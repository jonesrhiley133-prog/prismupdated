import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart' as cr;
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as hp;
import 'package:pointycastle/export.dart';
import 'package:prism_sync_drift/prism_sync_drift.dart';

import 'package:prism_plurality/core/database/app_database.dart';
import 'package:prism_plurality/core/database/database_provider.dart';
import 'package:prism_plurality/core/sync/drift_sync_adapter.dart';
import 'package:prism_plurality/data/repositories/sync_record_mixin.dart';
import 'package:prism_plurality/features/account/account_core.dart';
import 'package:prism_plurality/features/demo/demo_mode.dart';
import 'package:prism_plurality/features/prism_social/social_remote.dart'
    show normalizeServerUrl;

// ── Account sync ─────────────────────────────────────────────────────────
//
// Every device signed in to the same account keeps the same data.
//
//  • Local edits mark the changed row in a small queue (see
//    [SyncRecordMixin.accountSyncTap]).
//  • A push reads the current state of each marked row, encrypts the batch
//    with a key derived from the account's recovery key and appends it to
//    the account's log on the server.
//  • A pull downloads other devices' batches and writes them in through the
//    same adapter Prism Sync uses, so every synced table is covered.
//  • The server only orders bytes it can't read. A row is decided by whoever
//    reached the server last (row-level last write wins).
//  • Now and then a caught-up device uploads an encrypted snapshot so the
//    log can be trimmed and new devices start from it.

const _magic = 'PSYNC1';
const _maxBatchOps = 400;
const _maxBatchBytes = 6 * 1024 * 1024;
const _snapshotEvery = 500;

/// AES-256-GCM key for an account's sync data, derived from its recovery key.
Uint8List accountSyncKey(String recoveryKey) => Uint8List.fromList(
  cr.Hmac(
    cr.sha256,
    utf8.encode(normalizeRecoveryKey(recoveryKey)),
  ).convert(utf8.encode('prism-account-sync-v1')).bytes,
);

Uint8List sealSyncPayload(Uint8List key, Object? json) {
  final plain = GZipEncoder().encodeBytes(utf8.encode(jsonEncode(json, toEncodable: _encodable)));
  final r = Random.secure();
  final nonce = Uint8List.fromList(List.generate(12, (_) => r.nextInt(256)));
  final c = GCMBlockCipher(AESEngine())..init(true, AEADParameters(KeyParameter(key), 128, nonce, Uint8List(0)));
  final ct = c.process(Uint8List.fromList(plain));
  return Uint8List.fromList([...ascii.encode(_magic), ...nonce, ...ct]);
}

Object? openSyncPayload(Uint8List key, Uint8List blob) {
  if (blob.length < _magic.length + 12 + 16 || ascii.decode(blob.sublist(0, _magic.length), allowInvalid: true) != _magic) {
    throw const FormatException('Not an account sync batch');
  }
  final nonce = blob.sublist(_magic.length, _magic.length + 12);
  final c = GCMBlockCipher(AESEngine())..init(false, AEADParameters(KeyParameter(key), 128, nonce, Uint8List(0)));
  final plain = c.process(blob.sublist(_magic.length + 12));
  return jsonDecode(utf8.decode(GZipDecoder().decodeBytes(plain)));
}

Object? _encodable(Object? v) => switch (v) {
  DateTime d => d.toUtc().toIso8601String(),
  Uint8List b => base64.encode(b),
  _ => v.toString(),
};

// ── Status ───────────────────────────────────────────────────────────────

enum AccountSyncPhase { off, needsKey, idle, syncing, error }

@immutable
class AccountSyncStatus {
  const AccountSyncStatus({this.phase = AccountSyncPhase.off, this.lastSyncAt, this.pending = 0, this.message, this.received = 0, this.sent = 0});
  final AccountSyncPhase phase;
  final DateTime? lastSyncAt;
  final int pending;
  final String? message;

  /// Rows received / sent since Prism opened.
  final int received;
  final int sent;

