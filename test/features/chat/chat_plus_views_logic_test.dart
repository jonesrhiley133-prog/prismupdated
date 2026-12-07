import 'package:flutter_test/flutter_test.dart';
import 'package:prism_plurality/domain/models/conversation.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_plus_data.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_plus_views.dart';
import 'package:prism_plurality/features/chat/utils/markdown_utils.dart';
import 'package:prism_plurality/features/media_hub/emoji_data.dart';
import 'package:prism_plurality/features/media_hub/views/emoji_widgets.dart';

final _t = DateTime(2026, 3, 1, 12);
const _id = '11111111-1111-4111-8111-111111111111';

Conversation _conv(
  String id, {
  String? title,
  List<String> people = const [],
}) => Conversation(
  id: id,
  createdAt: _t,
  lastActivityAt: _t,
  title: title,
  participantIds: people,
);

ConversationExtras _extras(
  String conv, {
  bool pinned = false,
  bool fav = false,
}) => ConversationExtras(
  TrackerRecord(
    id: 'x$conv',
    kind: ChatPlusKind.conv,
    title: '',
    isPinned: pinned,
    createdAt: _t,
    modifiedAt: _t,
  ).withFields({'conv': conv, 'fav': fav}),
);

CustomEmoji _emoji(String code) => CustomEmoji(
  TrackerRecord(
    id: _id,
    kind: EmojiKind.emoji,
    title: code,
    createdAt: _t,
    modifiedAt: _t,
  ).withFields({'code': code, 'img': 'm1', 'scope': 'system'}),
);

void main() {
  group('conversation list order', () {
    test('pinned first, then favorites, otherwise unchanged', () {
      final list = [_conv('a'), _conv('b'), _conv('c'), _conv('d')];
      final out = orderConversations(list, {
        'c': _extras('c', pinned: true),
        'd': _extras('d', fav: true),
      });
      expect(out.map((c) => c.id), ['c', 'd', 'a', 'b']);
    });

    test('labels fall back to participant names', () {
      final names = {'p1': 'Rowan', 'p2': 'Sky'};
      expect(
        conversationLabel(_conv('a', title: 'Planning'), names),
        'Planning',
      );
      expect(
        conversationLabel(_conv('b', people: const ['p1', 'p2']), names),
        'Rowan, Sky',
      );
      expect(conversationLabel(_conv('c'), names, es: true), 'Conversación');
    });
  });

  group('shortcode typing', () {
    test('detects the partial code before the cursor', () {
      expect(currentShortcodeQuery('hi :sta', 7), 'sta');
      expect(currentShortcodeQuery('time 10:30', 10), isNull);
      expect(currentShortcodeQuery(':a', 2), isNull);
    });

    test('applying a suggestion inserts the token and moves the cursor', () {
      final r = applyShortcode('hi :sta there', 7, '<:star:$_id>');
      expect(r.text, 'hi <:star:$_id>  there');
      expect(r.cursor, 'hi <:star:$_id> '.length);
    });

    test('typed codes convert only for known emojis', () {
      final out = convertShortcodes('yay :star: and :nope:', [_emoji('star')]);
      expect(out, 'yay <:star:$_id> and :nope:');
    });
  });

  test('previews show custom emoji as :code:', () {
    expect(stripMarkdownMarkers('**hi** <:star:$_id>'), contains(':star:'));
    expect(stripMarkdownMarkers('<sticker:wave:$_id>'), contains(':wave:'));
  });
}
