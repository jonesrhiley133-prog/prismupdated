import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:prism_plurality/core/database/app_database.dart';
import 'package:prism_plurality/core/database/database_provider.dart';
import 'package:prism_plurality/core/database/database_providers.dart';
import 'package:prism_plurality/core/router/notification_navigation.dart';
import 'package:prism_plurality/core/sync/prism_sync_providers.dart';
import 'package:prism_plurality/features/locations/hub/location_meta.dart';
import 'package:prism_plurality/features/locations/hub/location_tracking.dart';
import 'package:prism_plurality/features/locations/providers/location_providers.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';

ProviderContainer _container(AppDatabase db) => ProviderContainer(
  overrides: [
    databaseProvider.overrideWithValue(db),
    prismSyncHandleProvider.overrideWithBuild((ref, notifier) => null),
  ],
);

const _queueKey = 'prism.locations.queue.v1';

Future<void> _queue(List<Map<String, Object?>> events) async {
  final p = await SharedPreferences.getInstance();
  await p.setStringList(_queueKey, [for (final e in events) jsonEncode(e)]);
}

Future<(ProviderContainer, String)> _setup({
  Map<String, Object?> prefs = const {},
  Map<String, Object?> place = const {},
}) async {
  SharedPreferences.setMockInitialValues({});
  final db = AppDatabase(NativeDatabase.memory());
  addTearDown(db.close);
  final c = _container(db);
  addTearDown(c.dispose);
  // Keep tracker records live so metadata lookups see new rows.
  c.listen(trackerRecordsProvider, (_, _) {});
  final loc = await c
      .read(locationsNotifierProvider.notifier)
      .createLocation(name: 'Maple Library', emoji: '📚');
  await c.read(locationHubActionsProvider).savePlace(loc!.id, {
    'lat': 51.5,
    'lng': -0.12,
    'radius': 150.0,
    'category': 'education',
    ...place,
  });
  await c.read(trackerRecordsProvider.future);
  await c.read(locationPrefsProvider.notifier).update({
    'enabled': true,
    'minStay': 5,
    ...prefs,
  });
  return (c, loc.id);
}

