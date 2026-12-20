import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/services/ai/ai_settings_store.dart';
import '../../../data/services/ai/gemini_ai_service.dart';
import '../../widgets/app_card.dart';

/// "AI Assistant" section for App Settings: add your own Gemini API
/// key (BYOK), test it, remove it, turn the assistant on/off.
/// The key is stored only on this phone and shown masked.
class AiSettingsSection extends StatefulWidget {
  const AiSettingsSection({super.key});

  @override
  State<AiSettingsSection> createState() => _AiSettingsSectionState();
}

class _AiSettingsSectionState extends State<AiSettingsSection> {
  final _store = AiSettingsStore();
  final _keyCtrl = TextEditingController();

  bool _loading = true;
  bool _enabled = true;
  String? _savedKey;
  bool _busy = false;
  String? _statusText;
  bool _statusIsError = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _keyCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final key = await _store.apiKey();
    final enabled = await _store.isEnabled();
    if (!mounted) return;
    setState(() {
      _savedKey = key;
      _enabled = enabled;
      _loading = false;
    });
  }

  void _setStatus(String text, {bool isError = false}) {
    if (!mounted) return;
    setState(() {
      _statusText = text;
      _statusIsError = isError;
    });
  }

  Future<void> _saveKey() async {
    final key = _keyCtrl.text.trim();
    if (!AiSettingsStore.looksLikeApiKey(key)) {
      _setStatus(
        'Ye key sahi nahi lag rahi. Google AI Studio se poori key '
        'copy karke paste karen.',
        isError: true,
      );
      return;
    }
    setState(() => _busy = true);
    await _store.saveApiKey(key);
    _keyCtrl.clear();
    if (!mounted) return;
    setState(() {
      _savedKey = key;
      _busy = false;
    });
    _setStatus('Key save ho gayi. Ab "Test connection" dabayen.');
  }

  Future<void> _testConnection() async {
    final key = _savedKey;
    if (key == null) return;
    setState(() => _busy = true);
    _setStatus('Connection check ho raha hai…');
    try {
      final model = await GeminiAiService().testConnection(key);
      _setStatus('Connection theek hai. Model: $model');
    } on AiException catch (e) {
      _setStatus(_friendly(e), isError: true);
    } catch (_) {
      _setStatus(
        'Connection check nahi ho saka. Dobara koshish karen.',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _friendly(AiException e) {
    switch (e.kind) {
      case AiErrorKind.invalidKey:
        return 'Key ghalat hai ya band ho chuki hai. Nayi key bana kar add karen.';
      case AiErrorKind.offline:
        return 'Internet band hai. Net on karke dobara test karen.';
      case AiErrorKind.quotaExhausted:
        return 'Key theek hai, lekin aaj ki free limit khatam hai. Kal dobara koshish karen.';
      case AiErrorKind.noKey:
        return 'Pehle key add karen.';
      case AiErrorKind.unknown:
        return e.message;
    }
  }

  Future<void> _removeKey() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('API key remove karen?'),
        content: const Text(
          'Key is phone se delete ho jayegi aur AI Assistant band ho '
          'jayega. Dukaan ka data mehfooz rahega.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _store.removeApiKey();
    if (!mounted) return;
    setState(() => _savedKey = null);
    _setStatus('Key remove ho gayi.');
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.emeraldSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.auto_awesome_rounded,
                  color: AppColors.emerald,
                  size: 19,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'AI Assistant',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    Text(
                      'Apni Gemini API key se hisaab ke sawal poochen',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              Switch(
                value: _enabled,
                onChanged: _loading
                    ? null
                    : (v) async {
                        await _store.setEnabled(v);
                        if (mounted) setState(() => _enabled = v);
                      },
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_loading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(8),
                child: CircularProgressIndicator(),
              ),
            )
          else ...[
            if (_savedKey != null) ...[
              Row(
                children: [
                  const Icon(
                    Icons.key_rounded,
                    size: 16,
                    color: AppColors.emerald,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Key saved: ${AiSettingsStore.maskKey(_savedKey!)}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : _testConnection,
                      icon: const Icon(Icons.wifi_tethering_rounded, size: 18),
                      label: const Text('Test connection'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : _removeKey,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.alertRed,
                      ),
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      label: const Text('Remove key'),
                    ),
                  ),
                ],
              ),
            ] else ...[
              TextField(
                controller: _keyCtrl,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                decoration: const InputDecoration(
                  labelText: 'Gemini API Key',
                  hintText: 'AIza…',
                  prefixIcon: Icon(Icons.key_rounded),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _busy ? null : _saveKey,
                  icon: const Icon(Icons.save_outlined),
                  label: const Text('Save key'),
                ),
              ),
            ],
            if (_statusText != null) ...[
              const SizedBox(height: 10),
              Text(
                _statusText!,
                style: TextStyle(
                  fontSize: 12.5,
                  color: _statusIsError
                      ? AppColors.alertRed
                      : AppColors.emeraldDark,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 12),
            const _KeyGuide(),
          ],
        ],
      ),
    );
  }
}

class _KeyGuide extends StatelessWidget {
  const _KeyGuide();

  @override
  Widget build(BuildContext context) {
    const steps = [
      'Browser mein aistudio.google.com kholen aur apne Google account se login karen.',
      '"Get API key" par tap karke nayi key banayen (muft hai).',
      'Key copy karke yahan paste karen aur Save dabayen.',
      'Key sirf is phone mein rehti hai — cloud par nahi jati.',
    ];
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.emeraldSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Muft key kaisay milegi?',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          ),
          const SizedBox(height: 6),
          for (var i = 0; i < steps.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                '${i + 1}. ${steps[i]}',
                style: const TextStyle(fontSize: 12.5, height: 1.35),
              ),
            ),
        ],
      ),
    );
  }
}
