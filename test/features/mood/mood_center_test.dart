import 'package:flutter_test/flutter_test.dart';
import 'package:prism_plurality/domain/models/mood_entry.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/mood/center/mood_center_data.dart';
import 'package:prism_plurality/features/mood/center/mood_center_stats.dart';
import 'package:prism_plurality/features/mood/data/emotion_library.dart';

MoodEntry _e(
  String id,
  DateTime at,
  List<String> emotions, {
  String? member,
  String? note,
  int intensity = 5,
}) => MoodEntry(
  id: id,
  memberId: member,
  emotions: emotions,
  intensity: intensity,
  note: note,
  recordedAt: at,
  createdAt: at,
  modifiedAt: at,
);

MoodMeta _m(String entry, Map<String, Object?> f, {bool private = false}) =>
    MoodMeta.of(
      TrackerRecord(
        id: 'm$entry',
        kind: MoodKind.meta,
        isPrivate: private,
        createdAt: DateTime(2026),
        modifiedAt: DateTime(2026),
      ).withFields({'entry': entry, ...f}),
    );

void main() {
  group('Mood library', () {
    test('every group mood exists in the shared library', () {
      for (final g in moodGroups) {
        for (final k in g.keys) {
          expect(isBuiltInEmotion(k), isTrue, reason: '${g.key}: $k');
        }
      }
    });

    test('there are twelve groups and over 90 grouped moods', () {
      expect(moodGroups.length, 12);
      expect(moodGroups.expand((g) => g.keys).toSet().length, greaterThan(90));
    });

    test('library keys stay unique', () {
      final keys = [
        for (final c in emotionLibrary)
          for (final e in c.emotions) e.key,
      ];
      expect(keys.toSet().length, keys.length);
    });

    test('ungrouped library emotions fall into a group by category', () {
      expect(moodGroupOf('elated').key, 'positive');
      expect(moodGroupOf('dissociated').key, 'disconnected');
      expect(moodGroupOf('custom:Sparkly').key, 'mixed');
      expect(
        moodGroupOf(
          'custom:Sparkly',
          customGroups: {'custom:Sparkly': 'high'},
        ).key,
        'high',
      );
    });

    test('valence weights by intensity and defaults to the middle', () {
      expect(valenceFor(const []), 3);
      expect(valenceFor(const ['happy']), 5);
      expect(valenceFor(const ['happy@1', 'sad@9']), 2);
    });
  });

  group('Check-in drafts', () {
    test('an emotions-only draft has no extra details', () {
      const d = MoodDraft(emotions: ['calm']);
      expect(d.hasDetails, isFalse);
      expect(d.isEmpty, isFalse);
      expect(const MoodDraft().isEmpty, isTrue);
    });

    test('collective entries have no single member', () {
      const d = MoodDraft(
        members: ['a', 'b'],
        attribution: MoodAttribution.collective,
      );
      expect(d.entryMember, isNull);
      expect(d.hasDetails, isTrue);
      expect(const MoodDraft(members: ['a', 'b']).entryMember, 'a');
    });

    test('meta fields round-trip through MoodMeta', () {
      const d = MoodDraft(
        emotions: ['calm@6'],
        scales: {MoodScale.clarity: 7, MoodScale.social: 3},
        duration: MoodDuration.hours,
        trend: MoodTrend.improving,
        needs: ['rest'],
        influences: ['music', unknownInfluence],
        members: ['a', 'b'],
        primary: ['calm'],
      );
      final m = _m('x', d.metaFields('x'));
      expect(m.scales, {MoodScale.clarity: 7, MoodScale.social: 3});
      expect(m.duration, MoodDuration.hours);
      expect(m.trend, MoodTrend.improving);
      expect(m.needs, ['rest']);
      expect(m.influences, ['music', unknownInfluence]);
      expect(m.members, ['a', 'b']);
      expect(m.primary, ['calm']);
    });

    test('older entries fill the draft from their 1–5 fields', () {
      final e = _e('1', DateTime(2026), [
        'sad',
      ], member: 'a').copyWith(energy: 2, stress: 4);
      final d = MoodDraft.fromEntry(e, null);
      expect(d.scales[MoodScale.energy], 4);
      expect(d.scales[MoodScale.stress], 8);
      expect(d.members, ['a']);
      expect(d.attribution, MoodAttribution.individual);
      expect(
        MoodDraft.fromEntry(
          _e('2', DateTime(2026), const []),
          null,
        ).attribution,
        MoodAttribution.unattributed,
      );
    });
  });

  group('Settings', () {
    test('defaults: standard mode, streaks off, private previews on', () {
      const s = MoodSettings({});
      expect(s.mode, LogMode.standard);
      expect(s.streaks, isFalse);
      expect(s.privatePreviews, isTrue);
      expect(s.sections.first, LogSection.feelings);
      expect(s.sections, contains(LogSection.note));
    });

    test('custom order and sections are respected', () {
      const s = MoodSettings({
        'mode': 'custom',
        'sections': ['note', 'feelings', 'needs'],
        'order': ['needs', 'note'],
      });
      expect(s.sections, [
        LogSection.needs,
        LogSection.note,
        LogSection.feelings,
      ]);
    });

    test('headmate overrides sit on top', () {
      const s = MoodSettings({
        'mode': 'detailed',
        'members': {
          'a': {'mode': 'quick'},
        },
      });
      expect(s.forMember('a').mode, LogMode.quick);
      expect(s.forMember('b').mode, LogMode.detailed);
    });

    test('dashboard hides and reorders sections', () {
      const s = MoodSettings({
        'dash': ['recent'],
        'dashHidden': ['headmates'],
      });
      expect(s.dashboard.first, DashSection.recent);
      expect(s.dashboard, isNot(contains(DashSection.headmates)));
    });
  });

  group('Stats', () {
    final d = DateTime(2026, 12, 8);
    final entries = [
      _e('1', d.add(const Duration(hours: 8)), ['okay'], member: 'a'),
      _e('2', d.add(const Duration(hours: 9)), [
        'overwhelmed@8',
        'tired@3',
      ], member: 'a'),
      _e('3', d.add(const Duration(hours: 12)), ['calm'], member: 'a'),
      _e('4', d.add(const Duration(hours: 15)), [
        'calm@7',
        'happy',
      ], member: 'b'),
      _e('5', d.subtract(const Duration(days: 1)), [
        'calm',
        'happy',
      ], note: 'park walk'),
    ];
    final meta = {
      '2': _m('2', {
        'influences': ['school', 'noise'],
      }),
      '3': _m('3', {
        'influences': ['music'],
      }),
      '4': _m('4', {
        'influences': ['music'],
        'members': ['b', 'c'],
      }),
      '5': _m('5', {'attr': 'collective'}, private: true),
    };

    test('today’s timeline is oldest first and only today', () {
      expect(
        [for (final e in dayTimeline(entries, d)) e.id],
        ['1', '2', '3', '4'],
      );
    });

    test('primary emotion prefers a marked one, then the most intense', () {
      expect(primaryEmotion(entries[1]), 'overwhelmed');
      expect(
        primaryEmotion(
          entries[1],
          _m('2', {
            'primary': ['tired'],
          }),
        ),
        'tired',
      );
    });

    test('frequency and co-occurrence', () {
      expect(emotionFrequency(entries).first, ('calm', 3));
      expect(coOccurring(entries).single, (('calm', 'happy'), 2));
    });

    test('transitions between groups for the same person', () {
      final t = transitions(entries);
      expect(t.any((x) => x.$1 == ('neutral', 'anxious')), isTrue);
      expect(t.any((x) => x.$1 == ('anxious', 'peaceful')), isTrue);
    });

    test('per member counts include everyone an entry is about', () {
      final p = perMember(entries, meta);
      expect(p['a']!.$1, 3);
      expect(p['c']!.$1, 1);
      expect(p[null]!.$1, 1);
    });

    test('influences are paired only when seen more than once', () {
      final i = influencePairs(entries, meta);
      expect(i.single.$1, 'music');
      expect(i.single.$3.key, 'peaceful');
    });

    test('streak counts consecutive days', () {
      expect(currentStreak(entries, now: d.add(const Duration(hours: 20))), 2);
      expect(currentStreak(const [], now: d), 0);
    });

    test('calendar groups per day without duplicates', () {
      final g = groupsByDay(entries)[d]!;
      expect(g.toSet().length, g.length);
      expect(g, containsAll(['neutral', 'anxious', 'peaceful', 'positive']));
    });

    test('history filters', () {
      expect(filterEntries(entries, meta, query: 'park').single.id, '5');
      expect(filterEntries(entries, meta, includePrivate: false).length, 4);
      expect(filterEntries(entries, meta, influence: 'music').length, 2);
      expect(filterEntries(entries, meta, member: 'c').single.id, '4');
      expect(filterEntries(entries, meta, group: 'anxious').single.id, '2');
    });

    test('time of day buckets', () {
      final t = timeOfDay(entries);
      expect(t[DayPart.morning]!.$1, 2);
      expect(t[DayPart.afternoon]!.$1, 2);
    });
  });
}
