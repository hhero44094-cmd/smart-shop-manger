import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:sqflite/sqflite.dart';

import '../database/database_helper.dart';
import '../repositories/backup_repository.dart';
import 'auth_service.dart';
import 'shop_wipe.dart';
import 'sync_service.dart';

/// User-facing reset failure with a Roman Urdu message for the UI.
class ResetShopException implements Exception {
  ResetShopException(this.message);
  final String message;
  @override
  String toString() => message;
}

class ResetShopResult {
  const ResetShopResult({
    required this.backupFileName,
    required this.backupFilePath,
    required this.cloudRowsDeleted,
    required this.cloudWiped,
  });

  final String backupFileName;
  final String backupFilePath;

  /// Cloud documents tombstoned (0 for a local-only reset).
  final int cloudRowsDeleted;
  final bool cloudWiped;
}

/// "Reset Shop Data" — account, PIN/fingerprint and Gemini API key
/// stay; every shop record goes, on this phone and in the cloud.
///
/// Order is deliberate:
/// 1. Connectivity + login check (cloud accounts only). Offline =
///    blocked, because a local-only wipe would let the cloud copy
///    restore everything on the next sync.
/// 2. Pause sync and wait for any running cycle to abort, so no pull
///    restores rows mid-wipe and no push re-uploads them.
/// 3. Auto-backup the database file. If this fails, nothing is wiped.
/// 4. Tombstone every cloud row + publish factory-default settings +
///    a reset marker other phones honor on pull. Local data is still
///    untouched here; if the cloud step fails, sync resumes and the
///    shop is as it was (any tombstones already written will simply
///    delete those rows locally on the next pull — backup exists).
/// 5. Wipe local tables in one transaction, clear sync queue/map,
///    and set pull/push watermarks to the reset timestamp so this
///    phone never pulls its own tombstones back.
/// 6. Resume sync. The queue is empty and only the default settings
///    row is mapped, so the next sync is a no-op.
class ResetShopService {
  ResetShopService({
    DatabaseHelper? dbHelper,
    BackupRepository? backupRepository,
  }) : _dbHelper = dbHelper ?? DatabaseHelper.instance,
       _backupRepository = backupRepository ?? BackupRepository();

  final DatabaseHelper _dbHelper;
  final BackupRepository _backupRepository;

  Future<ResetShopResult> resetShopData() async {
    final user = AuthService.instance.currentUser;
    final cloudAccount = user != null && AuthService.instance.firebaseReady;

    if (cloudAccount) {
      if (_dbHelper.activeAccountUid != user.uid) {
        throw ResetShopException(
          'Account theek se load nahi hua. App band karke dobara kholen, '
          'phir reset karen.',
        );
      }
      if (!await _cloudReachable(user.uid)) {
        throw ResetShopException(
          'Internet nahi hai. Reset ke liye internet lazmi hai, warna '
          'cloud se purana data wapas aa jayega. Net on karke dobara '
          'try karen.',
        );
      }
    } else if (!_dbHelper.hasOpenDatabase) {
      throw ResetShopException(
        'Pehle login karen, phir reset karen.',
      );
    }

    final sync = SyncService.instance;
    await sync.pauseSync();
    try {
      // Auto-backup first; a failed backup aborts the whole reset.
      final backup = await _backupRepository.createBackup(
        backupType: 'PRE_RESET',
      );

      final db = await _dbHelper.database;
      final settingsRows = await db.query(
        'shop_settings',
        columns: ['app_lock_enabled'],
        where: 'id = 1',
        limit: 1,
      );
      final appLockEnabled =
          settingsRows.isEmpty ||
          ((settingsRows.first['app_lock_enabled'] as num?)?.toInt() ?? 1) ==
              1;
      final nowIso = DateTime.now().toIso8601String();

      var cloudRowsDeleted = 0;
      int? resetTs;
      if (cloudAccount) {
        final result = await sync.tombstoneAllCloudRows(
          defaultSettingsCloud: ShopWipe.defaultSettingsCloud(
            appLockEnabled: appLockEnabled,
            nowIso: nowIso,
          ),
        );
        resetTs = result.timestampMs;
        cloudRowsDeleted = result.tombstoned;
      }

      await db.transaction((txn) async {
        await ShopWipe.wipeShopData(txn);
        if (resetTs != null) {
          // Watermarks at the reset timestamp: own tombstones/marker
          // are never pulled back, and future pushes order after them.
          for (final entry in {
            'last_pull_ms': resetTs.toString(),
            'last_push_ms': resetTs.toString(),
            'last_reset_ms': resetTs.toString(),
            'last_sync_at': DateTime.now().millisecondsSinceEpoch.toString(),
          }.entries) {
            await txn.insert('sync_meta', {
              'key': entry.key,
              'value': entry.value,
            }, conflictAlgorithm: ConflictAlgorithm.replace);
          }
          // Default settings row is already the cloud document; map it
          // so it is not re-queued as an unmapped row.
          await txn.insert('sync_map', {
            'table_name': 'shop_settings',
            'local_id': 1,
            'cloud_id': 'shop_settings',
            'remote_updated_at': resetTs,
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
      });

      sync.dataRevision.value++;
      await sync.refreshPendingCount();

      return ResetShopResult(
        backupFileName: backup.fileName,
        backupFilePath: backup.filePath,
        cloudRowsDeleted: cloudRowsDeleted,
        cloudWiped: cloudAccount,
      );
    } on ResetShopException {
      rethrow;
    } catch (e) {
      throw ResetShopException(
        'Reset mukammal nahi hua. Data mehfooz hai, dobara try karen. '
        '($e)',
      );
    } finally {
      sync.resumeSync();
    }
  }

  /// DNS probe + a real server read, so "connected to Wi-Fi with no
  /// internet" is also caught before anything is wiped.
  Future<bool> _cloudReachable(String uid) async {
    try {
      final dns = await InternetAddress.lookup(
        'firestore.googleapis.com',
      ).timeout(const Duration(seconds: 3));
      if (dns.isEmpty || dns.first.rawAddress.isEmpty) return false;
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('rows')
          .limit(1)
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 15));
      return true;
    } catch (_) {
      return false;
    }
  }
}
