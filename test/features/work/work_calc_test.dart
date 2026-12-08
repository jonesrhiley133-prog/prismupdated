import 'package:flutter_test/flutter_test.dart';

import 'package:prism_plurality/domain/models/work.dart';
import 'package:prism_plurality/features/work/center/work_calc.dart';

WorkSession _s(
  String id,
  DateTime start,
  DateTime end, {
  int rate = 925,
  int breakSec = 0,
  String job = 'j',
}) => WorkSession(
  id: id,
  jobId: job,
  startedAt: start,
  endedAt: end,
  hourlyRateCents: rate,
  breakSeconds: breakSec,
  createdAt: start,
  modifiedAt: start,
);

void main() {
  final now = DateTime(2026, 12, 8, 13, 20);
  // Dec 6: 3h14m paid (3h49m elapsed, 35m unpaid break).
  // Dec 7: 4h43m58s paid.
  final sessions = [
    _s('a', DateTime(2026, 12, 6, 17), DateTime(2026, 12, 6, 20, 49), breakSec: 35 * 60),
    _s('b', DateTime(2026, 12, 7, 17), DateTime(2026, 12, 7, 21, 43, 58)),
  ];

  WorkSummary of(WorkRange r) {
    final (f, t) = rangeBounds(r, now);
    return summarize(sessions: sessions, from: f, to: t, now: now);
  }

  test('required calculation: today, week, month', () {
    expect(of(WorkRange.today).worked.cents, 0);
    final week = of(WorkRange.week);
    expect(week.from, DateTime(2026, 12, 7));
    expect(week.worked.cents, 4378);
    expect(week.worked.shifts, 1);
    final month = of(WorkRange.month);
    expect(month.worked.cents, 7369);
    expect(month.worked.seconds, 7 * 3600 + 57 * 60 + 58);
    expect(month.worked.shifts, 2);
  });

  test('duplicates count once', () {
    final dup = [...sessions, _s('c', DateTime(2026, 12, 7, 17), DateTime(2026, 12, 7, 21, 43, 58))];
    final (f, t) = rangeBounds(WorkRange.month, now);
    expect(summarize(sessions: dup, from: f, to: t, now: now).worked.cents, 7369);
  });

  test('overnight shift splits across midnight', () {
    final s = [_s('n', DateTime(2026, 12, 1, 22), DateTime(2026, 12, 2, 2), rate: 1000)];
    final r = summarize(sessions: s, from: DateTime(2026, 12, 1), to: DateTime(2026, 12, 3), now: now);
    expect(r.byDay[DateTime(2026, 12, 1)]!.seconds, 7200);
    expect(r.byDay[DateTime(2026, 12, 2)]!.seconds, 7200);
    expect(r.worked.cents, 4000);
    final only2 = summarize(sessions: s, from: DateTime(2026, 12, 2), to: DateTime(2026, 12, 3), now: now);
    expect(only2.worked.cents, 2000);
    expect(only2.worked.shifts, 0);
  });

  test('timed unpaid break comes off its own day; paid break does not', () {
    final s = [_s('t', DateTime(2026, 12, 1, 22), DateTime(2026, 12, 2, 2), rate: 1000, breakSec: 1800)];
    final x = {
      't': ShiftExtras(
        breaks: [
          WorkBreak(DateTime(2026, 12, 2, 0, 30), DateTime(2026, 12, 2, 1)),
          WorkBreak(DateTime(2026, 12, 1, 23), DateTime(2026, 12, 1, 23, 15), paid: true),
        ],
      ),
    };
    final r = summarize(
      sessions: s,
      from: DateTime(2026, 12, 1),
      to: DateTime(2026, 12, 3),
      now: now,
      extras: x,
    );
    expect(r.byDay[DateTime(2026, 12, 1)]!.seconds, 7200);
    expect(r.byDay[DateTime(2026, 12, 2)]!.seconds, 5400);
  });

  test('historical wage stays on old shifts', () {
    final s = [
      _s('o', DateTime(2026, 11, 2, 9), DateTime(2026, 11, 2, 10), rate: 900),
      _s('p', DateTime(2026, 11, 3, 9), DateTime(2026, 11, 3, 10), rate: 1200),
    ];
    final r = summarize(sessions: s, from: DateTime(2026, 11, 1), to: DateTime(2026, 12, 1), now: now);
    expect(r.worked.cents, 2100);
  });

  test('weekly overtime premium', () {
    final s = [
      for (var i = 0; i < 5; i++)
        _s('w$i', DateTime(2026, 11, 2 + i, 8), DateTime(2026, 11, 2 + i, 17), rate: 1000),
    ];
    final r = summarize(
      sessions: s,
      from: DateTime(2026, 11, 2),
      to: DateTime(2026, 11, 9),
      now: now,
      rules: {'j': const PayRules(overtime: true)},
    );
    expect(r.worked.regularCents, 45000);
    expect(r.worked.overtimeCents, 2500); // 5h × $10 × 0.5
  });

  test('scheduled shifts do not count as worked', () {
    final p = [
      PlannedShift(
        id: 'x',
        jobId: 'j',
        start: DateTime(2026, 12, 9, 17),
        end: DateTime(2026, 12, 9, 21),
        rateCents: 925,
      ),
    ];
    final (f, t) = rangeBounds(WorkRange.week, now);
    final r = summarize(sessions: sessions, from: f, to: t, now: now, planned: p);
    expect(r.worked.cents, 4378);
    expect(r.scheduled.cents, 3700);
    expect(r.projected.cents, 8078);
  });

  test('simple predictor', () {
    final p = predictSimple(
      hoursPerDay: 4,
      daysPerWeek: 5,
      rateCents: 925,
      period: PredictPeriod.week,
      now: now,
    );
    expect(p.seconds, 20 * 3600);
    expect(p.cents, 18500);
    final m = predictSimple(
      hoursPerDay: 4,
      daysPerWeek: 5,
      rateCents: 925,
      period: PredictPeriod.month,
      now: now,
    );
    expect(m.cents, (18500 * 31 / 7).round());
  });

  test('weekly recurrence expands', () {
    final r = ScheduleRule(
      id: 'r',
      jobId: 'j',
      start: DateTime(2026, 12, 7, 17),
      end: DateTime(2026, 12, 7, 21),
      freq: 'weekly',
      weekdays: const [1, 3],
      skip: const {'2026-12-09'},
    );
    final out = expandSchedule([r], DateTime(2026, 12, 7), DateTime(2026, 12, 21));
    expect(out.map((e) => e.start.day).toList(), [7, 14, 16]);
  });

  test('pay periods', () {
    final b = payPeriodFor(
      PaySchedule(type: 'biweekly', anchor: DateTime(2026, 11, 30)),
      DateTime(2026, 12, 8),
    );
    expect(b.start, DateTime(2026, 11, 30));
    expect(b.end, DateTime(2026, 12, 14));
    final sm = payPeriodFor(const PaySchedule(type: 'semimonthly'), DateTime(2026, 12, 20));
    expect(sm.start, DateTime(2026, 12, 16));
    expect(sm.end, DateTime(2027, 1, 1));
  });

  test('historical needs two weeks', () {
    expect(
      predictHistorical(
        byWeek: {DateTime(2026): const WorkAmount(seconds: 3600, regularCents: 900)},
        period: PredictPeriod.week,
        now: now,
      ).insufficient,
      true,
    );
  });
}
