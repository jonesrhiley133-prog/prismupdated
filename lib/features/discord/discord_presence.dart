import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:prism_plurality/domain/models/fronting_session.dart';
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/discord/discord_ipc.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';

/// Rich Presence talks to the Discord desktop app on the same computer, so
/// it only runs in Prism's desktop builds (Linux, macOS).
bool get discordPresenceSupported =>
    !kIsWeb && (Platform.isLinux || Platform.isMacOS);

/// A Discord application id built in with `--dart-define`, used when the
/// system hasn't entered their own. (Not a secret: it's shown publicly on
/// every profile that uses it.)
const discordBuiltInAppId = String.fromEnvironment('PRISM_DISCORD_APP_ID');

abstract final class DiscordShow {
  /// "Fronting: Ivy, Sol".
  static const names = 'names';

  /// "2 fronting".
  static const count = 'count';

  /// Only the system's own text.
  static const text = 'text';
}

/// Rich Presence settings. Kept on this device (it's the computer running
/// Discord that matters).
@immutable
class DiscordPresenceSettings {
  const DiscordPresenceSettings({
    this.enabled = false,
    this.appId = '',
    this.show = DiscordShow.names,
    this.hidden = const {},
    this.text = '',
    this.avatar = true,
    this.timer = true,
    this.emoji = true,
    this.showNobody = false,
    this.buttonLabel = '',
    this.buttonUrl = '',
  });

  final bool enabled;
  final String appId;
  final String show;

  /// Headmates never named on Discord (they're left out, or counted as
  /// "someone" when they're the only one fronting).
  final Set<String> hidden;

  /// The second line, e.g. "🌈 the Starlight system".
  final String text;
  final bool avatar;
  final bool timer;
  final bool emoji;

  /// Say "Nobody logged" instead of clearing the status.
  final bool showNobody;
  final String buttonLabel;
  final String buttonUrl;

  String get effectiveAppId => appId.trim().isNotEmpty ? appId.trim() : discordBuiltInAppId;

  static bool validAppId(String s) => RegExp(r'^\d{15,22}$').hasMatch(s.trim());

  DiscordPresenceSettings copyWith({
    bool? enabled,
    String? appId,
    String? show,
    Set<String>? hidden,
    String? text,
    bool? avatar,
    bool? timer,
    bool? emoji,
    bool? showNobody,
    String? buttonLabel,
    String? buttonUrl,
  }) => DiscordPresenceSettings(
    enabled: enabled ?? this.enabled,
    appId: appId ?? this.appId,
    show: show ?? this.show,
    hidden: hidden ?? this.hidden,
    text: text ?? this.text,
    avatar: avatar ?? this.avatar,
    timer: timer ?? this.timer,
    emoji: emoji ?? this.emoji,
    showNobody: showNobody ?? this.showNobody,
    buttonLabel: buttonLabel ?? this.buttonLabel,
    buttonUrl: buttonUrl ?? this.buttonUrl,
  );

  Map<String, Object?> toJson() => {
    'enabled': enabled,
    'appId': appId,
    'show': show,
    'hidden': hidden.toList(),
    'text': text,
    'avatar': avatar,
    'timer': timer,
    'emoji': emoji,
    'showNobody': showNobody,
    'buttonLabel': buttonLabel,
    'buttonUrl': buttonUrl,
  };

  static DiscordPresenceSettings fromJson(Object? j) {
    if (j is! Map) return const DiscordPresenceSettings();
    String s(String k) => j[k] is String ? j[k] as String : '';
    bool b(String k, bool d) => j[k] is bool ? j[k] as bool : d;
    return DiscordPresenceSettings(
      enabled: b('enabled', false),
      appId: s('appId'),
      show: const [DiscordShow.names, DiscordShow.count, DiscordShow.text].contains(j['show']) ? j['show'] as String : DiscordShow.names,
      hidden: {for (final x in (j['hidden'] as List?) ?? const []) if (x is String) x},
      text: s('text'),
      avatar: b('avatar', true),
      timer: b('timer', true),
      emoji: b('emoji', true),
      showNobody: b('showNobody', false),
      buttonLabel: s('buttonLabel'),
      buttonUrl: s('buttonUrl'),
    );
  }
}

class DiscordPresenceSettingsNotifier extends Notifier<DiscordPresenceSettings> {
  static const key = 'discord_presence_v1';

  @override
  DiscordPresenceSettings build() {
    _load();
    return const DiscordPresenceSettings();
  }

  Future<void> _load() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(key);
      if (raw != null) state = DiscordPresenceSettings.fromJson(jsonDecode(raw));
    } catch (_) {}
  }

  Future<void> update(DiscordPresenceSettings Function(DiscordPresenceSettings s) change) async {
    state = change(state);
    try {
      await (await SharedPreferences.getInstance()).setString(key, jsonEncode(state.toJson()));
    } catch (_) {}
  }
}

