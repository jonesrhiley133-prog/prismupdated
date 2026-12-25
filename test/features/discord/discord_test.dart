import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/discord/bridge/discord_connection_manager.dart';
import 'package:prism_plurality/features/discord/bridge/presence_core.dart';
import 'package:prism_plurality/features/discord/bridge/presence_sync_manager.dart';
import 'package:prism_plurality/features/discord/discord_ipc.dart';
import 'package:prism_plurality/features/discord/discord_presence.dart';
import 'package:prism_plurality/features/discord/discord_servers.dart';

/// A stand-in for the Discord desktop app on a Unix socket.
class FakeDiscord {
  FakeDiscord._(this.server, this.path);
  final ServerSocket server;
  final String path;
  final frames = <(int, Map<String, Object?>)>[];
  final _got = StreamController<(int, Map<String, Object?>)>.broadcast();
  bool reject = false;

  static Future<FakeDiscord> start(Directory dir) async {
    final path = '${dir.path}/discord-ipc-0';
    final s = await ServerSocket.bind(InternetAddress(path, type: InternetAddressType.unix), 0);
    final f = FakeDiscord._(s, path);
    s.listen(f._serve);
    return f;
  }

  void _serve(Socket c) {
    var buf = <int>[];
    c.listen((data) {
      buf.addAll(data);
      while (buf.length >= 8) {
        final h = ByteData.sublistView(Uint8List.fromList(buf.sublist(0, 8)));
        final op = h.getInt32(0, Endian.little);
        final len = h.getInt32(4, Endian.little);
        if (buf.length < 8 + len) break;
        final msg = (jsonDecode(utf8.decode(buf.sublist(8, 8 + len))) as Map).cast<String, Object?>();
        buf = buf.sublist(8 + len);
        frames.add((op, msg));
        _got.add((op, msg));
        if (op == DiscordIpc.opHandshake) {
          if (reject) {
            c.add(DiscordIpc.encode(DiscordIpc.opClose, {'code': 4000, 'message': 'Invalid Client ID'}));
          } else {
            // Split across two writes, like a real socket can.
            final f = DiscordIpc.encode(DiscordIpc.opFrame, {
              'cmd': 'DISPATCH',
              'evt': 'READY',
              'data': {'user': {'username': 'starlight', 'global_name': 'Starlight'}},
            });
            c.add(f.sublist(0, 5));
            c.add(f.sublist(5));
          }
        } else if (op == DiscordIpc.opFrame) {
          c.add(DiscordIpc.encode(DiscordIpc.opFrame, {'cmd': msg['cmd'], 'evt': null, 'nonce': msg['nonce'], 'data': {}}));
        }
      }
    });
  }

  Future<(int, Map<String, Object?>)> next(bool Function((int, Map<String, Object?>)) test) =>
      _got.stream.firstWhere(test).timeout(const Duration(seconds: 5));

  Future<void> stop() => server.close();
}

Member m(String id, String name, {String emoji = '❔', String? avatar}) =>
    Member(id: id, name: name, emoji: emoji, pkAvatarCachedUrl: avatar, createdAt: DateTime(2026));

