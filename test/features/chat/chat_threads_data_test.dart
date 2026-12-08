import 'package:flutter_test/flutter_test.dart';
import 'package:prism_plurality/domain/models/chat_message.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_plus_data.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_reminders.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_threads_data.dart';

ChatMessage _m(String id, int min, {String? reply, bool system = false}) =>
    ChatMessage(
      id: id,
      content: id,
      timestamp: DateTime(2026, 1, 1, 10, min),
      conversationId: 'c',
      replyToId: reply,
      isSystemMessage: system,
    );

MessageExtras _x(Map<String, Object?> f) => MessageExtras(
  TrackerRecord(
    id: 'r${f.hashCode}',
    kind: ChatPlusKind.msg,
    title: '',
    createdAt: DateTime(2026),
    modifiedAt: DateTime(2026),
  ).withFields({'msg': 'm', 'conv': 'c', ...f}),
);

void main() {
  group('ThreadIndex', () {
    test('nested replies belong to the first message', () {
      final t = ThreadIndex.build([
        _m('c', 3, reply: 'b'),
        _m('b', 2, reply: 'a'),
        _m('a', 1),
        _m('d', 4),
      ]);
      expect(t.count('a'), 2);
      expect(t.rootFor('c'), 'a');
      expect([for (final m in t.replies['a']!) m.id], ['b', 'c']);
      expect(t.count('d'), 0);
    });

    test('a reply to an unloaded message uses it as the root', () {
      final t = ThreadIndex.build([_m('x', 1, reply: 'old')]);
      expect(t.rootFor('x'), 'old');
      expect(t.count('old'), 1);
    });

    test('cycles and system messages are ignored safely', () {
      final t = ThreadIndex.build([
        _m('a', 1, reply: 'b'),
        _m('b', 2, reply: 'a'),
        _m('s', 3, reply: 'a', system: true),
      ]);
      expect(
        t.replies.values.expand((l) => l).map((m) => m.id),
        isNot(contains('s')),
      );
    });
  });

  group('acknowledgments', () {
    test('reads only explicit acknowledgments', () {
      expect(acksOf(null), isEmpty);
      final x = _x({
        'acks': {'m1': '2026-01-01T10:00:00.000', 'bad': 'nope'},
        'ackReq': true,
      });
      expect(acksOf(x).keys, ['m1']);
      expect(ackRequested(x), isTrue);
    });
  });

  group('reminders', () {
    final now = DateTime(2026, 1, 1, 12);
    test('plans future, unfinished reminders without message text', () {
      final plan = planMessageReminders([
        _x({'remindAt': '2026-01-01T13:00:00.000', 'remindNote': 'Call back'}),
        _x({'remindAt': '2026-01-01T14:00:00.000'}),
        _x({'remindAt': '2026-01-01T11:00:00.000'}),
        _x({'remindAt': '2026-01-01T15:00:00.000', 'remindDone': true}),
      ], now);
      expect(plan.length, 2);
      expect(plan.every((p) => p.title.contains('reminder')), isTrue);
      expect(plan.first.body, 'Call back');
      expect(plan.last.body, 'You asked to be reminded about a message.');
    });
  });
}
