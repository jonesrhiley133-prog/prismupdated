import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:prism_plurality/core/services/secure_storage.dart';
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/discord/discord_presence.dart' show DiscordShow, currentFronters;
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';

/// Posts who's fronting to Discord channels through channel webhooks
/// (Edit Channel › Integrations › Webhooks). Works from every device: it's
/// an ordinary web request, no Discord app needed.
///
/// Webhook links are kept in this device's secure storage and never synced:
/// anyone with one can post in that channel.

abstract final class DiscordHookMode {
  /// One message that's edited on every switch (a live status board).
  static const edit = 'edit';

  /// A new message for every switch (a switch log).
  static const post = 'post';
}

final _hookRe = RegExp(
  r'^https://(?:(?:ptb|canary)\.)?discord(?:app)?\.com/api/(?:v\d+/)?webhooks/(\d{15,22})/([A-Za-z0-9_-]{20,200})/?(?:\?.*)?$',
);

/// Whether [url] is a Discord channel webhook link.
bool isDiscordWebhookUrl(String url) => _hookRe.hasMatch(url.trim());

@immutable
class DiscordHook {
  const DiscordHook({
    required this.id,
    this.name = '',
    this.enabled = true,
    this.mode = DiscordHookMode.edit,
    this.show = DiscordShow.names,
    this.hidden = const {},
    this.text = '',
    this.username = '',
    this.avatars = true,
    this.postNobody = true,
    this.messageId,
    this.lastKey,
    this.lastSent,
    this.lastError,
  });

  final String id;

  /// What the system calls it, e.g. "#front-status".
  final String name;
  final bool enabled;
  final String mode;
  final String show;
  final Set<String> hidden;

  /// Footer line, e.g. "🌈 the Starlight system".
  final String text;

  /// The name the posts appear under (blank: "Prism").
  final String username;
  final bool avatars;

  /// Post (or show) "Nobody logged" when everyone stops fronting.
  final bool postNobody;

  /// The status message being edited ([DiscordHookMode.edit]).
  final String? messageId;

  /// What was last sent, so nothing is posted twice.
  final String? lastKey;
  final DateTime? lastSent;
  final String? lastError;

  DiscordHook copyWith({
    String? name,
    bool? enabled,
    String? mode,
    String? show,
    Set<String>? hidden,
    String? text,
    String? username,
    bool? avatars,
    bool? postNobody,
    String? Function()? messageId,
    String? Function()? lastKey,
    DateTime? Function()? lastSent,
    String? Function()? lastError,
  }) => DiscordHook(
    id: id,
    name: name ?? this.name,
    enabled: enabled ?? this.enabled,
    mode: mode ?? this.mode,
    show: show ?? this.show,
    hidden: hidden ?? this.hidden,
    text: text ?? this.text,
    username: username ?? this.username,
    avatars: avatars ?? this.avatars,
    postNobody: postNobody ?? this.postNobody,
    messageId: messageId != null ? messageId() : this.messageId,
    lastKey: lastKey != null ? lastKey() : this.lastKey,
    lastSent: lastSent != null ? lastSent() : this.lastSent,
    lastError: lastError != null ? lastError() : this.lastError,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'enabled': enabled,
    'mode': mode,
    'show': show,
    'hidden': hidden.toList(),
    'text': text,
    'username': username,
    'avatars': avatars,
    'postNobody': postNobody,
    'messageId': messageId,
    'lastKey': lastKey,
    'lastSent': lastSent?.millisecondsSinceEpoch,
    'lastError': lastError,
  };

  static DiscordHook? fromJson(Object? j) {
    if (j is! Map || j['id'] is! String) return null;
    String s(String k) => j[k] is String ? j[k] as String : '';
    bool b(String k, bool d) => j[k] is bool ? j[k] as bool : d;
    String? o(String k) => j[k] is String ? j[k] as String : null;
    return DiscordHook(
      id: j['id'] as String,
      name: s('name'),
      enabled: b('enabled', true),
      mode: j['mode'] == DiscordHookMode.post ? DiscordHookMode.post : DiscordHookMode.edit,
      show: const [DiscordShow.names, DiscordShow.count, DiscordShow.text].contains(j['show']) ? j['show'] as String : DiscordShow.names,
      hidden: {for (final x in (j['hidden'] as List?) ?? const []) if (x is String) x},
      text: s('text'),
      username: s('username'),
      avatars: b('avatars', true),
      postNobody: b('postNobody', true),
      messageId: o('messageId'),
      lastKey: o('lastKey'),
      lastSent: j['lastSent'] is int ? DateTime.fromMillisecondsSinceEpoch(j['lastSent'] as int) : null,
      lastError: o('lastError'),
    );
  }
}

