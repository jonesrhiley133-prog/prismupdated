// Prism Presence Bridge: the platform-neutral core.
//
// Fronting state goes in, a privacy-filtered, templated activity comes out.
// Transports (Discord desktop over local IPC, the Discord Social SDK on
// Android) only ever see the [PresenceActivity] this produces.

import 'package:flutter/foundation.dart';

import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/discord/discord_presence.dart' show DiscordPresenceSettings;

/// Who's fronting right now, as the [FrontingActivityObserver] sees it.
@immutable
class FrontingSnapshot {
  const FrontingSnapshot({this.primary, this.coFronters = const [], this.since, this.systemName});

  static const empty = FrontingSnapshot();

  /// The Primary fronter (fronting role), else the most recent switch.
  final Member? primary;

  /// Everyone else fronting, most recent first.
  final List<Member> coFronters;

  /// The latest switch.
  final DateTime? since;
  final String? systemName;

  bool get isEmpty => primary == null;
  List<Member> get all => [?primary, ...coFronters];

  /// Builds a snapshot from fronters ordered most recent first.
  factory FrontingSnapshot.from(List<Member> fronting, {String? primaryId, DateTime? since, String? systemName}) {
    if (fronting.isEmpty) return FrontingSnapshot(systemName: systemName);
    final primary = fronting.where((m) => m.id == primaryId).firstOrNull ?? fronting.first;
    return FrontingSnapshot(
      primary: primary,
      coFronters: [for (final m in fronting) if (m.id != primary.id) m],
      since: since,
      systemName: systemName,
    );
  }
}

/// A Rich Presence activity, independent of how it's sent.
@immutable
class PresenceActivity {
  const PresenceActivity({
    required this.details,
    this.state,
    this.startMs,
    this.largeImage,
    this.largeText,
    this.buttonLabel,
    this.buttonUrl,
    this.partySize,
  });

  /// First line under the app name (2–128 characters).
  final String details;

  /// Second line.
  final String? state;

  /// "elapsed" timer start, in milliseconds since the epoch.
  final int? startMs;

  /// An https picture.
  final String? largeImage;
  final String? largeText;
  final String? buttonLabel;
  final String? buttonUrl;

  /// How many are fronting ("2 of 2"), when co-fronters are shown.
  final int? partySize;

  /// The desktop client's SET_ACTIVITY shape.
  Map<String, Object?> toIpcJson() => {
    'details': details,
    'state': ?state,
    if (startMs != null) 'timestamps': {'start': startMs},
    if (largeImage != null) 'assets': {'large_image': largeImage, 'large_text': ?largeText},
    if (buttonLabel != null && buttonUrl != null)
      'buttons': [
        {'label': buttonLabel, 'url': buttonUrl},
      ],
    'instance': false,
  };

  /// What the native bridge reads (flat, platform-channel friendly).
  Map<String, Object?> toNative() => {
    'details': details,
    'state': ?state,
    'startMs': ?startMs,
    'largeImage': ?largeImage,
    'largeText': ?largeText,
    'buttonLabel': ?buttonLabel,
    'buttonUrl': ?buttonUrl,
    'partySize': ?partySize,
  };

  @override
  bool operator ==(Object other) => other is PresenceActivity && mapEquals(toNative(), other.toNative());

  @override
  int get hashCode => Object.hashAll(toNative().entries.map((e) => '${e.key}=${e.value}'));
}

/// Why nothing is being shared.
enum PresencePause { none, disabled, manual, locked, nobody }

/// Who may be shown, after privacy settings.
@immutable
class VisibleFronting {
  const VisibleFronting({this.shown = const [], this.hiddenCount = 0, this.systemName, this.since, this.pause = PresencePause.none});

  /// Fronters that may be named, primary first.
  final List<Member> shown;

  /// Fronters left out (hidden headmates, or co-fronters when those are off).
  final int hiddenCount;
  final String? systemName;
  final DateTime? since;
  final PresencePause pause;

  int get total => shown.length + hiddenCount;
}

/// Decides what may leave the device. Everything is off by default.
abstract final class PresencePrivacyManager {
  static VisibleFronting apply(FrontingSnapshot s, DiscordPresenceSettings settings, {required bool locked}) {
    if (!settings.enabled) return const VisibleFronting(pause: PresencePause.disabled);
    if (settings.paused) return const VisibleFronting(pause: PresencePause.manual);
    if (locked && settings.pauseWhenLocked) return const VisibleFronting(pause: PresencePause.locked);
    final system = settings.showSystemName && (s.systemName?.trim().isNotEmpty ?? false) ? s.systemName!.trim() : null;
    if (s.isEmpty) {
      return VisibleFronting(systemName: system, pause: settings.showNobody ? PresencePause.none : PresencePause.nobody);
    }
    final candidates = settings.showCoFronters ? s.all : [s.primary!];
    final shown = [for (final m in candidates) if (!settings.hidden.contains(m.id)) m];
    return VisibleFronting(
      shown: shown,
      hiddenCount: s.all.length - shown.length,
      systemName: system,
      since: settings.timer ? s.since : null,
    );
  }
}

/// Turns what may be shown into the activity's lines.
abstract final class PresenceTemplateManager {
  static const templates = ['fronting', 'system', 'count', 'custom'];

  static String _fit(String s, [int max = 128]) {
    final t = s.trim();
    return t.length <= max ? t : '${t.substring(0, max - 1)}…';
  }

  static String? _line(String? s) {
    if (s == null) return null;
    final t = _fit(s);
    if (t.isEmpty) return null;
    return t.length < 2 ? '$t ' : t;
  }

