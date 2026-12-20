import 'package:sqflite/sqflite.dart';

import '../../database/database_helper.dart';

/// Device-local storage for the user's own Gemini API key (BYOK).
///
/// The key lives in `sync_meta` inside the per-account database file.
/// `sync_meta` is NOT in [SyncTables.syncable], so the key is never
/// mirrored to Firestore, never logged, and each account on the same
/// phone keeps its own key. It only ever leaves the phone as the
/// `x-goog-api-key` header on requests to Google's Gemini API.
class AiSettingsStore {
  AiSettingsStore({DatabaseHelper? dbHelper})
    : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  final DatabaseHelper _dbHelper;

  static const String _keyApiKey = 'ai_gemini_api_key';
  static const String _keyEnabled = 'ai_assistant_enabled';

  Future<String?> _read(String key) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'sync_meta',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final value = rows.first['value'] as String?;
    return (value == null || value.isEmpty) ? null : value;
  }

  Future<void> _write(String key, String? value) async {
    final db = await _dbHelper.database;
    if (value == null || value.isEmpty) {
      await db.delete('sync_meta', where: 'key = ?', whereArgs: [key]);
    } else {
      await db.insert('sync_meta', {
        'key': key,
        'value': value,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  /// The saved Gemini API key, or null when none is set.
  Future<String?> apiKey() => _read(_keyApiKey);

  Future<bool> hasApiKey() async => (await apiKey()) != null;

  Future<void> saveApiKey(String key) => _write(_keyApiKey, key.trim());

  Future<void> removeApiKey() => _write(_keyApiKey, null);

  /// AI Assistant on/off. Defaults to ON once a key exists; the toggle
  /// only matters after setup.
  Future<bool> isEnabled() async => (await _read(_keyEnabled)) != '0';

  Future<void> setEnabled(bool enabled) =>
      _write(_keyEnabled, enabled ? '1' : '0');

  /// Masked form for display, e.g. `AIza••••••••wXyZ`. Never shows
  /// more than the first 4 and last 4 characters.
  static String maskKey(String key) {
    final k = key.trim();
    if (k.length <= 8) return '••••••••';
    return '${k.substring(0, 4)}••••••••${k.substring(k.length - 4)}';
  }

  /// Basic shape check so obvious paste mistakes are caught before a
  /// network call. Google AI Studio keys are long alphanumeric strings
  /// (usually starting with "AIza"); we only require plausible length
  /// and no spaces, so future key formats still work.
  static bool looksLikeApiKey(String key) {
    final k = key.trim();
    return k.length >= 20 && !k.contains(RegExp(r'\s'));
  }
}
