import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';

/// Discord servers shown on Home, from each server's public widget (Server
/// Settings › Widget › Enable Server Widget). Saved like other Prism data,
/// so every device shows them.
const discordServerKind = 'discord.server';

final _inviteRe = RegExp(
  r'^(?:https?://)?(?:www\.|ptb\.|canary\.)?(?:discord\.gg|discord(?:app)?\.com/invite)/([A-Za-z0-9-]{2,40})/?(?:[?#].*)?$',
  caseSensitive: false,
);

/// The invite code in a discord.gg / discord.com/invite link, or null.
String? discordInviteCode(String url) => _inviteRe.firstMatch(url.trim())?.group(1);

/// A server id (snowflake), or null.
String? discordGuildId(String s) {
  final t = s.trim();
  return RegExp(r'^\d{15,22}$').hasMatch(t) ? t : null;
}

@immutable
class DiscordInvite {
  const DiscordInvite({
    required this.code,
    required this.guildId,
    required this.name,
    this.iconUrl,
    this.description,
    this.members,
    this.online,
    this.channel,
  });

  final String code;
  final String guildId;
  final String name;
  final String? iconUrl;
  final String? description;
  final int? members;
  final int? online;
  final String? channel;

  static DiscordInvite? fromJson(Map<String, Object?> j) {
    final g = j['guild'];
    if (g is! Map || g['id'] is! String || j['code'] is! String) return null;
    final icon = g['icon'];
    final ch = j['channel'];
    return DiscordInvite(
      code: j['code'] as String,
      guildId: g['id'] as String,
      name: g['name']?.toString() ?? 'Discord',
      iconUrl: icon is String ? 'https://cdn.discordapp.com/icons/${g['id']}/$icon.png?size=128' : null,
      description: g['description'] is String ? g['description'] as String : null,
      members: j['approximate_member_count'] is int ? j['approximate_member_count'] as int : null,
      online: j['approximate_presence_count'] is int ? j['approximate_presence_count'] as int : null,
      channel: ch is Map && ch['name'] is String ? ch['name'] as String : null,
    );
  }
}

@immutable
class DiscordWidgetMember {
  const DiscordWidgetMember({required this.name, this.avatarUrl, this.status = 'online', this.activity, this.channelId});
  final String name;
  final String? avatarUrl;

  /// online, idle or dnd.
  final String status;

  /// What they're playing, if anything.
  final String? activity;

  /// The voice channel they're in.
  final String? channelId;
}

@immutable
class DiscordWidget {
  const DiscordWidget({
    required this.id,
    required this.name,
    this.invite,
    this.online = 0,
    this.members = const [],
    this.channels = const [],
  });

  final String id;
  final String name;

  /// The widget's join link (when the server set an invite channel).
  final String? invite;
  final int online;
  final List<DiscordWidgetMember> members;

  /// Voice channels: (id, name).
  final List<(String, String)> channels;

  /// Voice channels with people in them, busiest first.
  List<(String, int)> get busyVoice {
    final counts = <String, int>{};
    for (final m in members) {
      if (m.channelId != null) counts[m.channelId!] = (counts[m.channelId!] ?? 0) + 1;
    }
    final names = {for (final c in channels) c.$1: c.$2};
    return [
      for (final e in counts.entries) if (names[e.key] != null) (names[e.key]!, e.value),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
  }

  static DiscordWidget? fromJson(Map<String, Object?> j) {
    if (j['id'] is! String) return null;
    return DiscordWidget(
      id: j['id'] as String,
      name: j['name']?.toString() ?? 'Discord',
      invite: j['instant_invite'] is String ? j['instant_invite'] as String : null,
      online: j['presence_count'] is int ? j['presence_count'] as int : 0,
      members: [
        for (final m in (j['members'] as List?) ?? const [])
          if (m is Map && m['username'] is String)
            DiscordWidgetMember(
              name: m['username'] as String,
              avatarUrl: m['avatar_url'] is String ? m['avatar_url'] as String : null,
              status: m['status'] is String ? m['status'] as String : 'online',
              activity: m['game'] is Map ? (m['game'] as Map)['name']?.toString() : null,
              channelId: m['channel_id'] is String ? m['channel_id'] as String : null,
            ),
      ],
      channels: [
        for (final c in (j['channels'] as List?) ?? const [])
          if (c is Map && c['id'] is String && c['name'] is String) (c['id'] as String, c['name'] as String),
      ],
    );
  }
}

class DiscordApiException implements Exception {
  const DiscordApiException(this.code);

