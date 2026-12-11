import 'package:flutter_test/flutter_test.dart';

import 'package:prism_plurality/domain/models/cycle_entry.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/cycle/cx/cx_engine.dart';
import 'package:prism_plurality/features/cycle/utils/cycle_advanced.dart';
import 'package:prism_plurality/features/cycle/utils/cycle_stats.dart';

final _t0 = DateTime(2026, 1, 1);

/// Period days: each start gets [len] days of medium flow.
Map<String, CycleEntry> _periods(
  List<DateTime> starts, {
  int len = 5,
  Map<String, List<String>> sym = const {},
}) {
  final out = <String, CycleEntry>{};
  for (final s in starts) {
    for (var i = 0; i < len; i++) {
      final d = cxAdd(s, i);
      final k = CycleStats.dateKey(d);
      out[k] = CycleEntry(
        id: k,
        date: k,
        flow: 3,
        symptoms: sym[k] ?? const [],
        createdAt: _t0,
        modifiedAt: _t0,
      );
    }
  }
  for (final e in sym.entries) {
    out.putIfAbsent(
      e.key,
      () => CycleEntry(id: e.key, date: e.key, symptoms: e.value, createdAt: _t0, modifiedAt: _t0),
    );
  }
  return out;
}

List<DateTime> _starts(List<int> lengths, {DateTime? from}) {
  var d = from ?? DateTime(2026, 1, 1);
  final out = [d];
  for (final l in lengths) {
    d = cxAdd(d, l);
    out.add(d);
  }
  return out;
}

CxForecast _forecast(Map<String, CycleEntry> byDate, DateTime today, {bool enabled = true}) =>
    CxForecast.compute(
      stats: CycleStats.of(byDate.values, today: today),
      byDate: byDate,
      today: today,
      enabled: enabled,
    );

TrackerRecord _log(String date, Map<String, Object?> fields, {String? member, bool private = false}) =>
    TrackerRecord(
      id: 'l$date${fields.hashCode}',
      kind: CxKind.log,
      title: date,
      memberId: member,
      isPrivate: private,
      createdAt: _t0,
      modifiedAt: _t0,
    ).withFields(fields);

