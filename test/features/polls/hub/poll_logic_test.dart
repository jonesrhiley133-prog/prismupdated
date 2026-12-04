import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:prism_plurality/domain/models/models.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/polls/hub/poll_integrations.dart';
import 'package:prism_plurality/features/polls/hub/poll_model.dart';
import 'package:prism_plurality/features/polls/hub/poll_pages.dart';

// Fictional headmates and polls only.
final _t0 = DateTime(2026, 3, 2, 12);

TrackerRecord _rec(String id, String kind, {String? parent, String title = '', String? member, DateTime? at, Map<String, Object?> f = const {}}) => TrackerRecord(
  id: id,
  kind: kind,
  title: title,
  parentId: parent,
  memberId: member,
  data: jsonEncode(f),
  createdAt: at ?? _t0,
  modifiedAt: at ?? _t0,
);

PollVote _v(String id, String who, {String? text, DateTime? at}) => PollVote(id: id, memberId: who, votedAt: at ?? _t0, responseText: text);

PollView _poll({
  String id = 'p1',
  String question = 'Movie night pick?',
  bool anonymous = false,
  bool closed = false,
  bool multi = false,
  DateTime? created,
  DateTime? expires,
  List<PollOption>? options,
  Map<String, Object?> meta = const {},
}) => PollView(
  Poll(
    id: id,
    question: question,
    createdAt: created ?? _t0,
    isAnonymous: anonymous,
    isClosed: closed,
    allowsMultipleVotes: multi,
    expiresAt: expires,
    options: options ??
        [
          PollOption(id: '$id-a', text: 'Space film', votes: [_v('v1', 'm-ivy'), _v('v2', 'm-oak')]),
          PollOption(id: '$id-b', text: 'Cartoon', votes: [_v('v3', 'm-rue')]),
          const PollOption(id: 'c', text: 'Documentary'),
        ],
  ),
  _rec('meta-$id', PollKind.meta, parent: id, f: meta),
);

const _audience = AudienceContext(
  memberIds: {'m-ivy', 'm-oak', 'm-rue', 'm-sol'},
  groupMembers: {
    'g-art': {'m-ivy', 'm-sol'},
  },
);