  /// widget_disabled, not_found, rate_limited, offline, error.
  final String code;
  @override
  String toString() => 'DiscordApiException($code)';
}

/// Discord's public, no-login endpoints.
class DiscordApi {
  DiscordApi({http.Client? client, bool? allowNetwork})
    : _client = client ?? http.Client(),
      allowNetwork = allowNetwork ?? !(!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST'));

  final http.Client _client;

  /// Off in tests, so nothing reaches the internet.
  final bool allowNetwork;

  static const _base = 'https://discord.com/api/v10';

  Future<Map<String, Object?>> _get(String url) async {
    if (!allowNetwork) throw const DiscordApiException('offline');
    http.Response r;
    try {
      r = await _client.get(Uri.parse(url), headers: {'Accept': 'application/json', 'User-Agent': 'Prism'}).timeout(const Duration(seconds: 12));
    } catch (_) {
      throw const DiscordApiException('offline');
    }
    Object? j;
    try {
      j = jsonDecode(r.body);
    } catch (_) {}
    if (r.statusCode == 200 && j is Map) return j.cast<String, Object?>();
    final code = j is Map ? j['code'] : null;
    if (code == 50004) throw const DiscordApiException('widget_disabled');
    if (r.statusCode == 404 || code == 10004 || code == 10006) throw const DiscordApiException('not_found');
    if (r.statusCode == 429) throw const DiscordApiException('rate_limited');
    if (r.statusCode == 403) throw const DiscordApiException('widget_disabled');
    throw const DiscordApiException('error');
  }

  Future<DiscordInvite> invite(String code) async {
    final j = await _get('$_base/invites/${Uri.encodeComponent(code)}?with_counts=true');
    return DiscordInvite.fromJson(j) ?? (throw const DiscordApiException('not_found'));
  }

  Future<DiscordWidget> widget(String guildId) async {
    final j = await _get('$_base/guilds/$guildId/widget.json');
    return DiscordWidget.fromJson(j) ?? (throw const DiscordApiException('error'));
  }
}

final discordApiProvider = Provider<DiscordApi>((ref) => DiscordApi());

/// A server's live widget; refreshes every two minutes while shown.
final discordWidgetProvider = FutureProvider.autoDispose.family<DiscordWidget, String>((ref, guildId) {
  final t = Timer(const Duration(minutes: 2), ref.invalidateSelf);
  ref.onDispose(t.cancel);
  return ref.watch(discordApiProvider).widget(guildId);
});

/// An invite's server and member counts (cached for the session).
final discordInviteProvider = FutureProvider.family<DiscordInvite, String>(
  (ref, code) => ref.watch(discordApiProvider).invite(code),
);

@immutable
class DiscordServer {
  const DiscordServer(this.record);
  final TrackerRecord record;

  String get id => record.id;
  String get guildId => record.str('guild') ?? '';
  String get name => record.title.isNotEmpty ? record.title : 'Discord';
  String? get invite => record.str('invite');
  String? get iconUrl => record.str('icon');
  int get order => record.integer('order') ?? 0;
}

final discordServersProvider = Provider<List<DiscordServer>>((ref) {
  final recs = ref.watch(trackerKindProvider(discordServerKind)).value ?? const <TrackerRecord>[];
  return [for (final r in recs) DiscordServer(r)]
    ..sort((a, b) => a.order != b.order ? a.order.compareTo(b.order) : a.record.createdAt.compareTo(b.record.createdAt));
});

/// What adding [input] (an invite link or a server id) finds out.
@immutable
class DiscordServerLookup {
  const DiscordServerLookup({required this.guildId, required this.name, this.invite, this.iconUrl, this.widgetOn = true});
  final String guildId;
  final String name;
  final String? invite;
  final String? iconUrl;

  /// False when the server hasn't turned its widget on yet (it's saved
  /// anyway and shows how to turn it on).
  final bool widgetOn;
}

/// Looks [input] up. Throws [DiscordApiException] when it can't be found.
Future<DiscordServerLookup> lookUpDiscordServer(DiscordApi api, String input) async {
  final code = discordInviteCode(input) ?? (discordGuildId(input) == null && RegExp(r'^[A-Za-z0-9-]{2,40}$').hasMatch(input.trim()) ? input.trim() : null);
  DiscordInvite? inv;
  var guildId = discordGuildId(input);
  if (guildId == null) {
    if (code == null) throw const DiscordApiException('not_found');
    inv = await api.invite(code);
    guildId = inv.guildId;
  }
  try {
    final w = await api.widget(guildId);
    return DiscordServerLookup(guildId: guildId, name: w.name, invite: inv?.code ?? discordInviteCode(w.invite ?? ''), iconUrl: inv?.iconUrl);
  } on DiscordApiException catch (e) {
    if (e.code != 'widget_disabled' || inv == null) {
      if (e.code == 'widget_disabled') {
        return DiscordServerLookup(guildId: guildId, name: 'Discord', widgetOn: false);
      }
      rethrow;
    }
    return DiscordServerLookup(guildId: guildId, name: inv.name, invite: inv.code, iconUrl: inv.iconUrl, widgetOn: false);
  }
}

Future<void> saveDiscordServer(WidgetRef ref, DiscordServerLookup s) async {
  final existing = ref.read(discordServersProvider).where((x) => x.guildId == s.guildId).firstOrNull;
  final n = ref.read(trackerNotifierProvider.notifier);
  final fields = {
    'guild': s.guildId,
    if (s.invite != null) 'invite': s.invite,
    if (s.iconUrl != null) 'icon': s.iconUrl,
  };
  if (existing != null) {
    await n.save(existing.record.copyWith(title: s.name).withFields(fields));
  } else {
    await n.create(
      kind: discordServerKind,
      title: s.name,
      fields: {...fields, 'order': ref.read(discordServersProvider).length},
    );
  }
}
