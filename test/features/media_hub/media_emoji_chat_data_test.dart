import 'package:flutter_test/flutter_test.dart';
import 'package:prism_plurality/domain/models/chat_message.dart';
import 'package:prism_plurality/domain/models/conversation.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_plus_data.dart';
import 'package:prism_plurality/features/media_hub/emoji_data.dart';
import 'package:prism_plurality/features/media_hub/media_data.dart';

final _t = DateTime(2026, 3, 1);

TrackerRecord _rec(
  String id,
  String kind,
  Map<String, Object?> f, {
  String title = '',
  List<String> tags = const [],
  bool pinned = false,
  String? parent,
}) => TrackerRecord(
  id: id,
  kind: kind,
  title: title,
  tags: tags,
  isPinned: pinned,
  parentId: parent,
  createdAt: _t,
  modifiedAt: _t,
).withFields(f);

MediaEntry _entry(
  String src, {
  MediaSource source = MediaSource.image,
  MediaClass cls = MediaClass.image,
  int size = 1000,
  DateTime? added,
  TrackerRecord? meta,
  String? hash,
}) => MediaEntry(
  src: src,
  source: source,
  detected: cls,
  addedAt: added ?? _t,
  sizeBytes: size,
  meta: meta,
  hash: hash,
);

const _id1 = '11111111-1111-4111-8111-111111111111';
const _id2 = '22222222-2222-4222-8222-222222222222';

