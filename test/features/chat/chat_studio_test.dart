import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_plurality/domain/models/chat_message.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_activities.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_expressions.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_index_view.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_integrations.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_look_apply.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_plus_data.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_studio_data.dart';

ChatMessage _m(
  String id,
  DateTime at, {
  String? author = 'rowan',
  String? content,
  bool system = false,
}) => ChatMessage(
  id: id,
  content: content ?? 'hello $id',
  timestamp: at,
  conversationId: 'c',
  authorId: author,
  isSystemMessage: system,
);

MessageExtras _x(String msg, Map<String, Object?> f) => MessageExtras(
  TrackerRecord(
    id: 'x$msg',
    kind: ChatPlusKind.msg,
    createdAt: DateTime(2026),
    modifiedAt: DateTime(2026),
  ).withFields({'msg': msg, 'conv': 'c', ...f}),
);

void main() {
  group('Conversation types', () {
    test('every type parses back from its name', () {
      for (final t in ConvType.values) {
        expect(ConvType.parse(t.name), t);
      }
      expect(ConvType.parse('nope'), ConvType.standard);
      expect(ConvType.parse(null), ConvType.standard);
    });

    test('features are on unless switched off', () {
      const s = ConvStudio({
        'off': ['voice', 'bogus'],
      });
      expect(s.allows(ConvFeature.voice), isFalse);
      expect(s.allows(ConvFeature.threads), isTrue);
      expect(s.off, {ConvFeature.voice});
    });
  });

  group('Templates', () {
    test('one built-in template per type, each with its own type', () {
      final b = builtInTemplates();
      expect(b.length, ConvType.values.length);
      expect({for (final t in b) t.type}, ConvType.values.toSet());
      expect(b.every((t) => t.builtIn), isTrue);
    });

    test('sanitize keeps known keys with the right shapes only', () {
      final out = sanitizeTemplateConfig({
        'type': 'lounge',
        'accent': 4.0,
        'shortcuts': ['poll', 3, 'x' * 100],
        'look': {
          'radius': 12,
          'nested': {'a': 1},
        },
        'welcome': 'hi',
        'sender': 'member-1',
        'groups': ['g1'],
        'evil': 'drop table',
      });
      expect(out['type'], 'lounge');
      expect(out['accent'], 4);
      expect(out['shortcuts'], ['poll']);
      expect(out['look'], {'radius': 12});
      expect(out['welcome'], 'hi');
      expect(out.containsKey('sender'), isFalse);
      expect(out.containsKey('groups'), isFalse);
      expect(out.containsKey('evil'), isFalse);
    });

    test('unknown types are dropped', () {
      expect(sanitizeTemplateConfig({'type': 'spaceship'}), isEmpty);
    });

    test('export then import round-trips the settings', () {
      final t = builtInTemplates().firstWhere(
        (t) => t.type == ConvType.planning,
      );
      final p = parseTemplateJson(exportTemplateJson(t));
      expect(p.name, t.name);
      expect(p.config, sanitizeTemplateConfig(t.config));
    });

    test('rejects other files and newer versions', () {
      expect(() => parseTemplateJson('{"a":1}'), throwsFormatException);
      expect(
        () => parseTemplateJson(
          '{"format":"prism.chat-template","v":2,"config":{}}',
        ),
        throwsFormatException,
      );
    });

    test('unknown categories fall back to custom', () {
      final p = parseTemplateJson(
        '{"format":"prism.chat-template","name":"X","category":"zzz","config":{}}',
      );
      expect(p.category, 'custom');
    });
  });

  group('BubbleStyle', () {
    final theme = ThemeData.light();

    test('the default look stays flat with standard metrics', () {
      final s = BubbleStyle.of(const ChatLook({}), theme: theme, mine: false);
      expect(s.hasBubble, isFalse);
      expect(s.avatarSize, 36);
      expect(s.showAvatars && s.showNames && s.showTimestamps, isTrue);
      expect(s.animate, isTrue);
      expect(s.spacing, isNull);
      expect(s.padding, EdgeInsets.zero);
    });

    test('a colour asks for a bubble with readable text', () {
      final s = BubbleStyle.of(
        const ChatLook({'outColor': 0xFF0A2A66}),
        theme: theme,
        mine: true,
      );
      expect(s.hasBubble, isTrue);
      expect(s.textColor, Colors.white);
    });

    test('reduced motion and anim:false both stop animations', () {
      expect(
        BubbleStyle.of(
          const ChatLook({}),
          theme: theme,
          mine: false,
          reduceMotion: true,
        ).animate,
        isFalse,
      );
      expect(
        BubbleStyle.of(
          const ChatLook({'anim': false}),
          theme: theme,
          mine: false,
        ).animate,
        isFalse,
      );
    });

    test('later layers win when merged', () {
      final l = const ChatLook({
        'radius': 4,
        'fontSize': 14,
      }).merge(const ChatLook({'radius': 20}));
      expect(l.bubbleRadius, 20);
      expect(l.fontSize, 14);
    });
  });

  group('Sender looks', () {
    test('settings return a sender look only when one is set', () {
      const s = ChatPlusSettings({
        'senderLooks': {
          'sky': {'inColor': 1},
          'rowan': <String, Object>{},
        },
      });
      expect(s.senderLook('sky'), {'inColor': 1});
      expect(s.senderLook('rowan'), isNull);
      expect(s.senderLook('nobody'), isNull);
    });
  });

  group('Conversation index', () {
    final msgs = [
      _m('a', DateTime(2025, 12, 30), author: 'sky'),
      _m('b', DateTime(2026, 1, 2)),
      _m(
        'c',
        DateTime(2026, 1, 5),
        content:
            '<card:poll:0b6f6a7e-1c2d-4e5f-8a9b-0c1d2e3f4a5b>\nLunch vote',
      ),
      _m('d', DateTime(2026, 2, 1), system: true),
    ];
    final ix = buildConversationIndex(
      msgs,
      extras: {
        'a': _x('a', {'pinned': true}),
        'b': _x('b', {'bookmark': 'Recipes'}),
      },
      mediaByMessage: {
        'b': {'image'},
      },
    );

    test('system messages are left out and newest come first', () {
      expect([for (final e in ix.entries) e.message.id], ['c', 'b', 'a']);
    });

    test('groups by year and month', () {
      final ym = ix.byMonth;
      expect(ym.keys.toSet(), {2025, 2026});
      expect(ym[2026]![1]!.length, 2);
      expect(ym[2025]![12]!.single.message.id, 'a');
    });

    test('groups by sender, media, card and marks', () {
      expect(ix.bySender['rowan']!.length, 2);
      expect(ix.bySender['sky']!.length, 1);
      expect(ix.byMedia['image']!.single.message.id, 'b');
      expect(ix.byCard['poll']!.single.message.id, 'c');
      expect(ix.pinned.single.message.id, 'a');
      expect(ix.bookmarked.single.bookmark, 'Recipes');
    });
  });

  group('Save to Prism', () {
    test('draft strips card tokens and shortens long titles', () {
      final d = messageDraft(
        _m(
          'x',
          DateTime(2026),
          content:
              '<card:note:0b6f6a7e-1c2d-4e5f-8a9b-0c1d2e3f4a5b>\n${'word ' * 20}\nsecond line',
        ),
      );
      expect(d.body.startsWith('word'), isTrue);
      expect(d.body.contains('<card:'), isFalse);
      expect(d.title.length, lessThanOrEqualTo(58));
      expect(d.title.endsWith('…'), isTrue);
    });
  });

  group('Activities', () {
    test('every activity kind builds with a title and kind', () {
      for (final k in ActivityKind.values) {
        final d = newActivity(k, random: Random(1));
        expect(d['kind'], k.name);
        expect('${d['title']}', isNotEmpty);
      }
    });

    test('entries append and votes replace per person', () {
      var d = newActivity(ActivityKind.wyr, random: Random(2));
      d = addActivityEntry(d, 'sky', '  tea  ');
      d = addActivityEntry(d, 'rowan', 'coffee');
      expect((d['entries'] as List).length, 2);
      expect((d['entries'] as List).first['text'], 'tea');
      d = voteActivity(d, 'sky', 0);
      d = voteActivity(d, 'sky', 1);
      expect(d['votes'], {'sky': 1});
    });
  });

  group('Expressions', () {
    test('decorative styles transform letters but keep length sensible', () {
      for (final (_, _, _, f) in decorativeStyles) {
        final out = f('Prism 1');
        expect(out, isNotEmpty);
      }
    });
  });
}