void main() {
  group('results', () {
    test('choice results never invent votes and pick the leader', () {
      final o = computeOutcome(_poll());
      expect(o.totalVoters, 3);
      expect(o.leader?.option.text, 'Space film');
      expect(o.tallies.firstWhere((t) => t.option.id == 'c').voters, 0);
      expect(o.voterShare(o.tallies.first), closeTo(2 / 3, 1e-9));
    });

    test('no votes means no winner', () {
      final o = computeOutcome(_poll(options: const [PollOption(id: 'x', text: 'A'), PollOption(id: 'y', text: 'B')]));
      expect(o.totalVoters, 0);
      expect(o.winners, isEmpty);
    });

    test('ties are reported as ties', () {
      final o = computeOutcome(_poll(options: [
        PollOption(id: 'x', text: 'Tea', votes: [_v('1', 'm-ivy')]),
        PollOption(id: 'y', text: 'Cocoa', votes: [_v('2', 'm-oak')]),
      ]));
      expect(o.tied, isTrue);
      expect(o.leader, isNull);
    });

    test('voter and selection shares differ for multiple choice', () {
      final o = computeOutcome(_poll(multi: true, meta: {'type': PollFormats.multiple}, options: [
        PollOption(id: 'x', text: 'Walk', votes: [_v('1', 'm-ivy'), _v('2', 'm-oak')]),
        PollOption(id: 'y', text: 'Read', votes: [_v('3', 'm-ivy')]),
      ]));
      final walk = o.tallies.firstWhere((t) => t.option.id == 'x');
      expect(o.voterShare(walk), 1.0);
      expect(o.selectionShare(walk), closeTo(2 / 3, 1e-9));
    });
  });

  group('audience', () {
    test('group audiences limit who may vote', () {
      final p = _poll(meta: {'audience': AudienceMode.groups, 'audienceIds': ['g-art']});
      expect(canVote(p, _audience, 'm-ivy'), isTrue);
      expect(canVote(p, _audience, 'm-oak'), isFalse);
      expect(canVote(p, _audience, null), isFalse);
    });
  });

  group('filter', () {
    test('search, status and participation filters combine', () {
      final polls = [
        _poll(),
        _poll(id: 'p2', question: 'Dinner plans', closed: true),
      ];
      List<PollView> run(Map<String, Object?> m, {String me = 'm-sol'}) => applyFilter(polls, PollFilter(m), now: _t0, key: (p) => voterKey(p, me), me: me);
      expect(run({'q': 'dinner'}).map((p) => p.id), ['p2']);
      expect(run({'status': ['active']}).map((p) => p.id), ['p1']);
      expect(run({'part': 'notVoted'}).length, 2);
      expect(run({'part': 'voted'}, me: 'm-ivy').length, 2);
    });
  });

  group('anonymity', () {
    test('export never names anonymous voters or keeps their reasons', () {
      final p = _poll(anonymous: true, options: [
        PollOption(id: 'x', text: 'Yes', votes: [_v('1', 'm-ivy', text: 'yes||because')]),
      ]);
      final json = jsonEncode(pollExportJson(p, (id) => 'Name of $id'));
      expect(json, isNot(contains('m-ivy')));
      expect(json, isNot(contains('Name of')));
      expect(json, isNot(contains('because')));
      expect(json, contains('anonymous'));
    });

    test('public export names voters', () {
      final json = jsonEncode(pollExportJson(_poll(), (id) => id == 'm-ivy' ? 'Ivy' : id));
      expect(json, contains('Ivy'));
    });

    test('profiles never list anonymous or hashed votes', () {
      final anon = _poll(id: 'a', anonymous: true);
      final hashed = _poll(id: 'h', meta: {'hashVoters': true}, options: [
        PollOption(id: 'x', text: 'A', votes: [_v('1', hashedVoterKey('h', 'm-ivy'))]),
      ]);
      final open = _poll(id: 'o');
      expect(memberPublicVotes([anon, hashed, open], 'm-ivy').map((p) => p.id), ['o']);
    });

    test('hashed voter keys are one-way and per poll', () {
      final a = hashedVoterKey('p1', 'm-ivy');
      expect(isHashedVoter(a), isTrue);
      expect(a, isNot(contains('m-ivy')));
      expect(a, isNot(hashedVoterKey('p2', 'm-ivy')));
    });
  });

  group('calendar', () {
    test('day entries cover opening, closing and review', () {
      final day = DateTime(2026, 3, 9);
      final p = _poll(expires: DateTime(2026, 3, 9, 18), meta: {
        'opensAt': DateTime(2026, 3, 9, 8).toUtc().toIso8601String(),
        'reviewAt': DateTime(2026, 3, 9).toUtc().toIso8601String(),
      });
      final kinds = pollDayEntries([p], day).map((e) => e.kind).toList();
      expect(kinds, [PollDayKind.review, PollDayKind.opens, PollDayKind.closes]);
      expect(pollDayEntries([p], DateTime(2026, 3, 10)), isEmpty);
    });
  });

  group('notifications', () {
    final s = PollSettings(null);

    test('quiet hours move reminders to the end of the window', () {
      expect(outsideQuiet(DateTime(2026, 1, 1, 23, 30), 22, 7), DateTime(2026, 1, 2, 7));
      expect(outsideQuiet(DateTime(2026, 1, 1, 6), 22, 7), DateTime(2026, 1, 1, 7));
      expect(outsideQuiet(DateTime(2026, 1, 1, 12), 22, 7), DateTime(2026, 1, 1, 12));
      expect(outsideQuiet(DateTime(2026, 1, 1, 12), null, null), DateTime(2026, 1, 1, 12));
    });

    test('closing soon only for eligible members who have not voted', () {
      final now = _t0;
      final p = _poll(expires: now.add(const Duration(hours: 30)));
      final forSol = planPollReminders([p], s, 'm-sol', _audience, now);
      expect(forSol.where((r) => r.body.startsWith('Closes')).length, 1);
      final forIvy = planPollReminders([p], s, 'm-ivy', _audience, now);
      expect(forIvy.where((r) => r.body.startsWith('Closes')), isEmpty);
      expect(forIvy.where((r) => r.body == 'Poll closed').length, 1);
    });

    test('muted members get nothing', () {
      final muted = PollSettings(_rec('s', PollKind.settings, f: {'mutedMembers': ['m-sol']}));
      final p = _poll(expires: _t0.add(const Duration(hours: 30)));
      expect(planPollReminders([p], muted, 'm-sol', _audience, _t0), isEmpty);
      expect(planPollEvents(polls: [p], comments: const [], s: muted, me: 'm-sol', audience: _audience, since: _t0.subtract(const Duration(days: 1)), now: _t0, delivered: const {}), isEmpty);
    });

    test('events fire once and anonymous comments stay anonymous', () {
      final since = _t0.subtract(const Duration(hours: 1));
      final p = _poll(created: _t0.subtract(const Duration(minutes: 10)), meta: {'creator': 'm-ivy'});
      final comments = [
        _rec('c1', PollKind.comment, parent: 'p1', title: 'Hi @[m-sol]', member: null, at: _t0.subtract(const Duration(minutes: 5)), f: {'anon': true, 'mentions': ['m-sol']}),
        _rec('c0', PollKind.comment, parent: 'p1', title: 'Mine', member: 'm-sol', at: _t0.subtract(const Duration(minutes: 9))),
        _rec('c2', PollKind.comment, parent: 'p1', title: 'Agreed', member: 'm-oak', at: _t0.subtract(const Duration(minutes: 4)), f: {'replyTo': 'c0'}),
      ];
      List<PollEvent> run(Set<String> delivered) => planPollEvents(
        polls: [p],
        comments: comments,
        s: s,
        me: 'm-sol',
        audience: _audience,
        since: since,
        now: _t0,
        delivered: delivered,
        names: const {'m-oak': 'Oak', 'm-sol': 'Sol'},
      );
      final first = run(const {});
      expect(first.map((e) => e.key).toSet(), {'new:p1', 'mention:c1', 'reply:c2'});
      final mention = first.firstWhere((e) => e.key == 'mention:c1');
      expect(mention.title, startsWith('Someone'));
      expect(mention.body, 'Hi @Sol');
      expect(first.firstWhere((e) => e.key == 'reply:c2').title, startsWith('Oak'));
      expect(run(first.map((e) => e.key).toSet()), isEmpty);
    });

    test('nothing from before the baseline is news', () {
      final p = _poll(created: _t0.subtract(const Duration(days: 3)));
      expect(planPollEvents(polls: [p], comments: const [], s: s, me: 'm-sol', audience: _audience, since: _t0.subtract(const Duration(days: 1)), now: _t0, delivered: const {}), isEmpty);
    });

    test('results notice for voters once a poll finishes', () {
      final p = _poll(expires: _t0.subtract(const Duration(minutes: 30)));
      final ev = planPollEvents(polls: [p], comments: const [], s: s, me: 'm-ivy', audience: _audience, since: _t0.subtract(const Duration(hours: 1)), now: _t0, delivered: const {});
      expect(ev.map((e) => e.key), ['results:p1:1']);
    });
  });

  group('recurrence', () {
    test('weekly polls repeat a week later', () {
      expect(nextOccurrence('weekly', DateTime(2026, 1, 5, 9)), DateTime(2026, 1, 12, 9));
      expect(nextOccurrence(null, DateTime(2026, 3, 2)), isNull);
    });
  });
}