final discordPresenceSettingsProvider =
    NotifierProvider<DiscordPresenceSettingsNotifier, DiscordPresenceSettings>(DiscordPresenceSettingsNotifier.new);

String _fit(String s, [int max = 128]) {
  final t = s.trim();
  if (t.length <= max) return t;
  return '${t.substring(0, max - 1)}…';
}

/// Discord wants two characters or more in each line.
String? _line(String? s) {
  if (s == null) return null;
  final t = _fit(s);
  if (t.isEmpty) return null;
  return t.length < 2 ? '$t ' : t;
}

bool _isWebUrl(String s) {
  final u = Uri.tryParse(s.trim());
  return u != null && (u.scheme == 'https' || u.scheme == 'http') && u.host.isNotEmpty;
}

/// What Discord shows for [fronting] (most recent first), or null to clear
/// the status. [since] is the latest switch, for the "elapsed" timer.
Map<String, Object?>? discordActivity({
  required DiscordPresenceSettings settings,
  required List<Member> fronting,
  DateTime? since,
  bool spanish = false,
}) {
  String es(String en, String sp) => spanish ? sp : en;
  final shown = [for (final m in fronting) if (!settings.hidden.contains(m.id)) m];
  final unnamed = fronting.length - shown.length;
  if (fronting.isEmpty && !settings.showNobody) return null;

  String label(Member m) {
    final name = (m.displayName?.trim().isNotEmpty ?? false) ? m.displayName!.trim() : m.name;
    final e = m.emoji.trim();
    return settings.emoji && e.isNotEmpty && e != '❔' ? '$e $name' : name;
  }

  final text = settings.text.trim();
  String details;
  if (fronting.isEmpty) {
    details = es('Nobody logged', 'Nadie registrado');
  } else {
    switch (settings.show) {
      case DiscordShow.count:
        details = es('${fronting.length} fronting', '${fronting.length} al frente');
      case DiscordShow.text:
        details = text.isNotEmpty ? text : es('Fronting', 'Al frente');
      default:
        if (shown.isEmpty) {
          details = es('Someone\'s fronting', 'Alguien está al frente');
        } else {
          final names = shown.map(label).join(', ');
          details = '${es('Fronting', 'Al frente')}: $names${unnamed > 0 ? ' +$unnamed' : ''}';
        }
    }
  }
  final state = settings.show == DiscordShow.text ? null : (text.isEmpty ? null : text);

  final avatarUrl = settings.avatar && shown.isNotEmpty && settings.show == DiscordShow.names
      ? shown.first.pkAvatarCachedUrl
      : null;
  final button = settings.buttonLabel.trim().isNotEmpty && _isWebUrl(settings.buttonUrl);

  return {
    'details': _line(details),
    if (_line(state) != null) 'state': _line(state),
    if (settings.timer && since != null && fronting.isNotEmpty)
      'timestamps': {'start': since.millisecondsSinceEpoch},
    if (avatarUrl != null && _isWebUrl(avatarUrl))
      'assets': {'large_image': avatarUrl.trim(), 'large_text': _fit(label(shown.first), 128)},
    if (button)
      'buttons': [
        {'label': _fit(settings.buttonLabel, 32), 'url': settings.buttonUrl.trim()},
      ],
    'instance': false,
  };
}

enum DiscordLink { off, connecting, connected, notRunning, rejected, unsupported }

@immutable
class DiscordLinkState {
  const DiscordLinkState(this.link, {this.username, this.detail});
  final DiscordLink link;
  final String? username;
  final String? detail;
}

/// Keeps one connection to Discord and sends the latest activity, no more
/// often than Discord allows (about one update every few seconds).
class DiscordPresenceClient {
  DiscordPresenceClient({DiscordIpc Function(String appId)? connect, this.minGap = const Duration(seconds: 4)})
    : _factory = connect ?? ((id) => DiscordIpc(clientId: id));

  final DiscordIpc Function(String appId) _factory;
  final Duration minGap;
  final status = ValueNotifier(const DiscordLinkState(DiscordLink.off));

