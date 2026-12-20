import 'dart:convert';
import 'package:crypto/crypto.dart';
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
    return true;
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
