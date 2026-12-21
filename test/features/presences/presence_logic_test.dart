import 'package:flutter_test/flutter_test.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/headmates/headmate_data.dart';
import 'package:prism_plurality/features/health/hub/health_triggers.dart';
import 'package:prism_plurality/features/presences/presence_data.dart';

// Fictional data only.
TrackerRecord _rec(
  String id,
  String kind,
  DateTime at, {
  String title = '',
  String? parentId,
  String? memberId,
  Map<String, Object?> fields = const {},
}) => TrackerRecord(
  id: id,
  kind: kind,
  title: title,
  parentId: parentId,
  memberId: memberId,
  occurredAt: at,
  createdAt: at,
  modifiedAt: at,
).withFields(fields);

void main() {
  group('presenceStats', () {
    final from = DateTime(2026, 6, 1);
    final to = DateTime(2026, 6, 29);
    final presences = [
      Presence(_rec('p1', PresenceKind.presence, DateTime(2026, 6, 3), title: 'Lantern')),
      Presence(_rec('p2', PresenceKind.presence, DateTime(2026, 4, 1), title: 'Echo')),
    ];
    final logs = [
      PresenceLog(_rec('l1', PresenceKind.log, DateTime(2026, 6, 3, 9), parentId: 'p1', fields: {
        'feelings': ['calm', 'curious'],
        'clarity': 2,
        'toward': 'friendly',
      })),
      PresenceLog(_rec('l2', PresenceKind.log, DateTime(2026, 6, 20, 22), parentId: 'p1', fields: {
        'feelings': ['calm'],
        'clarity': 4,
        'toward': 'friendly',
      })),
      PresenceLog(_rec('l3', PresenceKind.log, DateTime(2026, 6, 21, 15), parentId: 'p2', fields: {
        'feelings': ['scared'],
        'clarity': 3,
      })),
      // Out of range.
      PresenceLog(_rec('l4', PresenceKind.log, DateTime(2026, 5, 1, 9), parentId: 'p2', fields: {
        'feelings': ['angry'],
      })),
    ];

    test('counts logs, presences and new presences in range', () {
      final s = presenceStats(presences, logs, from, to);
      expect(s.logs, 3);
      expect(s.presences, 2);
      expect(s.newPresences, 1);
      expect(s.feelings.first.key, 'calm');
      expect(s.feelings.first.value, 2);
      expect(s.feelings.map((e) => e.key), isNot(contains('angry')));
      expect(s.toward['friendly'], 2);
      expect(s.averageClarity, 3);
    });

    test('buckets by week and part of day', () {
      final s = presenceStats(presences, logs, from, to);
      expect(s.perWeek, hasLength(4));
      expect(s.perWeek.reduce((a, b) => a + b), 3);
      expect(s.partOfDay['morning'], 1);
      expect(s.partOfDay['night'], 1);
    });

    test('empty range has no clarity average', () {
      final s = presenceStats(presences, logs, DateTime(2027), DateTime(2027, 2));
      expect(s.logs, 0);
      expect(s.averageClarity, isNull);
    });
  });

  group('triggers', () {
    Cue cue(String id, {bool glimmer = false, List<String> members = const []}) => Cue(
      _rec(id, 'hm.cue', DateTime(2026, 6), title: id, fields: {
        'type': glimmer ? CueType.glimmer : 'trigger',
        'members': members,
      }),
    );

    test('triggersFor skips glimmers and filters by alter', () {
      final cues = [
        cue('loud', members: ['a']),
        cue('sun', glimmer: true),
        cue('crowds'),
        cue('phone', members: ['b']),
      ];
      expect(triggersFor(cues, null).map((c) => c.id), ['loud', 'crowds', 'phone']);
      expect(triggersFor(cues, 'a').map((c) => c.id), ['loud', 'crowds']);
    });

    test('triggerCounts counts since a date, per alter, most first', () {
      TriggerEvent ev(String id, String cueId, DateTime at, String member) =>
          TriggerEvent(_rec(id, triggerEventKind, at, parentId: cueId, memberId: member));
      final events = [
        ev('e1', 'loud', DateTime(2026, 6, 10), 'a'),
        ev('e2', 'crowds', DateTime(2026, 6, 11), 'a'),
        ev('e3', 'crowds', DateTime(2026, 6, 12), 'b'),
        ev('e4', 'crowds', DateTime(2026, 6, 13), 'a'),
        ev('e5', 'loud', DateTime(2026, 5, 1), 'a'),
      ];
      final all = triggerCounts(events, DateTime(2026, 6));
      expect(all.first.key, 'crowds');
      expect(all.first.value, 3);
      expect({for (final e in all) e.key: e.value}['loud'], 1);
      final a = triggerCounts(events, DateTime(2026, 6), memberId: 'a');
      expect({for (final e in a) e.key: e.value}, {'crowds': 2, 'loud': 1});
    });
  });
}
