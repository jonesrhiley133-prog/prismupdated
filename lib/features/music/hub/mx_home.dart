import 'package:prism_plurality/features/headmates/headmate_tools.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/music/hub/mx_device.dart';
import 'package:prism_plurality/features/music/hub/mx_connect.dart';
import 'package:prism_plurality/features/music/hub/mx_data.dart';
import 'package:prism_plurality/features/music/hub/mx_manage.dart';
import 'package:prism_plurality/features/music/hub/mx_people.dart';
import 'package:prism_plurality/features/music/hub/mx_song.dart';
import 'package:prism_plurality/features/music/hub/mx_sources.dart';
import 'package:prism_plurality/features/music/hub/mx_tracker.dart';
import 'package:prism_plurality/features/music/hub/mx_widgets.dart';
import 'package:prism_plurality/features/music/models/music_models.dart';
import 'package:prism_plurality/features/music/services/music_library.dart';
import 'package:prism_plurality/features/music/services/music_player.dart';
import 'package:prism_plurality/features/music/views/mini_player.dart';
import 'package:prism_plurality/features/music/views/music_widgets.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';

/// Everything the home and discover pages draw on, computed once.
class _MxData {
  _MxData(WidgetRef ref)
    : lib = ref.watch(musicLibraryProvider).value ?? const MusicLibrary(),
      events = ref.watch(listenEventsProvider),
      profiles = ref.watch(musicProfilesProvider),
      settings = ref.watch(mxSettingsProvider),
      listeners = ref.watch(mxListenersNowProvider),
      now = DateTime.now();
  final MusicLibrary lib;
  final List<ListenEvent> events;
  final Map<String, MusicProfile> profiles;
  final MxSettings settings;
  final List<String> listeners;
  final DateTime now;

  int get _seed => now.year * 1000 + now.month * 40 + now.day;

  List<Track> mix(String kind, {String? memberId, int limit = 40}) => mxMix(
    kind,
    lib,
    events,
    profiles,
    now: now,
    discovery: settings.discovery,
    excludedArtists: {for (final a in settings.excludedArtists) a.toLowerCase()},
    memberId: memberId,
    limit: limit,
    seed: _seed + kind.hashCode % 997 + (memberId?.hashCode ?? 0) % 991,
  );

  /// Library songs from listening history, newest first, without repeats.
  List<Track> recentTracks({int limit = 20}) {
    final byKey = {for (final t in lib.tracks) trackKey(t.title, t.artist): t};
    final seen = <String>{};
    final out = <Track>[];
    for (final e in events) {
      final t = lib.track(e.trackId) ?? byKey[e.key];
      if (t != null && seen.add(t.id)) out.add(t);
      if (out.length >= limit) break;
    }
    return out;
  }
}

String _greeting(BuildContext c, int hour) => hour < 5
    ? tr(c, 'Up late', 'Despiertos tarde')
    : hour < 12
    ? tr(c, 'Good morning', 'Buenos días')
    : hour < 18
    ? tr(c, 'Good afternoon', 'Buenas tardes')
    : tr(c, 'Good evening', 'Buenas noches');

Future<void> _playMix(BuildContext context, WidgetRef ref, List<Track> tracks, String name) async {
  if (tracks.isEmpty) {
    PrismToast.show(context, message: tr(context, 'Nothing for this mix yet. Listen a bit more, or add songs.', 'Aún no hay nada para esta mezcla. Escucha un poco más o añade canciones.'));
    return;
  }
  await ref.read(musicControllerProvider.notifier).playTracks([for (final t in tracks) t.id], name: name);
}

// ───────────────────────────── Listen ─────────────────────────────

class MxListenPage extends ConsumerWidget {
  const MxListenPage({super.key, required this.onOpenPage});
  final ValueChanged<String> onOpenPage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final d = _MxData(ref);
    final names = ref.watch(memberNameMapProvider);
    final members = hmMembers(ref);
    final playing = ref.watch(musicControllerProvider.select((s) => (s.hasTrack, s.playing)));
    final current = ref.watch(currentTrackProvider);
    final session = ref.watch(activeMusicSessionProvider);
    final hidden = d.settings.homeHidden;
    final first = d.listeners.isEmpty ? null : names[d.listeners.first];

