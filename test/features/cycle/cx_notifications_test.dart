import 'package:flutter_test/flutter_test.dart';

import 'package:prism_plurality/domain/models/cycle_entry.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/cycle/cx/cx_engine.dart';
import 'package:prism_plurality/features/cycle/cx/cx_notifications.dart';
import 'package:prism_plurality/features/cycle/utils/cycle_stats.dart';

final _t0 = DateTime(2026, 1, 1);

TrackerRecord _rec(String kind, Map<String, Object?> f, {String title = ''}) => TrackerRecord(
  id: '$kind$title${f.hashCode}',
  kind: kind,
  title: title,
  createdAt: _t0,
  modifiedAt: _t0,
).withFields(f);

CxForecast _forecast(DateTime today) {
  final byDate = <String, CycleEntry>{};
  var d = DateTime(2026, 1, 1);
  for (final l in [28, 29, 28, 30, 0]) {
    for (var i = 0; i < 5; i++) {
      final k = CycleStats.dateKey(cxAdd(d, i));
      byDate[k] = CycleEntry(id: k, date: k, flow: 3, createdAt: _t0, modifiedAt: _t0);
    }
    d = cxAdd(d, l);
  }
  return CxForecast.compute(
    stats: CycleStats.of(byDate.values, today: today),
    byDate: byDate,
    today: today,
  );
}

void main() {
  final now = DateTime(2026, 5, 1, 8);
  final forecast = _forecast(now);

  test('nothing is planned without reminders', () {
    final plan = planCxReminders(
      settings: CxSettings(null),
      reminders: const [],
      forecast: forecast,
      now: now,
    );
    expect(plan, isEmpty);
  });

  test('discreet wording never mentions periods or cycles', () {
    final plan = planCxReminders(
      settings: CxSettings(null),
      reminders: [
        CxReminder(_rec(CxKind.reminder, {'type': 'upcoming', 'min': 1200, 'before': 2})),
        CxReminder(_rec(CxKind.reminder, {'type': 'start', 'min': 540})),
        CxReminder(_rec(CxKind.reminder, {'type': 'daily', 'min': 1260})),
      ],
      forecast: forecast,
      now: now,
    );
    expect(plan, isNotEmpty);
    for (final p in plan) {
      final text = '${p.title} ${p.body}'.toLowerCase();
      expect(text.contains('period'), isFalse, reason: text);
      expect(text.contains('cycle'), isFalse, reason: text);
      expect(p.at.isAfter(now), isTrue);
    }
  });

  test('upcoming reminder lands before the earliest estimate', () {
    final plan = planCxReminders(
      settings: CxSettings(_rec(CxKind.settings, {'discreet': false})),
      reminders: [
        CxReminder(_rec(CxKind.reminder, {'type': 'upcoming', 'min': 1200, 'before': 2})),
      ],
      forecast: forecast,
      now: now,
    );
    expect(plan, hasLength(1));
    expect(plan.single.at, cxAdd(forecast.next!.earliest, -2).add(const Duration(hours: 20)));
    expect(plan.single.body, contains('estimate'));
  });

  test('estimates off: prediction reminders are skipped, daily ones stay', () {
    final plan = planCxReminders(
      settings: CxSettings(_rec(CxKind.settings, {'predict': false})),
      reminders: [
        CxReminder(_rec(CxKind.reminder, {'type': 'upcoming', 'min': 1200})),
        CxReminder(
          _rec(CxKind.reminder, {
            'type': 'daily',
            'min': 1260,
            'days': [1],
          }),
        ),
      ],
      forecast: forecast,
      now: now,
    );
    expect(plan, isNotEmpty);
    expect(plan.every((p) => p.payload == 'cycle:daily' && p.at.weekday == DateTime.monday), isTrue);
  });

  test('switched-off reminders are not scheduled', () {
    final plan = planCxReminders(
      settings: CxSettings(null),
      reminders: [
        CxReminder(_rec(CxKind.reminder, {'type': 'daily', 'on': false})),
      ],
      forecast: forecast,
      now: now,
    );
    expect(plan, isEmpty);
  });
}