  static bool _web(String? s) {
    final u = s == null ? null : Uri.tryParse(s.trim());
    return u != null && u.scheme == 'https' && u.host.isNotEmpty;
  }

  static String label(Member m, {bool emoji = true}) {
    final name = (m.displayName?.trim().isNotEmpty ?? false) ? m.displayName!.trim() : m.name;
    final e = m.emoji.trim();
    return emoji && e.isNotEmpty && e != '❔' ? '$e $name' : name;
  }

  /// The activity for [v], or null to clear the status.
  static PresenceActivity? render(VisibleFronting v, DiscordPresenceSettings s, {bool spanish = false}) {
    if (v.pause != PresencePause.none) return null;
    String es(String en, String sp) => spanish ? sp : en;
    final names = v.shown.map((m) => label(m, emoji: s.emoji)).toList();
    final primary = names.firstOrNull;
    final co = names.skip(1).toList();
    final more = v.hiddenCount > 0 ? ' +${v.hiddenCount}' : '';
    final nobody = v.total == 0;
    final someone = es('Someone', 'Alguien');
    final all = nobody ? es('Nobody logged', 'Nadie registrado') : (names.isEmpty ? someone : '${names.join(', ')}$more');

    String fill(String t) => t
        .replaceAll('{system}', v.systemName ?? '')
        .replaceAll('{fronter}', primary ?? (nobody ? '' : someone))
        .replaceAll('{cofronters}', co.isEmpty ? '' : co.join(', '))
        .replaceAll('{count}', '${v.total}')
        .replaceAll('{all}', all)
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .trim();

    String? details;
    String? state;
    switch (s.template) {
      case 'system':
        details = v.systemName ?? (nobody ? all : es('Fronting', 'Al frente'));
        state = nobody ? (v.systemName != null ? all : null) : '${es('Currently fronting', 'Al frente ahora')}: $all';
      case 'count':
        details = nobody ? all : es('${v.total} fronting', '${v.total} al frente');
        state = v.systemName;
      case 'custom':
        details = fill(s.customDetails.trim().isEmpty ? '{all}' : s.customDetails);
        state = s.customState.trim().isEmpty ? null : fill(s.customState);
      default:
        details = nobody
            ? all
            : names.isEmpty
            ? es('Someone\'s fronting', 'Alguien está al frente')
            : '${es('Fronting', 'Al frente')}: $all';
        state = s.text.trim().isNotEmpty ? s.text : v.systemName;
    }
    final d = _line(details) ?? _line(es('Fronting', 'Al frente'))!;
    final avatar = s.avatar && v.shown.isNotEmpty && s.template != 'count' ? v.shown.first.pkAvatarCachedUrl : null;
    final button = s.buttonLabel.trim().isNotEmpty && _web(s.buttonUrl);
    return PresenceActivity(
      details: d,
      state: _line(state),
      startMs: nobody ? null : v.since?.millisecondsSinceEpoch,
      largeImage: _web(avatar) ? avatar!.trim() : null,
      largeText: _web(avatar) ? _fit(label(v.shown.first, emoji: s.emoji)) : null,
      buttonLabel: button ? _fit(s.buttonLabel, 32) : null,
      buttonUrl: button ? s.buttonUrl.trim() : null,
      partySize: s.showCoFronters && v.total > 1 && s.template != 'custom' ? v.total : null,
    );
  }
}

/// How far a capability can be relied on, on this device, right now.
enum CapabilityState {
  /// Not possible here (with the reason in [Capability.note]).
  unavailable,

  /// Built in, but hasn't succeeded on this device yet.
  untested,

  /// Has worked on this device.
  verified,

  /// Works, with a limit described in [Capability.note].
  limited,
}

@immutable
class Capability {
  const Capability(this.state, [this.note]);
  const Capability.no(String note) : this(CapabilityState.unavailable, note);
  final CapabilityState state;
  final String? note;

  bool get usable => state != CapabilityState.unavailable;
}

/// What this device's Discord route can do. Nothing reads as verified until
/// it has actually worked here.
@immutable
class PresenceCapabilities {
  const PresenceCapabilities({
    required this.route,
    required this.authentication,
    required this.publishing,
    required this.background,
    required this.images,
    required this.multipleFronters,
  });

  /// desktop_ipc, android_sdk, or none.
  final String route;
  final Capability authentication;
  final Capability publishing;
  final Capability background;
  final Capability images;
  final Capability multipleFronters;

  static const none = PresenceCapabilities(
    route: 'none',
    authentication: Capability.no('platform'),
    publishing: Capability.no('platform'),
    background: Capability.no('platform'),
    images: Capability.no('platform'),
    multipleFronters: Capability.no('platform'),
  );

  PresenceCapabilities copyWith({Capability? authentication, Capability? publishing, Capability? background, Capability? images, Capability? multipleFronters}) =>
      PresenceCapabilities(
        route: route,
        authentication: authentication ?? this.authentication,
        publishing: publishing ?? this.publishing,
        background: background ?? this.background,
        images: images ?? this.images,
        multipleFronters: multipleFronters ?? this.multipleFronters,
      );

  static Capability _parse(Object? j) {
    if (j is! Map) return const Capability.no('unknown');
    final st = CapabilityState.values.where((v) => v.name == j['state']).firstOrNull ?? CapabilityState.unavailable;
    return Capability(st, j['note'] as String?);
  }

  /// Reads what the native side reports.
  static PresenceCapabilities fromNative(Map<Object?, Object?> j) => PresenceCapabilities(
    route: j['route'] as String? ?? 'none',
    authentication: _parse(j['authentication']),
    publishing: _parse(j['publishing']),
    background: _parse(j['background']),
    images: _parse(j['images']),
    multipleFronters: _parse(j['multipleFronters']),
  );
}
