import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as hp;
import 'package:http/testing.dart';

import 'package:prism_plurality/core/database/app_database.dart';
import 'package:prism_plurality/data/repositories/drift_tracker_record_repository.dart';
import 'package:prism_plurality/data/repositories/sync_record_mixin.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/account/account_core.dart';
import 'package:prism_plurality/features/account/account_sync.dart';

/// A tiny stand-in for the account server's /v1/sync routes.
class FakeSyncServer {
  final ops = <({int seq, String device, Uint8List blob})>[];
  (int, Uint8List)? snapshot;
  var _seq = 0;
  int pushes = 0;

  late final hp.Client client = MockClient((req) async {
    final path = req.url.path;
    if (req.headers['authorization'] != 'Bearer ${'t' * 40}') return hp.Response('{"error":{"code":"unauthorized"}}', 401);
    if (req.method == 'POST' && path == '/v1/sync/push') {
      pushes++;
      ops.add((seq: ++_seq, device: req.headers['x-sync-device']!, blob: req.bodyBytes));
      return hp.Response(jsonEncode({'seq': _seq}), 201);
    }
    if (req.method == 'GET' && path == '/v1/sync/pull') {
      final after = int.parse(req.url.queryParameters['after']!);
      final snap = snapshot;
      if (snap != null && after < snap.$1) return hp.Response(jsonEncode({'reset': true, 'snapshotSeq': snap.$1, 'head': _seq, 'ops': []}), 200);
      return hp.Response(
        jsonEncode({
          'reset': false,
          'snapshotSeq': snap?.$1,
          'head': _seq,
          'ops': [
            for (final o in ops.where((o) => o.seq > after).take(200)) {'seq': o.seq, 'device': o.device, 'data': base64.encode(o.blob)},
          ],
        }),
        200,
      );
    }
    if (path == '/v1/sync/snapshot' && req.method == 'GET') {
      final s = snapshot;
      if (s == null) return hp.Response('{"error":{"code":"not_found"}}', 404);
      return hp.Response.bytes(s.$2, 200, headers: {'x-sync-seq': '${s.$1}'});
    }
    if (path == '/v1/sync/snapshot' && req.method == 'PUT') {
      final seq = int.parse(req.url.queryParameters['seq']!);
      snapshot = (seq, req.bodyBytes);
      ops.removeWhere((o) => o.seq <= seq);
      return hp.Response('{"ok":true}', 200);
    }
    return hp.Response('{"error":{"code":"not_found"}}', 404);
  });
}

void main() {
  const account = SavedAccount(server: 'https://example.test', username: 'moon', userId: 'u1', token: 'tttttttttttttttttttttttttttttttttttttttt', backupKey: 'ABCDEFGHJKLMNPQRSTUVWXYZ2');

  late FakeSyncServer server;
  final dbs = <AppDatabase>[];

  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);
  setUp(() => server = FakeSyncServer());
  tearDown(() async {
    SyncRecordMixin.accountSyncTap = null;
    for (final d in dbs) {
      await d.close();
    }
    dbs.clear();
  });

  (AppDatabase, AccountSyncEngine, DriftTrackerRecordRepository) device() {
    final db = AppDatabase(NativeDatabase.memory());
    dbs.add(db);
    final engine = AccountSyncEngine(db: db, account: account, http: server.client);
    return (db, engine, DriftTrackerRecordRepository(db.trackerRecordsDao, null));
  }

  /// Runs [write] with [engine] as the capture hook, like the app does for
  /// the database it's using.
  Future<void> on(AccountSyncEngine engine, Future<void> Function() write) async {
    SyncRecordMixin.accountSyncTap = engine.capture;
    await write();
    SyncRecordMixin.accountSyncTap = null;
  }

  TrackerRecord rec(String id, String title) => TrackerRecord(id: id, kind: 'note', title: title, createdAt: DateTime.utc(2026, 1, 1), modifiedAt: DateTime.utc(2026, 1, 1));

  Future<List<String>> titles(DriftTrackerRecordRepository r) async {
    final all = await r.getAll();
    return [for (final x in all) x.title]..sort();
  }

  test('payloads are encrypted and only open with the same recovery key', () {
    final key = accountSyncKey(account.backupKey!);
    final blob = sealSyncPayload(key, {'hello': 'world'});
    expect(utf8.decode(blob, allowMalformed: true), isNot(contains('world')));
    expect(openSyncPayload(key, blob), {'hello': 'world'});
    expect(() => openSyncPayload(accountSyncKey('ZZZZZZZZZZZZZZZZZZZZZZZZZ'), blob), throwsA(anything));
  });

  test('two devices merge existing data, then share edits and deletes', () async {
    final (_, eA, rA) = device();
    final (_, eB, rB) = device();

    // Both had data before signing in.
    await rA.create(rec('a1', 'From A'));
    await rB.create(rec('b1', 'From B'));

    await eA.sync();
    await eB.sync();
    await eA.sync();
    expect(await titles(rA), ['From A', 'From B']);
    expect(await titles(rB), ['From A', 'From B']);

    // Live edits travel both ways.
    await on(eA, () async => rA.update(rec('b1', 'Edited on A')));
    await on(eB, () async => rB.create(rec('b2', 'New on B')));
    await eA.sync();
    await eB.sync();
    await eA.sync();
    expect(await titles(rA), ['Edited on A', 'From A', 'New on B']);
    expect(await titles(rB), ['Edited on A', 'From A', 'New on B']);

    // Deletes too.
    await on(eB, () => rB.delete('a1'));
    await eB.sync();
    await eA.sync();
    expect(await titles(rA), ['Edited on A', 'New on B']);

    // Nothing left to send; a quiet sync pushes nothing.
    final before = server.pushes;
    await eA.sync();
    await eB.sync();
    expect(server.pushes, before);
    expect(server.ops.every((o) => !utf8.decode(o.blob, allowMalformed: true).contains('Edited')), isTrue);
  });

  test('an unsent local edit wins over an older incoming one', () async {
    final (_, eA, rA) = device();
    final (_, eB, rB) = device();
    await rA.create(rec('x', 'v0'));
    await eA.sync();
    await eB.sync();

    await on(eA, () async => rA.update(rec('x', 'A wrote first')));
    await eA.sync();
    await on(eB, () async => rB.update(rec('x', 'B wrote later')));
    await eB.sync();
    await eA.sync();
    expect(await titles(rA), ['B wrote later']);
    expect(await titles(rB), ['B wrote later']);
  });

  test('a caught-up device uploads a snapshot; a new device starts from it', () async {
    final db = AppDatabase(NativeDatabase.memory());
    dbs.add(db);
    final eA = AccountSyncEngine(db: db, account: account, http: server.client, snapshotEvery: 2);
    final rA = DriftTrackerRecordRepository(db.trackerRecordsDao, null);
    await rA.create(rec('s1', 'Snap one'));
    await eA.sync();
    await on(eA, () async => rA.create(rec('s2', 'Snap two')));
    await eA.sync();
    await on(eA, () async => rA.create(rec('s3', 'Snap three')));
    await eA.sync(); // pushes s3
    await eA.sync(); // caught up: snapshot
    expect(server.snapshot, isNotNull);
    expect(server.ops.where((o) => o.seq <= server.snapshot!.$1), isEmpty);

    final (_, eC, rC) = device();
    await eC.sync();
    expect(await titles(rC), ['Snap one', 'Snap three', 'Snap two']);
  });
}
