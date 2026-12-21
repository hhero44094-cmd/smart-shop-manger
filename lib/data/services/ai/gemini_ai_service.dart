import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'ai_data_tools.dart';

/// Why an AI request failed, so the UI can show the right message.
enum AiErrorKind {
  /// No API key saved yet.
  noKey,

  /// Key rejected by Google (wrong / revoked key).
  invalidKey,

  /// No internet connection.
  offline,

  /// Every model in the fallback chain hit its quota / was unavailable.
  quotaExhausted,

  /// Anything else (server error, bad response, timeout).
  unknown,
}

class AiException implements Exception {
  const AiException(this.kind, this.message);
  final AiErrorKind kind;
  final String message;
  @override
  String toString() => 'AiException($kind): $message';
}

class AiReply {
  const AiReply({
    required this.text,
    required this.modelUsed,
    required this.contents,
  });

  final String text;

  /// Which model in the fallback chain actually answered.
  final String modelUsed;

  /// Updated conversation contents to pass back on the next question.
  final List<Map<String, dynamic>> contents;
}

/// Gemini REST client with read-only function calling and an automatic
/// model fallback chain: if one model is out of quota (429),
/// unavailable (404) or erroring (5xx), the next model is tried
/// silently — the user just gets an answer.
class GeminiAiService {
  GeminiAiService({
    http.Client? client,
    AiDataTools? tools,
    List<String>? models,
  }) : _client = client ?? http.Client(),
       _tools = tools ?? AiDataTools(),
       models = models ?? fallbackModels;

  final http.Client _client;
  final AiDataTools _tools;

  /// Model fallback chain, best free limits first. Edit this one list
  /// when Google renames/retires models.
  static const List<String> fallbackModels = [
    'gemini-3.5-flash-lite',
    'gemini-3.1-flash-lite',
    'gemini-3.8-flash',
    'gemini-3.6-flash',
  ];

  final List<String> models;

  static const String _baseUrl =
      'https://generativelanguage.googleapis.com/v1beta/models';
  static const Duration _requestTimeout = Duration(seconds: 40);
  static const int _maxToolRounds = 4;
  static const int _maxHistoryTurns = 20;

  static const String systemPrompt = '''
You are the AI Assistant inside Smart Shop Manager, a shop accounting app used by small shopkeepers in Pakistan.
You have FULL read access to the shop data through your tools: customers (with phone numbers and addresses), suppliers, products (SKU, barcode, cost and sale price, stock), sales invoices and their items, purchases, expenses, cash, payments, categories, returns and shop info. Whatever information is in the app, you can get it with the right tool.
Rules:
- Answer ONLY from the tool results. Never invent numbers, names or phone numbers.
- For ANY question about app/shop information, call the right tool first. Never say "mere paas record nahi hai" or "ye information available nahi" without checking a tool. If a tool returns found:false or an empty list, only then say plainly that it is not in the app.
- You may call several tools for one question (e.g. customer_detail plus list_sales).
- Tool choice: "sary/sab customer", "customer ke naam aur number/list", "kitnay customer hain" -> list_customers (ALL customers with phone, even zero balance). One specific customer -> customer_detail. customer_balances is ONLY for udhaar questions (kis ka kitna udhaar hai). All suppliers -> list_suppliers, one supplier -> supplier_detail. Products/items list -> list_products, one product -> product_detail. Sales list -> list_sales, one invoice -> sale_detail. Purchases -> list_purchases / purchase_detail. Kharcha detail -> list_expenses. Cash/balance -> cash_summary or list_cash_transactions. Payments -> list_payments. Categories -> list_categories. Dukaan ki maloomat -> shop_info. Returns/wapsi -> list_returns. General shop/app overview -> shop_overview.
- When the user asks for a list, give the FULL list from the tool result (every name/number), not just a summary. If the tool note says only first N shown, tell the user that too.
- Plain text ONLY. Never use markdown: no **bold**, no __, no # headings, no tables. Simple lines are fine; a dash "- " list is ok.
- Reply in the SAME language as the user: Roman Urdu question -> Roman Urdu answer; English question -> English answer; Urdu script -> Urdu script.
- Keep answers short, clear and friendly. Use "Rs" for money, e.g. Rs 12,500.
- A short practical suggestion is welcome (e.g. low stock warning), but never change or promise to change any data. You are read-only.
- If the question is not about the shop, politely say you only help with shop accounts, stock and reports.
''';

