// Wearable metrics: resting heart rate, HRV, oxygen, breathing, skin
// temperature, floors and sleep stages, with source priority, device
// tracking and sync history. Fictional data only.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health/health.dart';

import 'package:prism_plurality/core/database/database_providers.dart';
import 'package:prism_plurality/core/features/feature_state.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/domain/repositories/entity_repository.dart';
import 'package:prism_plurality/features/fitness/health/health_sync.dart';
import 'package:prism_plurality/features/trackers/tracker_kinds.dart';

class _Repo implements EntityRepository<TrackerRecord> {
  final rows = <TrackerRecord>[];
  @override
  Stream<List<TrackerRecord>> watchAll() async* {
    yield [...rows];
  }

  @override
  Future<List<TrackerRecord>> getAll() async => [...rows];
  @override
  Future<TrackerRecord?> getById(String id) async => rows.where((r) => r.id == id).firstOrNull;
  @override
  Future<void> create(TrackerRecord item) async => rows.add(item);
  @override
  Future<void> update(TrackerRecord item) async => rows[rows.indexWhere((r) => r.id == item.id)] = item;
  @override
  Future<void> delete(String id) async => rows.removeWhere((r) => r.id == id);
}

class _Gw implements HealthGateway {
  _Gw(this.points);
  final List<HealthDataPoint> points;
  Set<HealthDataType> failing = {};
  @override
  bool get supported => true;
  @override
  bool get ios => false;
  @override
  Future<String> availability() async => 'available';
  @override
  Future<void> install() async {}
  @override
  Future<bool> request(List<HealthDataType> types) async => true;
  @override
  Future<bool?> has(List<HealthDataType> types) async => true;
  @override
  Future<bool> requestHistory() async => true;
  @override
  Future<void> revoke() async {}
  @override
  Future<List<HealthDataPoint>> read(List<HealthDataType> types, DateTime from, DateTime to) async {
    if (types.any(failing.contains)) throw StateError('read failed');
    return [
      for (final p in points)
        if (types.contains(p.type) && !p.dateFrom.isBefore(from)) p,
    ];
  }

  @override
  Future<int?> steps(DateTime from, DateTime to) async => null;
}

HealthDataPoint _p(
  String id,
  HealthDataType type,
  String source,
  DateTime at,
  num value, {
  HealthDataUnit unit = HealthDataUnit.NO_UNIT,
  int minutes = 1,
  String? model,
}) => HealthDataPoint(
  uuid: id,
  value: NumericHealthValue(numericValue: value),
  type: type,
  unit: unit,
  dateFrom: at,
  dateTo: at.add(Duration(minutes: minutes)),
  sourcePlatform: HealthPlatformType.googleHealthConnect,
  sourceDeviceId: 'd',
  sourceId: source,
  sourceName: source,
  deviceModel: model,
);

