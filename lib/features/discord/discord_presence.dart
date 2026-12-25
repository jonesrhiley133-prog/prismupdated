import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:prism_plurality/domain/models/fronting_session.dart';
import 'package:prism_plurality/domain/models/member.dart';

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
    this.template = 'fronting',
    this.customDetails = '',
    this.customState = '',
    this.showSystemName = false,
    this.showCoFronters = true,
    this.paused = false,
    this.pauseWhenLocked = true,
  });

  /// Which [PresenceTemplateManager] layout to use: fronting, system, count
  /// or custom.
  final String template;

  /// Custom template lines, with {system} {fronter} {cofronters} {count}
  /// {all} filled in.
  final String customDetails;
  final String customState;
  final bool showSystemName;
  final bool showCoFronters;

  /// Sharing paused by hand ("Pause sharing").
  final bool paused;

  /// Stop sharing while Prism is locked with a PIN or biometrics.
  final bool pauseWhenLocked;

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
    String? template,
    String? customDetails,
    String? customState,
    bool? showSystemName,
    bool? showCoFronters,
    bool? paused,
    bool? pauseWhenLocked,
  }) => DiscordPresenceSettings(
    template: template ?? this.template,
    customDetails: customDetails ?? this.customDetails,
    customState: customState ?? this.customState,
    showSystemName: showSystemName ?? this.showSystemName,
    showCoFronters: showCoFronters ?? this.showCoFronters,
    paused: paused ?? this.paused,
    pauseWhenLocked: pauseWhenLocked ?? this.pauseWhenLocked,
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
    'template': template,
    'customDetails': customDetails,
    'customState': customState,
    'showSystemName': showSystemName,
    'showCoFronters': showCoFronters,
    'paused': paused,
    'pauseWhenLocked': pauseWhenLocked,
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
      // Older settings only had "show": map it onto a template.
      template: const ['fronting', 'system', 'count', 'custom'].contains(j['template'])
          ? j['template'] as String
          : switch (j['show']) {
              DiscordShow.count => 'count',
              DiscordShow.text => 'custom',
              _ => 'fronting',
            },
      customDetails: j['customDetails'] is String ? j['customDetails'] as String : (j['show'] == DiscordShow.text ? s('text') : ''),
      customState: s('customState'),
      showSystemName: b('showSystemName', false),
      showCoFronters: b('showCoFronters', true),
      paused: b('paused', false),
      pauseWhenLocked: b('pauseWhenLocked', true),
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