  AccountSyncStatus copyWith({AccountSyncPhase? phase, DateTime? lastSyncAt, int? pending, String? message, bool clearMessage = false, int? received, int? sent}) => AccountSyncStatus(
    phase: phase ?? this.phase,
    lastSyncAt: lastSyncAt ?? this.lastSyncAt,
    pending: pending ?? this.pending,
    message: clearMessage ? null : (message ?? this.message),
    received: received ?? this.received,
    sent: sent ?? this.sent,
  );
}

class AccountSyncStatusNotifier extends Notifier<AccountSyncStatus> {
  @override
  AccountSyncStatus build() => const AccountSyncStatus();
  void set(AccountSyncStatus s) => state = s;
  void change(AccountSyncStatus Function(AccountSyncStatus s) f) => state = f(state);
}

final accountSyncStatusProvider = NotifierProvider<AccountSyncStatusNotifier, AccountSyncStatus>(AccountSyncStatusNotifier.new);

// ── Local queue and state ────────────────────────────────────────────────

/// Raw tables next to the app's own (created on first use, no migration):
///  • acct_sync_dirty: rows changed here and not yet uploaded.
///  • acct_sync_state: device id, read position and flags per account.
class AccountSyncStore {
  AccountSyncStore(this.db);
  final AppDatabase db;
  bool _ready = false;
  int _ver = 0;

  Future<void> ensure() async {
    if (_ready) return;
    await db.customStatement('CREATE TABLE IF NOT EXISTS acct_sync_dirty (tbl TEXT NOT NULL, eid TEXT NOT NULL, ver INTEGER NOT NULL, PRIMARY KEY (tbl, eid))');
    await db.customStatement('CREATE TABLE IF NOT EXISTS acct_sync_state (k TEXT PRIMARY KEY, v TEXT NOT NULL)');
    _ready = true;
  }

  int _nextVer() {
    final now = DateTime.now().microsecondsSinceEpoch;
    _ver = now > _ver ? now : _ver + 1;
    return _ver;
  }

  Future<void> markDirty(Iterable<(String, String)> keys) async {
    await ensure();
    for (final (t, e) in keys) {
      await db.customInsert(
        'INSERT INTO acct_sync_dirty (tbl, eid, ver) VALUES (?, ?, ?) ON CONFLICT (tbl, eid) DO UPDATE SET ver = excluded.ver',
        variables: [Variable.withString(t), Variable.withString(e), Variable.withInt(_nextVer())],
      );
    }
  }

  Future<List<(String, String, int)>> dirty({int limit = _maxBatchOps}) async {
    await ensure();
    final rows = await db.customSelect('SELECT tbl, eid, ver FROM acct_sync_dirty ORDER BY ver LIMIT ?', variables: [Variable.withInt(limit)]).get();
    return [for (final r in rows) (r.read<String>('tbl'), r.read<String>('eid'), r.read<int>('ver'))];
  }

  Future<int> dirtyCount() async {
    await ensure();
    final r = await db.customSelect('SELECT COUNT(*) AS c FROM acct_sync_dirty').getSingle();
    return r.read<int>('c');
  }

  Future<bool> isDirty(String t, String e) async {
    final r = await db.customSelect('SELECT 1 FROM acct_sync_dirty WHERE tbl = ? AND eid = ?', variables: [Variable.withString(t), Variable.withString(e)]).get();
    return r.isNotEmpty;
  }

  /// Clears marks that weren't touched again since they were read.
  Future<void> clear(List<(String, String, int)> done) async {
    await db.transaction(() async {
      for (final (t, e, v) in done) {
        await db.customStatement('DELETE FROM acct_sync_dirty WHERE tbl = ? AND eid = ? AND ver = ?', [t, e, v]);
      }
    });
  }

  Future<void> drop(String t, String e) => db.customStatement('DELETE FROM acct_sync_dirty WHERE tbl = ? AND eid = ?', [t, e]);

  Future<String?> get(String k) async {
    await ensure();
    final r = await db.customSelect('SELECT v FROM acct_sync_state WHERE k = ?', variables: [Variable.withString(k)]).getSingleOrNull();
    return r?.read<String>('v');
  }