void main() {
  test('pickDailySource honours priority, else the largest total', () {
    expect(pickDailySource({'a': 10, 'b': 30})!.$2, 'b');
    expect(pickDailySource({'a': 10, 'b': 30}, priority: ['a'])!.$2, 'a');
    expect(pickDailySource({'a': 10, 'b': 30}, priority: ['zzz'])!.$2, 'b');
  });

  test('averagePerDay never mixes sources', () {
    final d = DateTime(2026, 4, 2, 8);
    final out = averagePerDay([
      (d, 'Watch', 60),
      (d.add(const Duration(hours: 1)), 'Watch', 64),
      (d, 'Phone', 90),
    ]);
    final v = out.values.single;
    expect(v.$2, 'Watch', reason: 'most readings wins');
    expect(v.$1, 62);
    expect(
      averagePerDay(
        [(d, 'Watch', 60), (d, 'Watch', 61), (d, 'Phone', 90)],
        priority: ['Phone'],
      ).values.single.$1,
      90,
    );
  });

  ProviderContainer container(_Repo repo, _Gw gw) {
    final c = ProviderContainer(
      overrides: [
        trackerRecordRepositoryProvider.overrideWithValue(repo),
        healthGatewayProvider.overrideWithValue(gw),
        featureStatesProvider.overrideWithValue({'fitness': true, 'healthIntegration': true}),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  test('wearable metrics land on the day record with their sources', () async {
    final repo = _Repo();
    final n = DateTime.now();
    final night = DateTime(n.year, n.month, n.day, 2);
    final gw = _Gw([
      _p('r1', HealthDataType.RESTING_HEART_RATE, 'Fitbit', night, 58, model: 'Charge 6'),
      _p('r2', HealthDataType.RESTING_HEART_RATE, 'Fitbit', night.add(const Duration(hours: 1)), 60),
      _p('v1', HealthDataType.HEART_RATE_VARIABILITY_RMSSD, 'Fitbit', night, 41.25),
      _p('o1', HealthDataType.BLOOD_OXYGEN, 'Fitbit', night, 96),
      _p('b1', HealthDataType.RESPIRATORY_RATE, 'Fitbit', night, 14.2),
      _p('t1', HealthDataType.SKIN_TEMPERATURE, 'Fitbit', night, -0.3, unit: HealthDataUnit.DEGREE_CELSIUS),
      _p('f1', HealthDataType.FLIGHTS_CLIMBED, 'Phone', night, 4),
      _p('f2', HealthDataType.FLIGHTS_CLIMBED, 'Phone', night.add(const Duration(hours: 5)), 3),
      _p('s1', HealthDataType.SLEEP_DEEP, 'Fitbit', night, 0, minutes: 70),
      _p('s2', HealthDataType.SLEEP_REM, 'Fitbit', night.add(const Duration(hours: 2)), 0, minutes: 50),
      _p('s3', HealthDataType.SLEEP_LIGHT, 'Fitbit', night.add(const Duration(hours: 3)), 0, minutes: 150),
    ]);
    final c = container(repo, gw);
    final svc = c.read(healthSyncProvider);
    await svc.connect(healthWearableCategories);
    final r = await svc.sync(trigger: 'manual');
    expect(r.error, isNull);
    final day = repo.rows.singleWhere((x) => x.kind == TrackerKind.fitnessDaily);
    expect(day.integer('restingHr'), 59);
    expect(day.number('hrvMs'), 41.3);
    expect(day.str('hrvKind'), 'rmssd');
    expect(day.number('spo2'), 96.0);
    expect(day.number('respRate'), 14.2);
    expect(day.number('skinTemp'), -0.3);
    expect(day.str('skinTempKind'), 'delta');
    expect(day.integer('floors'), 7);
    expect(day.integer('sleepDeep'), 70);
    expect(day.integer('sleepRem'), 50);
    expect(day.integer('sleepLight'), 150);
    expect(day.str('restingHrSource'), 'Fitbit');

    final s = HealthSettings(repo.rows.firstWhere((x) => x.kind == TrackerKind.fitnessSource));
    final fitbit = s.sourceInfo.firstWhere((i) => i.name == 'Fitbit');
    expect(fitbit.metrics, containsAll(['restingHr', 'hrvMs', 'spo2', 'sleepStages']));
    expect(fitbit.devices, ['Charge 6']);
    expect(s.history.single.status, 'ok');
    expect(s.history.single.trigger, 'manual');
  });

  test('history records partial and failed syncs, newest first, capped', () async {
    final repo = _Repo();
    final n = DateTime.now();
    final gw = _Gw([
      _p('r1', HealthDataType.RESTING_HEART_RATE, 'Watch', n.subtract(const Duration(hours: 1)), 61),
    ])..failing = {HealthDataType.BLOOD_OXYGEN};
    final c = container(repo, gw);
    final svc = c.read(healthSyncProvider);
    await svc.connect({HealthCategory.restingHeartRate, HealthCategory.bloodOxygen});
    await svc.sync();
    gw.failing = {};
    await svc.sync(trigger: 'auto');
    final s = HealthSettings(repo.rows.firstWhere((x) => x.kind == TrackerKind.fitnessSource));
    expect(s.history.map((h) => h.status), ['ok', 'partial']);
    expect(s.history.first.trigger, 'auto');
    expect(s.history.last.categories['bloodOxygen'], 'failed');
  });

  test('old settings never switch on wearable categories by themselves', () {
    final s = HealthSettings(null);
    expect(s.categories.intersection(healthWearableCategories), isEmpty);
  });
}
