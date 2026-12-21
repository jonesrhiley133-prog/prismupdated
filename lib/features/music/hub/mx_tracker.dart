import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/fronting_roles/roles_data.dart';
import 'package:prism_plurality/features/music/hub/mx_data.dart';
import 'package:prism_plurality/features/music/models/music_models.dart';
import 'package:prism_plurality/features/music/services/music_library.dart';
import 'package:prism_plurality/features/music/services/music_player.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';

/// Who listening is credited to right now, from Music settings and fronting.
/// Choosing a music profile never changes who is fronting.
List<String> currentListeners(Ref ref) {
  final s = ref.read(mxSettingsProvider);
  final out = switch (s.listener) {
    MxListener.fronting => [for (final f in ref.read(activeSessionsProvider).value ?? const []) ?f.memberId],
    MxListener.primary => [?ref.read(primaryFronterIdProvider)],
    MxListener.chosen => s.chosen,
    _ => <String>[],
  };
  return [
    for (final m in out.toSet())
      if (!s.untracked.contains(m)) m,
  ];
}

class _Segment {
  _Segment(this.track, this.members, this.sessionId) : start = DateTime.now();
  final Track track;
  final DateTime start;
  List<String> members;
  final String? sessionId;
  int ms = 0;
  DateTime? playingSince;
  bool untracked = false;

  int listened(DateTime now) => ms + (playingSince == null ? 0 : now.difference(playingSince!).inMilliseconds);
}

/// Times what the Prism player plays and writes listening records.
/// Paused time is never counted; songs heard for less than the minimum
/// aren't recorded unless skips are kept (and then marked as skipped).
class ListenTracker extends Notifier<void> {
  _Segment? _seg;
  final List<Map<String, Object?>> _pending = [];
  Timer? _flush;

  @override
  void build() {
    ref.listen(musicControllerProvider.select((s) => (s.currentId, s.playing)), (prev, next) {
      _onPlayer(prev?.$1, next.$1, next.$2);
    });
    ref.listen(activeSessionsProvider, (_, _) => _onFrontChange());
    ref.onDispose(() {
      _close(DateTime.now());
      _flush?.cancel();
      unawaited(_write());
    });
  }

  /// Set while an embedded (YouTube / SoundCloud) player has the floor,
  /// so changes in Prism's own player don't end its song.
  bool _embedded = false;

  void _onPlayer(String? prevId, String? id, bool playing) {
    if (_embedded) return;
    final now = DateTime.now();
    if (_seg != null && _seg!.track.id != id) _close(now);
    if (id == null) return;
    final t = _seg?.track ?? ref.read(musicLibraryProvider).value?.track(id);
    if (t == null) return;
    _apply(t, playing, now);
  }

  void _apply(Track t, bool playing, DateTime now) {
    if (_seg == null) {
      final s = ref.read(mxSettingsProvider);
      _seg = _Segment(t, currentListeners(ref), ref.read(activeMusicSessionProvider)?.id)..untracked = s.private || s.excludedSources.contains(t.source);
    }
    final seg = _seg!;
    if (playing && seg.playingSince == null) {
      seg.playingSince = now;
    } else if (!playing && seg.playingSince != null) {
      seg.ms += now.difference(seg.playingSince!).inMilliseconds;
      seg.playingSince = null;
    }
  }

  void _onFrontChange() {
    final seg = _seg;
    if (seg == null) return;
    final s = ref.read(mxSettingsProvider);
    if (s.listener != MxListener.fronting && s.listener != MxListener.primary) return;
    final now = DateTime.now();
    final members = currentListeners(ref);
    switch (s.frontChange) {
      case MxFrontChange.split:
        final wasPlaying = seg.playingSince != null;
        _close(now, split: true);
        _seg = _Segment(seg.track, members, seg.sessionId)
          ..untracked = seg.untracked
          ..playingSince = wasPlaying ? now : null;
      case MxFrontChange.latest:
        seg.members = members;
    }
  }

  void _close(DateTime now, {bool split = false}) {
    final seg = _seg;
    _seg = null;
    if (seg == null || seg.untracked) return;
    final s = ref.read(mxSettingsProvider);
    final ms = seg.listened(now);
    final dur = seg.track.durationMs;
    final counts = listenCounts(s, ms, dur);
    final skipped = !split && dur > 0 && ms < dur * 0.9 && !counts;
    if (!counts && !(s.keepSkips && ms > 2000 && !split)) return;
    if (seg.members.isNotEmpty && seg.members.every(s.untracked.contains)) return;
    _pending.add({
      'title': seg.track.title,
      'start': seg.start,
      'end': now,
      'fields': listenFields(
        trackId: seg.track.id,
        artist: seg.track.artist,
        album: seg.track.album,
        source: seg.track.source,
        listenedMs: ms,
        durationMs: dur,
        skipped: skipped,
        members: seg.members,
        origin: MxOrigin.played,
        sessionId: seg.sessionId,
        mode: s.listener,
      ),
      'member': seg.members.firstOrNull,
    });
    // Writes are batched so a run of skips doesn't hammer the database.
    _flush?.cancel();
    _flush = Timer(const Duration(seconds: 3), () => unawaited(_write()));
  }

  Future<void> _write() async {
    if (_pending.isEmpty) return;
    final batch = [..._pending];
    _pending.clear();
    if (!ref.mounted) return;
    final n = ref.read(trackerNotifierProvider.notifier);
    if (ref.read(mxSettingsProvider).record == null) {
      await n.create(kind: MxKind.settings, fields: {'since': DateTime.now().millisecondsSinceEpoch});
    }
    for (final e in batch) {
      await n.create(
        kind: MxKind.listen,
        title: e['title']! as String,
        occurredAt: e['start']! as DateTime,
        endedAt: e['end']! as DateTime,
        memberId: e['member'] as String?,
        fields: e['fields']! as Map<String, Object?>,
      );
    }
  }

  /// An embedded player (YouTube, SoundCloud) reports its state. Timing
  /// works exactly as for Prism's own player. [durationMs] fills in the
  /// song's length when the library doesn't know it.
  void embedState(Track t, bool playing, {int durationMs = 0}) {
    final now = DateTime.now();
    if (!_embedded) _close(now);
    _embedded = true;
    if (_seg != null && _seg!.track.id != t.id) _close(now);
    final track = t.durationMs == 0 && durationMs > 0 ? t.copyWith(durationMs: durationMs) : t;
    _apply(track, playing, now);
  }

  /// The embedded player closed or moved on.
  void embedEnd() {
    if (!_embedded) return;
    _close(DateTime.now());
    _embedded = false;
  }

  /// Records the song playing now immediately (e.g. before the app closes).
  Future<void> flush() async {
    _flush?.cancel();
    await _write();
  }
}

final listenTrackerProvider = NotifierProvider<ListenTracker, void>(ListenTracker.new);

/// Who listening would be credited to right now (for the UI).
final mxListenersNowProvider = Provider<List<String>>((ref) {
  ref.watch(mxSettingsProvider);
  ref.watch(activeSessionsProvider);
  ref.watch(primaryFronterIdProvider);
  return currentListeners(ref);
});