String _escape(String s) => s.replaceAllMapped(RegExp(r'([*_~`|>\\])'), (m) => '\\${m[1]}');

String _cut(String s, int max) => s.length <= max ? s : '${s.substring(0, max - 1)}…';

bool _web(String? s) {
  final u = s == null ? null : Uri.tryParse(s.trim());
  return u != null && u.scheme == 'https' && u.host.isNotEmpty;
}

int? _memberColor(Member m) {
  if (!m.customColorEnabled) return null;
  final hex = (m.customColorHex ?? '').replaceFirst('#', '');
  final v = int.tryParse(hex.length == 8 ? hex.substring(2) : hex, radix: 16);
  return hex.length == 6 || hex.length == 8 ? v : null;
}

/// The message for [fronting] (most recent switch first), or null when
/// nothing should be sent.
Map<String, Object?>? discordWebhookMessage({
  required DiscordHook hook,
  required List<Member> fronting,
  DateTime? since,
  bool spanish = false,
}) {
  String es(String en, String sp) => spanish ? sp : en;
  if (fronting.isEmpty && !hook.postNobody) return null;
  final shown = [for (final m in fronting) if (!hook.hidden.contains(m.id)) m];
  final unnamed = fronting.length - shown.length;

  String label(Member m) {
    final name = (m.displayName?.trim().isNotEmpty ?? false) ? m.displayName!.trim() : m.name;
    final e = m.emoji.trim();
    final pro = (m.pronouns ?? '').trim();
    return '${e.isNotEmpty && e != '❔' ? '$e ' : ''}**${_escape(name)}**${pro.isEmpty ? '' : ' (${_escape(pro)})'}';
  }

  final lines = <String>[];
  String title;
  if (fronting.isEmpty) {
    title = es('Nobody logged', 'Nadie registrado');
  } else {
    title = es('Fronting now', 'Al frente ahora');
    switch (hook.show) {
      case DiscordShow.count:
        lines.add(es('${fronting.length} fronting', '${fronting.length} al frente'));
      case DiscordShow.text:
        lines.add(hook.text.trim().isEmpty ? es('Someone\'s here', 'Alguien está aquí') : _escape(hook.text.trim()));
      default:
        if (shown.isEmpty) {
          lines.add(es('Someone\'s fronting', 'Alguien está al frente'));
        } else {
          lines.addAll(shown.map(label));
          if (unnamed > 0) lines.add(es('+$unnamed more', '+$unnamed más'));
        }
    }
  }
  if (since != null) {
    final t = since.millisecondsSinceEpoch ~/ 1000;
    // Discord shows these in each reader's own time zone, and "2 hours ago"
    // keeps counting by itself.
    lines.add('${es('Since', 'Desde')} <t:$t:t> · <t:$t:R>');
  }

  final named = hook.show == DiscordShow.names && shown.isNotEmpty;
  final avatar = named && hook.avatars ? shown.first.pkAvatarCachedUrl : null;
  final color = (named ? _memberColor(shown.first) : null) ?? (fronting.isEmpty ? 0x80848E : 0x5865F2);
  final footer = hook.show == DiscordShow.text ? '' : hook.text.trim();

  return {
    'username': _cut(hook.username.trim().isEmpty ? 'Prism' : hook.username.trim(), 80),
    // Never pings anyone, whatever the names contain.
    'allowed_mentions': {'parse': <String>[]},
    'embeds': [
      {
        'title': title,
        'description': _cut(lines.join('\n'), 4000),
        'color': color,
        if (_web(avatar)) 'thumbnail': {'url': avatar!.trim()},
        if (footer.isNotEmpty) 'footer': {'text': _cut(footer, 2048)},
      },
    ],
  };
}

class DiscordWebhookException implements Exception {
  const DiscordWebhookException(this.code, [this.retryAfter]);

  /// gone (deleted webhook), rate_limited, offline, rejected, error.
  final String code;
  final Duration? retryAfter;
  @override
  String toString() => 'DiscordWebhookException($code)';
}