  Future<void> put(String k, String? v) async {
    await ensure();
    if (v == null) {
      await db.customStatement('DELETE FROM acct_sync_state WHERE k = ?', [k]);
    } else {
      await db.customStatement('INSERT INTO acct_sync_state (k, v) VALUES (?, ?) ON CONFLICT (k) DO UPDATE SET v = excluded.v', [k, v]);
    }
  }

  Future<String> deviceId() async {
    final cur = await get('device');
    if (cur != null) return cur;
    const chars = 'abcdefghijkmnpqrstuvwxyz23456789';
    final r = Random.secure();
    final id = List.generate(20, (_) => chars[r.nextInt(chars.length)]).join();
    await put('device', id);
    return id;
  }
}

// ── Server calls ─────────────────────────────────────────────────────────

class AccountSyncClient {
  AccountSyncClient(this.server, this.token, [hp.Client? http]) : _http = http ?? hp.Client();
  final String server;
  final String token;
  final hp.Client _http;

  Uri _u(String p) => Uri.parse('${normalizeServerUrl(server)}$p');
  Map<String, String> get _auth => {'authorization': 'Bearer $token'};

  Never _fail(hp.Response r) {
    var code = 'http_${r.statusCode}';
    try {
      final e = (jsonDecode(r.body) as Map)['error'];
      if (e is Map) code = '${e['code']}';
    } catch (_) {}
    throw AccountError(code, switch (code) {
      'unauthorized' => 'You were signed out. Sign in again to keep syncing.',
      'rate_limited' => 'The server asked Prism to slow down. Sync will retry.',
      'too_large' => 'A change was too large for the server.',
      'http_404' => "This server doesn't support syncing yet.",
      _ => "Couldn't sync ($code).",
    }, r.statusCode);
  }

  Future<hp.Response> _send(Future<hp.Response> f) async {
    try {
      return await f.timeout(const Duration(minutes: 2));
    } on TimeoutException {
      throw const AccountError('timeout', "The server didn't answer.");
    } catch (e) {
      if (e is AccountError) rethrow;
      throw const AccountError('offline', "Couldn't reach the server.");
    }
  }

  Future<int> push(Uint8List blob, String device) async {
    final r = await _send(_http.post(_u('/v1/sync/push'), headers: {..._auth, 'content-type': 'application/octet-stream', 'x-sync-device': device}, body: blob));
    if (r.statusCode >= 300) _fail(r);
    return ((jsonDecode(r.body) as Map)['seq'] as num).toInt();
  }

  Future<Map<String, Object?>> pull(int after, {int limit = 200}) async {
    final r = await _send(_http.get(_u('/v1/sync/pull?after=$after&limit=$limit'), headers: _auth));
    if (r.statusCode >= 300) _fail(r);
    return (jsonDecode(r.body) as Map).cast<String, Object?>();
  }

  Future<(int, Uint8List)?> snapshot() async {
    final r = await _send(_http.get(_u('/v1/sync/snapshot'), headers: _auth));
    if (r.statusCode == 404) return null;
    if (r.statusCode >= 300) _fail(r);
    return (int.parse(r.headers['x-sync-seq'] ?? '0'), r.bodyBytes);
  }

  Future<void> putSnapshot(int seq, Uint8List blob) async {
    final r = await _send(_http.put(_u('/v1/sync/snapshot?seq=$seq'), headers: {..._auth, 'content-type': 'application/octet-stream'}, body: blob));
    if (r.statusCode >= 300) _fail(r);
  }
}

// ── Engine ───────────────────────────────────────────────────────────────

/// Syncs one database with one account. Calls are serialized; [sync] while a
/// run is going schedules exactly one more run after it.
class AccountSyncEngine {
  AccountSyncEngine({required this.db, required this.account, hp.Client? http, this.onStatus, this.beforeFirstSync,
    this.snapshotEvery = _snapshotEvery,
  })
    : store = AccountSyncStore(db),
      client = AccountSyncClient(account.server, account.token, http),
      _key = accountSyncKey(account.backupKey!);

  final AppDatabase db;
  final SavedAccount account;
  final AccountSyncStore store;
  final AccountSyncClient client;
  final void Function(AccountSyncStatus Function(AccountSyncStatus s))? onStatus;

  /// Runs once before this device first merges with the account (used to
  /// take a safety backup).
  final Future<void> Function()? beforeFirstSync;

