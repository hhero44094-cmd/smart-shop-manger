import 'dart:io';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sqflite/sqflite.dart';
import '../database/database_helper.dart';
import '../models/backup_history_model.dart';
import 'settings_repository.dart';

class BackupValidationResult {
  final bool isValid;
  final String message;
  final int tableCount;
  final int fileSizeBytes;
  const BackupValidationResult({
    required this.isValid,
    required this.message,
    this.tableCount = 0,
    this.fileSizeBytes = 0,
  });
}

class BackupRepository {
  BackupRepository({
    DatabaseHelper? dbHelper,
    SettingsRepository? settingsRepository,
  }) : _dbHelper = dbHelper ?? DatabaseHelper.instance,
       _settingsRepository = settingsRepository ?? SettingsRepository();
  final DatabaseHelper _dbHelper;
  final SettingsRepository _settingsRepository;

  static const List<String> _requiredTables = [
    'users',
    'shop_settings',
    'products',
    'categories',
    'customers',
    'suppliers',
    'sales',
    'sale_items',
    'purchases',
    'purchase_items',
    'expenses',
    'cash_transactions',
  ];

  Future<Directory> getBackupDirectory() async {
    final appDir = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(appDir.path, 'backups'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<BackupHistory> createBackup({String backupType = 'MANUAL'}) async {
    final backupDir = await getBackupDirectory();
    final dbPath = await _dbHelper.getDatabasePath();
    final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    final fileName = 'smart_shop_backup_$timestamp.db';
    final destPath = p.join(backupDir.path, fileName);
    final db = await _dbHelper.database;
    try {
      await db.rawQuery('PRAGMA wal_checkpoint(TRUNCATE)');
    } catch (_) {}
    await _dbHelper.closeDatabase();
    late File copied;
    try {
      final source = File(dbPath);
      if (!await source.exists()) {
        throw StateError('Database file does not exist.');
      }
      copied = await source.copy(destPath);
    } finally {
      await _dbHelper.reinitializeDatabase();
    }
    final record = BackupHistory(
      fileName: fileName,
      filePath: destPath,
      fileSizeBytes: await copied.length(),
      backupType: backupType,
      status: 'SUCCESS',
      createdAt: DateTime.now().toIso8601String(),
    );
    final reopened = await _dbHelper.database;
    final id = await reopened.insert('backup_history', record.toMap());
    return record.copyWith(id: id);
  }

  Future<void> shareBackupFile(String filePath) async {
    if (!await File(filePath).exists()) {
      throw StateError('Backup file not found on device.');
    }
    await Share.shareXFiles(
      [XFile(filePath)],
      subject: 'Smart Shop Manager Backup',
      text: 'Smart Shop Manager offline database backup file.',
    );
  }

  Future<BackupValidationResult> validateBackupFile(String filePath) async {
    final file = File(filePath);
    if (!await file.exists()) {
      return const BackupValidationResult(
        isValid: false,
        message: 'Selected backup file does not exist.',
      );
    }
    final size = await file.length();
    if (size < 4096) {
      return BackupValidationResult(
        isValid: false,
        message: 'Backup file is too small or corrupted.',
        fileSizeBytes: size,
      );
    }
    final headerBytes = await file.openRead(0, 16).first;
    if (String.fromCharCodes(headerBytes.take(15)) != 'SQLite format 3') {
      return BackupValidationResult(
        isValid: false,
        message: 'Invalid file format. Please select a valid .db backup file.',
        fileSizeBytes: size,
      );
    }
    Database? tempDb;
    try {
      tempDb = await openReadOnlyDatabase(filePath);
      final rows = await tempDb.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table'",
      );
      final names = rows.map((r) => (r['name'] as String?) ?? '').toSet();
      for (final t in _requiredTables) {
        if (!names.contains(t)) {
          return BackupValidationResult(
            isValid: false,
            message: 'Incompatible backup: missing required table "$t".',
            tableCount: names.length,
            fileSizeBytes: size,
          );
        }
      }
      return BackupValidationResult(
        isValid: true,
        message: 'Backup file verified successfully.',
        tableCount: names.length,
        fileSizeBytes: size,
      );
    } catch (e) {
      return BackupValidationResult(
        isValid: false,
        message: 'Unable to read backup database: $e',
        fileSizeBytes: size,
      );
    } finally {
      await tempDb?.close();
    }
  }

  Future<void> restoreFromFile(String sourceFilePath) async {
    final validation = await validateBackupFile(sourceFilePath);
    if (!validation.isValid) throw StateError(validation.message);
    final dbPath = await _dbHelper.getDatabasePath();
    final backupDir = await getBackupDirectory();
    final safetyPath = p.join(
      backupDir.path,
      'pre_restore_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}.db',
    );
    await _dbHelper.closeDatabase();
    final current = File(dbPath);
    var createdSafety = false;
    if (await current.exists()) {
      await current.copy(safetyPath);
      createdSafety = true;
    }
    try {
      final wal = File('$dbPath-wal');
      final shm = File('$dbPath-shm');
      if (await wal.exists()) await wal.delete();
      if (await shm.exists()) await shm.delete();
      await File(sourceFilePath).copy(dbPath);
      await _dbHelper.reinitializeDatabase();
      // The restored file becomes THIS account's database: rebind its
      // ownership metadata so sync treats it as this shop's data.
      final activeUid = _dbHelper.activeAccountUid;
      if (activeUid != null) {
        final db = await _dbHelper.database;
        await db.insert('sync_meta', {
          'key': 'account_uid',
          'value': activeUid,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    } catch (e) {
      if (createdSafety && await File(safetyPath).exists()) {
        await File(safetyPath).copy(dbPath);
        await _dbHelper.reinitializeDatabase();
      }
      rethrow;
    }
  }

  Future<List<BackupHistory>> getBackupHistory({int limit = 20}) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'backup_history',
      orderBy: 'created_at DESC, id DESC',
      limit: limit,
    );
    return rows.map(BackupHistory.fromMap).toList();
  }

  Future<BackupHistory?> getLastBackup() async {
    final list = await getBackupHistory(limit: 1);
    return list.isEmpty ? null : list.first;
  }

  Future<BackupHistory?> checkAndRunAutoBackup() async {
    final settings = await _settingsRepository.getSettings();
    if (!settings.autoBackupEnabled) return null;
    final last = await getLastBackup();
    final todayKey = DateFormat('yyyy-MM-dd').format(DateTime.now());
    if (last != null && last.createdAt.startsWith(todayKey)) return null;
    return createBackup(backupType: 'AUTO');
  }
}