/// Sends webhook messages. Edits [messageId] when given (falls back to a
/// new message if it was deleted) and returns the message's id.
class DiscordWebhookSender {
  DiscordWebhookSender({http.Client? client, bool? allowNetwork})
    : _client = client ?? http.Client(),
      allowNetwork = allowNetwork ?? !(!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST'));

  final http.Client _client;
  final bool allowNetwork;

  Uri _uri(String url, {String? message, bool wait = false}) {
    final u = Uri.parse(url.trim());
    final path = u.path.replaceFirst(RegExp(r'/$'), '');
    final q = {...u.queryParameters, if (wait) 'wait': 'true'};
    return Uri(
      scheme: u.scheme,
      host: u.host,
      path: message == null ? path : '$path/messages/$message',
      queryParameters: q.isEmpty ? null : q,
    );
  }

  Future<http.Response> _req(String method, Uri uri, Map<String, Object?> body) async {
    if (!allowNetwork) throw const DiscordWebhookException('offline');
    for (var attempt = 0; attempt < 2; attempt++) {
      http.Response r;
      try {
        final req = http.Request(method, uri)
          ..headers['Content-Type'] = 'application/json'
          ..headers['User-Agent'] = 'Prism'
          ..body = jsonEncode(body);
        r = await http.Response.fromStream(await _client.send(req).timeout(const Duration(seconds: 15)));
      } catch (_) {
        throw const DiscordWebhookException('offline');
      }
      if (r.statusCode != 429) return r;
      double wait = 2;
      try {
        wait = ((jsonDecode(r.body) as Map)['retry_after'] as num).toDouble();
      } catch (_) {}
      if (attempt == 1 || wait > 30) {
        throw DiscordWebhookException('rate_limited', Duration(milliseconds: (wait * 1000).ceil()));
      }
      await Future<void>.delayed(Duration(milliseconds: (wait * 1000).ceil() + 100));
    }
    throw const DiscordWebhookException('rate_limited');
  }

  Future<String?> send(String url, Map<String, Object?> message, {String? messageId}) async {
    if (messageId != null) {
      final r = await _req('PATCH', _uri(url, message: messageId), message);
      if (r.statusCode >= 200 && r.statusCode < 300) return messageId;
      // 404 with code 10008 is "Unknown Message": it was deleted, post anew.
      if (r.statusCode != 404 || !r.body.contains('10008')) _fail(r);
    }
    final r = await _req('POST', _uri(url, wait: true), message);
    if (r.statusCode >= 200 && r.statusCode < 300) {
      try {
        return (jsonDecode(r.body) as Map)['id']?.toString();
      } catch (_) {
        return null;
      }
    }
    _fail(r);
  }

  Never _fail(http.Response r) {
    if (r.statusCode == 401 || r.statusCode == 404) throw const DiscordWebhookException('gone');
    if (r.statusCode == 400 || r.statusCode == 403) throw const DiscordWebhookException('rejected');
    throw const DiscordWebhookException('error');
  }
}

/// Where webhook links live. Secure storage in the app; a map in tests.
abstract class DiscordHookSecrets {
  Future<String?> read(String hookId);
  Future<void> write(String hookId, String url);
  Future<void> delete(String hookId);
}

class SecureDiscordHookSecrets implements DiscordHookSecrets {
  static String _key(String id) => 'discord_webhook_url_$id';

  @override
  Future<String?> read(String hookId) async => (await safeSecureRead(_key(hookId))).value;

  @override
  Future<void> write(String hookId, String url) => safeSecureWrite(_key(hookId), url);

  @override
  Future<void> delete(String hookId) async {
    try {
      await runLockedSecureStorageOp(() => secureStorage.delete(key: _key(hookId)));
    } catch (_) {}
  }
}

final discordHookSecretsProvider = Provider<DiscordHookSecrets>((ref) => SecureDiscordHookSecrets());
final discordWebhookSenderProvider = Provider<DiscordWebhookSender>((ref) => DiscordWebhookSender());

/// The webhooks set up on this device.
class DiscordHooksNotifier extends Notifier<List<DiscordHook>> {
  static const key = 'discord_webhooks_v1';
  bool loaded = false;

  @override
  List<DiscordHook> build() {
    _load();
    return const [];
  }

  Future<void> _load() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(key);
      if (raw != null) {
        state = [for (final j in (jsonDecode(raw) as List)) ?DiscordHook.fromJson(j)];
      }
    } catch (_) {}
    loaded = true;
    // Let the sync provider look again now the list is known.
    state = [...state];
  }

  Future<void> _save() async {
    try {
      await (await SharedPreferences.getInstance()).setString(key, jsonEncode([for (final h in state) h.toJson()]));
    } catch (_) {}
  }

  static String newId() {
    final r = Random.secure();
    return List.generate(12, (_) => r.nextInt(36).toRadixString(36)).join();
  }

  /// Adds or replaces [hook]; [url] replaces its link when given.
  Future<void> put(DiscordHook hook, {String? url}) async {
    if (url != null) await ref.read(discordHookSecretsProvider).write(hook.id, url.trim());
    final i = state.indexWhere((h) => h.id == hook.id);
    state = i < 0 ? [...state, hook] : ([...state]..[i] = hook);
    await _save();
  }

  Future<void> patch(String id, DiscordHook Function(DiscordHook h) change) async {
    final i = state.indexWhere((h) => h.id == id);
    if (i < 0) return;
    state = [...state]..[i] = change(state[i]);
    await _save();
  }

  Future<void> remove(String id) async {
    await ref.read(discordHookSecretsProvider).delete(id);
    state = [for (final h in state) if (h.id != id) h];
    await _save();
  }
}

