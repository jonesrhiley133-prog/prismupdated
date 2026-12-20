import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/health/hub/health_hub_data.dart';
import 'package:prism_plurality/features/health/hub/health_med_timeline.dart';
import 'package:prism_plurality/features/health/hub/med_effects.dart';
import 'package:prism_plurality/features/insights/utils/cross_patterns.dart';
import 'package:prism_plurality/features/trackers/tracker_kinds.dart';

// Fictional data only.
Medication _med(Map<String, Object?> f) => Medication(
  TrackerRecord(id: 'm1', kind: TrackerKind.healthMed, title: 'Example', data: jsonEncode(f), createdAt: DateTime(2026, 1, 1), modifiedAt: DateTime(2026, 1, 1)),
);

void main() {
  group('compareAround', () {
    test('compares the two weeks either side of a change', () {
      final at = DateTime(2026, 3, 15);
      final days = <DateTime, PatternDay>{
        for (var i = -14; i < 14; i++)
          DateTime(2026, 3, 15 + i): PatternDay()
            ..sleepBefore = i < 0 ? 5 : 7
            ..mood = i < 0 ? 2 : 4,
      };
      final rows = compareAround(days, at);
      final sleep = rows.firstWhere((r) => r.measure == EffectMeasure.sleep);
      expect(sleep.before, 5);
      expect(sleep.after, 7);
      expect(sleep.beforeDays, 14);
      expect(rows.any((r) => r.measure == EffectMeasure.switches), isFalse);
    });

    test('needs a few days of data on both sides', () {
      final days = {
        DateTime(2026, 3, 14): PatternDay()..mood = 2,
        for (var i = 0; i < 5; i++) DateTime(2026, 3, 15 + i): PatternDay()..mood = 4,
      };
      expect(compareAround(days, DateTime(2026, 3, 15)), isEmpty);
    });
  });

  group('medication history', () {
    test('a new medication records when it started', () {
      final h = medHistoryAfterSave(null, {'start': '2026-02-01T00:00:00.000'});
      expect(h.single['kind'], MedChangeKind.started);
    });

    test('only what changed is recorded, with the reason', () {
      final old = _med({'strength': '50 mg', 'amount': '1 tablet', 'times': [{'m': 480}]});
      final h = medHistoryAfterSave(old, {'strength': '100 mg', 'amount': '1 tablet', 'times': [{'m': 480}]}, reason: 'Review');
      expect(h.single['kind'], MedChangeKind.changed);
      expect((h.single['diff'] as Map).keys, ['strength']);
      expect(h.single['note'], 'Review');
      expect(medHistoryAfterSave(old, {'strength': '50 mg', 'amount': '1 tablet', 'times': [{'m': 480}]}), isEmpty);
    });

    test('setting an end date records a stop, and the timeline reads it back', () {
      final old = _med({'strength': '50 mg', 'start': '2026-01-01T00:00:00.000'});
      final h = medHistoryAfterSave(old, {'strength': '50 mg', 'end': '2026-02-01T00:00:00.000'});
      expect(h.single['kind'], MedChangeKind.stopped);
      final after = _med({'strength': '50 mg', 'start': '2026-01-01T00:00:00.000', 'end': '2026-02-01T00:00:00.000', 'history': h});
      expect(after.changes.map((c) => c.kind), [MedChangeKind.stopped, MedChangeKind.started]);
      expect(after.changes.last.implied, isTrue);
    });
  });
}