  DiscordIpc? _ipc;
  String? _ipcAppId;
  bool _enabled = false;
  String _appId = '';
  Map<String, Object?>? _want;
  String? _sent;
  Timer? _timer;
  DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);
  bool _busy = false;
  bool _disposed = false;

  /// What should be showing. Sent shortly, and again whenever Discord is
  /// reopened.
  void update({required bool enabled, required String appId, Map<String, Object?>? activity}) {
    final changed = enabled != _enabled || appId != _appId || jsonEncode(activity) != jsonEncode(_want);
    _enabled = enabled;
    _appId = appId;
    _want = activity;
    if (changed) _schedule(const Duration(milliseconds: 800));
  }

  /// Tries again now (the "Reconnect" button).
  void retry() => _schedule(Duration.zero);

  void _schedule(Duration delay) {
    if (_disposed) return;
    _timer?.cancel();
    final gap = minGap - DateTime.now().difference(_last);
    _timer = Timer(gap > delay ? gap : delay, _flush);
  }

  Future<void> _flush() async {
    if (_busy || _disposed) {
      if (!_disposed) _schedule(const Duration(seconds: 1));
      return;
    }
    _busy = true;
    try {
      if (!_enabled || _appId.isEmpty) {
        final ipc = _ipc;
        if (ipc != null && ipc.connected) {
          try {
            await ipc.setActivity(null);
          } catch (_) {}
        }
        await ipc?.close();
        _ipc = null;
        _sent = null;
        status.value = const DiscordLinkState(DiscordLink.off);
        return;
      }
      if (_ipc != null && _ipcAppId != _appId) {
        await _ipc!.close();
        _ipc = null;
      }
      if (_ipc == null || !_ipc!.connected) {
        status.value = const DiscordLinkState(DiscordLink.connecting);
        final ipc = _factory(_appId);
        ipc.onClosed = (reason) {
          if (_ipc != ipc || _disposed) return;
          _ipc = null;
          _sent = null;
          status.value = DiscordLinkState(DiscordLink.notRunning, detail: reason);
          _schedule(const Duration(seconds: 15));
        };
        try {
          await ipc.connect();
        } on DiscordIpcException catch (e) {
          status.value = DiscordLinkState(
            e.code == 'rejected' ? DiscordLink.rejected : DiscordLink.notRunning,
            detail: e.detail,
          );
          // Discord may be opened later; a rejected id needs a fix first.
          if (e.code != 'rejected') _schedule(const Duration(seconds: 30));
          return;
        }
        _ipc = ipc;
        _ipcAppId = _appId;
        _sent = null;
        status.value = DiscordLinkState(DiscordLink.connected, username: ipc.username);
      }
      final body = jsonEncode(_want);
      if (body == _sent) return;
      _last = DateTime.now();
      try {
        await _ipc!.setActivity(_want);
        _sent = body;
      } on DiscordIpcException catch (e) {
        if (e.code == 'error') {
          status.value = DiscordLinkState(DiscordLink.connected, username: _ipc?.username, detail: e.detail);
          _sent = body;
        } else {
          _schedule(const Duration(seconds: 10));
        }
      }
    } finally {
      _busy = false;
    }
  }

  Future<void> dispose() async {
    _disposed = true;
    _timer?.cancel();
    final ipc = _ipc;
    _ipc = null;
    if (ipc != null && ipc.connected) {
      try {
        await ipc.setActivity(null);
      } catch (_) {}
    }
    await ipc?.close();
  }
}

final discordPresenceClientProvider = Provider<DiscordPresenceClient>((ref) {
  final c = DiscordPresenceClient();
  if (!discordPresenceSupported) c.status.value = const DiscordLinkState(DiscordLink.unsupported);
  ref.onDispose(c.dispose);
  return c;
});

/// Who's fronting, most recent switch first, and when that switch was.
(List<Member>, DateTime?) currentFronters(List<FrontingSession> active, Map<String, Member> byId) {
  final sessions = [for (final s in active) if (!s.isSleep && s.memberId != null && byId[s.memberId] != null) s]
    ..sort((a, b) => b.startTime.compareTo(a.startTime));
  final seen = <String>{};
  return (
    [for (final s in sessions) if (seen.add(s.memberId!)) byId[s.memberId]!],
    sessions.firstOrNull?.startTime,
  );
}

/// Kept alive from the app root on desktop: keeps Discord in step with
/// who's fronting.
final discordPresenceProvider = Provider<void>((ref) {
  if (!discordPresenceSupported) return;
  final settings = ref.watch(discordPresenceSettingsProvider);
  final client = ref.watch(discordPresenceClientProvider);
  if (!settings.enabled) {
    client.update(enabled: false, appId: settings.effectiveAppId);
    return;
  }
  final active = ref.watch(activeSessionsProvider).value;
  final members = ref.watch(allMembersProvider).value;
  if (active == null || members == null) return;
  final (fronting, since) = currentFronters(active, {for (final m in members) m.id: m});
  final spanish = PlatformDispatcher.instance.locale.languageCode == 'es';
  client.update(
    enabled: true,
    appId: settings.effectiveAppId,
    activity: discordActivity(settings: settings, fronting: fronting, since: since, spanish: spanish),
  );
});