  /// Asks one question. [history] is the contents list from the
  /// previous [AiReply] (empty for a new chat).
  Future<AiReply> ask({
    required String apiKey,
    required String question,
    List<Map<String, dynamic>> history = const [],
  }) async {
    final contents = <Map<String, dynamic>>[
      ...history,
      {
        'role': 'user',
        'parts': [
          {'text': question},
        ],
      },
    ];

    AiException? lastError;
    for (final model in models) {
      try {
        final reply = await _askModel(apiKey, model, contents);
        return AiReply(
          text: reply.text,
          modelUsed: model,
          contents: _trimHistory(reply.contents),
        );
      } on AiException catch (e) {
        // Wrong key / offline will fail on every model: stop at once.
        if (e.kind == AiErrorKind.invalidKey || e.kind == AiErrorKind.offline) {
          rethrow;
        }
        lastError = e; // quota / unavailable: try next model silently
      }
    }
    throw lastError ??
        const AiException(
          AiErrorKind.quotaExhausted,
          'All AI models are busy right now.',
        );
  }

  /// Sends a tiny request to check the key works. Returns the model
  /// that answered. Throws [AiException] with a friendly kind.
  Future<String> testConnection(String apiKey) async {
    final reply = await ask(apiKey: apiKey, question: 'Reply with: OK');
    return reply.modelUsed;
  }

  Future<AiReply> _askModel(
    String apiKey,
    String model,
    List<Map<String, dynamic>> initialContents,
  ) async {
    final contents = List<Map<String, dynamic>>.from(initialContents);

    for (var round = 0; round <= _maxToolRounds; round++) {
      final response = await _post(apiKey, model, {
        'systemInstruction': {
          'parts': [
            {'text': systemPrompt},
          ],
        },
        'contents': contents,
        'tools': [
          {'functionDeclarations': AiDataTools.functionDeclarations()},
        ],
        'toolConfig': {
          'functionCallingConfig': {'mode': 'AUTO'},
        },
        'generationConfig': {'temperature': 0.3, 'maxOutputTokens': 1024},
      });

      final parts = extractParts(response);
      final functionCalls = parts
          .where((p) => p['functionCall'] is Map)
          .toList();

      if (functionCalls.isEmpty || round == _maxToolRounds) {
        final text = stripMarkdown(
          parts.map((p) => p['text']).whereType<String>().join(),
        ).trim();
        if (text.isEmpty) {
          throw const AiException(
            AiErrorKind.unknown,
            'AI returned an empty answer.',
          );
        }
        contents.add({
          'role': 'model',
          'parts': [
            {'text': text},
          ],
        });
        return AiReply(text: text, modelUsed: model, contents: contents);
      }

      // Model wants shop data: run each read-only tool locally and
      // hand back only the aggregated summary.
      contents.add({'role': 'model', 'parts': parts});
      final responseParts = <Map<String, dynamic>>[];
      for (final part in functionCalls) {
        final call = Map<String, dynamic>.from(part['functionCall'] as Map);
        final name = call['name'] as String? ?? '';
        final args = call['args'] is Map
            ? Map<String, dynamic>.from(call['args'] as Map)
            : <String, dynamic>{};
        final result = await _tools.execute(name, args);
        responseParts.add({
          'functionResponse': {
            'name': name,
            'response': {'result': result},
          },
        });
      }
      contents.add({'role': 'user', 'parts': responseParts});
    }
    throw const AiException(AiErrorKind.unknown, 'AI took too many steps.');
  }