  /// Upload a snapshot once the log has grown by this many batches.
  final int snapshotEvery;
  final Uint8List _key;

  late final SyncAdapterWithCompletion _bundle = buildSyncAdapterWithCompletion(db);
  DriftSyncAdapter get _adapter => _bundle.adapter;

  String get _ns => account.key;
  Future<void>? _running;
  bool _again = false;
  bool disposed = false;

  void _status(AccountSyncStatus Function(AccountSyncStatus s) f) => onStatus?.call(f);

  /// The capture hook: mark changed rows for upload.
  Future<void> capture(List<CapturedSyncOp> ops) => store.markDirty([
    for (final op in ops)
      if (!op.isDivergenceAware) (op.table, op.entityId),
  ]);

  Future<void> sync() {
    if (_running != null) {
      _again = true;
      return _running!;
    }
    final f = _loop();
    _running = f;
    return f.whenComplete(() => _running = null);
  }

  Future<void> _loop() async {
    do {
      _again = false;
      if (disposed) return;
      await _once();
    } while (_again && !disposed);
  }

  Future<void> _once() async {
    _status((s) => s.copyWith(phase: AccountSyncPhase.syncing, clearMessage: true));
    try {
      await store.ensure();
      final device = await store.deviceId();
      // A new sign-in re-merges: changes made while signed out weren't
      // tracked.
      final tokenMark = cr.sha256.convert(utf8.encode(account.token)).toString().substring(0, 16);
      if (await store.get('$_ns|session') != tokenMark) {
        await store.put('$_ns|seeded', null);
        await store.put('$_ns|session', tokenMark);
      }
      if (await store.get('$_ns|seeded') != '1') {
        await beforeFirstSync?.call();
        final applied = await _pullAll(device, track: true);
        await _seed(skip: applied);
        await store.put('$_ns|seeded', '1');
      } else {
        await _pullAll(device);
      }
      await _pushAll(device);
      await _maybeSnapshot(device);
      final pending = await store.dirtyCount();
      _status((s) => s.copyWith(phase: AccountSyncPhase.idle, lastSyncAt: DateTime.now(), pending: pending, clearMessage: true));
    } catch (e, st) {
      debugPrint('Account sync failed: $e\n$st');
      final pending = await store.dirtyCount().catchError((_) => 0);
      _status((s) => s.copyWith(phase: AccountSyncPhase.error, pending: pending, message: e is AccountError ? e.message : 'Sync failed: $e'));
    }
  }

  // ── pull

  Future<int> _cursor() async => int.tryParse(await store.get('$_ns|cursor') ?? '') ?? 0;

  /// Downloads and applies everything new. Returns the rows written.
  Future<Set<(String, String)>> _pullAll(String device, {bool track = false}) async {
    final applied = <(String, String)>{};
    var cursor = await _cursor();
    for (var guard = 0; guard < 100000; guard++) {
      final r = await client.pull(cursor);
      if (r['reset'] == true) {
        final snap = await client.snapshot();
        if (snap == null) throw const AccountError('no_snapshot', 'The server lost its snapshot. Try again.');
        final payload = (openSyncPayload(_key, snap.$2)! as Map).cast<String, Object?>();
        await _apply((payload['ops']! as List).cast<Map<Object?, Object?>>(), applied);
        cursor = snap.$1;
        await store.put('$_ns|cursor', '$cursor');
        await store.put('$_ns|snapSeen', '$cursor');
        continue;
      }
      if (r['snapshotSeq'] != null) await store.put('$_ns|snapSeen', '${r['snapshotSeq']}');
      await store.put('$_ns|head', '${r['head'] ?? cursor}');
      final ops = (r['ops']! as List).cast<Map<Object?, Object?>>();
      if (ops.isEmpty) break;
      for (final o in ops) {
        final seq = (o['seq']! as num).toInt();
        if (o['device'] != device) {
          final payload = (openSyncPayload(_key, base64.decode(o['data']! as String))! as Map).cast<String, Object?>();
          await _apply((payload['ops']! as List).cast<Map<Object?, Object?>>(), applied);
        }
        cursor = seq;
        await store.put('$_ns|cursor', '$cursor');
      }
    }
    return track ? applied : const {};
  }