    if (d.lib.tracks.isEmpty && d.events.isEmpty) {
      return ListView(
        padding: EdgeInsets.fromLTRB(16, 24, 16, 120 + NavBarInset.of(context)),
        children: [
          const Center(child: HubIconBadge(Icons.library_music_rounded, size: 72)),
          const SizedBox(height: 16),
          Text(
            tr(context, 'Your music lives here', 'Tu música vive aquí'),
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            tr(
              context,
              'Add audio files to play them offline, save links from YouTube Music, SoundCloud or Spotify, or import your listening history. Then give each headmate their own music.',
              'Añade archivos de audio para escucharlos sin conexión, guarda enlaces de YouTube Music, SoundCloud o Spotify, o importa tu historial. Luego dale a cada headmate su propia música.',
            ),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 20),
          if (deviceMusicSupported && !ref.watch(deviceMusicProvider).on) ...[
            PrismButton(label: tr(context, 'Use the music on this phone', 'Usar la música del teléfono'), icon: Icons.smartphone_rounded, tone: PrismButtonTone.filled, expanded: true, onPressed: () => askForDeviceMusic(context, ref)),
            const SizedBox(height: 8),
          ],
          PrismButton(label: tr(context, 'Add music', 'Añadir música'), icon: Icons.add_rounded, tone: deviceMusicSupported && !ref.watch(deviceMusicProvider).on ? PrismButtonTone.outlined : PrismButtonTone.filled, expanded: true, onPressed: () => showAddMusic(context)),
        ],
      );
    }

