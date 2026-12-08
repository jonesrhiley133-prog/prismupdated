import 'package:flutter_test/flutter_test.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_cards_data.dart';
import 'package:prism_plurality/features/chat/utils/markdown_utils.dart';

const _id = '0b5f1a2c-3d4e-4f60-8a9b-0c1d2e3f4a5b';

void main() {
  group('card content', () {
    test('round-trips and keeps unknown types', () {
      final c = cardContent(CardType.poll, _id, '📊 Lunch?');
      final p = parseCardContent(c)!;
      expect(p.type, 'poll');
      expect(p.id, _id);
      expect(p.fallback, '📊 Lunch?');
      expect(
        parseCardContent('<card:future_kind:$_id>\nhi')!.type,
        'future_kind',
      );
      expect(CardType.parse('future_kind'), isNull);
    });
    test('ordinary text is not a card', () {
      expect(parseCardContent('hello <card:poll:x>'), isNull);
      expect(stripCardToken('hello'), 'hello');
    });
    test('previews show the fallback only', () {
      final c = cardContent(CardType.quote, _id, '💬 Be kind');
      expect(stripCardToken(c), '💬 Be kind');
      expect(stripMarkdownMarkers(c), isNot(contains('<card:')));
    });
  });

  group('poll', () {
    final d = {
      'options': [
        {'id': 'a', 'text': 'A'},
        {'id': 'b', 'text': 'B'},
      ],
    };
    test('single choice replaces the vote', () {
      var x = PollCard.vote(d, 'm1', 'a');
      x = PollCard.vote(x, 'm1', 'b');
      expect(PollCard.tally(x), {'a': 0, 'b': 1});
      expect(PollCard.voters(x), 1);
    });
    test('multi choice adds and toggles', () {
      var x = PollCard.vote({...d, 'multi': true}, 'm1', 'a');
      x = PollCard.vote(x, 'm1', 'b');
      expect(PollCard.tally(x), {'a': 1, 'b': 1});
      x = PollCard.vote(x, 'm1', 'a');
      expect(PollCard.tally(x)['a'], 0);
    });
  });

  group('checklist', () {
    final d = {
      'items': [
        {'id': '1', 'text': 'Parent'},
        {'id': '2', 'text': 'Child', 'depth': 1},
        {'id': '3', 'text': 'Other'},
      ],
    };
    test('toggle records who and history', () {
      final x = ChecklistCard.toggle(d, '3', 'm2');
      final item = ChecklistCard.items(x).last;
      expect(item['done'], true);
      expect(item['doneBy'], 'm2');
      expect(ChecklistCard.progress(x), (done: 1, total: 3));
      expect((x['history'] as List).single['by'], 'm2');
    });
    test('moving a parent keeps its children with it', () {
      final x = ChecklistCard.moveBlock(d, 0, up: false);
      expect(
        [for (final i in ChecklistCard.items(x)) i['id']],
        ['3', '1', '2'],
      );
    });
  });

  test('moving up past a parent jumps its whole block', () {
    final d = {
      'items': [
        {'id': '1'},
        {'id': '2', 'depth': 1},
        {'id': '3'},
      ],
    };
    final x = ChecklistCard.moveBlock(d, 2, up: true);
    expect([for (final i in ChecklistCard.items(x)) i['id']], ['3', '1', '2']);
    // A child can't leave its parent by moving.
    expect(ChecklistCard.moveBlock(d, 1, up: true), same(d));
  });

  group('decision', () {
    final d = {
      'choices': [
        {'id': 'x', 'text': 'X'},
        {'id': 'y', 'text': 'Y'},
      ],
    };
    test('votes, points, decide and reopen', () {
      var x = DecisionCard.vote(d, 'm1', 'x');
      x = DecisionCard.addPoint(x, 'x', true, 'Fast');
      expect(DecisionCard.tally(x)['x'], 1);
      expect(DecisionCard.choices(x).first['pros'], ['Fast']);
      x = DecisionCard.decide(x, 'm1', 'x');
      expect(x['final'], 'x');
      expect(x['closed'], true);
      x = DecisionCard.decide(x, 'm1', null);
      expect(x.containsKey('final'), false);
      expect(x['closed'], false);
    });
  });

  test('responses count by key', () {
    var x = ResponsesCard.respond(const {}, 'm1', {'rsvp': 'yes'});
    x = ResponsesCard.respond(x, 'm2', {'rsvp': 'yes'});
    x = ResponsesCard.respond(x, 'm3', {'rsvp': 'no'});
    expect(ResponsesCard.countBy(x, 'rsvp'), {'yes': 2, 'no': 1});
    x = ResponsesCard.clear(x, 'm3');
    expect(ResponsesCard.countBy(x, 'rsvp'), {'yes': 2});
  });
}