  Future<void> _apply(List<Map<Object?, Object?>> ops, Set<(String, String)> applied) async {
    if (ops.isEmpty) return;
    _bundle.beginSyncBatch();
    var n = 0;
    try {
      for (var i = 0; i < ops.length; i += 50) {
        final chunk = ops.sublist(i, min(i + 50, ops.length));
        await SyncRecordMixin.suppress(() => db.transaction(() async {
          for (final op in chunk) {
            final t = op['t'] as String?, e = op['e'] as String?;
            if (t == null || e == null || _adapter.entityForTable(t) == null) continue;
            // A row changed here and not yet uploaded wins: it reaches the
            // server after this batch, so every device ends on it.
            if (await store.isDirty(t, e)) continue;
            try {
              if (op['d'] == 1 || op['d'] == true) {
                await _adapter.hardDelete(t, e);
              } else {
                await _adapter.applyFields(t, e, (op['f']! as Map).cast<String, dynamic>());
              }
              applied.add((t, e));
              n++;
            } catch (err) {
              debugPrint('Account sync skipped $t/$e: $err');
            }
          }
        }));
      }
    } finally {
      await _bundle.completeSyncBatch();
    }
    if (n > 0) _status((s) => s.copyWith(received: s.received + n));
  }

  // ── push

  Future<Map<String, Object?>> _opFor(String t, String e) async {
    final entity = _adapter.entityForTable(t);
    final row = entity == null ? null : await entity.readRow(e);
    return row == null ? {'t': t, 'e': e, 'd': 1} : {'t': t, 'e': e, 'f': row};
  }

  Future<void> _pushAll(String device) async {
    for (var guard = 0; guard < 100000; guard++) {
      final batch = await store.dirty();
      if (batch.isEmpty) return;
      final ops = <Map<String, Object?>>[];
      for (final (t, e, _) in batch) {
        if (_adapter.entityForTable(t) == null) continue;
        ops.add(await _opFor(t, e));
      }
      ops.sort((a, b) => _order(a['t']! as String).compareTo(_order(b['t']! as String)));
      await _pushOps(device, ops);
      await store.clear(batch);
      _status((s) => s.copyWith(sent: s.sent + ops.length));
    }
  }

  Future<void> _pushOps(String device, List<Map<String, Object?>> ops) async {
    if (ops.isEmpty) return;
    final blob = sealSyncPayload(_key, {'v': 1, 'd': device, 'ops': ops});
    if (blob.length > _maxBatchBytes && ops.length > 1) {
      final half = ops.length ~/ 2;
      await _pushOps(device, ops.sublist(0, half));
      await _pushOps(device, ops.sublist(half));
      return;
    }
    await client.push(blob, device);
  }

  /// Parents (members, conversations…) before the rows that point at them.
  late final Map<String, int> _tableOrder = {
    for (var i = 0; i < _adapter.entities.length; i++) _adapter.entities[i].tableName: i,
  };
  int _order(String t) => _tableOrder[t] ?? 1 << 20;

  // ── first merge

  /// Marks every local row the account didn't just send, so this device's
  /// existing data joins the account.
  Future<void> _seed({required Set<(String, String)> skip}) async {
    final byName = {for (final t in db.allTables) t.actualTableName: t};
    for (final entity in _adapter.entities) {
      final table = byName[entity.tableName];
      if (table == null) continue;
      final rows = await db.select(table).get();
      final keys = <(String, String)>[];
      for (final row in rows) {
        try {
          final k = (entity.tableName, entity.entityIdFor(row));
          if (!skip.contains(k)) keys.add(k);
        } catch (_) {}
      }
      for (var i = 0; i < keys.length; i += 500) {
        await db.transaction(() => store.markDirty(keys.sublist(i, min(i + 500, keys.length))));
      }
    }
  }

  // ── snapshots

