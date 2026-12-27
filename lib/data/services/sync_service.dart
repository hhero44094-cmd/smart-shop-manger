import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../database/database_helper.dart';
import 'auth_service.dart';
import 'shop_wipe.dart';
import 'sync_tables.dart';

/// Observable sync state for the UI (settings screen / status chips).
class SyncStatus {
  const SyncStatus({
    this.syncing = false,
    this.lastSyncAt,
    this.pendingCount = 0,
    this.error,
  });

  final bool syncing;
  final DateTime? lastSyncAt;
  final int pendingCount;
  final String? error;

  SyncStatus copyWith({
    bool? syncing,
    DateTime? lastSyncAt,
    int? pendingCount,
    String? error,
    bool clearError = false,
  }) {
    return SyncStatus(
      syncing: syncing ?? this.syncing,
      lastSyncAt: lastSyncAt ?? this.lastSyncAt,
      pendingCount: pendingCount ?? this.pendingCount,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

/// Generic row-sync engine between local SQLite and Firestore.
///
/// Layout: `users/{uid}/rows/{table}__{cloudId}` documents with fields
/// `table`, `data` (row columns, FK columns translated to cloud ids),
/// `updated_at` (epoch ms), `deleted` (tombstone flag) and `device_id`.
///
/// Local SQLite is the source of truth: the app works fully offline, change
/// triggers queue local edits, and [syncNow] pulls remote changes first and
/// then pushes the queue. Conflicts resolve last-write-wins by `updated_at`.
class SyncService {
  SyncService._();
  static final SyncService instance = SyncService._();

  /// Pseudo-table for the Reset Shop Data marker document
  /// (`users/{uid}/rows/shop_reset__marker`). Not a local table: when a
  /// phone pulls a marker newer than the last reset it has seen, it
  /// wipes its local shop data instead of re-uploading it. This is
  /// what stops a second phone (including one with never-synced rows)
  /// from resurrecting a reset shop.
  static const String resetMarkerTable = 'shop_reset';
  static const String resetMarkerDocId = 'shop_reset__marker';

  final ValueNotifier<SyncStatus> status = ValueNotifier(const SyncStatus());

  /// Bumped whenever a pull applies remote changes, so the UI can
  /// reload its providers and show fresh data without an app restart.
  final ValueNotifier<int> dataRevision = ValueNotifier(0);

  bool _running = false;
  Future<void>? _runningFuture;

  /// Incremented on account switch/logout so a sync started for the
  /// previous account aborts instead of touching the new account's DB.
  int _generation = 0;

  void invalidateForAccountSwitch() {
    _generation++;
    status.value = const SyncStatus();
  }

  /// While true, [syncNow] is a no-op. Used by Reset Shop Data so no
  /// pull can restore data mid-wipe and no push can re-upload it.
  bool _paused = false;
  bool get isPaused => _paused;

  /// Pauses sync and waits for any in-flight cycle to abort/finish.
  /// Bumping the generation makes a running cycle stop at its next
  /// checkpoint instead of applying rows to a half-wiped database.
  Future<void> pauseSync() async {
    _paused = true;
    _generation++;
    while (_running) {
      await _runningFuture;
    }
    status.value = status.value.copyWith(syncing: false);
  }

  void resumeSync() {
    _paused = false;
  }

  bool _stillCurrent(int generation, String uid) =>
      generation == _generation &&
      AuthService.instance.currentUser?.uid == uid &&
      DatabaseHelper.instance.activeAccountUid == uid;
  static const Uuid _uuid = Uuid();

  CollectionReference<Map<String, dynamic>> _rowsRef(String uid) {
    return FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('rows');
  }

  /// The "bell" document (`users/{uid}/meta/bell`). Every push that
  /// writes rows also rings it in the same batch, and other phones
  /// listen to just this one document: a change means "new data,
  /// pull now". That is the realtime path — no 1-minute polling,
  /// and only one document read per change instead of listening to
  /// the whole shop.
  static DocumentReference<Map<String, dynamic>> bellRef(String uid) {
    return FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('meta')
        .doc('bell');
  }

  /// Runs one pull + push cycle. Safe to call often: no-ops when logged
  /// out, when Firebase is unavailable, or when this account's database
  /// is not the open one. If a sync is already running, waits for it and
  /// then runs again if the account changed meanwhile (login flow relies
  /// on this to actually pull the new account's data). Never throws;
  /// failures land in [status] so the UI can show them.
  /// True when this account's local database already holds shop data
  /// (or has completed a sync before), so the app can open instantly
  /// from local data and sync in the background. False only on the
  /// first login of an account on this phone, when the cloud copy
  /// still has to be downloaded before there is anything to show.
  /// A brand-new shop that finished its first sync counts as having
  /// data (last_sync_at is set) even if it only has seed categories.
  Future<bool> hasLocalShopData() async {
    if (!DatabaseHelper.instance.hasOpenDatabase) return false;
    try {
      final db = await DatabaseHelper.instance.database;
      final rows = await db.rawQuery(
        'SELECT '
        "(SELECT value FROM sync_meta WHERE key = 'last_pull_ms') AS pull_ms, "
        "(SELECT value FROM sync_meta WHERE key = 'last_sync_at') AS sync_at, "
        'EXISTS(SELECT 1 FROM products) AS has_products, '
        'EXISTS(SELECT 1 FROM sales) AS has_sales, '
        'EXISTS(SELECT 1 FROM customers) AS has_customers, '
        'EXISTS(SELECT 1 FROM suppliers) AS has_suppliers, '
        'EXISTS(SELECT 1 FROM purchases) AS has_purchases, '
        'EXISTS(SELECT 1 FROM expenses) AS has_expenses',
      );
      if (rows.isEmpty) return false;
      final row = rows.first;
      final pullMs = int.tryParse(row['pull_ms'] as String? ?? '') ?? 0;
      if (pullMs > 0) return true;
      if ((row['sync_at'] as String?)?.isNotEmpty ?? false) return true;
      return row.values.skip(2).any((v) => (v as num?)?.toInt() == 1);
    } catch (_) {
      // If in doubt, treat as returning user: opening instantly with
      // local data and syncing in background is always safe.
      return true;
    }
  }

  /// [pullOnly] downloads cloud changes without pushing the local
  /// queue — used on first login, where only the download matters
  /// for showing data; the push runs right after entering the app.
  Future<void> syncNow({bool pullOnly = false}) async {
    if (_paused) return;
    var waited = false;
    while (_running) {
      waited = true;
      await _runningFuture;
    }
    if (waited) {
      // Account may have switched while we waited; run for whoever is
      // logged in now. Same account: the finished run already covered
      // us, unless it was pull-only and this call also needs to push.
      final uid = AuthService.instance.currentUser?.uid;
      if (uid == null) return;
      if (uid == _lastRunUid && (pullOnly || !_lastRunPullOnly)) return;
    }
    _runningFuture = _syncNowInternal(pullOnly: pullOnly);
    await _runningFuture;
  }

  String? _lastRunUid;
  bool _lastRunPullOnly = false;

  Future<void> _syncNowInternal({bool pullOnly = false}) async {
    if (_paused) return;
    final user = AuthService.instance.currentUser;
    if (user == null || !AuthService.instance.firebaseReady) {
      await refreshPendingCount();
      return;
    }
    // Only ever sync the open database to its own account. Session
    // setup opens the right file before calling this; the periodic /
    // auth-stream triggers may fire earlier and simply no-op.
    if (DatabaseHelper.instance.activeAccountUid != user.uid) return;
    final generation = _generation;
    _running = true;
    _lastRunUid = user.uid;
    _lastRunPullOnly = pullOnly;
    status.value = status.value.copyWith(syncing: true, clearError: true);
    try {
      final db = await DatabaseHelper.instance.database;

      final applied = await _pull(db, user.uid, generation);
      if (applied > 0) dataRevision.value++;
      if (!_stillCurrent(generation, user.uid)) return;
      if (pullOnly) {
        // First-login download done. Mark the account as synced so
        // later opens are instant even for a brand-new empty shop;
        // the caller runs a full sync (push) right after entering.
        final now = DateTime.now();
        await _setMeta(
          db,
          'last_sync_at',
          now.millisecondsSinceEpoch.toString(),
        );
        status.value = status.value.copyWith(
          syncing: false,
          lastSyncAt: now,
          pendingCount: await _pendingCount(db),
          clearError: true,
        );
        return;
      }
      await _enqueueUnmappedRows(db);
      await _push(db, user.uid, generation);
      if (!_stillCurrent(generation, user.uid)) return;

      final now = DateTime.now();
      await _setMeta(db, 'last_sync_at', now.millisecondsSinceEpoch.toString());
      status.value = status.value.copyWith(
        syncing: false,
        lastSyncAt: now,
        pendingCount: await _pendingCount(db),
        clearError: true,
      );
    } catch (e) {
      if (_stillCurrent(generation, user.uid)) {
        status.value = status.value.copyWith(
          syncing: false,
          error: _friendlySyncError(e),
        );
        await refreshPendingCount();
      }
    } finally {
      _running = false;
      if (status.value.syncing) {
        status.value = status.value.copyWith(syncing: false);
      }
    }
  }

  /// Cloud half of Reset Shop Data. Caller must have paused sync
  /// ([pauseSync]) and verified connectivity first.
  ///
  /// Every existing row document is tombstoned (`deleted: true`) at
  /// one fresh monotonic timestamp — hard-deleting them would leave
  /// other phones with local copies they could push back. The
  /// shop_settings document is replaced with factory defaults so the
  /// old shop name/logo/counters die everywhere, and a reset marker
  /// document tells other phones to wipe locally on their next pull
  /// (covering rows they never synced). Returns the timestamp used
  /// and how many documents were tombstoned.
  Future<({int timestampMs, int tombstoned})> tombstoneAllCloudRows({
    required Map<String, Object?> defaultSettingsCloud,
  }) async {
    final user = AuthService.instance.currentUser;
    if (user == null) throw StateError('Not logged in.');
    final db = await DatabaseHelper.instance.database;
    final deviceId = await _deviceId(db);
    final rowsRef = _rowsRef(user.uid);
    final ts = await _nextPushTimestamp(db);

    // Collect every document id first, then write in batches, so a
    // failure part-way is at least not caused by paging over a
    // collection that is changing under us.
    final docIds = <String>[];
    Query<Map<String, dynamic>> query = rowsRef
        .orderBy(FieldPath.documentId)
        .limit(500);
    while (true) {
      final snapshot = await query.get().timeout(const Duration(seconds: 25));
      if (snapshot.docs.isEmpty) break;
      docIds.addAll(snapshot.docs.map((d) => d.id));
      if (snapshot.docs.length < 500) break;
      query = rowsRef
          .orderBy(FieldPath.documentId)
          .startAfterDocument(snapshot.docs.last)
          .limit(500);
    }

    var tombstoned = 0;
    for (var start = 0; start < docIds.length; start += 400) {
      final chunk = docIds.skip(start).take(400);
      final batch = FirebaseFirestore.instance.batch();
      var writes = 0;
      for (final docId in chunk) {
        if (docId == 'shop_settings__shop_settings' ||
            docId == resetMarkerDocId) {
          continue; // Replaced below, not tombstoned.
        }
        final table = docId.contains('__')
            ? docId.substring(0, docId.indexOf('__'))
            : docId;
        batch.set(rowsRef.doc(docId), {
          'table': table,
          'data': <String, Object?>{},
          'updated_at': ts,
          'deleted': true,
          'device_id': deviceId,
        });
        writes++;
      }
      if (writes > 0) {
        await batch.commit().timeout(const Duration(seconds: 30));
        tombstoned += writes;
      }
    }

    // Fresh defaults + reset marker, same timestamp, last.
    final batch = FirebaseFirestore.instance.batch();
    batch.set(rowsRef.doc('shop_settings__shop_settings'), {
      'table': 'shop_settings',
      'data': defaultSettingsCloud,
      'updated_at': ts,
      'deleted': false,
      'device_id': deviceId,
    });
    batch.set(rowsRef.doc(resetMarkerDocId), {
      'table': resetMarkerTable,
      'data': {'reset_at': ts},
      'updated_at': ts,
      'deleted': false,
      'device_id': deviceId,
    });
    batch.set(bellRef(user.uid), {'updated_at': ts, 'device_id': deviceId});
    await batch.commit().timeout(const Duration(seconds: 30));

    return (timestampMs: ts, tombstoned: tombstoned);
  }

  Future<void> refreshPendingCount() async {
    if (!DatabaseHelper.instance.hasOpenDatabase) {
      status.value = status.value.copyWith(pendingCount: 0);
      return;
    }
    try {
      final db = await DatabaseHelper.instance.database;
      final lastSyncMs = int.tryParse(await _meta(db, 'last_sync_at') ?? '');
      status.value = status.value.copyWith(
        pendingCount: await _pendingCount(db),
        lastSyncAt: lastSyncMs == null
            ? status.value.lastSyncAt
            : DateTime.fromMillisecondsSinceEpoch(lastSyncMs),
      );
    } catch (_) {
      // Status display only; never let it break the app.
    }
  }

  // ---------------------------------------------------------------- meta

  Future<String?> _meta(Database db, String key) async {
    final rows = await db.query(
      'sync_meta',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  Future<void> _setMeta(Database db, String key, String value) async {
    await db.insert('sync_meta', {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<String> _deviceId(Database db) async {
    var id = await _meta(db, 'device_id');
    if (id == null) {
      id = _uuid.v4();
      await _setMeta(db, 'device_id', id);
    }
    return id;
  }

  Future<int> _pendingCount(Database db) async {
    final rows = await db.rawQuery('SELECT COUNT(*) AS c FROM sync_queue');
    return (rows.first['c'] as num?)?.toInt() ?? 0;
  }

  // ---------------------------------------------------------------- pull

  /// Returns how many remote documents were applied.
  Future<int> _pull(Database db, String uid, int generation) async {
    var appliedTotal = 0;
    var lastPullMs = int.tryParse(await _meta(db, 'last_pull_ms') ?? '') ?? 0;
    final rowsRef = _rowsRef(uid);

    while (true) {
      Query<Map<String, dynamic>> query = rowsRef
          .where('updated_at', isGreaterThan: lastPullMs)
          .orderBy('updated_at')
          .limit(500);
      final snapshot = await query.get().timeout(const Duration(seconds: 25));
      if (snapshot.docs.isEmpty) break;
      if (!_stillCurrent(generation, uid)) return appliedTotal;

      final docs = snapshot.docs
          .map((d) => _RemoteRow.fromDoc(d.id, d.data()))
          .where(
            (r) =>
                SyncTables.syncable.contains(r.table) ||
                r.table == resetMarkerTable,
          )
          .toList();

      final stuck = await _applyRemote(db, docs);
      appliedTotal += docs.length;
      if (stuck) {
        // Some rows could not be applied yet (missing parent row). Keep
        // last_pull_ms where it is so they are retried on the next sync
        // instead of being skipped forever. Applying is idempotent.
        break;
      }

      final maxUpdated = docs.fold<int>(
        lastPullMs,
        (m, r) => r.updatedAt > m ? r.updatedAt : m,
      );
      if (maxUpdated == lastPullMs) break;
      lastPullMs = maxUpdated;
      await _setMeta(db, 'last_pull_ms', lastPullMs.toString());
      if (snapshot.docs.length < 500) break;
    }
    return appliedTotal;
  }

  /// Applies pulled documents. Returns true if any document is stuck
  /// (its parent row has not arrived yet).
  Future<bool> _applyRemote(Database db, List<_RemoteRow> docs) async {
    if (docs.isEmpty) return false;
    var stuck = false;

    await db.transaction((txn) async {
      // Silence change-capture triggers while applying remote rows.
      await txn.insert('sync_meta', {
        'key': 'applying_remote',
        'value': '1',
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      try {
        // Reset marker first: if another phone reset the shop after
        // the last reset this phone saw, wipe local shop data (and
        // the sync queue/map, so nothing here can be pushed back)
        // before applying the fresh default settings that follow.
        final markers = docs.where((d) => d.table == resetMarkerTable);
        if (markers.isNotEmpty) {
          final markerTs = markers.fold<int>(
            0,
            (m, d) => d.updatedAt > m ? d.updatedAt : m,
          );
          final seenRows = await txn.query(
            'sync_meta',
            columns: ['value'],
            where: 'key = ?',
            whereArgs: ['last_reset_ms'],
            limit: 1,
          );
          final seen =
              int.tryParse(
                seenRows.isEmpty
                    ? ''
                    : (seenRows.first['value'] as String? ?? ''),
              ) ??
              0;
          if (markerTs > seen) {
            await ShopWipe.wipeShopData(txn);
            await txn.insert('sync_meta', {
              'key': 'last_reset_ms',
              'value': markerTs.toString(),
            }, conflictAlgorithm: ConflictAlgorithm.replace);
            // Re-silence triggers: wipeShopData restored the flag.
            await txn.insert('sync_meta', {
              'key': 'applying_remote',
              'value': '1',
            }, conflictAlgorithm: ConflictAlgorithm.replace);
          }
        }

        // Upserts parents-first, repeated passes until everything lands.
        final upserts =
            docs
                .where((d) => !d.deleted && d.table != resetMarkerTable)
                .toList()
              ..sort(
                (a, b) => SyncTables.applyOrder
                    .indexOf(a.table)
                    .compareTo(SyncTables.applyOrder.indexOf(b.table)),
              );
        var remaining = upserts;
        while (remaining.isNotEmpty) {
          final deferred = <_RemoteRow>[];
          var progress = false;
          for (final doc in remaining) {
            if (await _applyUpsert(txn, doc)) {
              progress = true;
            } else {
              deferred.add(doc);
            }
          }
          if (!progress) {
            stuck = true;
            break;
          }
          remaining = deferred;
        }

        // Deletes children-first so foreign keys do not block them.
        final deletes = docs.where((d) => d.deleted).toList()
          ..sort(
            (a, b) => SyncTables.applyOrder
                .indexOf(b.table)
                .compareTo(SyncTables.applyOrder.indexOf(a.table)),
          );
        var remainingDeletes = deletes;
        while (remainingDeletes.isNotEmpty) {
          final deferred = <_RemoteRow>[];
          var progress = false;
          for (final doc in remainingDeletes) {
            if (await _applyDelete(txn, doc)) {
              progress = true;
            } else {
              deferred.add(doc);
            }
          }
          if (!progress) {
            stuck = true;
            break;
          }
          remainingDeletes = deferred;
        }
      } finally {
        await txn.insert('sync_meta', {
          'key': 'applying_remote',
          'value': '0',
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
    return stuck;
  }

  Future<Map<String, Object?>?> _mapByCloudId(
    DatabaseExecutor db,
    String table,
    String cloudId,
  ) async {
    final rows = await db.query(
      'sync_map',
      where: 'table_name = ? AND cloud_id = ?',
      whereArgs: [table, cloudId],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  Future<void> _saveMap(
    DatabaseExecutor db,
    String table,
    int localId,
    String cloudId,
    int remoteUpdatedAt,
  ) async {
    await db.insert('sync_map', {
      'table_name': table,
      'local_id': localId,
      'cloud_id': cloudId,
      'remote_updated_at': remoteUpdatedAt,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// Returns false when the row must wait for a parent row to arrive.
  Future<bool> _applyUpsert(DatabaseExecutor txn, _RemoteRow doc) async {
    final existing = await _mapByCloudId(txn, doc.table, doc.cloudId);
    if (existing != null &&
        doc.updatedAt <=
            ((existing['remote_updated_at'] as num?)?.toInt() ?? 0)) {
      return true; // Already have this (or a newer) version.
    }

    // Translate FK cloud ids back to local ids.
    final data = Map<String, Object?>.from(doc.data)..remove('id');
    final fks = SyncTables.foreignKeys[doc.table] ?? const {};
    for (final entry in fks.entries) {
      final cloudFk = data[entry.key];
      if (cloudFk == null) continue;
      if (cloudFk is! String) return false;
      final parent = await _mapByCloudId(txn, entry.value, cloudFk);
      if (parent == null) return false; // Parent not pulled yet.
      data[entry.key] = parent['local_id'];
    }

    int localId;
    if (doc.table == 'shop_settings') {
      localId = 1;
      data['id'] = 1;
      final rows = await txn.query(
        'shop_settings',
        columns: ['id', 'app_lock_enabled'],
        where: 'id = 1',
        limit: 1,
      );
      // App lock is this phone's own choice; a settings row pulled
      // from another phone (or a reset) must not switch it off.
      if (rows.isNotEmpty) {
        data['app_lock_enabled'] = rows.first['app_lock_enabled'];
      }
      if (rows.isEmpty) {
        await txn.insert('shop_settings', data);
      } else {
        await txn.update('shop_settings', data, where: 'id = 1');
      }
    } else if (existing != null) {
      localId = (existing['local_id'] as num).toInt();
      final updated = await txn.update(
        doc.table,
        data,
        where: 'id = ?',
        whereArgs: [localId],
      );
      if (updated == 0) {
        // Mapped row vanished locally; recreate it.
        localId = await txn.insert(doc.table, data);
      }
    } else {
      try {
        localId = await txn.insert(doc.table, data);
      } on DatabaseException {
        // UNIQUE collision (seeded category, same SKU / invoice number...):
        // adopt the existing local row as this cloud row.
        final adopted = await _adoptByUniqueColumn(txn, doc, data);
        if (adopted == null) return false;
        localId = adopted;
      }
    }

    await _saveMap(txn, doc.table, localId, doc.cloudId, doc.updatedAt);
    return true;
  }

  Future<int?> _adoptByUniqueColumn(
    DatabaseExecutor txn,
    _RemoteRow doc,
    Map<String, Object?> data,
  ) async {
    final uniqueColumn = SyncTables.uniqueColumns[doc.table];
    if (uniqueColumn == null || data[uniqueColumn] == null) return null;
    final rows = await txn.query(
      doc.table,
      columns: ['id'],
      where: '$uniqueColumn = ?',
      whereArgs: [data[uniqueColumn]],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final localId = (rows.first['id'] as num).toInt();
    await txn.update(doc.table, data, where: 'id = ?', whereArgs: [localId]);
    return localId;
  }

  /// Returns false when children still reference the row.
  Future<bool> _applyDelete(DatabaseExecutor txn, _RemoteRow doc) async {
    final existing = await _mapByCloudId(txn, doc.table, doc.cloudId);
    if (existing == null) return true; // Never had it locally.
    final localId = (existing['local_id'] as num).toInt();
    try {
      await txn.delete(doc.table, where: 'id = ?', whereArgs: [localId]);
    } on DatabaseException {
      return false; // Children still present; retry after their deletes.
    }
    await txn.delete(
      'sync_map',
      where: 'table_name = ? AND cloud_id = ?',
      whereArgs: [doc.table, doc.cloudId],
    );
    return true;
  }

  // ---------------------------------------------------------------- push

  /// Queues every local row that has never been synced (first login on a
  /// phone that already has shop data, seeded rows, restored backups...).
  Future<void> _enqueueUnmappedRows(Database db) async {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final batch = db.batch();
    for (final table in SyncTables.syncable) {
      batch.execute(
        'INSERT INTO sync_queue (table_name, local_id, op, changed_at) '
        'SELECT \'$table\', t.id, \'upsert\', $nowMs FROM $table t '
        'WHERE NOT EXISTS (SELECT 1 FROM sync_map m '
        'WHERE m.table_name = \'$table\' AND m.local_id = t.id) '
        'AND NOT EXISTS (SELECT 1 FROM sync_queue q '
        'WHERE q.table_name = \'$table\' AND q.local_id = t.id)',
      );
    }
    await batch.commit(noResult: true);
  }

  Future<void> _push(Database db, String uid, int generation) async {
    final deviceId = await _deviceId(db);
    final rowsRef = _rowsRef(uid);

    // Loop: pushing a row can enqueue its unmapped parents, which then
    // need pushing in the same cycle.
    for (var round = 0; round < 10; round++) {
      if (!_stillCurrent(generation, uid)) return;
      final queue = await db.query('sync_queue', orderBy: 'id ASC');
      if (queue.isEmpty) return;

      // Coalesce: keep only the latest op per row.
      final latestByKey = <String, Map<String, Object?>>{};
      for (final entry in queue) {
        latestByKey['${entry['table_name']}__${entry['local_id']}'] = entry;
      }
      final entries = latestByKey.values.toList()
        ..sort(
          (a, b) =>
              (a['id'] as num).toInt().compareTo((b['id'] as num).toInt()),
        );

      final nowMs = await _nextPushTimestamp(db);
      var progressed = false;

      for (var start = 0; start < entries.length; start += 400) {
        final chunk = entries.skip(start).take(400).toList();
        final batch = FirebaseFirestore.instance.batch();
        final doneQueueIds = <int>[];
        final mapUpdates = <(String, int, String)>[]; // table, localId, cloudId
        final mapDeletes = <(String, String)>[]; // table, cloudId

        for (final entry in chunk) {
          final table = entry['table_name'] as String;
          final localId = (entry['local_id'] as num).toInt();
          final op = entry['op'] as String;
          if (!SyncTables.syncable.contains(table)) {
            doneQueueIds.add((entry['id'] as num).toInt());
            continue;
          }

          if (op == 'delete') {
            final map = await _mapByLocalId(db, table, localId);
            if (map != null) {
              final cloudId = map['cloud_id'] as String;
              batch.set(rowsRef.doc('${table}__$cloudId'), {
                'table': table,
                'data': <String, Object?>{},
                'updated_at': nowMs,
                'deleted': true,
                'device_id': deviceId,
              });
              mapDeletes.add((table, cloudId));
            }
            doneQueueIds.add((entry['id'] as num).toInt());
            continue;
          }

          final rows = await db.query(
            table,
            where: 'id = ?',
            whereArgs: [localId],
            limit: 1,
          );
          if (rows.isEmpty) {
            // Row was deleted after being queued; the delete entry (or a
            // later round) handles the tombstone.
            doneQueueIds.add((entry['id'] as num).toInt());
            continue;
          }
          final row = rows.first;

          final cloudId = await _ensureCloudId(db, table, localId, row);
          final data = await _rowToCloudData(db, table, row);
          if (data == null) {
            // A referenced parent row is missing locally; leave this entry
            // queued and try again next sync instead of pushing broken FKs.
            continue;
          }

          batch.set(rowsRef.doc('${table}__$cloudId'), {
            'table': table,
            'data': data,
            'updated_at': nowMs,
            'deleted': false,
            'device_id': deviceId,
          });
          mapUpdates.add((table, localId, cloudId));
          doneQueueIds.add((entry['id'] as num).toInt());
        }

        if (doneQueueIds.isEmpty) continue;
        // Ring the bell in the same batch so other phones pull
        // this change in realtime instead of polling.
        batch.set(bellRef(uid), {'updated_at': nowMs, 'device_id': deviceId});
        // Offline, a Firestore batch commit can wait indefinitely;
        // time out so login/periodic sync never hangs. The writes are
        // idempotent (same doc ids) and the queue entries stay queued,
        // so a later sync safely re-pushes anything not confirmed.
        await batch.commit().timeout(const Duration(seconds: 25));
        progressed = true;

        await db.transaction((txn) async {
          for (final (table, localId, cloudId) in mapUpdates) {
            await _saveMap(txn, table, localId, cloudId, nowMs);
          }
          for (final (table, cloudId) in mapDeletes) {
            await txn.delete(
              'sync_map',
              where: 'table_name = ? AND cloud_id = ?',
              whereArgs: [table, cloudId],
            );
          }
          // Remove every queued entry for rows we just pushed (including
          // older coalesced duplicates), but keep entries created while
          // the batch was in flight.
          final maxDoneId = doneQueueIds.reduce((a, b) => a > b ? a : b);
          final pushedKeys = <String>{
            for (final entry in chunk)
              if (doneQueueIds.contains((entry['id'] as num).toInt()))
                '${entry['table_name']}__${entry['local_id']}',
          };
          final pending = await txn.query(
            'sync_queue',
            where: 'id <= ?',
            whereArgs: [maxDoneId],
          );
          for (final entry in pending) {
            if (pushedKeys.contains(
              '${entry['table_name']}__${entry['local_id']}',
            )) {
              await txn.delete(
                'sync_queue',
                where: 'id = ?',
                whereArgs: [entry['id']],
              );
            }
          }
        });
      }

      if (!progressed) return; // Everything left is stuck; retry next sync.
    }
  }

  /// Monotonic push timestamp so this device's writes always order after
  /// anything it has already pulled or pushed (clock-skew guard for LWW).
  Future<int> _nextPushTimestamp(Database db) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final lastPull = int.tryParse(await _meta(db, 'last_pull_ms') ?? '') ?? 0;
    final lastPush = int.tryParse(await _meta(db, 'last_push_ms') ?? '') ?? 0;
    var ts = now;
    if (ts <= lastPull) ts = lastPull + 1;
    if (ts <= lastPush) ts = lastPush + 1;
    await _setMeta(db, 'last_push_ms', ts.toString());
    return ts;
  }

  Future<Map<String, Object?>?> _mapByLocalId(
    DatabaseExecutor db,
    String table,
    int localId,
  ) async {
    final rows = await db.query(
      'sync_map',
      where: 'table_name = ? AND local_id = ?',
      whereArgs: [table, localId],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  /// Returns the cloud id for a local row, creating (and remembering) one
  /// when needed. Newly mapped parent rows are queued so their data is
  /// pushed in the same sync cycle.
  Future<String> _ensureCloudId(
    Database db,
    String table,
    int localId,
    Map<String, Object?> row,
  ) async {
    final existing = await _mapByLocalId(db, table, localId);
    if (existing != null) return existing['cloud_id'] as String;

    final cloudId = SyncTables.deterministicCloudId(table, row) ?? _uuid.v4();
    // A deterministic id may already be mapped to a different local row
    // (e.g. seed category adopted during pull). Reuse that mapping target
    // only when it is this row; otherwise fall back to a uuid.
    final clash = await _mapByCloudId(db, table, cloudId);
    if (clash != null && (clash['local_id'] as num).toInt() != localId) {
      final fallback = _uuid.v4();
      await _saveMap(db, table, localId, fallback, 0);
      return fallback;
    }
    await _saveMap(db, table, localId, cloudId, 0);
    return cloudId;
  }

  /// Converts a local row to its cloud form (FK ids -> cloud ids).
  /// Returns null when a referenced parent row no longer exists locally.
  Future<Map<String, Object?>?> _rowToCloudData(
    Database db,
    String table,
    Map<String, Object?> row,
  ) async {
    final data = Map<String, Object?>.from(row)..remove('id');
    final fks = SyncTables.foreignKeys[table] ?? const {};
    for (final entry in fks.entries) {
      final localFk = data[entry.key];
      if (localFk == null) continue;
      final parentId = (localFk as num).toInt();
      final parentRows = await db.query(
        entry.value,
        where: 'id = ?',
        whereArgs: [parentId],
        limit: 1,
      );
      if (parentRows.isEmpty) return null;
      final wasMapped = await _mapByLocalId(db, entry.value, parentId);
      data[entry.key] = await _ensureCloudId(
        db,
        entry.value,
        parentId,
        parentRows.first,
      );
      if (wasMapped == null) {
        // Parent has never been pushed; queue it for this sync cycle.
        await db.insert('sync_queue', {
          'table_name': entry.value,
          'local_id': parentId,
          'op': 'upsert',
          'changed_at': DateTime.now().millisecondsSinceEpoch,
        });
      }
    }
    return data;
  }

  String _friendlySyncError(Object e) {
    if (e is TimeoutException) {
      return 'No internet connection. Changes are saved on this phone '
          'and will sync when you are back online.';
    }
    if (e is FirebaseException) {
      switch (e.code) {
        case 'unavailable':
        case 'network-request-failed':
          return 'No internet connection. Changes are saved on this phone '
              'and will sync when you are back online.';
        case 'permission-denied':
          return 'Cloud sync was denied. Please log in again.';
        case 'unauthenticated':
          return 'Session expired. Please log in again to sync.';
        default:
          return 'Sync failed (${e.code}). Your data is safe on this phone.';
      }
    }
    return 'Sync failed. Your data is safe on this phone.';
  }
}

class _RemoteRow {
  _RemoteRow({
    required this.table,
    required this.cloudId,
    required this.data,
    required this.updatedAt,
    required this.deleted,
  });

  factory _RemoteRow.fromDoc(String docId, Map<String, dynamic> fields) {
    final table = (fields['table'] as String?) ?? '';
    final prefix = '${table}__';
    final cloudId = docId.startsWith(prefix)
        ? docId.substring(prefix.length)
        : docId;
    final rawData = fields['data'];
    return _RemoteRow(
      table: table,
      cloudId: cloudId,
      data: rawData is Map
          ? rawData.map((k, v) => MapEntry(k.toString(), v))
          : <String, Object?>{},
      updatedAt: (fields['updated_at'] as num?)?.toInt() ?? 0,
      deleted: fields['deleted'] == true,
    );
  }

  final String table;
  final String cloudId;
  final Map<String, Object?> data;
  final int updatedAt;
  final bool deleted;
}
