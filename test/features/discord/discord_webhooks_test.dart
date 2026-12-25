import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:prism_plurality/domain/models/fronting_session.dart';
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/discord/discord_presence.dart' show DiscordShow;
import 'package:prism_plurality/features/discord/discord_webhooks.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';

const hookUrl = 'https://discord.com/api/webhooks/123456789012345678/abcdefghijklmnopqrstuvwxyz_ABCDEF-123';

class MemSecrets implements DiscordHookSecrets {
  final map = <String, String>{};
  @override
  Future<void> delete(String hookId) async => map.remove(hookId);
  @override
  Future<String?> read(String hookId) async => map[hookId];
  @override
  Future<void> write(String hookId, String url) async => map[hookId] = url;
}

Member m(String id, String name, {String emoji = '❔', String? avatar, String? color, String? pronouns}) => Member(
  id: id,
  name: name,
  emoji: emoji,
  pronouns: pronouns,
  pkAvatarCachedUrl: avatar,
  customColorEnabled: color != null,
  customColorHex: color,
  createdAt: DateTime(2026),
);

Map<String, Object?> embed(Map<String, Object?> msg) => ((msg['embeds'] as List).first as Map).cast<String, Object?>();

void main() {
  final ivy = m('a', 'Ivy', emoji: '🌿', avatar: 'https://example.com/ivy.png', color: '#33AA66', pronouns: 'she/her');
  final sol = m('b', 'S*l_');
  final since = DateTime.utc(2026, 12, 25, 9);
  final t = since.millisecondsSinceEpoch ~/ 1000;

  test('recognises webhook links only', () {
    expect(isDiscordWebhookUrl(hookUrl), isTrue);
    expect(isDiscordWebhookUrl('https://discordapp.com/api/v10/webhooks/123456789012345678/abcdefghijklmnopqrstuvwxyz?thread_id=5'), isTrue);
    expect(isDiscordWebhookUrl('http://discord.com/api/webhooks/123456789012345678/abcdefghijklmnopqrstuvwxyz'), isFalse);
    expect(isDiscordWebhookUrl('https://evil.example/api/webhooks/123456789012345678/abcdefghijklmnopqrstuvwxyz'), isFalse);
    expect(isDiscordWebhookUrl('https://discord.gg/abc'), isFalse);
  });

  group('message', () {
    test('names, pronouns, colour, picture, live time and no pings', () {
      final msg = discordWebhookMessage(hook: const DiscordHook(id: 'h', text: 'the Starlight system'), fronting: [ivy, sol], since: since)!;
      final e = embed(msg);
      expect(msg['username'], 'Prism');
      expect(msg['allowed_mentions'], {'parse': <String>[]});
      expect(e['title'], 'Fronting now');
      expect(e['description'], '🌿 **Ivy** (she/her)\n**S\\*l\\_**\nSince <t:$t:t> · <t:$t:R>');
      expect(e['color'], 0x33AA66);
      expect(e['thumbnail'], {'url': 'https://example.com/ivy.png'});
      expect(e['footer'], {'text': 'the Starlight system'});
    });

    test('hidden headmates, count, own text and nobody', () {
      const hide = DiscordHook(id: 'h', hidden: {'a'});
      expect(embed(discordWebhookMessage(hook: hide, fronting: [ivy, sol])!)['description'], '**S\\*l\\_**\n+1 more');
      final only = embed(discordWebhookMessage(hook: hide, fronting: [ivy])!);
      expect(only['description'], "Someone's fronting");
      expect(only.containsKey('thumbnail'), isFalse);
      expect(only['color'], 0x5865F2, reason: 'a hidden headmate\'s colour doesn\'t give them away');
      expect(embed(discordWebhookMessage(hook: const DiscordHook(id: 'h', show: DiscordShow.count), fronting: [ivy, sol])!)['description'], '2 fronting');
      expect(embed(discordWebhookMessage(hook: const DiscordHook(id: 'h', show: DiscordShow.text, text: 'Here'), fronting: [ivy])!)['description'], 'Here');
      expect(embed(discordWebhookMessage(hook: const DiscordHook(id: 'h'), fronting: const [])!)['title'], 'Nobody logged');
      expect(discordWebhookMessage(hook: const DiscordHook(id: 'h', postNobody: false), fronting: const []), isNull);
      expect(embed(discordWebhookMessage(hook: const DiscordHook(id: 'h'), fronting: [sol], spanish: true)!)['title'], 'Al frente ahora');
    });

    test('settings survive a round trip', () {
      final h = DiscordHook(id: 'h', name: '#front', mode: DiscordHookMode.post, hidden: const {'x'}, messageId: '9', lastSent: DateTime(2026, 1, 2));
      final back = DiscordHook.fromJson(jsonDecode(jsonEncode(h.toJson())))!;
      expect(back.name, '#front');
      expect(back.mode, DiscordHookMode.post);
      expect(back.hidden, {'x'});
      expect(back.messageId, '9');
      expect(back.lastSent, DateTime(2026, 1, 2));
    });
  });

  group('sender', () {
    test('posts and waits for the id, edits after, reposts a deleted message', () async {
      final calls = <String>[];
      var deleted = false;
      final s = DiscordWebhookSender(
        allowNetwork: true,
        client: MockClient((r) async {
          calls.add('${r.method} ${r.url}');
          if (r.method == 'POST') return http.Response('{"id": "777"}', 200);
          if (deleted) return http.Response('{"code": 10008, "message": "Unknown Message"}', 404);
          return http.Response('{"id": "777"}', 200);
        }),
      );
      expect(await s.send(hookUrl, {'content': 'x'}), '777');
      expect(calls.last, 'POST $hookUrl?wait=true');
      expect(await s.send(hookUrl, {'content': 'x'}, messageId: '777'), '777');
      expect(calls.last, 'PATCH $hookUrl/messages/777');
      deleted = true;
      expect(await s.send(hookUrl, {'content': 'x'}, messageId: '777'), '777');
      expect(calls.sublist(calls.length - 2), ['PATCH $hookUrl/messages/777', 'POST $hookUrl?wait=true']);
    });

    test('keeps a thread id, waits out a short rate limit, reports a deleted webhook', () async {
      var n = 0;
      final s = DiscordWebhookSender(
        allowNetwork: true,
        client: MockClient((r) async {
          n++;
          expect(r.url.queryParameters['thread_id'], '42');
          if (n == 1) return http.Response('{"retry_after": 0.05}', 429);
          return http.Response('{"id": "1"}', 200);
        }),
      );
      expect(await s.send('$hookUrl?thread_id=42', {}), '1');
      expect(n, 2);
      final gone = DiscordWebhookSender(allowNetwork: true, client: MockClient((r) async => http.Response('{"code": 10015}', 404)));
      await expectLater(gone.send(hookUrl, {}), throwsA(isA<DiscordWebhookException>().having((e) => e.code, 'code', 'gone')));
      await expectLater(DiscordWebhookSender().send(hookUrl, {}), throwsA(isA<DiscordWebhookException>().having((e) => e.code, 'code', 'offline')));
    });
  });

  test('runner: posts once, edits on a switch, skips repeats, keeps the link secret', () async {
    SharedPreferences.setMockInitialValues({});
    final requests = <http.Request>[];
    final sessions = StreamController<List<FrontingSession>>.broadcast();
    final secrets = MemSecrets();
    final c = ProviderContainer(overrides: [
      discordHookSecretsProvider.overrideWithValue(secrets),
      discordWebhookSenderProvider.overrideWithValue(DiscordWebhookSender(
        allowNetwork: true,
        client: MockClient((r) async {
          requests.add(r);
          return http.Response('{"id": "555"}', 200);
        }),
      )),
      allMembersProvider.overrideWith((ref) => Stream.value([ivy, sol])),
      activeSessionsProvider.overrideWith((ref) => sessions.stream),
    ]);
    addTearDown(c.dispose);
    c.listen(activeSessionsProvider, (_, _) {});
    c.listen(allMembersProvider, (_, _) {});
    c.listen(discordHooksProvider, (_, _) {});
    await Future<void>.delayed(const Duration(milliseconds: 50));
    sessions.add([FrontingSession(id: 's1', memberId: 'a', startTime: since)]);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    await c.read(discordHooksProvider.notifier).put(const DiscordHook(id: 'h1', name: '#front'), url: hookUrl);
    final runner = c.read(discordHookRunnerProvider);
    expect(await runner.send('h1'), isNull);
    expect(requests.single.method, 'POST');
    expect(embed(jsonDecode(requests.single.body) as Map<String, Object?>)['description'], startsWith('🌿 **Ivy**'));
    expect(c.read(discordHooksProvider).single.messageId, '555');

    expect(await runner.send('h1'), isNull);
    expect(requests, hasLength(1), reason: 'nothing changed');

    sessions.add([FrontingSession(id: 's2', memberId: 'b', startTime: since.add(const Duration(hours: 1)))]);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await runner.send('h1');
    expect(requests.last.method, 'PATCH');
    expect(requests.last.url.path, endsWith('/messages/555'));

    final saved = (await SharedPreferences.getInstance()).getString(DiscordHooksNotifier.key)!;
    expect(saved, isNot(contains('abcdefghijklmnop')), reason: 'the link stays in secure storage');
    expect(secrets.map['h1'], hookUrl);

    await c.read(discordHooksProvider.notifier).remove('h1');
    expect(secrets.map, isEmpty);
    await sessions.close();
  });
}
