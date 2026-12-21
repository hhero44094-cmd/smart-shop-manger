import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/pdf_generator.dart';
import '../../../providers/settings_provider.dart';
import '../../../data/services/ai/ai_settings_store.dart';
import '../../../data/services/ai/gemini_ai_service.dart';
import '../../../data/services/report_pdf_service.dart';
import '../../navigation/main_shell.dart';

class _ChatMessage {
  const _ChatMessage({
    required this.text,
    required this.fromUser,
    this.question,
    this.isError = false,
  });
  final String text;
  final bool fromUser;

  /// For AI answers: the question that produced this answer (for PDF).
  final String? question;
  final bool isError;
}

/// AI Assistant chat: ask about sales, profit, stock and udhaar in
/// Roman Urdu or English. Read-only — the AI only explains numbers
/// the app computes locally.
class AiAssistantScreen extends StatefulWidget {
  const AiAssistantScreen({super.key});

  @override
  State<AiAssistantScreen> createState() => _AiAssistantScreenState();
}

class _AiAssistantScreenState extends State<AiAssistantScreen> {
  final _store = AiSettingsStore();
  final _service = GeminiAiService();
  final _inputCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  final List<_ChatMessage> _messages = [];
  List<Map<String, dynamic>> _history = const [];

  bool _loadingSetup = true;
  bool _hasKey = false;
  bool _enabled = true;
  bool _sending = false;
  bool _generatingReport = false;

  static const List<String> _suggestions = [
    'Sab se zyada kya bika?',
    'Kis customer ka sab se zyada udhaar hai?',
    'Is mahinay munafa kitna hua?',
    'Stock kam kis ka hai?',
    'Aaj ki sale kitni hui?',
    'Is mahinay kharcha kitna hua?',
  ];

