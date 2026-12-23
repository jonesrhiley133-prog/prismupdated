import 'dart:async';

import 'package:prism_plurality/core/router/app_router.dart' show appRootNavigatorKey;
import 'package:prism_plurality/domain/models/fronting_session.dart';
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/music/hub/mx_data.dart';
import 'package:prism_plurality/features/music/models/music_models.dart';
import 'package:prism_plurality/features/music/services/music_library.dart';
import 'package:prism_plurality/features/music/services/music_player.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// What happens when someone with a theme song switches in.
abstract final class ThemeOnSwitch {
  static const off = 'off';

  /// A small card offers to play it.
  static const ask = 'ask';

  /// It starts playing (unless music is already playing, then it asks).
  static const play = 'play';
  static const values = [off, ask, play];
}

/// Members who started fronting between [prev] and [next], newest first.
/// Only sessions that started in the last few minutes count, so opening
/// Prism (or a sync bringing in old sessions) doesn't set songs off.
List<String> newFronters(List<FrontingSession>? prev, List<FrontingSession> next, {DateTime? now}) {
  if (prev == null) return const [];
  final t = now ?? DateTime.now();
  final before = {for (final s in prev) if (!s.isSleep && s.memberId != null) s.memberId!};
  final fresh = [
    for (final s in next)
      if (!s.isSleep && s.memberId != null && !before.contains(s.memberId) && t.difference(s.startTime).abs() < const Duration(minutes: 3)) s,
  ]..sort((a, b) => b.startTime.compareTo(a.startTime));
  return [for (final s in fresh) s.memberId!];
}

/// The theme song to offer for [ids] (the first who has one), with the
/// member and the queue to play: the song, then their favourites if
/// [withFavourites].
({Member member, Track track, List<String> queue})? themeFor(
  List<String> ids,
  Map<String, MusicProfile> profiles,
  MusicLibrary lib,
  Map<String, Member> members, {
  bool withFavourites = false,
}) {
  for (final id in ids) {
    final p = profiles[id];
    final m = members[id];
    if (p == null || m == null || p.off) continue;
    final t = lib.track(p.themeSong);
    if (t == null) continue;
    final queue = [t.id, if (withFavourites) ...p.favorites.where((f) => f != t.id && lib.track(f) != null)];
    return (member: m, track: t, queue: queue);
  }
  return null;
}

/// Keep alive from the app root: plays or offers a theme song on switch.
final themeSongOnSwitchProvider = Provider<void>((ref) {
  ref.listen<AsyncValue<List<FrontingSession>>>(activeSessionsProvider, (prev, next) {
    final p = prev?.value;
    final n = next.value;
    if (n == null) return;
    final ids = newFronters(p, n);
    if (ids.isEmpty) return;
    final s = ref.read(mxSettingsProvider);
    if (s.themeOnSwitch == ThemeOnSwitch.off) return;
    final lib = ref.read(musicLibraryProvider).value;
    if (lib == null) return;
    final pick = themeFor(
      ids,
      ref.read(musicProfilesProvider),
      lib,
      {for (final m in ref.read(allMembersProvider).value ?? const <Member>[]) m.id: m},
      withFavourites: s.themeThenFavourites,
    );
    if (pick == null) return;
    Future<void> play() => ref.read(musicControllerProvider.notifier).playTracks(pick.queue, name: pick.member.name);
    final busy = ref.read(musicControllerProvider).playing;
    if (s.themeOnSwitch == ThemeOnSwitch.play && !busy) {
      unawaited(play());
      _ThemeCard.show(pick.member, pick.track, playing: true, onPlay: play);
    } else {
      _ThemeCard.show(pick.member, pick.track, playing: false, onPlay: play);
    }
  });
});

/// A card that floats over Prism for a few seconds.
class _ThemeCard extends StatefulWidget {
  const _ThemeCard({required this.member, required this.track, required this.playing, required this.onPlay, required this.onClose});
  final Member member;
  final Track track;
  final bool playing;
  final Future<void> Function() onPlay;
  final VoidCallback onClose;

  static OverlayEntry? _entry;

  static void show(Member member, Track track, {required bool playing, required Future<void> Function() onPlay}) {
    final overlay = appRootNavigatorKey.currentState?.overlay;
    if (overlay == null) return;
    _entry?.remove();
    late final OverlayEntry e;
    e = OverlayEntry(
      builder: (_) => _ThemeCard(
        member: member,
        track: track,
        playing: playing,
        onPlay: onPlay,
        onClose: () {
          if (_entry == e) _entry = null;
          if (e.mounted) e.remove();
        },
      ),
    );
    _entry = e;
    overlay.insert(e);
  }

  @override
  State<_ThemeCard> createState() => _ThemeCardState();
}

class _ThemeCardState extends State<_ThemeCard> {
  Timer? _t;
  late bool _playing = widget.playing;

  @override
  void initState() {
    super.initState();
    _t = Timer(Duration(seconds: widget.playing ? 6 : 12), widget.onClose);
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final m = widget.member;
    final t = widget.track;
    final name = m.name;
    return Positioned(
      left: 12,
      right: 12,
      top: MediaQuery.paddingOf(context).top + 8,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Material(
            color: Colors.transparent,
            child: Semantics(
              liveRegion: true,
              child: Container(
                padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: cs.primary.withValues(alpha: 0.35)),
                  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 18, offset: const Offset(0, 6))],
                ),
                child: Row(
                  children: [
                    Text(m.emoji == '❔' ? '🎵' : m.emoji, style: const TextStyle(fontSize: 26)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _playing ? tr(context, 'Playing $name’s theme', 'Suena el tema de $name') : tr(context, '$name’s theme song', 'Canción tema de $name'),
                            style: theme.textTheme.labelMedium?.copyWith(color: cs.primary, fontWeight: FontWeight.w700),
                          ),
                          Text(
                            t.artist.isEmpty ? t.title : '${t.title} · ${t.artist}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                    if (!_playing)
                      PrismButton(
                        label: tr(context, 'Play', 'Reproducir'),
                        icon: PhosphorIcons.play(PhosphorIconsStyle.fill),
                        tone: PrismButtonTone.filled,
                        density: PrismControlDensity.compact,
                        onPressed: () {
                          unawaited(widget.onPlay());
                          setState(() => _playing = true);
                          _t?.cancel();
                          _t = Timer(const Duration(seconds: 3), widget.onClose);
                        },
                      ),
                    PrismIconButton(
                      icon: PhosphorIcons.x(),
                      tooltip: tr(context, 'Close', 'Cerrar'),
                      size: 36,
                      iconSize: 18,
                      onPressed: widget.onClose,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
