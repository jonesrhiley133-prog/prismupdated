import 'package:flutter_test/flutter_test.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/care/care_data.dart';
import 'package:prism_plurality/features/fronting_stats/fs_engine.dart';
import 'package:prism_plurality/features/insights/utils/cross_patterns.dart';

// Fictional data only.
void main() {
  final today = DateTime(2026, 6, 30);

  Map<DateTime, PatternDay> days({required double recentSleep, double usualSleep = 7.5, int recentSwitches = 2, int usualSwitches = 2}) => {
    for (var i = 0; i < 49; i++)
      DateTime(2026, 6, 30 - i): PatternDay()
        ..sleepBefore = i < 7 ? recentSleep : usualSleep
        ..switches = i < 7 ? recentSwitches : usualSwitches
        ..mood = 3,
  };

  group('earlyWarning', () {
    test('flags less sleep and more switching than usual', () {
      final r = earlyWarning(days: days(recentSleep: 5, recentSwitches: 6), today: today);
      final worse = {for (final x in r) if (x.worse) x.signal};
      expect(worse, {EwSignal.sleep, EwSignal.switches});
      final sleep = r.firstWhere((x) => x.signal == EwSignal.sleep);
      expect(sleep.recent, 5);
      expect(sleep.usual, 7.5);
    });

    test('a steady week flags nothing', () {
      final r = earlyWarning(days: days(recentSleep: 7.3), today: today);
      expect(r.where((x) => x.worse), isEmpty);
    });

    test('only watches the chosen signals', () {
      final r = earlyWarning(days: days(recentSleep: 5, recentSwitches: 6), today: today, only: {EwSignal.mood});
      expect(r.map((x) => x.signal), [EwSignal.mood]);
    });

    test('needs enough days on both sides', () {
      final few = {for (var i = 0; i < 5; i++) DateTime(2026, 6, 30 - i): PatternDay()..sleepBefore = 4};
      expect(earlyWarning(days: few, today: today), isEmpty);
    });

    test('counts missed doses per week against the usual rate', () {
      final usual = [for (var w = 2; w < 8; w++) DateTime(2026, 6, 30 - w * 7)];
      final recent = [DateTime(2026, 6, 29), DateTime(2026, 6, 28), DateTime(2026, 6, 27)];
      final r = earlyWarning(days: const {}, today: today, missed: [...usual, ...recent]);
      final m = r.single;
      expect(m.signal, EwSignal.missedMeds);
      expect(m.recent, 3);
      expect(m.worse, isTrue);
    });
  });

  test('frontersDuring lists who was out during lost time, longest first', () {
    final t = TimeLoss(
      TrackerRecord(
        id: 't',
        kind: CareKind.timeLoss,
        title: '',
        occurredAt: DateTime(2026, 6, 1, 10),
        endedAt: DateTime(2026, 6, 1, 13),
        createdAt: DateTime(2026, 6, 1),
        modifiedAt: DateTime(2026, 6, 1),
      ).withFields({'minutes': 180}),
    );
    final sessions = [
      FsSession(id: '1', memberId: 'a', start: DateTime(2026, 6, 1, 9), end: DateTime(2026, 6, 1, 10, 30)),
      FsSession(id: '2', memberId: 'b', start: DateTime(2026, 6, 1, 10, 30), end: DateTime(2026, 6, 1, 14)),
      FsSession(id: '3', memberId: 'c', start: DateTime(2026, 6, 1, 15)),
    ];
    expect(frontersDuring(t, sessions, now: DateTime(2026, 6, 2)), ['b', 'a']);
  });

  test('partOfDay', () {
    expect(partOfDay(7), 'morning');
    expect(partOfDay(14), 'afternoon');
    expect(partOfDay(19), 'evening');
    expect(partOfDay(2), 'night');
  });
}
