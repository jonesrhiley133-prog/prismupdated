import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:prism_plurality/core/database/database_providers.dart';
import 'package:prism_plurality/domain/models/fronting_session.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/music/hub/mx_data.dart';
import 'package:prism_plurality/features/music/hub/mx_import_parse.dart';
import 'package:prism_plurality/features/music/services/music_library.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';

/// Listening in other apps on this device (Android only). The person grants
/// notification access; Prism then sees which song music apps report as
/// playing, times it natively, and records it here with Prism's own rules.

const _channel = MethodChannel('com.prismplural.prism/external_music');

bool get externalMusicSupported => !kIsWeb && Platform.isAndroid;

/// Well-known music apps and the source each one counts as.
const knownMusicApps = <String, String>{
  'com.spotify.music': 'spotify',
  'com.google.android.apps.youtube.music': 'youtubeMusic',
  'com.google.android.youtube': 'youtube',
  'com.soundcloud.android': 'soundcloud',
  'com.apple.android.music': 'appleMusic',
  'deezer.android.app': 'deezer',
  'com.bandcamp.android': 'bandcamp',
  'com.aspiro.tidal': 'app',
  'com.amazon.mp3': 'app',
  'com.pandora.android': 'app',
  'com.qobuz.music': 'app',
  'com.maxmpz.audioplayer': 'app',
  'org.videolan.vlc': 'app',
  'com.sec.android.app.music': 'app',
  'com.miui.player': 'app',
  'com.google.android.apps.podcasts': 'app',
};

/// Apps chosen by default when tracking is first turned on: music apps only
/// (video and podcast apps have to be picked on purpose).
const defaultTrackedApps = {
  'com.spotify.music',
  'com.google.android.apps.youtube.music',
  'com.soundcloud.android',
  'com.apple.android.music',
  'deezer.android.app',
  'com.bandcamp.android',
  'com.aspiro.tidal',
  'com.amazon.mp3',
  'com.pandora.android',
  'com.qobuz.music',
  'com.sec.android.app.music',
  'com.miui.player',
};

String sourceForPackage(String pkg) => knownMusicApps[pkg] ?? 'app';

/// One song another app played, as timed on the device.
class ExternalListen {
  const ExternalListen({
    required this.pkg,
    required this.app,
    required this.title,
    required this.artist,
    required this.album,
    required this.durationMs,
    required this.ms,
    required this.start,
    required this.end,
  });

  static ExternalListen? fromJson(Object? j) {
    if (j is! Map) return null;
    final title = j['title'];
    final start = j['start'], end = j['end'], ms = j['ms'];
    if (title is! String || title.trim().isEmpty || start is! num || end is! num || ms is! num) return null;
    return ExternalListen(
      pkg: '${j['pkg'] ?? ''}',
      app: '${j['app'] ?? j['pkg'] ?? ''}',
      title: title.trim(),
      artist: '${j['artist'] ?? ''}'.trim(),
      album: '${j['album'] ?? ''}'.trim(),
      durationMs: j['dur'] is num ? (j['dur'] as num).toInt() : 0,
      ms: ms.toInt(),
      start: DateTime.fromMillisecondsSinceEpoch(start.toInt()),
      end: DateTime.fromMillisecondsSinceEpoch(end.toInt()),
    );
  }

  final String pkg;
  final String app;
  final String title;
  final String artist;
  final String album;
  final int durationMs;
  final int ms;
  final DateTime start;
  final DateTime end;

  String get source => sourceForPackage(pkg);
}

List<ExternalListen> parseExternalQueue(String raw) {
  try {
    final j = jsonDecode(raw);
    if (j is! List) return const [];
    return [for (final x in j) ?ExternalListen.fromJson(x)];
  } catch (_) {
    return const [];
  }
}

/// What to record from [items], applying Music settings. [membersAt] gives
/// who listening is credited to at a moment. Returns the records' fields.
List<({ExternalListen item, List<String> members, bool skipped})> planExternalListens(
  List<ExternalListen> items,
  MxSettings s,
  List<ListenEvent> existing,
  List<String> Function(DateTime at) membersAt,
) {
  final kept = dedupeListens(items, existing, keyOf: (e) => trackKey(e.title, e.artist), startOf: (e) => e.start);
  final out = <({ExternalListen item, List<String> members, bool skipped})>[];
  if (s.private) return out;
  for (final e in kept) {
    if (s.excludedSources.contains(e.source)) continue;
    final counts = listenCounts(s, e.ms, e.durationMs);
    if (!counts && !(s.keepSkips && e.ms > 2000)) continue;
    final members = [
      for (final m in membersAt(e.start))
        if (!s.untracked.contains(m)) m,
    ];
    out.add((item: e, members: members, skipped: !counts));
  }
  return out;
}

// ------------------------------------------------------------------ config

class ExternalConfig {
  const ExternalConfig({this.on = false, this.apps = const {}, this.granted = false, this.loaded = false});
  final bool on;
  final Set<String> apps;
  final bool granted;
  final bool loaded;

  ExternalConfig copyWith({bool? on, Set<String>? apps, bool? granted, bool? loaded}) =>
      ExternalConfig(on: on ?? this.on, apps: apps ?? this.apps, granted: granted ?? this.granted, loaded: loaded ?? this.loaded);
}

/// Device-only settings (which apps this phone tracks), never synced.
class ExternalConfigNotifier extends Notifier<ExternalConfig> {
  static const _kOn = 'music_ext_on', _kApps = 'music_ext_apps';

