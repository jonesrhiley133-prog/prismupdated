import 'package:flutter_test/flutter_test.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/fitness/fx/fx_data.dart';
import 'package:prism_plurality/features/fitness/fx/fx_devices.dart';
import 'package:prism_plurality/features/fitness/health/health_sync.dart' show dayKey;
import 'package:prism_plurality/features/trackers/tracker_kinds.dart';

final _t0 = DateTime(2026, 3, 10, 12);

TrackerRecord _r(String id, String kind, Map<String, Object?> f, {DateTime? at, String? member}) =>
    TrackerRecord(
      id: id,
      kind: kind,
      occurredAt: at,
      memberId: member,
      createdAt: _t0,
      modifiedAt: _t0,
    ).withFields(f);

void main() {
  test('daily rows merge per day and keep each value\'s source', () {
    final days = fxBuildDays([
      _r('a', TrackerKind.fitnessDaily, {
        'dayKey': '2026-03-10',
        'platform': 'healthconnect',
        'steps': 4000,
        'stepsSource': 'Samsung Health',
      }),
      _r('b', TrackerKind.fitnessDaily, {
        'dayKey': '2026-03-10',
        'platform': 'file',
        'steps': 5200,
        'fileSource': 'Garmin export',
        'restingHr': 61,
      }),
      _r('c', TrackerKind.fitnessDaily, {
        'dayKey': '2026-03-09',
        'sleepDeep': 70,
        'sleepStagesSource': 'Fitbit',
      }),
    ]);
    expect(days.keys, containsAll(['2026-03-10', '2026-03-09']));
    final d = days['2026-03-10']!;
    expect(d['steps'], 5200);
    expect(d.sources['steps'], 'Garmin export');
    expect(d['restingHr'], 61);
    expect(d.platforms, {'healthconnect', 'file'});
    expect(days['2026-03-09']!.sources['sleepDeep'], 'Fitbit');
  });

  test('series skips days without data and baseline counts days', () {
    final days = fxBuildDays([
      for (var i = 1; i <= 6; i++)
        if (i != 3)
          _r('d$i', TrackerKind.fitnessDaily, {
            'dayKey': dayKey(_t0.subtract(Duration(days: i))),
            'restingHr': 60 + i,
          }),
    ]);
    final s = fxSeries(days, 'restingHr', _t0, 7);
    expect(s.length, 5);
    expect(s.first.$2, 66);
    final (avg, n) = fxBaseline(days, 'restingHr', _t0)!;
    expect(n, 5);
    expect(avg, closeTo((61 + 62 + 64 + 65 + 66) / 5, 1e-9));
    expect(fxBaseline(days, 'hrvMs', _t0), isNull);
  });

  test('live workout elapsed time excludes pauses and freezes while paused', () {
    final start = _t0;
    final running = _r('w', TrackerKind.fitnessWorkout, {'live': true, 'pausedMs': 60000}, at: start);
    expect(fxElapsed(running, start.add(const Duration(minutes: 11))), const Duration(minutes: 10));
    final paused = running.withFields({'pausedAt': start.add(const Duration(minutes: 5)).toIso8601String()});
    expect(fxElapsed(paused, start.add(const Duration(hours: 3))), const Duration(minutes: 4));
    expect(fxIsLive(paused), isTrue);
    expect(fxIsLive(paused.copyWith(endedAt: start)), isFalse);
    expect(fxClock(const Duration(minutes: 64, seconds: 5)), '1:04:05');
  });

  test('fronting lookup uses the time recorded, latest covering span wins', () {
    final spans = <FxFront>[
      (start: DateTime(2026, 3, 10, 8), end: DateTime(2026, 3, 10, 12), memberId: 'a'),
      (start: DateTime(2026, 3, 10, 10), end: null, memberId: 'b'),
      (start: DateTime(2026, 3, 10, 13), end: DateTime(2026, 3, 10, 14), memberId: null),
    ];
    expect(fxFronterAt(spans, DateTime(2026, 3, 10, 9)), 'a');
    expect(fxFronterAt(spans, DateTime(2026, 3, 10, 11)), 'b');
    expect(fxFronterAt(spans, DateTime(2026, 3, 10, 7)), isNull);
    // End is exclusive; an unattributed span is ignored.
    expect(fxFronterAt(spans.take(1).toList(), DateTime(2026, 3, 10, 12)), isNull);
    expect(fxFronterAt([spans[2]], DateTime(2026, 3, 10, 13, 30)), isNull);
  });

  test('goals: steps per day and active minutes per week come from daily values', () {
    final now = DateTime(2026, 3, 11, 18); // a Wednesday
    final days = fxBuildDays([
      _r('m', TrackerKind.fitnessDaily, {'dayKey': '2026-03-09', 'steps': 3000, 'activeMinutes': 20}),
      _r('t', TrackerKind.fitnessDaily, {'dayKey': '2026-03-10', 'steps': 4000, 'activeMinutes': 15}),
      _r('w', TrackerKind.fitnessDaily, {'dayKey': '2026-03-11', 'steps': 6500, 'activeMinutes': 30}),
      _r('old', TrackerKind.fitnessDaily, {'dayKey': '2026-03-08', 'steps': 9000, 'activeMinutes': 90}),
    ]);
    final daily = _r('g1', TrackerKind.fitnessGoal, {'metric': 'steps', 'period': 'day', 'target': 6000});
    final weekly = _r('g2', TrackerKind.fitnessGoal, {
      'metric': 'activeMinutes',
      'period': 'week',
      'target': 150,
    });
    expect(fxGoalProgress(daily, const [], days, now), (6500, 6000));
    expect(fxGoalProgress(weekly, const [], days, now), (65, 150));
    // Workout goals still work, including the new per-day period.
    final w = _r('w1', TrackerKind.fitnessWorkout, {'minutes': 40}, at: DateTime(2026, 3, 11, 7));
    final minutesToday = _r('g3', TrackerKind.fitnessGoal, {
      'metric': 'minutes',
      'period': 'day',
      'target': 30,
    });
    expect(fxGoalProgress(minutesToday, [w], days, now), (40, 30));
  });

  test('active weeks are counted, never chained', () {
    final now = DateTime(2026, 3, 11);
    final ws = [
      for (final d in [0, 14, 15, 35])
        _r('w$d', TrackerKind.fitnessWorkout, {}, at: now.subtract(Duration(days: d))),
    ];
    // This week, two weeks ago (twice), five weeks ago: 3 distinct weeks,
    // and the gaps reset nothing.
    expect(fxActiveWeeks(ws, now), 3);
    expect(fxActiveWeeks(const [], now), 0);
  });

  test('manufacturer is only named when recognisable', () {
    expect(fxManufacturer('Samsung Health', const ['Galaxy Watch']), 'Samsung');
    expect(fxManufacturer('Health Connect', const ['Charge 6 by Fitbit']), 'Fitbit (Google)');
    expect(fxManufacturer('Some App', const []), isNull);
    expect(fxManufacturer('Unknown', const ['Watch']), isNull);
  });
}
