import 'package:flutter_test/flutter_test.dart';
import 'package:prism_plurality/domain/models/mood_entry.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/mood/center/mood_center_data.dart';
import 'package:prism_plurality/features/mood/center/mood_center_insights.dart';
import 'package:prism_plurality/features/mood/center/mood_center_transfer.dart';

final _t = DateTime(2026, 3, 2, 9);

MoodEntry _e(String id, int h, List<String> em, {String? who}) => MoodEntry(
  id: id,
  memberId: who,
  emotions: em,
  recordedAt: _t.add(Duration(hours: h)),
  createdAt: _t,
  modifiedAt: _t,
);

MoodMeta _m(String entry, Map<String, Object?> f, {bool private = false}) {
  final r = TrackerRecord(
    id: 'r$entry',
    kind: MoodKind.meta,
    isPrivate: private,
    createdAt: _t,
    modifiedAt: _t,
  ).withFields({'entry': entry, ...f});
  return MoodMeta.of(r);
}

void main() {
  group('quiet hours', () {
    test('plain range', () {
      expect(inQuietHours(13 * 60, '12:00', '14:00'), isTrue);
      expect(inQuietHours(14 * 60, '12:00', '14:00'), isFalse);
    });
    test('wraps past midnight', () {
      expect(inQuietHours(23 * 60, '22:00', '07:00'), isTrue);
      expect(inQuietHours(6 * 60, '22:00', '07:00'), isTrue);
      expect(inQuietHours(8 * 60, '22:00', '07:00'), isFalse);
    });
    test('unset or invalid means no quiet hours', () {
      expect(inQuietHours(60, null, null), isFalse);
      expect(inQuietHours(60, 'x', '07:00'), isFalse);
    });
  });

  group('reminders', () {
    test('off by default', () {
      expect(planMoodReminders(const MoodSettings({}), _t), isEmpty);
    });
    test('skips quiet hours and past times; previews stay private', () {
      final s = MoodSettings({
        'reminders': true,
        'times': ['08:00', '12:30', '23:00'],
        'quietStart': '22:00',
        'quietEnd': '07:00',
      });
      final plan = planMoodReminders(s, _t, days: 2);
      expect(plan.map((p) => p.at.hour), [12, 8, 12]);
      expect(plan.every((p) => p.title == 'Prism'), isTrue);
      expect(plan.first.body.toLowerCase(), isNot(contains('mood')));
    });
    test('without private previews it says what it is', () {
      final s = MoodSettings({
        'reminders': true,
        'times': ['20:00'],
        'privatePreviews': false,
      });
      expect(planMoodReminders(s, _t, days: 1).single.title, 'Mood check-in');
    });
  });

  group('export / import', () {
    final entries = [
      _e('a', 0, ['calm@6', 'grateful'], who: 'm1'),
      _e('b', 2, ['worried@7']),
    ];
    final meta = {
      'a': _m('a', {
        'influences': ['music'],
        'members': ['m1', 'm2'],
        'primary': ['calm'],
        'scales': {'clarity': 8},
      }),
      'b': _m('b', {'attr': 'unattributed'}, private: true),
    };

    test('private entries are left out unless included', () {
      final out = buildMoodExport(entries: entries, meta: meta);
      expect((out['entries'] as List).length, 1);
      final all = buildMoodExport(entries: entries, meta: meta, includePrivate: true);
      expect((all['entries'] as List).length, 2);
      expect(out['format'], moodExportFormat);
    });

    test('details survive a round trip', () {
      final out = buildMoodExport(entries: entries, meta: meta, includePrivate: true);
      final list = (out['entries'] as List).cast<Map<String, dynamic>>();
      final a = draftFromExport(list[0]);
      expect(a.emotions, ['calm@6', 'grateful']);
      expect(a.primary, ['calm']);
      expect(a.members, ['m1', 'm2']);
      expect(a.influences, ['music']);
      expect(a.scales[MoodScale.clarity], 8);
      expect(a.at, entries[0].recordedAt);
      final b = draftFromExport(list[1]);
      expect(b.isPrivate, isTrue);
      expect(b.attribution, MoodAttribution.unattributed);
    });
  });

  group('observations', () {
    test('describe patterns without claiming causes', () {
      final es = [
        for (var i = 0; i < 4; i++) ...[
          _e('w$i', i * 24, ['worried'], who: 'm1'),
          _e('c$i', i * 24 + 2, ['calm', 'grateful'], who: 'm1'),
        ],
      ];
      final obs = observations(es, const {});
      expect(obs, isNotEmpty);
      for (final o in obs) {
        final t = o.text.toLowerCase();
        expect(t, isNot(contains('because')));
        expect(t, isNot(contains('cause')));
        expect(t, isNot(contains('switch')));
      }
      expect(obs.first.text, contains('followed by'));
    });
  });

  test('moods in a group get their own emoji', () {
    expect(moodEmoji('worried'), isNot(moodEmoji('nervous')));
    expect(moodEmoji('custom:Zzz'), isNotEmpty);
  });
}