  Future<void> _maybeSnapshot(String device) async {
    final head = int.tryParse(await store.get('$_ns|head') ?? '') ?? 0;
    final cursor = await _cursor();
    final seen = int.tryParse(await store.get('$_ns|snapSeen') ?? '') ?? 0;
    if (head - seen < snapshotEvery || cursor < head) return;
    final last = DateTime.tryParse(await store.get('$_ns|snapAt') ?? '');
    if (last != null && DateTime.now().difference(last) < const Duration(hours: 6)) return;
    if (await store.dirtyCount() > 0) return;
    await store.put('$_ns|snapAt', DateTime.now().toIso8601String());
    final ops = <Map<String, Object?>>[];
    final byName = {for (final t in db.allTables) t.actualTableName: t};
    for (final entity in _adapter.entities) {
      final table = byName[entity.tableName];
      if (table == null) continue;
      for (final row in await db.select(table).get()) {
        try {
          ops.add({'t': entity.tableName, 'e': entity.entityIdFor(row), 'f': entity.toSyncFields(row)});
        } catch (_) {}
      }
    }
    final blob = sealSyncPayload(_key, {'v': 1, 'd': device, 'ops': ops});
    try {
      await client.putSnapshot(cursor, blob);
      await store.put('$_ns|snapSeen', '$cursor');
    } on AccountError catch (e) {
      debugPrint('Account sync snapshot skipped: $e');
    }
  }
}

// ── App wiring ───────────────────────────────────────────────────────────

/// Runs account sync for the active account while Prism is open: on start,
/// a couple of seconds after each local change, every 30 seconds and when
/// the app comes back to the foreground.
AccountSyncEngine? _engine;

final accountSyncListenerProvider = Provider<void>((ref) {
  AccountSyncEngine? engine;
  Timer? poll, debounce;
  AppLifecycleListener? life;
  final status = ref.read(accountSyncStatusProvider.notifier);

  void stop() {
    engine?.disposed = true;
    engine = null;
    _engine = null;
    poll?.cancel();
    debounce?.cancel();
    life?.dispose();
    life = null;
    SyncRecordMixin.accountSyncTap = null;
  }

  void start(SavedAccount? a) {
    stop();
    if (DemoMode.active || a == null || !a.sync) {
      status.set(const AccountSyncStatus());
      if (a != null && !DemoMode.active) {
        // Changes made while sync is off aren't tracked, so turning it back
        // on merges everything again.
        try {
          unawaited(AccountSyncStore(ref.read(databaseProvider)).put('${a.key}|seeded', null).catchError((_) {}));
        } catch (_) {}
      }
      return;
    }
    if (a.backupKey == null) {
      status.set(const AccountSyncStatus(phase: AccountSyncPhase.needsKey, message: 'Enter your recovery key to sync this device.'));
      return;
    }
    final AppDatabase db;
    try {
      db = ref.read(databaseProvider);
    } catch (_) {
      return;
    }
    final e = AccountSyncEngine(
      db: db,
      account: a,
      onStatus: status.change,
      beforeFirstSync: () async {
        try {
          await ref.read(accountActionsProvider).backUpNow(a, label: 'Before turning on sync');
        } catch (err) {
          debugPrint('Pre-sync backup skipped: $err');
        }
      },
    );
    engine = e;
    _engine = e;
    status.change((s) => s.copyWith(phase: AccountSyncPhase.idle, clearMessage: true));
    SyncRecordMixin.accountSyncTap = (ops) async {
      await e.capture(ops);
      debounce?.cancel();
      debounce = Timer(const Duration(seconds: 2), () => unawaited(e.sync()));
    };
    unawaited(Future<void>.delayed(const Duration(seconds: 3), e.sync));
    poll = Timer.periodic(const Duration(seconds: 30), (_) => unawaited(e.sync()));
    life = AppLifecycleListener(onResume: () => unawaited(e.sync()));
  }

  ref.listen<SavedAccount?>(activeAccountProvider, (prev, next) {
    final changed = prev?.key != next?.key || prev?.sync != next?.sync || prev?.backupKey != next?.backupKey || prev?.token != next?.token;
    if (changed) start(next);
  }, fireImmediately: true);
  ref.onDispose(stop);
});

/// Runs a sync now (for "Sync now"). Completes when it's done.
Future<void> accountSyncNow() => _engine?.sync() ?? Future<void>.value();
