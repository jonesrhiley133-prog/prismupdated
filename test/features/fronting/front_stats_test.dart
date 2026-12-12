import 'package:flutter_test/flutter_test.dart';
import 'package:prism_plurality/domain/models/fronting_session.dart';
import 'package:prism_plurality/domain/models/mood_entry.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/fronting/services/front_stats.dart';
import 'package:prism_plurality/features/insights/utils/life_insight.dart';
import 'package:prism_plurality/features/trackers/tracker_kinds.dart';

final _now = DateTime(2026, 6, 15, 20);

FrontingSession _s(String id, String member, DateTime a, DateTime? b) =>
    FrontingSession(id: id, memberId: member, startTime: a, endTime: b);

MoodEntry _m(String id, String member, DateTime at, int mood, [List<String> emo = const []]) =>
    MoodEntry(id: id, memberId: member, recordedAt: at, mood: mood, emotions: emo, createdAt: at, modifiedAt: at);

void main() {
  test('group stats count only time when everyone is out', () {
    final d = DateTime(2026, 6, 14);
    final sessions = [
      _s('1', 'a', d.add(const Duration(hours: 9)), d.add(const Duration(hours: 12))),
      _s('2', 'b', d.add(const Duration(hours: 10)), d.add(const Duration(hours: 11))),
      _s('3', 'b', d.add(const Duration(hours: 11, minutes: 30)), d.add(const Duration(hours: 13))),
    ];
    final g = GroupFrontStats.compute(
      memberIds: ['a', 'b'],
      sessions: sessions,
      moods: [
        _m('m1', 'a', d.add(const Duration(hours: 10, minutes: 15)), 5, ['calm']),
        _m('m2', 'b', d.add(const Duration(hours: 14)), 2),
      ],
      now: _now,
    );
    expect(g.togetherMinutes, 90);
    expect(g.stretches, 2);
    expect(g.longest, const Duration(hours: 1));
    expect(g.moodTogether!.average, 5);
    expect(g.moodApart!.average, 2);
    expect(g.pairs.single.$3, 90);
    expect(g.dayParts[1], 90); // morning
  });

  test('member stats: totals, co-fronters and solo time', () {
    final d = DateTime(2026, 6, 15);
    final m = MemberFrontStats.compute(
      memberId: 'a',
      sessions: [
        _s('1', 'a', d.add(const Duration(hours: 8)), d.add(const Duration(hours: 10))),
        _s('2', 'b', d.add(const Duration(hours: 9)), d.add(const Duration(hours: 11))),
      ],
      moods: [_m('m', 'a', d.add(const Duration(hours: 9)), 4)],
      now: _now,
    );
    expect(m.minutes, 120);
    expect(m.sessions, 1);
    expect(m.soloMinutes, 60);
    expect(m.coFronters.single, ('b', 60));
    expect(m.streak, 1);
    expect(m.share, closeTo(120 / 180, 1e-9));
    expect(m.moodWhileFronting!.count, 1);
  });

  test('life insight links mood to other things that were logged', () {
    final moods = <MoodEntry>[];
    final workouts = <TrackerRecord>[];
    for (var i = 0; i < 10; i++) {
      final day = DateTime(2026, 6, 15 - i, 12);
      final worked = i.isEven;
      moods.add(_m('m$i', 'a', day, worked ? 4 : 2));
      if (worked) {
        workouts.add(
          TrackerRecord(
            id: 'w$i',
            kind: TrackerKind.fitnessWorkout,
            occurredAt: day,
            createdAt: day,
            modifiedAt: day,
          ).withFields({'minutes': 30}),
        );
      }
    }
    final x = buildLifeInsight(
      day: DateTime(2026, 6, 15),
      now: _now,
      moods: moods,
      records: {TrackerKind.fitnessWorkout: workouts},
    );
    expect(x.counts['workouts'], 5);
    expect(x.workoutMinutes, 150);
    final l = x.links.firstWhere((l) => l.key == 'workout');
    expect(l.withAvg, 4);
    expect(l.withoutAvg, 2);
    expect(x.mood!.average, 3);
  });
}