  Future<Map<String, dynamic>> _post(
    String apiKey,
    String model,
    Map<String, dynamic> body,
  ) async {
    final http.Response response;
    try {
      response = await _client
          .post(
            Uri.parse('$_baseUrl/$model:generateContent'),
            headers: {
              'Content-Type': 'application/json',
              'x-goog-api-key': apiKey,
            },
            body: jsonEncode(body),
          )
          .timeout(_requestTimeout);
    } on SocketException {
      throw const AiException(
        AiErrorKind.offline,
        'No internet connection. AI Assistant needs internet; '
        'the rest of the app works offline.',
      );
    } on TimeoutException {
      throw const AiException(
        AiErrorKind.unknown,
        'AI took too long to answer. Please try again.',
      );
    } on http.ClientException {
      throw const AiException(
        AiErrorKind.offline,
        'No internet connection. AI Assistant needs internet; '
        'the rest of the app works offline.',
      );
    }

    Map<String, dynamic> decoded;
    try {
      decoded = Map<String, dynamic>.from(jsonDecode(response.body) as Map);
    } catch (_) {
      decoded = {};
    }

    if (response.statusCode == 200) return decoded;
    throw classifyError(response.statusCode, decoded);
  }

  // ------------------------------------------------------------ parsing

  /// Extracts the parts of the first candidate. Pure and unit-testable.
  static List<Map<String, dynamic>> extractParts(
    Map<String, dynamic> response,
  ) {
    final candidates = response['candidates'];
    if (candidates is! List || candidates.isEmpty) return const [];
    final first = candidates.first;
    if (first is! Map) return const [];
    final content = first['content'];
    if (content is! Map) return const [];
    final parts = content['parts'];
    if (parts is! List) return const [];
    return [
      for (final p in parts)
        if (p is Map) Map<String, dynamic>.from(p),
    ];
  }

  /// Maps an HTTP error to an [AiException]. Pure and unit-testable.
  /// The API key is never included in messages.
  static AiException classifyError(int statusCode, Map<String, dynamic> body) {
    final error = body['error'];
    final message = error is Map ? (error['message'] as String? ?? '') : '';
    final lower = message.toLowerCase();

    if (statusCode == 429 ||
        lower.contains('quota') ||
        lower.contains('resource_exhausted') ||
        lower.contains('rate limit')) {
      return const AiException(
        AiErrorKind.quotaExhausted,
        'AI free limit reached for now.',
      );
    }
    if (statusCode == 401 ||
        statusCode == 403 ||
        lower.contains('api key') ||
        lower.contains('api_key')) {
      return const AiException(
        AiErrorKind.invalidKey,
        'Gemini API key is not valid. Please check the key in Settings.',
      );
    }
    if (statusCode == 404 || lower.contains('not found')) {
      // Model retired/unavailable: fallback chain handles it.
      return const AiException(
        AiErrorKind.quotaExhausted,
        'AI model unavailable.',
      );
    }
    if (statusCode >= 500) {
      return const AiException(
        AiErrorKind.unknown,
        'Google AI server problem. Please try again in a little while.',
      );
    }
    return const AiException(
      AiErrorKind.unknown,
      'AI request failed. Please try again.',
    );
  }

  /// Defensive plain-text cleanup: the chat UI shows raw text, so
  /// remove markdown markers the model may still emit. Pure/testable.
  static String stripMarkdown(String text) {
    var out = text.replaceAll('**', '').replaceAll('__', '');
    out = out.replaceAll(RegExp(r'^#{1,6}\s+', multiLine: true), '');
    out = out.replaceAll(RegExp(r'`{1,3}'), '');
    return out;
  }

  static List<Map<String, dynamic>> _trimHistory(
    List<Map<String, dynamic>> contents,
  ) {
    if (contents.length <= _maxHistoryTurns) return contents;
    // Keep the tail, but never start mid tool-exchange: drop leading
    // functionResponse turns so the conversation stays valid.
    var trimmed = contents.sublist(contents.length - _maxHistoryTurns);
    while (trimmed.isNotEmpty &&
        (trimmed.first['parts'] as List?)?.any(
              (p) => p is Map && p.containsKey('functionResponse'),
            ) ==
            true) {
      trimmed = trimmed.sublist(1);
    }
    return trimmed;
  }
}
