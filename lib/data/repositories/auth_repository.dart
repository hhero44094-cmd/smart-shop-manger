import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:sqflite/sqflite.dart' show ConflictAlgorithm;
import '../database/database_helper.dart';
import '../models/user_model.dart';

class AuthRepository {
  AuthRepository({DatabaseHelper? dbHelper})
    : _dbHelper = dbHelper ?? DatabaseHelper.instance;
  final DatabaseHelper _dbHelper;

  static String hashPin(String pin) =>
      sha256.convert(utf8.encode(pin.trim())).toString();

  Future<UserModel?> getActiveUser() async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'users',
      where: 'is_active = 1',
      orderBy: 'id ASC',
      limit: 1,
    );
    return rows.isEmpty ? null : UserModel.fromMap(rows.first);
  }

  Future<bool> verifyPin(String pin) async {
    final user = await getActiveUser();
    if (user == null || user.pinHash != hashPin(pin)) return false;
    await _touch(user.id!);
    return true;
  }

  Future<bool> changePin({
    required String currentPin,
    required String newPin,
  }) async {
    if (newPin.trim().length < 4) {
      throw ArgumentError('PIN must be at least 4 digits.');
    }
    final user = await getActiveUser();
    if (user == null || user.pinHash != hashPin(currentPin)) return false;
    final db = await _dbHelper.database;
    await db.update(
      'users',
      {
        'pin_hash': hashPin(newPin),
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [user.id],
    );
    await _setMeta('pin_set', '1');
    return true;
  }

  // --- Own-PIN setup state (local only; sync_meta never syncs) ---

  Future<String?> _meta(String key) async {
    final db = await _dbHelper.database;
    try {
      final rows = await db.query(
        'sync_meta',
        where: 'key = ?',
        whereArgs: [key],
        limit: 1,
      );
      return rows.isEmpty ? null : rows.first['value'] as String?;
    } catch (_) {
      return null;
    }
  }

  Future<void> _setMeta(String key, String value) async {
    final db = await _dbHelper.database;
    try {
      await db.insert('sync_meta', {
        'key': key,
        'value': value,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    } catch (_) {
      // sync_meta exists from DB v2; ignore on very old backups.
    }
  }

  /// True once the shopkeeper has chosen their own PIN. Installs from
  /// before v1.2 still carry the seeded default PIN; those count as
  /// "not set" so the create-PIN prompt appears. A PIN the user already
  /// changed away from the default counts as set.
  Future<bool> isPinSet() async {
    if (await _meta('pin_set') == '1') return true;
    final user = await getActiveUser();
    if (user != null && user.pinHash != hashPin('1234')) {
      await _setMeta('pin_set', '1');
      return true;
    }
    return false;
  }

  /// True if the create-PIN prompt was already shown and skipped, so we
  /// do not nag on every launch. Turning app lock on in Settings asks
  /// again regardless.
  Future<bool> wasPinSetupSkipped() async =>
      await _meta('pin_setup_skipped') == '1';

  Future<void> markPinSetupSkipped() => _setMeta('pin_setup_skipped', '1');

  /// Sets a brand-new PIN without asking for the current one. Only call
  /// after first-time setup or a verified account re-confirmation
  /// (Forgot PIN), never from an unauthenticated screen.
  Future<void> setNewPin(String newPin) async {
    if (newPin.trim().length != 4) {
      throw ArgumentError('PIN must be 4 digits.');
    }
    final user = await getActiveUser();
    if (user == null) throw StateError('No local user found.');
    final db = await _dbHelper.database;
    await db.update(
      'users',
      {
        'pin_hash': hashPin(newPin),
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [user.id],
    );
    await _setMeta('pin_set', '1');
    await _setMeta('pin_setup_skipped', '0');
  }

  Future<void> setBiometricEnabled(bool enabled) async {
    final user = await getActiveUser();
    if (user == null) return;
    final db = await _dbHelper.database;
    await db.update(
      'users',
      {
        'biometric_enabled': enabled ? 1 : 0,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [user.id],
    );
  }

  Future<void> updateUserName(String fullName) async {
    final user = await getActiveUser();
    if (user == null) return;
    final db = await _dbHelper.database;
    await db.update(
      'users',
      {
        'full_name': fullName.trim(),
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [user.id],
    );
  }

  Future<void> recordBiometricLogin() async {
    final user = await getActiveUser();
    if (user != null) await _touch(user.id!);
  }

  Future<void> _touch(int id) async {
    final db = await _dbHelper.database;
    final now = DateTime.now().toIso8601String();
    await db.update(
      'users',
      {'last_login_at': now, 'updated_at': now},
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