void main() {
  group('media classification', () {
    test('detects types from mime and name', () {
      expect(
        detectMediaClass(source: MediaSource.image, mime: 'image/gif'),
        MediaClass.gif,
      );
      expect(
        detectMediaClass(source: MediaSource.file, name: 'Screenshot_2026.png'),
        MediaClass.screenshot,
      );
      expect(
        detectMediaClass(source: MediaSource.file, name: 'notes.pdf'),
        MediaClass.document,
      );
      expect(
        detectMediaClass(
          source: MediaSource.file,
          name: 'song.mp3',
          mime: 'audio/mpeg',
        ),
        MediaClass.music,
      );
      expect(detectMediaClass(source: MediaSource.avatar), MediaClass.avatar);
      expect(
        detectMediaClass(source: MediaSource.file, name: 'x.svg'),
        MediaClass.svg,
      );
    });

    test('manual classification overrides detection', () {
      final e = _entry(
        'a',
        meta: _rec('m', MediaHubKind.item, {'src': 'a', 'class': 'artwork'}),
      );
      expect(e.cls, MediaClass.artwork);
    });
  });

  group('smart albums', () {
    final now = DateTime(2026, 3, 10);
    final recent = _entry('r', added: DateTime(2026, 3, 8));
    final old = _entry('o', added: DateTime(2026, 1, 1), size: 9 << 20);
    test('AND and OR combinations', () {
      const rules = [
        SmartRule(SmartField.addedWithin, '7'),
        SmartRule(SmartField.largerThan, '5'),
      ];
      expect(
        evaluateRules(rules, recent, matchAll: true, used: {}, now: now),
        isFalse,
      );
      expect(
        evaluateRules(rules, recent, matchAll: false, used: {}, now: now),
        isTrue,
      );
      expect(
        evaluateRules(rules, old, matchAll: false, used: {}, now: now),
        isTrue,
      );
    });
    test('unused and negation', () {
      const unused = SmartRule(SmartField.unused);
      expect(unused.test(recent, used: {'r'}, now: now), isFalse);
      expect(unused.test(old, used: {'r'}, now: now), isTrue);
      const notUnused = SmartRule(SmartField.unused, '', true);
      expect(notUnused.test(recent, used: {'r'}, now: now), isTrue);
    });
    test('rules round-trip through JSON', () {
      const r = SmartRule(SmartField.tag, 'cozy', true);
      final back = SmartRule.fromJson(r.toJson())!;
      expect(back.field, SmartField.tag);
      expect(back.value, 'cozy');
      expect(back.negate, isTrue);
    });
  });

  test('usage index finds ids and file references in record data', () {
    final idx = buildUsageIndex([
      [
        'rec-a',
        'scrap.page',
        'Page',
        '{"img":"$_id1","bg":"video:abc.mp4"}',
        null,
        null,
      ],
      ['rec-b', 'member.profile', '', '{"banner":"$_id1"}', 'mem', null],
    ]);
    expect(idx[_id1]!.map((u) => u[0]), ['rec-a', 'rec-b']);
    expect(idx['video:abc.mp4']!.single[0], 'rec-a');
  });

  test('duplicates group by content hash', () {
    final groups = findDuplicates([
      _entry('a', hash: 'h1'),
      _entry('b', hash: 'h1'),
      _entry('c', hash: 'h2'),
    ]);
    expect(groups.single.map((e) => e.src), ['a', 'b']);
  });

  test('storage groups add measured sizes', () {
    final s = storageByGroup([
      _entry('a', size: 100),
      _entry('b', size: 50, source: MediaSource.video, cls: MediaClass.video),
      _entry('c', size: 7, source: MediaSource.chat),
    ]);
    expect(s[MediaGroup.images], 100);
    expect(s[MediaGroup.videos], 50);
    expect(s[MediaGroup.chat], 7);
  });

  group('custom emoji', () {
    final star = CustomEmoji(
      _rec(
        _id1,
        EmojiKind.emoji,
        {'code': 'prism_star', 'img': 'm1', 'scope': 'system'},
        title: 'Prism star',
        tags: ['sparkle'],
      ),
    );
    final mine = CustomEmoji(
      _rec(_id2, EmojiKind.emoji, {
        'code': 'bonnie_happy',
        'img': 'm2',
        'scope': 'alter',
        'owners': ['bonnie'],
      }),
    );

    test('shortcodes are validated and conflicts detected by scope', () {
      expect(validateShortcode('Bad Code', []), isNotNull);
      expect(validateShortcode('ok_code', [star]), isNull);
      expect(validateShortcode('prism_star', [star]), isNotNull);
      // Another alter may reuse a personal shortcode.
      expect(
        validateShortcode(
          'bonnie_happy',
          [mine],
          scope: EmojiScope.alter,
          owners: ['sam'],
        ),
        isNull,
      );
      expect(
        validateShortcode(
          'bonnie_happy',
          [mine],
          scope: EmojiScope.alter,
          owners: ['bonnie'],
        ),
        isNotNull,
      );
      expect(validateShortcode('prism_star', [star], exceptId: _id1), isNull);
    });

    test('tokens use stable ids and fall back to the shortcode', () {
      expect(star.token, '<:prism_star:$_id1>');
      expect(isCustomEmojiOnly('${star.token} ${mine.token}'), isTrue);
      expect(isCustomEmojiOnly('hi ${star.token}'), isFalse);
      expect(plainCustomEmoji('hi ${star.token}'), 'hi :prism_star:');
      expect(
        convertShortcodes('so :prism_star: yes :nope:', [star]),
        'so ${star.token} yes :nope:',
      );
    });

    test('stickers are detected and search covers tags', () {
      expect(stickerOf('<sticker:sleepy_cat:$_id2>')?.id, _id2);
      expect(stickerOf('hi <sticker:sleepy_cat:$_id2>'), isNull);
      expect(star.matches('sparkle'), isTrue);
      expect(star.matches(':prism'), isTrue);
      expect(mine.availableTo(memberId: 'sam'), isFalse);
      expect(mine.availableTo(memberId: 'bonnie'), isTrue);
    });

    test('shortcode suggestions are always valid', () {
      expect(shortcodeRe.hasMatch(suggestShortcode('Side Eye!!')), isTrue);
      expect(suggestShortcode('Side Eye!!'), 'side_eye');
      expect(shortcodeRe.hasMatch(suggestShortcode('✨')), isTrue);
    });
  });

  group('chat search and export', () {
    final m1 = ChatMessage(
      id: 'm1',
      content: 'Plans for https://example.com @[$_id1]',
      timestamp: DateTime(2026, 3, 2, 10),
      authorId: 'a',
      conversationId: 'c',
    );
    final m2 = ChatMessage(
      id: 'm2',
      content: 'edited later',
      timestamp: DateTime(2026, 3, 5),
      authorId: 'b',
      conversationId: 'c',
      editedAt: DateTime(2026, 3, 6),
    );

    test('filters combine', () {
      const f = ChatSearchFilter(text: 'plans', hasLink: true);
      expect(messageMatches(m1, f), isTrue);
      expect(messageMatches(m2, f), isFalse);
      expect(messageMatches(m2, const ChatSearchFilter(edited: true)), isTrue);
      expect(
        messageMatches(m1, const ChatSearchFilter(mentionsOf: _id1)),
        isTrue,
      );
      expect(
        messageMatches(m1, ChatSearchFilter(from: DateTime(2026, 3, 3))),
        isFalse,
      );
      final extras = MessageExtras(
        _rec('x', ChatPlusKind.msg, {'msg': 'm2', 'pinned': true}),
      );
      expect(
        messageMatches(
          m2,
          const ChatSearchFilter(pinned: true),
          extras: extras,
        ),
        isTrue,
      );
      expect(messageMatches(m1, const ChatSearchFilter(pinned: true)), isFalse);
    });

    test('exports in every format', () {
      final c = Conversation(
        id: 'c',
        createdAt: _t,
        lastActivityAt: _t,
        title: 'Planning',
        participantIds: const ['a', 'b'],
      );
      final names = {'a': 'Robin', 'b': 'Sky', _id1: 'Robin'};
      for (final f in ChatExportFormat.values) {
        final out = exportConversation(c, [m1, m2], names, f);
        expect(out, contains('Planning'));
        expect(out, contains('Sky'));
      }
      final json = exportConversation(c, [m1], names, ChatExportFormat.json);
      expect(parseConversationArchive(json).single['id'], 'm1');
      expect(
        exportConversation(c, [m1], names, ChatExportFormat.text),
        contains('@Robin'),
      );
      expect(
        exportConversation(
          c,
          [m1.copyWith(content: '<b>x</b>')],
          names,
          ChatExportFormat.html,
        ),
        contains('&lt;b&gt;'),
      );
    });

    test('looks merge and presets keep the default empty', () {
      expect(const ChatLook({}).isDefault, isTrue);
      final merged = const ChatLook({
        'radius': 4,
        'border': 1,
      }).merge(const ChatLook({'radius': 20}));
      expect(merged.bubbleRadius, 20);
      expect(merged.borderWidth, 1);
      expect(chatLookPresets.first.$4, isEmpty);
    });
  });
}