void main() {
  group('forecast', () {
    test('no data: no estimate, says more cycles are needed', () {
      final f = _forecast({}, DateTime(2026, 3, 1));
      expect(f.upcoming, isEmpty);
      expect(f.confidence, CxConfidence.none);
      expect(f.cycleDay, isNull);
    });

    test('one completed cycle: wide, low-confidence range', () {
      final starts = _starts([28]);
      final today = cxAdd(starts.last, 3);
      final f = _forecast(_periods(starts), today);
      expect(f.next, isNotNull);
      expect(f.confidence, CxConfidence.low);
      expect(cxDaysBetween(f.next!.earliest, f.next!.latest), greaterThanOrEqualTo(6));
      expect(f.reasons, contains(CxReason.fewCycles));
    });

    test('steady cycles: high confidence, start ≈ last start + mean', () {
      final starts = _starts([28, 28, 29, 28, 28]);
      final today = cxAdd(starts.last, 10);
      final f = _forecast(_periods(starts), today);
      expect(f.confidence, CxConfidence.high);
      expect(f.cycleDay, 11);
      expect(cxDaysBetween(starts.last, f.next!.start), inInclusiveRange(28, 29));
      expect(f.next!.earliest.isBefore(f.next!.start) || f.next!.earliest == f.next!.start, isTrue);
      expect(f.next!.latest.isAfter(f.next!.start), isTrue);
      expect(f.upcoming.length, 3);
    });

    test('irregular cycles: flagged and wider range', () {
      final starts = _starts([22, 38, 25, 40, 27]);
      final f = _forecast(_periods(starts), cxAdd(starts.last, 5));
      expect(f.reasons, contains(CxReason.irregular));
      expect(f.confidence, isNot(CxConfidence.high));
      expect(cxDaysBetween(f.next!.start, f.next!.latest), greaterThan(3));
    });

    test('recent shift leans on recent cycles', () {
      final starts = _starts([28, 28, 28, 28, 36, 37]);
      final f = _forecast(_periods(starts), cxAdd(starts.last, 2));
      expect(f.reasons, contains(CxReason.recentChange));
      expect(f.meanLength!, greaterThan(32));
    });

    test('changing recorded dates updates the estimate', () {
      final starts = _starts([28, 28, 28]);
      final today = cxAdd(starts.last, 5);
      final a = _forecast(_periods(starts), today).next!.start;
      final moved = [...starts.sublist(0, starts.length - 1), cxAdd(starts.last, 4)];
      final b = _forecast(_periods(moved), cxAdd(moved.last, 5)).next!.start;
      expect(b, isNot(a));
    });

    test('late: past the latest estimate, next start is never in the past', () {
      final starts = _starts([28, 28, 28]);
      final today = cxAdd(starts.last, 45);
      final f = _forecast(_periods(starts), today);
      expect(f.late, isTrue);
      expect(f.reasons, contains(CxReason.late));
      expect(f.next!.start.isAfter(today), isTrue);
      expect(f.next!.earliest.isAfter(today), isTrue);
    });

    test('predictions can be turned off entirely', () {
      final starts = _starts([28, 28, 28]);
      final f = _forecast(_periods(starts), cxAdd(starts.last, 3), enabled: false);
      expect(f.upcoming, isEmpty);
      expect(f.enabled, isFalse);
      expect(f.cycleDay, 4, reason: 'cycle day is recorded data, still shown');
    });

    test('fertile window and ovulation are estimates around next start − 14', () {
      final starts = _starts([28, 28, 28, 28]);
      final f = _forecast(_periods(starts), cxAdd(starts.last, 2));
      final u = f.next!;
      expect(cxDaysBetween(u.ovulation!, u.start), 14);
      expect(f.fertileOn(u.ovulation!), isTrue);
      expect(f.ovulationOn(u.ovulation!), isTrue);
      expect(f.estimatedPeriodOn(u.start), isTrue);
      expect(f.estimatedPeriodOn(cxAdd(u.start, -1)), isFalse);
    });
  });

  group('cycles and ranges', () {
    test('cycle records with lengths and period days', () {
      final starts = _starts([30, 26]);
      final byDate = _periods(starts, len: 4);
      final cycles = cxCycles(CycleStats.of(byDate.values, today: cxAdd(starts.last, 3)), byDate);
      expect(cycles.length, 3);
      expect(cycles[0].length, 30);
      expect(cycles[1].length, 26);
      expect(cycles.last.current, isTrue);
      expect(cycles.every((c) => c.periodDays == 4), isTrue);
      expect(cycles[0].end, cxAdd(starts[1], -1));
    });

    test('range dates', () {
      final starts = _starts([28, 28, 28, 28]);
      final byDate = _periods(starts);
      final today = cxAdd(starts.last, 3);
      final cycles = cxCycles(CycleStats.of(byDate.values, today: today), byDate);
      expect(cxRangeDates(CxRange.current, cycles, today)!.$1, starts.last);
      expect(cxRangeDates(CxRange.previous, cycles, today)!.$1, starts[3]);
      expect(cxRangeDates(CxRange.last3, cycles, today)!.$1, starts[1]);
      expect(cxRangeDates(CxRange.last12, cycles, today)!.$1, starts.first);
      expect(cxRangeDates(CxRange.previous, const [], today), isNull);
    });
  });

  group('insights', () {
    test('too little data: only the "more cycles needed" note, no invented patterns', () {
      final starts = _starts([28]);
      final byDate = _periods(starts);
      final today = cxAdd(starts.last, 2);
      final cycles = cxCycles(CycleStats.of(byDate.values, today: today), byDate);
      final obs = cxObservations(
        cycles: cycles,
        days: cxDayIndex(byDate, const []),
        phases: defaultPhases(
          averageCycle: 28,
          averagePeriod: 5,
          names: const {'menstrual': 'M', 'follicular': 'F', 'ovulation': 'O', 'luteal': 'L'},
        ),
        today: today,
      );
      expect(obs.map((o) => o.kind), ['more']);
    });

    test('headaches during periods are reported with their counts', () {
      final starts = _starts([28, 28, 28, 28]);
      final sym = <String, List<String>>{};
      for (final s in starts.sublist(starts.length - 2)) {
        for (var i = 0; i < 3; i++) {
          sym[CycleStats.dateKey(cxAdd(s, i))] = ['headache'];
        }
      }
      // Some logged non-period days without headaches.
      for (var i = 10; i < 16; i++) {
        sym[CycleStats.dateKey(cxAdd(starts[starts.length - 2], i))] = ['bloating'];
      }
      final byDate = _periods(starts, sym: sym);
      final today = cxAdd(starts.last, 6);
      final cycles = cxCycles(CycleStats.of(byDate.values, today: today), byDate);
      final obs = cxObservations(
        cycles: cycles,
        days: cxDayIndex(byDate, const []),
        phases: defaultPhases(
          averageCycle: 28,
          averagePeriod: 5,
          names: const {'menstrual': 'M', 'follicular': 'F', 'ovulation': 'O', 'luteal': 'L'},
        ),
        today: today,
      );
      final h = obs.firstWhere((o) => o.en.startsWith('Headache'));
      expect(h.en, contains('6 of 10'));
      expect(h.count, greaterThan(0));
      expect(obs.any((o) => o.kind == 'more'), isFalse);
      expect(obs.any((o) => o.kind == 'regularity'), isTrue);
    });

    test('logs from several headmates combine on the shared day', () {
      final day = CxDayData(
        day: DateTime(2026, 2, 3),
        logs: [
          CxLog(
            _log('2026-02-03', {
              'flow': 2,
              'sym': {
                'cramps': {'s': 1},
              },
            }, member: 'a'),
          ),
          CxLog(
            _log('2026-02-03', {
              'flow': 4,
              'sym': {
                'cramps': {'s': 3},
                'fatigue': {'s': 2},
              },
            }, member: 'b'),
          ),
        ],
      );
      expect(day.flow, 4);
      expect(day.symptoms, {'cramps': 3, 'fatigue': 2});
    });

    test('private logs are only visible to their author', () {
      final l = CxLog(_log('2026-02-03', {}, member: 'a', private: true));
      expect(l.visibleTo('a'), isTrue);
      expect(l.visibleTo('b'), isFalse);
      expect(l.visibleTo(null), isFalse);
      expect(CxLog(_log('2026-02-03', {}, member: 'a')).visibleTo('b'), isTrue);
    });

    test('symptom frequency per cycle', () {
      final starts = _starts([28, 28]);
      final sym = {
        CycleStats.dateKey(starts[0]): ['cramps'],
        CycleStats.dateKey(cxAdd(starts[0], 1)): ['cramps'],
        CycleStats.dateKey(starts[1]): ['cramps'],
      };
      final byDate = _periods(starts, sym: sym);
      final today = cxAdd(starts.last, 3);
      final cycles = cxCycles(CycleStats.of(byDate.values, today: today), byDate);
      final per = cxSymptomByCycle('cramps', cycles, cxDayIndex(byDate, const []), today);
      expect([for (final p in per) p.$2], [2, 1, 0]);
    });
  });

  test('settings defaults', () {
    const s = CxSettings();
    expect(s.predictions, isTrue);
    expect(s.discreet, isTrue);
    expect(s.indicators, contains('period'));
    expect(s.periodWord('period'), 'period');
  });
}