void main() {
  group('Rich Presence text', () {
    final ivy = m('a', 'Ivy', emoji: '🌿', avatar: 'https://example.com/ivy.png');
    final sol = m('b', 'Sol');
    final since = DateTime(2026, 12, 24, 9);

    Map<String, Object?>? discordActivity({required DiscordPresenceSettings settings, required List<Member> fronting, DateTime? since, bool spanish = false}) {
      final s = settings.copyWith(enabled: true);
      final v = PresencePrivacyManager.apply(FrontingSnapshot.from(fronting, since: since), s, locked: false);
      return PresenceTemplateManager.render(v, s, spanish: spanish)?.toIpcJson();
    }

    test('names who is fronting, with emoji, picture and timer', () {
      final a = discordActivity(
        settings: const DiscordPresenceSettings(enabled: true, text: '🌈 the Starlight system'),
        fronting: [ivy, sol],
        since: since,
      )!;
      expect(a['details'], 'Fronting: 🌿 Ivy, Sol');
      expect(a['state'], '🌈 the Starlight system');
      expect((a['timestamps'] as Map)['start'], since.millisecondsSinceEpoch);
      expect((a['assets'] as Map)['large_image'], 'https://example.com/ivy.png');
    });

    test('hidden headmates are left out or counted as someone', () {
      const s = DiscordPresenceSettings(hidden: {'a'});
      expect(discordActivity(settings: s, fronting: [ivy, sol])!['details'], 'Fronting: Sol +1');
      final only = discordActivity(settings: s, fronting: [ivy])!;
      expect(only['details'], "Someone's fronting");
      expect(only.containsKey('assets'), isFalse, reason: 'a hidden headmate\'s picture never shows');
    });

    test('count, own text, nobody, button and Spanish', () {
      expect(discordActivity(settings: const DiscordPresenceSettings(template: 'count'), fronting: [ivy, sol])!['details'], '2 fronting');
      final t = discordActivity(settings: DiscordPresenceSettings.fromJson({'show': 'text', 'text': 'Here'}), fronting: [ivy])!;
      expect(t['details'], 'Here', reason: 'the old "only my text" setting carries over');
      expect(t.containsKey('state'), isFalse);
      expect(discordActivity(settings: const DiscordPresenceSettings(), fronting: const []), isNull);
      expect(discordActivity(settings: const DiscordPresenceSettings(showNobody: true), fronting: const [])!['details'], 'Nobody logged');
      final b = discordActivity(
        settings: const DiscordPresenceSettings(buttonLabel: 'Our system', buttonUrl: 'https://example.com/us'),
        fronting: [sol],
      )!;
      expect(b['buttons'], [{'label': 'Our system', 'url': 'https://example.com/us'}]);
      expect(discordActivity(settings: const DiscordPresenceSettings(buttonLabel: 'x', buttonUrl: 'javascript:1'), fronting: [sol])!.containsKey('buttons'), isFalse);
      expect(discordActivity(settings: const DiscordPresenceSettings(), fronting: [sol], spanish: true)!['details'], 'Al frente: Sol');
    });

    test('settings survive a round trip and app ids are checked', () {
      const s = DiscordPresenceSettings(enabled: true, appId: '123456789012345678', show: DiscordShow.count, hidden: {'x'}, timer: false);
      final back = DiscordPresenceSettings.fromJson(jsonDecode(jsonEncode(s.toJson())));
      expect(back.enabled, isTrue);
      expect(back.appId, '123456789012345678');
      expect(back.show, DiscordShow.count);
      expect(back.hidden, {'x'});
      expect(back.timer, isFalse);
      expect(DiscordPresenceSettings.validAppId('12345'), isFalse);
      expect(DiscordPresenceSettings.validAppId(' 123456789012345678 '), isTrue);
    });

    test('socket paths cover Flatpak and Snap Discord', () {
      final p = DiscordIpc.defaultSocketPaths({'XDG_RUNTIME_DIR': '/run/user/1000/'});
      expect(p, contains('/run/user/1000/discord-ipc-0'));
      expect(p, contains('/run/user/1000/app/com.discordapp.Discord/discord-ipc-0'));
      expect(p, contains('/run/user/1000/snap.discord/discord-ipc-0'));
      expect(p.first, '/run/user/1000/discord-ipc-0');
    });
  });

  group('talking to Discord', () {
    late Directory dir;
    late FakeDiscord discord;
    setUp(() async {
      dir = Directory.systemTemp.createTempSync('dipc');
      discord = await FakeDiscord.start(dir);
    });
    tearDown(() async {
      await discord.stop();
      dir.deleteSync(recursive: true);
    });

    test('handshakes, sets and clears the activity', () async {
      final ipc = DiscordIpc(clientId: '123456789012345678', socketPaths: ['${dir.path}/missing', discord.path]);
      await ipc.connect();
      expect(ipc.connected, isTrue);
      expect(ipc.username, 'Starlight');
      expect(discord.frames.first.$1, DiscordIpc.opHandshake);
      expect(discord.frames.first.$2, {'v': 1, 'client_id': '123456789012345678'});
      await ipc.setActivity({'details': 'Fronting: Ivy'});
      final set = discord.frames.last.$2;
      expect(set['cmd'], 'SET_ACTIVITY');
      expect(((set['args'] as Map)['activity'] as Map)['details'], 'Fronting: Ivy');
      expect((set['args'] as Map)['pid'], pid);
      await ipc.setActivity(null);
      expect((discord.frames.last.$2['args'] as Map)['activity'], isNull);
      await ipc.close();
      expect(ipc.connected, isFalse);
    });

    test('a refused application id is reported', () async {
      discord.reject = true;
      final ipc = DiscordIpc(clientId: '1', socketPaths: [discord.path]);
      await expectLater(ipc.connect(), throwsA(isA<DiscordIpcException>().having((e) => e.code, 'code', 'rejected').having((e) => e.detail, 'detail', 'Invalid Client ID')));
    });

    test('no Discord running is reported', () async {
      final ipc = DiscordIpc(clientId: '1', socketPaths: ['${dir.path}/nope']);
      await expectLater(ipc.connect(), throwsA(isA<DiscordIpcException>().having((e) => e.code, 'code', 'not_running')));
    });

    test('the sync manager sends only changes, and clears when turned off', () async {
      final transport = DesktopIpcTransport(connect: (id) => DiscordIpc(clientId: id, socketPaths: [discord.path]));
      final c = PresenceSyncManager(transport, debounce: Duration.zero, minGap: Duration.zero);
      const ivy = PresenceActivity(details: 'Fronting: Ivy');
      c.update('123456789012345678', ivy);
      await discord.next((f) => f.$2['cmd'] == 'SET_ACTIVITY');
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(c.status.value.phase, SyncPhase.synced);
      expect(c.status.value.everPublished, isTrue);
      expect(transport.username, 'Starlight');
      final count = discord.frames.length;
      c.update('123456789012345678', const PresenceActivity(details: 'Fronting: Ivy'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(discord.frames.length, count, reason: 'nothing changed, nothing sent');
      c.update('123456789012345678', null);
      final cleared = await discord.next((f) => f.$2['cmd'] == 'SET_ACTIVITY' && (f.$2['args'] as Map)['activity'] == null);
      expect(cleared, isNotNull);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(c.status.value.phase, SyncPhase.idle);
      await c.dispose();
    });

    test('no Discord: waits and backs off instead of pretending', () async {
      final transport = DesktopIpcTransport(connect: (id) => DiscordIpc(clientId: id, socketPaths: ['${dir.path}/nope']));
      final c = PresenceSyncManager(transport, debounce: Duration.zero, minGap: Duration.zero);
      c.update('123456789012345678', const PresenceActivity(details: 'Fronting: Ivy'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(c.status.value.phase, SyncPhase.waiting);
      expect(c.status.value.error, 'not_running');
      expect(c.status.value.everPublished, isFalse);
      expect(c.backoffFor(1), const Duration(seconds: 2));
      expect(c.backoffFor(3), const Duration(seconds: 8));
      expect(c.backoffFor(20), const Duration(minutes: 5));
      await c.dispose();
    });
  });

  group('server widgets', () {
    test('reads invite links and server ids', () {
      expect(discordInviteCode('https://discord.gg/abcDEF'), 'abcDEF');
      expect(discordInviteCode('discord.com/invite/plural-hub?event=1'), 'plural-hub');
      expect(discordInviteCode('https://discordapp.com/invite/xyz/'), 'xyz');
      expect(discordInviteCode('https://discord.com/channels/1/2'), isNull);
      expect(discordInviteCode('https://example.com/discord.gg/x'), isNull);
      expect(discordGuildId(' 123456789012345678 '), '123456789012345678');
      expect(discordGuildId('abc'), isNull);
    });

    final widgetJson = {
      'id': '123456789012345678',
      'name': 'Cozy Plural Corner',
      'instant_invite': 'https://discord.com/invite/cozy',
      'presence_count': 42,
      'channels': [
        {'id': 'v1', 'name': 'Hangout', 'position': 0},
        {'id': 'v2', 'name': 'Study', 'position': 1},
      ],
      'members': [
        {'id': '0', 'username': 'Rowan', 'status': 'online', 'avatar_url': 'https://cdn/x.png', 'channel_id': 'v1'},
        {'id': '1', 'username': 'Mika', 'status': 'idle', 'game': {'name': 'Stardew Valley'}, 'channel_id': 'v1'},
        {'id': '2', 'username': 'Jo', 'status': 'dnd', 'channel_id': 'v2'},
      ],
    };

    test('parses a widget, busiest voice channel first', () {
      final w = DiscordWidget.fromJson(widgetJson)!;
      expect(w.name, 'Cozy Plural Corner');
      expect(w.online, 42);
      expect(w.members[1].activity, 'Stardew Valley');
      expect(w.busyVoice, [('Hangout', 2), ('Study', 1)]);
    });

    DiscordApi api(Map<String, (int, Object)> routes) => DiscordApi(
      allowNetwork: true,
      client: MockClient((req) async {
        for (final e in routes.entries) {
          if (req.url.path.contains(e.key)) return http.Response(jsonEncode(e.value.$2), e.value.$1);
        }
        return http.Response('{"code": 10004}', 404);
      }),
    );

    test('adding by invite finds the server and its widget', () async {
      final a = api({
        '/invites/cozy': (200, {
          'code': 'cozy',
          'guild': {'id': '123456789012345678', 'name': 'Cozy Plural Corner', 'icon': 'abc'},
          'approximate_member_count': 300,
          'approximate_presence_count': 42,
        }),
        '/widget.json': (200, widgetJson),
      });
      final s = await lookUpDiscordServer(a, 'https://discord.gg/cozy');
      expect(s.guildId, '123456789012345678');
      expect(s.invite, 'cozy');
      expect(s.iconUrl, 'https://cdn.discordapp.com/icons/123456789012345678/abc.png?size=128');
      expect(s.widgetOn, isTrue);
    });

    test('a server with its widget off is still added, and says so', () async {
      final a = api({
        '/invites/cozy': (200, {
          'code': 'cozy',
          'guild': {'id': '123456789012345678', 'name': 'Cozy Plural Corner'},
        }),
        '/widget.json': (403, {'code': 50004, 'message': 'Widget Disabled'}),
      });
      final s = await lookUpDiscordServer(a, 'discord.gg/cozy');
      expect(s.widgetOn, isFalse);
      expect(s.name, 'Cozy Plural Corner');
      await expectLater(lookUpDiscordServer(api({}), 'discord.gg/gone'), throwsA(isA<DiscordApiException>()));
    });

    test('nothing reaches the internet in tests', () async {
      await expectLater(DiscordApi().widget('1'), throwsA(isA<DiscordApiException>().having((e) => e.code, 'code', 'offline')));
    });
  });
}