  @override
  ExternalConfig build() {
    if (!externalMusicSupported) return const ExternalConfig(loaded: true);
    unawaited(_load());
    return const ExternalConfig();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final on = p.getBool(_kOn) ?? false;
    final apps = (p.getStringList(_kApps) ?? defaultTrackedApps.toList()).toSet();
    final granted = await _granted();
    if (!ref.mounted) return;
    state = ExternalConfig(on: on, apps: apps, granted: granted, loaded: true);
    await _push();
  }

  Future<bool> _granted() async {
    try {
      final r = await _channel.invokeMapMethod<String, Object?>('status');
      return r?['granted'] == true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _push() async {
    try {
      await _channel.invokeMethod('configure', {'on': state.on, 'apps': state.apps.toList()});
    } catch (_) {}
  }

  Future<void> refresh() async {
    final g = await _granted();
    if (ref.mounted) state = state.copyWith(granted: g);
    await _push();
  }

  Future<void> setOn(bool on) async {
    state = state.copyWith(on: on);
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kOn, on);
    await p.setStringList(_kApps, state.apps.toList());
    await _push();
  }

  Future<void> setApps(Set<String> apps) async {
    state = state.copyWith(apps: apps);
    final p = await SharedPreferences.getInstance();
    await p.setStringList(_kApps, apps.toList());
    await _push();
  }

  Future<void> openSettings() async {
    try {
      await _channel.invokeMethod('openSettings');
    } catch (_) {}
  }

  /// Installed well-known music apps plus any app that has reported playing.
  Future<Map<String, String>> apps() async {
    try {
      final installed = await _channel.invokeMapMethod<String, String>('installed', {'packages': knownMusicApps.keys.toList()}) ?? {};
      final seen = await _channel.invokeMapMethod<String, String>('seenApps') ?? {};
      return {...installed, ...seen};
    } catch (_) {
      return const {};
    }
  }
}

final externalConfigProvider = NotifierProvider<ExternalConfigNotifier, ExternalConfig>(ExternalConfigNotifier.new);

// -------------------------------------------------------------------- sync

/// Records songs other apps played: the queue saved while Prism was closed
/// (read on start and whenever Prism comes back), and songs reported live.
class ExternalListenSync extends Notifier<int> {
  AppLifecycleListener? _life;
  bool _busy = false;

  @override
  int build() {
    if (!externalMusicSupported) return 0;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'listen' && call.arguments is String) {
        final one = ExternalListen.fromJson(jsonDecode(call.arguments as String));
        if (one != null) await _record([one]);
      }
    });
    _life = AppLifecycleListener(onResume: () => unawaited(drain()));
    ref.onDispose(() {
      _life?.dispose();
      _channel.setMethodCallHandler(null);
    });
    ref.listen(externalConfigProvider.select((c) => c.loaded), (_, loaded) {
      if (loaded) unawaited(drain());
    });
    return 0;
  }

  Future<void> drain() async {
    if (_busy) return;
    _busy = true;
    try {
      final raw = await _channel.invokeMethod<String>('drain') ?? '[]';
      final items = parseExternalQueue(raw);
      if (items.isNotEmpty) await _record(items);
    } catch (_) {
      // Not available on this device; nothing to do.
    } finally {
      _busy = false;
    }
  }

  Future<void> _record(List<ExternalListen> items) async {
    if (!ref.mounted) return;
    final s = ref.read(mxSettingsProvider);
    // Who was fronting when each song started, from the fronting history.
    final from = items.map((e) => e.start).reduce((a, b) => a.isBefore(b) ? a : b);
    final to = items.map((e) => e.end).reduce((a, b) => a.isAfter(b) ? a : b);
    var sessions = <FrontingSession>[];
    if (s.listener == MxListener.fronting || s.listener == MxListener.primary) {
      try {
        sessions = await ref.read(frontingSessionRepositoryProvider).getSessionsBetween(from.subtract(const Duration(days: 1)), to);
      } catch (_) {
        sessions = ref.read(activeSessionsProvider).value ?? const [];
      }
    }
    if (!ref.mounted) return;
    List<String> membersAt(DateTime at) => switch (s.listener) {
      MxListener.fronting || MxListener.primary => frontersAt(sessions, at),
      MxListener.chosen => s.chosen,
      _ => const <String>[],
    };
    final plan = planExternalListens(items, s, ref.read(listenEventsProvider), membersAt);
    if (plan.isEmpty) return;
    final lib = ref.read(musicLibraryProvider).value;
    final ids = {for (final t in lib?.tracks ?? const []) trackKey(t.title, t.artist): t.id};
    final n = ref.read(trackerNotifierProvider.notifier);
    if (s.record == null) {
      await n.create(kind: MxKind.settings, fields: {'since': DateTime.now().millisecondsSinceEpoch});
    }
    for (final p in plan) {
      final e = p.item;
      await n.create(
        kind: MxKind.listen,
        title: e.title,
        occurredAt: e.start,
        endedAt: e.end,
        memberId: p.members.firstOrNull,
        fields: {
          ...listenFields(
            trackId: ids[trackKey(e.title, e.artist)],
            artist: e.artist,
            album: e.album,
            source: e.source,
            listenedMs: e.ms,
            durationMs: e.durationMs,
            skipped: p.skipped,
            members: p.members,
            origin: MxOrigin.external,
            mode: s.listener,
          ),
          'via': e.app,
        },
      );
    }
    if (ref.mounted) state = state + plan.length;
  }
}

final externalListenSyncProvider = NotifierProvider<ExternalListenSync, int>(ExternalListenSync.new);