final discordHooksProvider = NotifierProvider<DiscordHooksNotifier, List<DiscordHook>>(DiscordHooksNotifier.new);

/// What [hook] would send for the current fronters (null: nothing to send).
Map<String, Object?>? discordHookMessageFor(DiscordHook hook, Iterable<dynamic>? active, List<Member>? members) {
  if (active == null || members == null) return null;
  final (fronting, since) = currentFronters([...active], {for (final m in members) m.id: m});
  return discordWebhookMessage(
    hook: hook,
    fronting: fronting,
    since: since,
    spanish: PlatformDispatcher.instance.locale.languageCode == 'es',
  );
}

/// Sends webhook messages. Lives as long as the app, so a send that's
/// under way isn't cut off when the list of webhooks changes.
class DiscordHookRunner {
  DiscordHookRunner(this._ref);

  /// The runner's own provider ref: it watches nothing, so it isn't
  /// rebuilt (and doesn't go stale) while a send is under way.
  final Ref _ref;
  T _read<T>(ProviderListenable<T> p) => _ref.read(p);
  Timer? _timer;
  bool _busy = false;
  bool _again = false;

  Map<String, Object?>? messageFor(DiscordHook hook) =>
      discordHookMessageFor(hook, _read(activeSessionsProvider).value, _read(allMembersProvider).value);

  /// Sends to every enabled webhook whose message changed, after [delay]
  /// (so a quick correction doesn't post twice).
  void schedule([Duration delay = const Duration(seconds: 4)]) {
    _timer?.cancel();
    _timer = Timer(delay, _run);
  }

  Future<void> _run() async {
    if (_busy) {
      _again = true;
      return;
    }
    _busy = true;
    try {
      for (final h in _read(discordHooksProvider)) {
        if (h.enabled && h.lastError != 'gone') await send(h.id);
      }
    } finally {
      _busy = false;
    }
    if (_again) {
      _again = false;
      schedule(const Duration(seconds: 1));
    }
  }

  /// Sends webhook [id]'s current message. [force] sends even when it's
  /// the same as last time (the Test button). Returns an error code, or null.
  Future<String?> send(String id, {bool force = false}) async {
    final hook = _read(discordHooksProvider).where((h) => h.id == id).firstOrNull;
    if (hook == null) return null;
    final msg = messageFor(hook);
    if (msg == null) return force ? 'nothing' : null;
    final key = jsonEncode(msg);
    if (!force && key == hook.lastKey) return null;
    final url = await _read(discordHookSecretsProvider).read(hook.id);
    final n = _read(discordHooksProvider.notifier);
    if (url == null || !isDiscordWebhookUrl(url)) {
      await n.patch(hook.id, (h) => h.copyWith(lastError: () => 'gone'));
      return 'gone';
    }
    try {
      final mid = await _read(discordWebhookSenderProvider).send(
        url,
        msg,
        messageId: hook.mode == DiscordHookMode.edit ? hook.messageId : null,
      );
      await n.patch(hook.id, (h) => h.copyWith(
        messageId: () => hook.mode == DiscordHookMode.edit ? mid : h.messageId,
        lastKey: () => key,
        lastSent: () => DateTime.now(),
        lastError: () => null,
      ));
      return null;
    } on DiscordWebhookException catch (e) {
      await n.patch(hook.id, (h) => h.copyWith(lastError: () => e.code));
      if (e.code == 'rate_limited' || e.code == 'offline') schedule(e.retryAfter ?? const Duration(minutes: 1));
      return e.code;
    }
  }

  void dispose() => _timer?.cancel();
}

final discordHookRunnerProvider = Provider<DiscordHookRunner>((ref) {
  final r = DiscordHookRunner(ref);
  ref.onDispose(r.dispose);
  return r;
});

/// Kept alive from the app root: notices switches and lets the runner send.
final discordWebhookSyncProvider = Provider<void>((ref) {
  final hooks = ref.watch(discordHooksProvider);
  if (!ref.read(discordHooksProvider.notifier).loaded) return;
  if (!hooks.any((h) => h.enabled)) return;
  final active = ref.watch(activeSessionsProvider).value;
  final members = ref.watch(allMembersProvider).value;
  if (active == null || members == null) return;
  final changed = hooks.any((h) {
    if (!h.enabled || h.lastError == 'gone') return false;
    final m = discordHookMessageFor(h, active, members);
    return m != null && jsonEncode(m) != h.lastKey;
  });
  if (changed) ref.read(discordHookRunnerProvider).schedule();
});