    Widget section(String key) {
      if (hidden.contains(key)) return const SizedBox.shrink();
      switch (key) {
        case 'now':
          if (!playing.$1 || current == null) {
            if (session == null) return const SizedBox.shrink();
          }
          return Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Column(
              children: [
                if (session != null)
                  HubInset(
                    onTap: () => onOpenPage('sessions'),
                    child: Row(
                      children: [
                        Icon(Icons.radio_button_checked_rounded, color: cs.error, size: 18),
                        const SizedBox(width: 8),
                        Expanded(child: Text(tr(context, 'Session: ${session.title}', 'Sesión: ${session.title}'), style: theme.textTheme.bodyMedium)),
                        Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
                      ],
                    ),
                  ),
                if (playing.$1 && current != null) ...[
                  if (session != null) const SizedBox(height: 8),
                  HubInset(
                    onTap: () => openNowPlaying(ref),
                    child: Row(
                      children: [
                        TrackArt(track: current, size: 52),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(playing.$2 ? tr(context, 'Now playing', 'Sonando') : tr(context, 'Paused', 'En pausa'), style: theme.textTheme.labelSmall?.copyWith(color: cs.primary)),
                              Text(current.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleSmall),
                              if (current.artist.isNotEmpty) Text(current.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: playing.$2 ? tr(context, 'Pause', 'Pausa') : tr(context, 'Play', 'Reproducir'),
                          icon: Icon(playing.$2 ? Icons.pause_circle_filled_rounded : Icons.play_circle_fill_rounded, size: 40, color: cs.primary),
                          onPressed: () => ref.read(musicControllerProvider.notifier).toggle(),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          );
        case 'hero':
          final radio = d.mix('system');
          return Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Semantics(
              button: true,
              label: tr(context, 'Play System Radio', 'Reproducir Radio del sistema'),
              child: InkWell(
                borderRadius: BorderRadius.circular(22),
                onTap: () => _playMix(context, ref, radio, tr(context, 'System Radio', 'Radio del sistema')),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [cs.primary, Color.lerp(cs.primary, cs.tertiary, 0.6)!, Color.lerp(cs.tertiary, cs.surface, 0.3)!],
                    ),
                  ),
                  child: ExcludeSemantics(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tr(context, 'YOUR PERSONAL MIX', 'TU MEZCLA PERSONAL'),
                                style: theme.textTheme.labelSmall?.copyWith(color: cs.onPrimary.withValues(alpha: 0.8), letterSpacing: 1.2, fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                tr(context, 'System Radio', 'Radio del sistema'),
                                style: theme.textTheme.headlineSmall?.copyWith(color: cs.onPrimary, fontWeight: FontWeight.w800),
                              ),
                              Text(
                                tr(context, 'A little of everyone’s favourites.', 'Un poco de las favoritas de todos.'),
                                style: theme.textTheme.bodyMedium?.copyWith(color: cs.onPrimary.withValues(alpha: 0.85)),
                              ),
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                decoration: BoxDecoration(color: cs.onPrimary, borderRadius: BorderRadius.circular(20)),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.play_arrow_rounded, size: 18, color: cs.primary),
                                    const SizedBox(width: 4),
                                    Text(
                                      tr(context, 'Start listening', 'Empezar a escuchar'),
                                      style: theme.textTheme.labelLarge?.copyWith(color: cs.primary, fontWeight: FontWeight.w700),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (radio.isNotEmpty)
                          Transform.rotate(
                            angle: 0.08,
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 12)],
                              ),
                              child: TrackArt(track: radio.first, size: 86, radius: 14),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        case 'quick':
          final picks = [...d.mix('onRepeat', limit: 4), ...d.mix('daily', limit: 8)];
          final ids = <String>{};
          picks.retainWhere((t) => ids.add(t.id));
          if (picks.isEmpty) return const SizedBox.shrink();
          final shown = picks.take(8).toList();
          return Padding(
            padding: const EdgeInsets.only(top: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                MxHeading(tr(context, 'Quick picks', 'Selección rápida'), onMore: () => onOpenPage('discover')),
                LayoutBuilder(
                  builder: (context, c) {
                    final two = c.maxWidth > 520;
                    final w = two ? (c.maxWidth - 12) / 2 : c.maxWidth;
                    return Wrap(
                      spacing: 12,
                      children: [
                        for (var i = 0; i < shown.length; i++)
                          SizedBox(
                            width: w,
                            child: MxTrackRow(
                              track: shown[i],
                              onTap: () => mxPlay(context, ref, shown, i, name: tr(context, 'Quick picks', 'Selección rápida')),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
          );
        case 'recent':
          final r = d.recentTracks();
          if (r.isEmpty) return const SizedBox.shrink();
          return MxShelf(
            title: tr(context, 'Recently played', 'Escuchado recientemente'),
            onMore: () => onOpenPage('history'),
            children: [for (var i = 0; i < r.length; i++) MxCard(track: r[i], title: r[i].title, subtitle: r[i].artist, onTap: () => mxPlay(context, ref, r, i))],
          );
        case 'headmates':
          final cards = <Widget>[
            for (final m in members)
              if (!(d.profiles[m.id]?.off ?? false))
                MxCard(
                  title: tr(context, '${m.name}’s mix', 'Mezcla de ${m.name}'),
                  subtitle: tr(context, 'Their favourites', 'Sus favoritas'),
                  icon: Icons.person_rounded,
                  color: d.profiles[m.id]?.color != null ? Color(d.profiles[m.id]!.color!) : memberTint(m),
                  onTap: () {
                    final p = d.profiles[m.id];
                    final mine = [
                      ...d.lib.resolve([...?p?.favorites, ...?p?.comfort, ...?p?.pinned]).where((t) => t.playable),
                      ...d.mix('daily', memberId: m.id, limit: 30),
                    ];
                    final ids = <String>{};
                    mine.retainWhere((t) => ids.add(t.id));
                    _playMix(context, ref, mine, tr(context, '${m.name}’s mix', 'Mezcla de ${m.name}'));
                  },
                ),
            MxCard(
              title: tr(context, 'Shared favourites', 'Favoritas compartidas'),
              subtitle: tr(context, 'Played by more than one', 'De más de uno'),
              icon: Icons.diversity_3_rounded,
              color: cs.tertiary,
              onTap: () => _playMix(context, ref, d.mix('shared'), tr(context, 'Shared favourites', 'Favoritas compartidas')),
            ),
            MxCard(
              title: tr(context, 'Music memories', 'Recuerdos musicales'),
              subtitle: tr(context, 'Songs tied to moments', 'Canciones y momentos'),
              icon: Icons.bookmark_rounded,
              color: cs.secondary,
              onTap: () => onOpenPage('memories'),
            ),
          ];
          return MxShelf(title: tr(context, 'Made for your headmates', 'Para tus headmates'), onMore: () => onOpenPage('headmates'), children: cards);
        case 'forgotten':
          final f = d.mix('rediscover', limit: 15);
          if (f.isEmpty) return const SizedBox.shrink();
          return MxShelf(
            title: tr(context, 'Forgotten favourites', 'Favoritas olvidadas'),
            subtitle: tr(context, 'You used to play these a lot', 'Antes las escuchabas mucho'),
            children: [for (var i = 0; i < f.length; i++) MxCard(track: f[i], title: f[i].title, subtitle: f[i].artist, onTap: () => mxPlay(context, ref, f, i))],
          );
        case 'replayed':
          final f = d.mix('onRepeat', limit: 15);
          if (f.isEmpty) return const SizedBox.shrink();
          return MxShelf(
            title: tr(context, 'On repeat', 'En bucle'),
            children: [for (var i = 0; i < f.length; i++) MxCard(track: f[i], title: f[i].title, subtitle: f[i].artist, onTap: () => mxPlay(context, ref, f, i))],
          );
        case 'newlyAdded':
          final f = [...d.lib.tracks]..sort((a, b) => b.addedAt.compareTo(a.addedAt));
          final l = f.take(15).toList();
          if (l.isEmpty) return const SizedBox.shrink();
          return MxShelf(
            title: tr(context, 'Recently added', 'Añadidas recientemente'),
            onMore: () => onOpenPage('library'),
            children: [for (var i = 0; i < l.length; i++) MxCard(track: l[i], title: l[i].title, subtitle: l[i].artist, onTap: () => mxPlay(context, ref, l, i))],
          );
        case 'playlists':
          final pls = [
            for (final p in d.lib.playlists)
              if (!p.archived) p,
          ]..sort((a, b) => (b.updatedAt ?? DateTime(0)).compareTo(a.updatedAt ?? DateTime(0)));
          if (pls.isEmpty) return const SizedBox.shrink();
          return MxShelf(
            title: tr(context, 'Your playlists', 'Tus listas'),
            onMore: () => onOpenPage('playlists'),
            children: [
              for (final p in pls.take(12))
                MxCard(
                  title: p.name,
                  subtitle: p.smart ? tr(context, 'Smart playlist', 'Lista inteligente') : tr(context, '${p.trackIds.length} songs', '${p.trackIds.length} canciones'),
                  track: p.smart ? null : d.lib.resolve(p.trackIds).firstOrNull,
                  icon: p.smart ? Icons.auto_awesome_rounded : Icons.queue_music_rounded,
                  color: p.color == null ? null : Color(p.color!),
                  onTap: () => showMxPlaylist(context, p.id),
                ),
            ],
          );
        case 'onThisDay':
          if (!d.settings.memories) return const SizedBox.shrink();
          final otd = onThisDay(d.events, d.now);
          if (otd.isEmpty) return const SizedBox.shrink();
          final byKey = {for (final t in d.lib.tracks) trackKey(t.title, t.artist): t};
          final tracks = [for (final (_, e) in otd) ?(d.lib.track(e.trackId) ?? byKey[e.key])];
          if (tracks.isEmpty) return const SizedBox.shrink();
          return MxShelf(
            title: tr(context, 'On this day', 'Un día como hoy'),
            subtitle: tr(context, 'What you played on this date before', 'Lo que escuchabas esta fecha antes'),
            onMore: () => onOpenPage('memories'),
            children: [
              for (var i = 0; i < tracks.length; i++)
                MxCard(track: tracks[i], title: tracks[i].title, badge: '${otd[i].$1}y', subtitle: tracks[i].artist, onTap: () => mxPlay(context, ref, tracks, i)),
            ],
          );
        case 'inbox':
          final recs = ref.watch(musicRecsProvider);
          final mine = [
            for (final r in recs)
              if (!r.seen && (r.to.isEmpty || r.to.any(d.listeners.contains))) r,
          ];
          if (mine.isEmpty) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(top: 18),
            child: HubInset(
              onTap: () => onOpenPage('inbox'),
              child: Row(
                children: [
                  const HubIconBadge(Icons.mark_email_unread_rounded, size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      tr(context, '${mine.length} song${mine.length == 1 ? '' : 's'} waiting in the music inbox', '${mine.length} canción(es) esperando en el buzón'),
                      style: theme.textTheme.bodyLarge,
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
                ],
              ),
            ),
          );
      }
      return const SizedBox.shrink();
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 4, 16, 120 + NavBarInset.of(context)),
      children: [
        if (d.settings.greeting)
          Row(
            children: [
              Expanded(
                child: Text(first == null ? _greeting(context, d.now.hour) : '${_greeting(context, d.now.hour)}, $first', style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
              ),
              IconButton(tooltip: tr(context, 'Arrange this page', 'Organizar esta página'), icon: const Icon(Icons.tune_rounded), onPressed: () => showHomeArrange(context)),
            ],
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: ListeningAsChip(listeners: d.listeners),
        ),
        for (final s in d.settings.homeOrder) section(s),
      ],
    );
  }
}

/// Reorder and hide home sections.
Future<void> showHomeArrange(BuildContext context) => PrismSheet.show<void>(context: context, builder: (_) => const _HomeArrange());

String homeSectionLabel(BuildContext c, String k) => switch (k) {
  'now' => tr(c, 'Now playing', 'Sonando ahora'),
  'hero' => tr(c, 'System Radio', 'Radio del sistema'),
  'quick' => tr(c, 'Quick picks', 'Selección rápida'),
  'recent' => tr(c, 'Recently played', 'Escuchado recientemente'),
  'headmates' => tr(c, 'Made for your headmates', 'Para tus headmates'),
  'forgotten' => tr(c, 'Forgotten favourites', 'Favoritas olvidadas'),
  'replayed' => tr(c, 'On repeat', 'En bucle'),
  'newlyAdded' => tr(c, 'Recently added', 'Añadidas recientemente'),
  'playlists' => tr(c, 'Your playlists', 'Tus listas'),
  'onThisDay' => tr(c, 'On this day', 'Un día como hoy'),
  'inbox' => tr(c, 'Music inbox', 'Buzón de música'),
  _ => k,
};

class _HomeArrange extends ConsumerWidget {
  const _HomeArrange();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(mxSettingsProvider);
    final order = s.homeOrder;
    final hidden = s.homeHidden;
    return SizedBox(
      height: 520,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(tr(context, 'Drag to reorder. Switch off what you don’t want.', 'Arrastra para reordenar. Desactiva lo que no quieras.'), style: Theme.of(context).textTheme.bodySmall),
          ),
          Expanded(
            child: ReorderableListView(
              buildDefaultDragHandles: true,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              onReorder: (a, b) {
                final l = [...order];
                final x = l.removeAt(a);
                l.insert(b > a ? b - 1 : b, x);
                saveMxSettings(ref, {'home': l});
              },
              children: [
                for (final k in order)
                  PrismSwitchRow(
                    key: ValueKey(k),
                    title: homeSectionLabel(context, k),
                    value: !hidden.contains(k),
                    onChanged: (v) => saveMxSettings(ref, {
                      'homeHidden': v
                          ? [
                              for (final x in hidden)
                                if (x != k) x,
                            ]
                          : [...hidden, k],
                    }),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────────── Discover ─────────────────────────────

class MxDiscoverPage extends ConsumerWidget {
  const MxDiscoverPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final d = _MxData(ref);
    final members = hmMembers(ref);
    final tint = [cs.primary, cs.tertiary, cs.secondary];
    final genres = <String, int>{};
    final decades = <int, int>{};
    for (final t in d.lib.tracks) {
      if (t.genre.isNotEmpty) genres[t.genre] = (genres[t.genre] ?? 0) + 1;
      if (t.year != null) decades[t.year! ~/ 10 * 10] = (decades[t.year! ~/ 10 * 10] ?? 0) + 1;
    }
    final now = DateTime.now();
    final topArtists = mxStats(d.events, DateTime(now.year, now.month - 3, now.day), now.add(const Duration(days: 1))).artists.take(8).toList();
    final hourName = now.hour < 12
        ? tr(context, 'Morning', 'Mañana')
        : now.hour < 18
        ? tr(context, 'Afternoon', 'Tarde')
        : tr(context, 'Night', 'Noche');
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 4, 16, 120 + NavBarInset.of(context)),
      children: [
        Text(
          tr(context, 'Mixes made from your own library and listening. They change every day.', 'Mezclas hechas con tu biblioteca y tus escuchas. Cambian cada día.'),
          style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
        ),
        MxShelf(
          title: tr(context, 'Mixes for today', 'Mezclas de hoy'),
          children: [
            for (final (i, (k, en, es, ben, bes)) in mxMixKinds.indexed)
              MxCard(
                title: k == 'timeOfDay' ? '$hourName ${tr(context, 'Mix', 'Mezcla')}' : tr(context, en, es),
                subtitle: tr(context, ben, bes),
                icon: switch (k) {
                  'daily' => Icons.today_rounded,
                  'system' => Icons.radio_rounded,
                  'shared' => Icons.diversity_3_rounded,
                  'comfort' => Icons.spa_rounded,
                  'timeOfDay' => now.hour < 18 ? Icons.wb_sunny_rounded : Icons.nights_stay_rounded,
                  'rediscover' => Icons.replay_rounded,
                  'unplayed' => Icons.explore_rounded,
                  'recentAdds' => Icons.fiber_new_rounded,
                  _ => Icons.repeat_rounded,
                },
                color: tint[i % 3],
                onTap: () => _playMix(context, ref, d.mix(k), tr(context, en, es)),
              ),
          ],
        ),
        if (members.length > 1)
          MxShelf(
            title: tr(context, 'Through someone else’s ears', 'Con los oídos de otro'),
            subtitle: tr(context, 'Another headmate’s favourites you haven’t played', 'Favoritas de otro headmate que no has escuchado'),
            children: [
              for (final m in members)
                if (!d.listeners.contains(m.id))
                  MxCard(
                    title: m.name,
                    subtitle: tr(context, 'Their picks', 'Sus elecciones'),
                    icon: Icons.hearing_rounded,
                    color: memberTint(m),
                    onTap: () {
                      final heardByMe = {
                        for (final e in d.events)
                          if (e.members.any(d.listeners.contains)) e.key,
                      };
                      final theirs = [
                        ...d.lib.resolve([...?d.profiles[m.id]?.favorites, ...?d.profiles[m.id]?.pinned]),
                        ...d.mix('onRepeat', memberId: m.id),
                      ];
                      final ids = <String>{};
                      final out = [
                        for (final t in theirs)
                          if (t.playable && !heardByMe.contains(trackKey(t.title, t.artist)) && ids.add(t.id)) t,
                      ];
                      _playMix(context, ref, out, tr(context, 'Through ${m.name}’s ears', 'Con los oídos de ${m.name}'));
                    },
                  ),
            ],
          ),
        if (topArtists.isNotEmpty)
          MxShelf(
            title: tr(context, 'Artist radio', 'Radio de artista'),
            height: 150,
            children: [for (final a in topArtists) MxCard(title: a.label, size: 104, icon: Icons.person_rounded, color: cs.secondary, onTap: () => showArtistPage(context, a.label))],
          ),
        if (genres.isNotEmpty) ...[
          MxHeading(tr(context, 'Genres', 'Géneros'), top: 18),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final g in (genres.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).take(20))
                PrismChip(
                  label: g.key,
                  selected: false,
                  onTap: () => _playMix(
                    context,
                    ref,
                    [
                      for (final t in d.lib.tracks)
                        if (t.playable && t.genre == g.key) t,
                    ]..shuffle(),
                    g.key,
                  ),
                ),
            ],
          ),
        ],
        if (decades.isNotEmpty) ...[
          MxHeading(tr(context, 'By decade', 'Por década'), top: 18),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final dec in decades.keys.toList()..sort())
                PrismChip(
                  label: "${dec}s",
                  selected: false,
                  onTap: () => _playMix(
                    context,
                    ref,
                    [
                      for (final t in d.lib.tracks)
                        if (t.playable && t.year != null && t.year! ~/ 10 * 10 == dec) t,
                    ]..shuffle(),
                    "${dec}s",
                  ),
                ),
            ],
          ),
        ],
        MxHeading(
          tr(context, 'Explore elsewhere', 'Explorar en otros sitios'),
          top: 18,
          subtitle: tr(context, 'Opens the service’s own search for artists you like.', 'Abre la búsqueda del servicio para artistas que te gustan.'),
        ),
        for (final a in topArtists.take(3))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(tr(context, 'Like ${a.label}:', 'Como ${a.label}:'), style: theme.textTheme.bodyMedium),
                for (final s in mxSources)
                  if (s.caps.searchOut && s.key != 'youtube') HubPill(s.name, icon: s.icon, onTap: () => openMusicLink(context, s.searchUri('${a.label} radio').toString())),
              ],
            ),
          ),
        if (topArtists.isEmpty) Text(tr(context, 'Listen to a few songs and suggestions appear here.', 'Escucha algunas canciones y aparecerán sugerencias aquí.'), style: theme.textTheme.bodySmall),
        const SizedBox(height: 12),
        Text(
          tr(context, 'How adventurous mixes are, and artists to leave out, are in Music settings.', 'Lo atrevidas que son las mezclas y los artistas a excluir están en los ajustes de Música.'),
          style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
        ),
      ],
    );
  }
}

// ───────────────────────────── Search ─────────────────────────────

class MxSearchPage extends ConsumerStatefulWidget {
  const MxSearchPage({super.key});
  @override
  ConsumerState<MxSearchPage> createState() => _MxSearchPageState();
}

class _MxSearchPageState extends ConsumerState<MxSearchPage> {
  final _q = TextEditingController();
  String? _source;
  bool _favs = false;
  String _played = 'any';

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  void _remember(String q) {
    final s = ref.read(mxSettingsProvider).record?.strings('searches') ?? const <String>[];
    if (q.trim().length < 2) return;
    saveMxSettings(ref, {
      'searches': [q.trim(), ...s.where((x) => x != q.trim())].take(10).toList(),
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final d = _MxData(ref);
    final q = _q.text.trim().toLowerCase();
    final names = ref.watch(memberNameMapProvider);
    final history = d.settings.record?.strings('searches') ?? const <String>[];
    final playedKeys = {for (final e in d.events) e.key};
    final link = detectSource(_q.text);

    bool match(String s) => s.toLowerCase().contains(q);
    final songs = q.isEmpty
        ? <Track>[]
        : [
            for (final t in d.lib.tracks)
              if ((match(t.title) || match(t.artist) || match(t.album) || match(t.genre) || t.tags.any(match) || match(t.note ?? '')) &&
                  (_source == null || t.source == _source) &&
                  (!_favs || t.favorite) &&
                  (_played == 'any' || (_played == 'yes') == playedKeys.contains(trackKey(t.title, t.artist))))
                t,
          ];
    final artists = q.isEmpty
        ? <String>[]
        : {
            for (final t in d.lib.tracks)
              for (final a in splitArtists(t.artist))
                if (match(a)) a,
            for (final e in d.events)
              for (final a in splitArtists(e.artist))
                if (match(a)) a,
          }.toList();
    final albums = q.isEmpty
        ? <(String, String)>[]
        : {
            for (final t in d.lib.tracks)
              if (t.album.isNotEmpty && match(t.album)) (t.album, t.artist),
          }.toList();
    final pls = q.isEmpty
        ? []
        : [
            for (final p in d.lib.playlists)
              if (match(p.name) || match(p.description)) p,
          ];
    final libKeys = {for (final t in d.lib.tracks) trackKey(t.title, t.artist)};
    final heard = q.isEmpty
        ? <ListenEvent>[]
        : {
            for (final e in d.events)
              if (!libKeys.contains(e.key) && (match(e.title) || match(e.artist))) e.key: e,
          }.values.take(20).toList();
    final people = q.isEmpty
        ? <String>[]
        : [
            for (final p in d.profiles.values)
              if (!p.off && ([...p.artists, ...p.genres, ...p.albums].any(match) || match(p.bio ?? ''))) p.memberId,
          ];
    final memories = q.isEmpty
        ? []
        : [
            for (final m in ref.watch(musicMemoriesProvider))
              if (match(m.title) || match(m.body ?? '') || match(m.trackTitle)) m,
          ];

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 4, 16, 120 + NavBarInset.of(context)),
      children: [
        PrismTextField(
          controller: _q,
          hintText: tr(context, 'Songs, artists, albums, playlists, or paste a link', 'Canciones, artistas, álbumes, listas, o pega un enlace'),
          prefixIcon: const Icon(Icons.search_rounded),
          onChanged: (_) => setState(() {}),
          onSubmitted: _remember,
        ),
        const SizedBox(height: 8),
        if (link != null)
          HubInset(
            onTap: () => showAddLink(context, url: _q.text.trim()),
            child: Row(
              children: [
                Icon(mxSource(link).icon, color: mxSource(link).color),
                const SizedBox(width: 10),
                Expanded(child: Text(tr(context, 'Add this ${mxSource(link).name} link to your library', 'Añadir este enlace de ${mxSource(link).name} a tu biblioteca'))),
                const Icon(Icons.add_rounded),
              ],
            ),
          ),
        if (q.isEmpty) ...[
          if (history.isNotEmpty) ...[
            MxHeading(tr(context, 'Recent searches', 'Búsquedas recientes'), top: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final h in history) PrismChip(label: h, selected: false, onTap: () => setState(() => _q.text = h)),
                HubPill(tr(context, 'Clear', 'Borrar'), icon: Icons.close_rounded, onTap: () => saveMxSettings(ref, {'searches': null})),
              ],
            ),
          ],
          MxHeading(tr(context, 'Browse', 'Explorar'), top: 16),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final g in {
                for (final t in d.lib.tracks)
                  if (t.genre.isNotEmpty) t.genre,
              }.take(16))
                PrismChip(label: g, selected: false, onTap: () => setState(() => _q.text = g)),
              for (final a in {
                for (final t in d.lib.tracks)
                  if (t.artist.isNotEmpty) splitArtists(t.artist).first,
              }.take(12))
                PrismChip(label: a, selected: false, onTap: () => setState(() => _q.text = a)),
            ],
          ),
        ] else ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                PrismChip(label: tr(context, 'Favourites', 'Favoritas'), selected: _favs, onTap: () => setState(() => _favs = !_favs)),
                const SizedBox(width: 6),
                PrismChip(label: tr(context, 'Played before', 'Escuchadas'), selected: _played == 'yes', onTap: () => setState(() => _played = _played == 'yes' ? 'any' : 'yes')),
                const SizedBox(width: 6),
                PrismChip(label: tr(context, 'Never played', 'Sin escuchar'), selected: _played == 'no', onTap: () => setState(() => _played = _played == 'no' ? 'any' : 'no')),
                for (final s in {for (final t in d.lib.tracks) t.source}) ...[
                  const SizedBox(width: 6),
                  PrismChip(label: sourceName(s), selected: _source == s, onTap: () => setState(() => _source = _source == s ? null : s)),
                ],
              ],
            ),
          ),
          if (songs.isNotEmpty) ...[
            MxHeading(tr(context, 'Songs', 'Canciones'), top: 14),
            for (var i = 0; i < songs.length && i < 50; i++)
              MxTrackRow(
                track: songs[i],
                onTap: () {
                  _remember(_q.text);
                  mxPlay(context, ref, songs, i);
                },
              ),
          ],
          if (artists.isNotEmpty) ...[
            MxHeading(tr(context, 'Artists', 'Artistas'), top: 14),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [for (final a in artists.take(20)) HubPill(a, icon: Icons.person_rounded, onTap: () => showArtistPage(context, a))],
            ),
          ],
          if (albums.isNotEmpty) ...[
            MxHeading(tr(context, 'Albums', 'Álbumes'), top: 14),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [for (final (al, ar) in albums.take(20)) HubPill(al, icon: Icons.album_rounded, onTap: () => showAlbumPage(context, al, ar))],
            ),
          ],
          if (pls.isNotEmpty) ...[
            MxHeading(tr(context, 'Playlists', 'Listas'), top: 14),
            for (final p in pls) ListTileLike(icon: Icons.queue_music_rounded, label: p.name, onTap: () => showMxPlaylist(context, p.id)),
          ],
          if (people.isNotEmpty) ...[
            MxHeading(tr(context, 'Headmates who like this', 'Headmates a quienes les gusta'), top: 14),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [for (final m in people) HubPill(names[m] ?? '?', icon: Icons.person_pin_rounded, onTap: () => showMusicProfile(context, m))],
            ),
          ],
          if (memories.isNotEmpty) ...[MxHeading(tr(context, 'Memories', 'Recuerdos'), top: 14), for (final m in memories) MemoryTile(memory: m)],
          if (heard.isNotEmpty) ...[
            MxHeading(tr(context, 'In your history', 'En tu historial'), top: 14, subtitle: tr(context, 'Heard elsewhere, not in your library', 'Escuchadas en otro sitio, no en tu biblioteca')),
            for (final e in heard) ListTileLike(icon: mxSource(e.source).icon, label: e.title, subtitle: [e.artist, sourceName(e.source)].where((x) => x.isNotEmpty).join(' · '), onTap: () {}),
          ],
          if (songs.isEmpty && artists.isEmpty && albums.isEmpty && pls.isEmpty && heard.isEmpty && people.isEmpty && memories.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 18),
              child: Text(tr(context, 'Nothing in your library matches.', 'Nada en tu biblioteca coincide.'), style: theme.textTheme.bodyMedium),
            ),
          YouTubeSearchSection(query: _q.text.trim()),
          MxHeading(tr(context, 'Search on', 'Buscar en'), top: 18),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final s in mxSources)
                if (s.caps.searchOut)
                  HubPill(
                    s.name,
                    icon: s.icon,
                    onTap: () {
                      _remember(_q.text);
                      openMusicLink(context, s.searchUri(_q.text.trim()).toString());
                    },
                  ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            tr(
              context,
              'These open the service’s own search. Found something? Copy its link and paste it here to save it.',
              'Esto abre la búsqueda del propio servicio. ¿Encontraste algo? Copia su enlace y pégalo aquí para guardarlo.',
            ),
            style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
          ),
        ],
      ],
    );
  }
}