void main() {
  test('tracking is off by default and prefs round-trip', () {
    const p = LocationTrackingPrefs();
    expect(p.enabled, isFalse);
    expect(p.hideAddressInNotifications, isTrue);
    expect(p.batterySaver, isTrue);
    final back = LocationTrackingPrefs.fromJson(
      p.copyWith({'enabled': true, 'minStay': 12}).toJson(),
    );
    expect(back.enabled, isTrue);
    expect(back.minStayMinutes, 12);
  });

  test('schedule and pause gate tracking', () {
    final now = DateTime(2026, 3, 2, 12); // Monday noon
    final p = const LocationTrackingPrefs(
      enabled: true,
      scheduleOn: true,
      scheduleStart: 8,
      scheduleEnd: 18,
      scheduleDays: [1, 2, 3, 4, 5],
    );
    expect(p.activeAt(now), isTrue);
    expect(p.activeAt(DateTime(2026, 3, 2, 20)), isFalse);
    expect(p.activeAt(DateTime(2026, 3, 7, 12)), isFalse); // Saturday
    final paused = p.copyWith({
      'pausedUntil': now.add(const Duration(hours: 1)).toIso8601String(),
    });
    expect(paused.activeAt(now), isFalse);
  });

  test('geofence enter + exit become one automatic visit', () async {
    final (c, id) = await _setup();
    final t0 = DateTime(2026, 3, 2, 9, 0);
    await _queue([
      {'place': id, 'type': 'enter', 'at': t0.toIso8601String()},
      {
        'place': id,
        'type': 'exit',
        'at': t0.add(const Duration(minutes: 40)).toIso8601String(),
      },
    ]);
    await c
        .read(locationTrackingEngineProvider)
        .processQueue(now: t0.add(const Duration(hours: 1)));
    final sessions = await c.read(locationSessionRepositoryProvider).getAll();
    expect(sessions, hasLength(1));
    expect(sessions.single.startedAt, t0);
    expect(sessions.single.endedAt, t0.add(const Duration(minutes: 40)));
    await c.read(trackerRecordsProvider.future);
    expect(c.read(visitMetaProvider(sessions.single.id)).isAuto, isTrue);
  });

  test('a stay shorter than the minimum is not logged', () async {
    final (c, id) = await _setup();
    final t0 = DateTime(2026, 3, 2, 9, 0);
    await _queue([
      {'place': id, 'type': 'enter', 'at': t0.toIso8601String()},
      {
        'place': id,
        'type': 'exit',
        'at': t0.add(const Duration(minutes: 2)).toIso8601String(),
      },
    ]);
    await c.read(locationTrackingEngineProvider).processQueue(now: t0);
    expect(await c.read(locationSessionRepositoryProvider).getAll(), isEmpty);
  });

  test('an ongoing stay becomes a visit once the minimum passes', () async {
    final (c, id) = await _setup();
    final t0 = DateTime(2026, 3, 2, 9, 0);
    await _queue([
      {'place': id, 'type': 'enter', 'at': t0.toIso8601String()},
    ]);
    final engine = c.read(locationTrackingEngineProvider);
    await engine.processQueue(now: t0.add(const Duration(minutes: 1)));
    expect(await c.read(locationSessionRepositoryProvider).getAll(), isEmpty);
    // Session recovery: the candidate survives in storage until later.
    await engine.processQueue(now: t0.add(const Duration(minutes: 6)));
    final s = await c.read(locationSessionRepositoryProvider).getAll();
    expect(s.single.isActive, isTrue);
    expect(s.single.startedAt, t0);
  });

  test('events are ignored when off, paused or excluded', () async {
    final t0 = DateTime(2026, 3, 2, 9, 0);
    final events = (String id) => [
      {'place': id, 'type': 'enter', 'at': t0.toIso8601String()},
      {
        'place': id,
        'type': 'exit',
        'at': t0.add(const Duration(hours: 1)).toIso8601String(),
      },
    ];
    for (final setup in [
      () => _setup(prefs: {'enabled': false}),
      () => _setup(
        prefs: {
          'pausedUntil': t0.add(const Duration(days: 1)).toIso8601String(),
        },
      ),
      () => _setup(place: {'excludeTracking': true}),
      () => _setup(place: {'autoDetect': false}),
    ]) {
      final (c, id) = await setup();
      await _queue(events(id));
      await c.read(locationTrackingEngineProvider).processQueue(now: t0);
      expect(await c.read(locationSessionRepositoryProvider).getAll(), isEmpty);
    }
  });

  test('confirm mode keeps detected visits for review', () async {
    final (c, id) = await _setup(prefs: {'confirm': true});
    final t0 = DateTime(2026, 3, 2, 9, 0);
    await _queue([
      {'place': id, 'type': 'enter', 'at': t0.toIso8601String()},
      {
        'place': id,
        'type': 'exit',
        'at': t0.add(const Duration(minutes: 30)).toIso8601String(),
      },
    ]);
    final engine = c.read(locationTrackingEngineProvider);
    await engine.processQueue(now: t0.add(const Duration(hours: 1)));
    expect(await c.read(locationSessionRepositoryProvider).getAll(), isEmpty);
    final pending = c.read(pendingVisitsProvider);
    expect(pending, hasLength(1));
    expect(pending.single.end, t0.add(const Duration(minutes: 30)));
    await engine.confirmPending(pending.single);
    final s = await c.read(locationSessionRepositoryProvider).getAll();
    expect(s.single.endedAt, t0.add(const Duration(minutes: 30)));
    expect(c.read(pendingVisitsProvider), isEmpty);
  });

  test('re-entering within minutes continues the same visit', () async {
    final (c, id) = await _setup(prefs: {'minStay': 0});
    final t0 = DateTime(2026, 3, 2, 9, 0);
    await _queue([
      {'place': id, 'type': 'enter', 'at': t0.toIso8601String()},
      {
        'place': id,
        'type': 'exit',
        'at': t0.add(const Duration(minutes: 30)).toIso8601String(),
      },
      {
        'place': id,
        'type': 'enter',
        'at': t0.add(const Duration(minutes: 33)).toIso8601String(),
      },
    ]);
    await c
        .read(locationTrackingEngineProvider)
        .processQueue(now: t0.add(const Duration(minutes: 40)));
    final s = await c.read(locationSessionRepositoryProvider).getAll();
    expect(s, hasLength(1));
    expect(s.single.isActive, isTrue);
  });

  test('split, merge and duplicate detection', () async {
    final (c, id) = await _setup();
    final n = c.read(locationsNotifierProvider.notifier);
    final hub = c.read(locationHubActionsProvider);
    final repo = c.read(locationSessionRepositoryProvider);
    final t0 = DateTime(2026, 3, 2, 9, 0);
    await n.addPastSession(
      locationId: id,
      startedAt: t0,
      endedAt: t0.add(const Duration(hours: 2)),
    );
    var s = (await repo.getAll()).single;
    await hub.splitVisit(s, t0.add(const Duration(hours: 1)));
    var all = await repo.getAll();
    expect(all, hasLength(2));
    expect(hub.duplicates(all), hasLength(1));
    final sorted = [...all]..sort((a, b) => a.startedAt.compareTo(b.startedAt));
    await hub.mergeVisits(sorted[0], sorted[1]);
    all = await repo.getAll();
    expect(all, hasLength(1));
    s = all.single;
    expect(s.startedAt, t0);
    expect(s.endedAt, t0.add(const Duration(hours: 2)));
  });

  test('retention removes old visits only', () async {
    final (c, id) = await _setup();
    final n = c.read(locationsNotifierProvider.notifier);
    final hub = c.read(locationHubActionsProvider);
    final now = DateTime(2026, 6, 1);
    await n.addPastSession(
      locationId: id,
      startedAt: now.subtract(const Duration(days: 40)),
      endedAt: now.subtract(const Duration(days: 40, hours: -1)),
    );
    await n.addPastSession(
      locationId: id,
      startedAt: now.subtract(const Duration(days: 2)),
      endedAt: now.subtract(const Duration(days: 2, hours: -1)),
    );
    c.listen(locationSessionsProvider, (_, _) {});
    await c.read(locationSessionsProvider.future);
    await hub.saveSettings({'retention': 30});
    await c.read(trackerRecordsProvider.future);
    expect(await hub.applyRetention(now: now, globalDays: 30), 1);
    expect(
      await c.read(locationSessionRepositoryProvider).getAll(),
      hasLength(1),
    );
  });

  test('location notification payloads parse to a location intent', () {
    final i = NotificationIntent.parse('prism:location:abc-123');
    expect(i?.isLocation, isTrue);
    expect(i?.isFronting, isFalse);
    expect(NotificationIntent.parse('prism:location:../x'), isNull);
    expect(NotificationIntent.parse('prism:fronting:v1')?.isLocation, isFalse);
  });

  test('distance helper', () {
    expect(distanceMetres(0, 0, 0, 0), 0);
    expect(distanceMetres(0, 0, 0, 1), closeTo(111195, 50));
  });
}