  @override
  void initState() {
    super.initState();
    _loadSetup();
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSetup() async {
    final hasKey = await _store.hasApiKey();
    final enabled = await _store.isEnabled();
    if (!mounted) return;
    setState(() {
      _hasKey = hasKey;
      _enabled = enabled;
      _loadingSetup = false;
    });
  }

  Future<void> _openSettings() async {
    await Navigator.pushNamed(context, AppRoutes.appSettings);
    if (mounted) _loadSetup();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send([String? preset]) async {
    final question = (preset ?? _inputCtrl.text).trim();
    if (question.isEmpty || _sending) return;
    final apiKey = await _store.apiKey();
    if (!mounted) return;
    if (apiKey == null) {
      setState(() => _hasKey = false);
      return;
    }
    _inputCtrl.clear();
    setState(() {
      _messages.add(_ChatMessage(text: question, fromUser: true));
      _sending = true;
    });
    _scrollToBottom();
    try {
      final reply = await _service.ask(
        apiKey: apiKey,
        question: question,
        history: _history,
      );
      if (!mounted) return;
      setState(() {
        _history = reply.contents;
        _messages.add(
          _ChatMessage(text: reply.text, fromUser: false, question: question),
        );
      });
    } on AiException catch (e) {
      if (!mounted) return;
      setState(() {
        _messages.add(
          _ChatMessage(
            text: _friendlyError(e),
            fromUser: false,
            question: question,
            isError: true,
          ),
        );
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _messages.add(
          _ChatMessage(
            text: 'Kuch masla ho gaya. Dobara koshish karen.',
            fromUser: false,
            question: question,
            isError: true,
          ),
        );
      });
    } finally {
      if (mounted) setState(() => _sending = false);
      _scrollToBottom();
    }
  }

  Future<void> _downloadReport(ShopReportType type) async {
    if (_generatingReport) return;
    setState(() => _generatingReport = true);
    try {
      final settings = context.read<SettingsProvider>().settings;
      final report = await ReportPdfService().build(
        type,
        shopName: settings.shopName,
        currencySymbol: settings.currencySymbol,
      );
      // System share sheet: save/download, WhatsApp, print, etc.
      await PdfGenerator.sharePdf(report.bytes, report.fileName);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('PDF nahi ban saka. Dobara koshish karen.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _generatingReport = false);
    }
  }

  bool get _hasAnswers => _messages.any((m) => !m.fromUser && !m.isError);

  Future<void> _exportPdf(List<AiReportEntry> entries) async {
    if (entries.isEmpty) return;
    try {
      final shopName = context.read<SettingsProvider>().settings.shopName;
      final bytes = await PdfGenerator.generateAiReportPdf(
        shopName: shopName,
        entries: entries,
      );
      final now = DateTime.now();
      String two(int v) => v.toString().padLeft(2, '0');
      final fileName =
          'ai-report-${now.year}-${two(now.month)}-${two(now.day)}.pdf';
      // System share sheet: save/download, WhatsApp, print, etc.
      await PdfGenerator.sharePdf(bytes, fileName);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('PDF nahi ban saka. Dobara koshish karen.'),
        ),
      );
    }
  }

  void _exportAnswer(_ChatMessage message) {
    _exportPdf([
      AiReportEntry(question: message.question ?? '', answer: message.text),
    ]);
  }

  void _exportChat() {
    _exportPdf([
      for (final m in _messages)
        if (!m.fromUser && !m.isError)
          AiReportEntry(question: m.question ?? '', answer: m.text),
    ]);
  }

  Future<void> _copyAnswer(_ChatMessage message) async {
    await Clipboard.setData(ClipboardData(text: message.text));
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Jawab copy ho gaya.')));
  }

  String _friendlyError(AiException e) {
    switch (e.kind) {
      case AiErrorKind.noKey:
        return 'Pehle Settings mein apni Gemini API key add karen.';
      case AiErrorKind.invalidKey:
        return 'API key sahi nahi hai. Settings mein ja kar key check karen.';
      case AiErrorKind.offline:
        return 'Internet band hai. AI Assistant ke liye internet chahiye, '
            'baqi app offline chalti rahegi.';
      case AiErrorKind.quotaExhausted:
        return 'Aaj ki free AI limit khatam ho gayi hai. '
            'Kal dobara koshish karen, ya apni key ka plan check karen.';
      case AiErrorKind.unknown:
        return e.message;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.auto_awesome_rounded, size: 20),
            SizedBox(width: 8),
            Text('AI Assistant'),
          ],
        ),
        actions: [
          if (_hasAnswers)
            IconButton(
              tooltip: 'Poori chat ki PDF',
              icon: const Icon(Icons.picture_as_pdf_outlined),
              onPressed: _exportChat,
            ),
        ],
      ),
      body: _loadingSetup
          ? const Center(child: CircularProgressIndicator())
          : (!_hasKey || !_enabled)
          ? _buildSetupGuide()
          : _buildChat(),
    );
  }

  Widget _buildSetupGuide() {
    final turnedOff = _hasKey && !_enabled;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const SizedBox(height: 24),
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppColors.primaryNavy, AppColors.emerald],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Icon(
            Icons.auto_awesome_rounded,
            color: Colors.white,
            size: 36,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          turnedOff ? 'AI Assistant band hai' : 'AI Assistant setup karen',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        Text(
          turnedOff
              ? 'Settings se AI Assistant on karen, phir yahan sawal pooch sakte hain.'
              : 'Apni muft Gemini API key add karen, phir dukaan ke hisaab '
                    'ke baray mein sawal pooch sakte hain — sab se zyada kya '
                    'bika, munafa kitna hua, kis ka udhaar zyada hai. '
                    'Key sirf is phone mein rehti hai.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 20),
        ElevatedButton.icon(
          onPressed: _openSettings,
          icon: const Icon(Icons.settings_outlined),
          label: const Text('Settings mein key add karen'),
        ),
      ],
    );
  }

  Widget _buildChat() {
    return Column(
      children: [
        Expanded(
          child: _messages.isEmpty
              ? _buildEmptyState()
              : ListView.builder(
                  controller: _scrollCtrl,
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  itemCount: _messages.length + (_sending ? 1 : 0),
                  itemBuilder: (context, i) {
                    if (i == _messages.length) {
                      return const _TypingBubble();
                    }
                    return _MessageBubble(
                      message: _messages[i],
                      onPdf: () => _exportAnswer(_messages[i]),
                      onCopy: () => _copyAnswer(_messages[i]),
                    );
                  },
                ),
        ),
        _buildReportPdfRow(),
        if (_messages.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in _suggestions)
                  ActionChip(
                    label: Text(s),
                    onPressed: _sending ? null : () => _send(s),
                  ),
              ],
            ),
          ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _inputCtrl,
                    minLines: 1,
                    maxLines: 3,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(),
                    decoration: const InputDecoration(
                      hintText: 'Sawal likhen… e.g. Sab se zyada kya bika?',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(24)),
                      ),
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: _sending ? null : () => _send(),
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.emerald,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.send_rounded),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildReportPdfRow() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 0, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.picture_as_pdf_outlined,
                size: 16,
                color: AppColors.emeraldDark,
              ),
              const SizedBox(width: 6),
              Text(
                'Report PDF download karen',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: AppColors.primaryNavy,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (_generatingReport) ...[
                const SizedBox(width: 10),
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.only(right: 16),
            child: Row(
              children: [
                for (final type in ShopReportType.values) ...[
                  ActionChip(
                    avatar: const Icon(
                      Icons.download_rounded,
                      size: 16,
                      color: AppColors.emeraldDark,
                    ),
                    label: Text(ReportPdfService.labels[type]!),
                    backgroundColor: AppColors.emeraldSoft,
                    side: BorderSide.none,
                    onPressed: _generatingReport
                        ? null
                        : () => _downloadReport(type),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.auto_awesome_rounded,
              size: 44,
              color: AppColors.emerald,
            ),
            const SizedBox(height: 12),
            Text(
              'Dukaan ke hisaab ke baray mein poochen',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              'Roman Urdu ya English, jis mein chahen sawal karen. '
              'AI sirf report parh kar jawab deti hai, data badalti nahi.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.onPdf,
    required this.onCopy,
  });
  final _ChatMessage message;
  final VoidCallback onPdf;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final fromUser = message.fromUser;
    return Align(
      alignment: fromUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.82,
        ),
        decoration: BoxDecoration(
          color: fromUser ? AppColors.emerald : AppColors.cardBackground,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(fromUser ? 16 : 4),
            bottomRight: Radius.circular(fromUser ? 4 : 16),
          ),
          border: fromUser ? null : Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            SelectableText(
              message.text,
              style: TextStyle(
                color: fromUser ? Colors.white : AppColors.textPrimary,
                fontSize: 14.5,
                height: 1.35,
              ),
            ),
            if (!fromUser && !message.isError) ...[
              const SizedBox(height: 6),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _BubbleAction(
                    icon: Icons.picture_as_pdf_outlined,
                    label: 'PDF',
                    onPressed: onPdf,
                  ),
                  const SizedBox(width: 4),
                  _BubbleAction(
                    icon: Icons.copy_outlined,
                    label: 'Copy',
                    onPressed: onCopy,
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TypingBubble extends StatefulWidget {
  const _TypingBubble();

  @override
  State<_TypingBubble> createState() => _TypingBubbleState();
}

class _TypingBubbleState extends State<_TypingBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (context, _) {
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < 3; i++) ...[
                  if (i > 0) const SizedBox(width: 5),
                  Opacity(
                    opacity: 0.3 + 0.7 * ((_ctrl.value + i / 3) % 1),
                    child: const CircleAvatar(
                      radius: 4,
                      backgroundColor: AppColors.emerald,
                    ),
                  ),
                ],
                const SizedBox(width: 10),
                const Text(
                  'AI soch raha hai…',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _BubbleAction extends StatelessWidget {
  const _BubbleAction({
    required this.icon,
    required this.label,
    required this.onPressed,
  });
  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: AppColors.emeraldDark,
        backgroundColor: AppColors.emeraldSoft,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
      icon: Icon(icon, size: 15),
      label: Text(label),
    );
  }
}
