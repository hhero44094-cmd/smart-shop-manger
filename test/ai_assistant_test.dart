import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:smart_shop_manager/data/services/ai/ai_data_tools.dart';
import 'package:smart_shop_manager/data/services/ai/ai_settings_store.dart';
import 'package:smart_shop_manager/core/utils/pdf_generator.dart';
import 'package:smart_shop_manager/data/services/ai/gemini_ai_service.dart';

Map<String, dynamic> textResponse(String text) => {
  'candidates': [
    {
      'content': {
        'role': 'model',
        'parts': [
          {'text': text},
        ],
      },
    },
  ],
};

void main() {
  group('key masking and shape', () {
    test('mask shows only first/last 4', () {
      expect(
        AiSettingsStore.maskKey('AIzaSyD1234567890wXyZ'),
        'AIza••••••••wXyZ',
      );
      expect(AiSettingsStore.maskKey('short'), '••••••••');
    });

    test('shape check', () {
      expect(AiSettingsStore.looksLikeApiKey('AIzaSyD1234567890abcd'), isTrue);
      expect(AiSettingsStore.looksLikeApiKey('abc'), isFalse);
      expect(
        AiSettingsStore.looksLikeApiKey('AIzaSyD 1234567890abcd'),
        isFalse,
      );
    });
  });

  group('period ranges', () {
    final now = DateTime(2026, 12, 21, 15, 30);

    test('this_month starts on the 1st', () {
      final (start, end) = AiDataTools.periodRange('this_month', now: now);
      expect(start, DateTime(2026, 12, 1).toIso8601String());
      expect(end, DateTime(2026, 12, 21, 23, 59, 59, 999).toIso8601String());
    });

    test('last_month is the whole previous month', () {
      final (start, end) = AiDataTools.periodRange('last_month', now: now);
      expect(start, DateTime(2026, 11, 1).toIso8601String());
      expect(end, DateTime(2026, 11, 30, 23, 59, 59, 999).toIso8601String());
    });

    test('unknown period falls back to this_month', () {
      expect(
        AiDataTools.periodRange('nonsense', now: now),
        AiDataTools.periodRange('this_month', now: now),
      );
    });
  });

  group('response parsing and error classification', () {
    test('extractParts reads text and function calls', () {
      final parts = GeminiAiService.extractParts({
        'candidates': [
          {
            'content': {
              'parts': [
                {
                  'functionCall': {
                    'name': 'sales_summary',
                    'args': {'period': 'today'},
                  },
                },
              ],
            },
          },
        ],
      });
      expect(parts, hasLength(1));
      expect(parts.first['functionCall']['name'], 'sales_summary');
      expect(GeminiAiService.extractParts({}), isEmpty);
    });

    test('429 is quota, 400 api key is invalid, 404 is fallback-able', () {
      expect(
        GeminiAiService.classifyError(429, {}).kind,
        AiErrorKind.quotaExhausted,
      );
      expect(
        GeminiAiService.classifyError(400, {
          'error': {
            'message': 'API key not valid. Please pass a valid API key.',
          },
        }).kind,
        AiErrorKind.invalidKey,
      );
      expect(
        GeminiAiService.classifyError(404, {
          'error': {'message': 'models/x is not found'},
        }).kind,
        AiErrorKind.quotaExhausted,
      );
      expect(GeminiAiService.classifyError(500, {}).kind, AiErrorKind.unknown);
    });
  });

  group('list tools and plain text', () {
    test('declarations include list/overview tools', () {
      final names = AiDataTools.functionDeclarations()
          .map((d) => d['name'])
          .toList();
      expect(
        names,
        containsAll([
          'list_customers',
          'customer_detail',
          'list_suppliers',
          'supplier_detail',
          'list_products',
          'product_detail',
          'list_sales',
          'sale_detail',
          'list_purchases',
          'purchase_detail',
          'list_expenses',
          'cash_summary',
          'list_cash_transactions',
          'list_payments',
          'list_categories',
          'shop_info',
          'list_returns',
          'shop_overview',
          'customer_balances',
        ]),
      );
    });

    test('stripMarkdown removes bold, headings and backticks', () {
      expect(
        GeminiAiService.stripMarkdown('- **adil**: Rs 700\n## Total\n`x`'),
        '- adil: Rs 700\nTotal\nx',
      );
    });
  });

  group('model fallback chain', () {
    test('quota on first model silently falls to the next', () async {
      final tried = <String>[];
      final client = MockClient((request) async {
        tried.add(request.url.path);
        if (request.url.path.contains('gemini-3.5-flash-lite')) {
          return http.Response(
            jsonEncode({
              'error': {
                'message': 'Quota exceeded',
                'status': 'RESOURCE_EXHAUSTED',
              },
            }),
            429,
          );
        }
        return http.Response(
          jsonEncode(textResponse('Cake sab se zyada bika.')),
          200,
        );
      });
      final service = GeminiAiService(client: client);
      final reply = await service.ask(
        apiKey: 'test-key',
        question: 'Kya bika?',
      );
      expect(reply.text, contains('Cake'));
      expect(reply.modelUsed, 'gemini-3.1-flash-lite');
      expect(tried, hasLength(2));
    });

    test('invalid key stops immediately, no fallback', () async {
      var calls = 0;
      final client = MockClient((request) async {
        calls++;
        return http.Response(
          jsonEncode({
            'error': {'message': 'API key not valid.'},
          }),
          400,
        );
      });
      final service = GeminiAiService(client: client);
      await expectLater(
        service.ask(apiKey: 'bad', question: 'hi'),
        throwsA(
          isA<AiException>().having(
            (e) => e.kind,
            'kind',
            AiErrorKind.invalidKey,
          ),
        ),
      );
      expect(calls, 1);
    });

    test('function call round trip returns tool result to model', () async {
      var calls = 0;
      Map<String, dynamic>? secondBody;
      final client = MockClient((request) async {
        calls++;
        if (calls == 1) {
          return http.Response(
            jsonEncode({
              'candidates': [
                {
                  'content': {
                    'role': 'model',
                    'parts': [
                      {
                        'functionCall': {
                          'name': 'not_a_real_tool',
                          'args': <String, dynamic>{},
                        },
                      },
                    ],
                  },
                },
              ],
            }),
            200,
          );
        }
        secondBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(jsonEncode(textResponse('Jawab mil gaya.')), 200);
      });
      final service = GeminiAiService(client: client);
      final reply = await service.ask(apiKey: 'k', question: 'sawal');
      expect(reply.text, 'Jawab mil gaya.');
      expect(calls, 2);
      final contents = secondBody!['contents'] as List;
      final lastParts = (contents.last as Map)['parts'] as List;
      expect((lastParts.first as Map).containsKey('functionResponse'), isTrue);
    });
  });

  group('report PDFs', () {
    bool isPdf(List<int> bytes) =>
        bytes.length > 4 && String.fromCharCodes(bytes.take(4)) == '%PDF';

    test('table report PDF builds with totals and many rows', () async {
      final bytes = await PdfGenerator.generateTableReportPdf(
        shopName: 'FJ General Store',
        title: 'Udhaar Report',
        subtitle: '2 customer',
        headers: const ['#', 'Customer', 'Balance', 'Status'],
        rows: [
          for (var i = 0; i < 80; i++)
            ['${i + 1}', 'customer $i', 'Rs ${i * 10}', 'Udhaar baqi'],
        ],
        totalsRow: const ['', 'Total', 'Rs 31,600', ''],
      );
      expect(isPdf(bytes), isTrue);
      expect(bytes.length, greaterThan(2000));
    });

    test('table report PDF handles empty rows', () async {
      final bytes = await PdfGenerator.generateTableReportPdf(
        shopName: '',
        title: 'Stock Report',
        headers: const ['#', 'Product'],
        rows: const [],
      );
      expect(isPdf(bytes), isTrue);
    });

    test('AI answer PDF builds and sanitizes punctuation', () async {
      final bytes = await PdfGenerator.generateAiReportPdf(
        shopName: 'FJ General Store',
        entries: const [
          AiReportEntry(
            question: 'Sary customer ka list do?',
            answer:
                'Yeh rahe customers \u2014 adil: Rs 700\u2026\n- samir: Rs 0',
          ),
        ],
      );
      expect(isPdf(bytes), isTrue);
    });
  });
}
