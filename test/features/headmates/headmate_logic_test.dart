import 'package:flutter_test/flutter_test.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/fronting_stats/fs_engine.dart';
import 'package:prism_plurality/features/headmates/headmate_catch_up.dart';
import 'package:prism_plurality/features/headmates/headmate_data.dart';

// Fictional data only.
FsSession _s(String id, String member, DateTime start, [DateTime? end]) =>
    FsSession(id: id, memberId: member, start: start, end: end);

void main() {
  final now = DateTime(2026, 5, 10, 12);

  group('catchUpSince', () {
    test('starts from when the headmate last left the front', () {
      final sessions = [
        _s('1', 'a', DateTime(2026, 5, 9, 8), DateTime(2026, 5, 9, 10)),
        _s('2', 'b', DateTime(2026, 5, 9, 10), DateTime(2026, 5, 10, 11)),
        _s('3', 'a', DateTime(2026, 5, 10, 11)),
      ];
      expect(catchUpSince('a', sessions, null, now), DateTime(2026, 5, 9, 10));
    });

    test('a later "caught up" mark wins', () {
      final sessions = [_s('1', 'a', DateTime(2026, 5, 9, 8), DateTime(2026, 5, 9, 10))];
      final seen = DateTime(2026, 5, 9, 18);
      expect(catchUpSince('a', sessions, seen, now), seen);
    });

    test('falls back to the seen mark when never fronted', () {
      expect(catchUpSince('a', const <FsSession>[], null, now), isNull);
    });
  });

  group('planCoverage', () {
    FrontPlan plan(String member) => FrontPlan(
      TrackerRecord(
        id: 'p',
        kind: HmKind.plan,
        title: 'Appointment',
        memberId: member,
        occurredAt: DateTime(2026, 5, 9, 9),
        endedAt: DateTime(2026, 5, 9, 11),
        createdAt: DateTime(2026, 5, 1),
        modifiedAt: DateTime(2026, 5, 1),
      ),
    );

    test('counts only the planned headmate inside the window', () {
      final sessions = [
        (memberId: 'a', start: DateTime(2026, 5, 9, 8), end: DateTime(2026, 5, 9, 10) as DateTime?),
        (memberId: 'b', start: DateTime(2026, 5, 9, 10), end: DateTime(2026, 5, 9, 11) as DateTime?),
      ];
      expect(planCoverage(plan('a'), sessions), closeTo(0.5, 0.001));
    });

    test('is capped at 1', () {
      final sessions = [(memberId: 'a', start: DateTime(2026, 5, 9, 7), end: DateTime(2026, 5, 9, 13) as DateTime?)];
      expect(planCoverage(plan('a'), sessions), 1);
    });
  });
}
