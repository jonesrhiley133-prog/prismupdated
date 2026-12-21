import 'package:intl/intl.dart';

import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/music/hub/mx_data.dart';
import 'package:prism_plurality/features/music/hub/mx_people.dart';
import 'package:prism_plurality/features/music/hub/mx_sources.dart';
import 'package:prism_plurality/features/music/hub/mx_widgets.dart';
import 'package:prism_plurality/features/music/models/music_models.dart';
import 'package:prism_plurality/features/music/services/music_library.dart';
import 'package:prism_plurality/features/music/views/music_screen.dart';
import 'package:prism_plurality/features/music/views/music_widgets.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';

Future<void> showSongPage(BuildContext context, String trackId) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (_, scroll) => _SongPage(id: trackId, scroll: scroll),
);

Future<void> showArtistPage(BuildContext context, String artist) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (_, scroll) => _ArtistPage(artist: artist, scroll: scroll),
);

Future<void> showAlbumPage(BuildContext context, String album, String artist) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (_, scroll) => _AlbumPage(album: album, artist: artist, scroll: scroll),
);

/// Listening figures shared by song, artist and album pages.
class _ListenFacts extends ConsumerWidget {
  const _ListenFacts({required this.events});
  final List<ListenEvent> events;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final df = DateFormat.yMMMd(context.dateLocale);
    final names = ref.watch(memberNameMapProvider);
    if (events.isEmpty) {
      return Text(tr(context, 'No listening recorded yet.', 'Aún no hay escuchas registradas.'), style: theme.textTheme.bodySmall);
    }
    final sorted = [...events]..sort((a, b) => a.start.compareTo(b.start));
    final ms = events.fold<int>(0, (a, e) => a + e.effectiveMs);
    final per = <String, int>{};
    for (final e in events) {
      for (final m in e.members) {
        per[m] = (per[m] ?? 0) + 1;
      }
    }
    final top = per.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    Widget fact(String v, String l) => Expanded(
      child: HubInset(
        child: Column(
          children: [
            Text(v, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            Text(l, textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [fact('${events.length}', tr(context, 'listens', 'escuchas')), const SizedBox(width: 8), fact(formatListenTime(ms), tr(context, 'listened', 'escuchado'))]),
        const SizedBox(height: 8),
        Text('${tr(context, 'First heard', 'Primera vez')}: ${df.format(sorted.first.start)} · ${tr(context, 'Last', 'Última')}: ${df.format(sorted.last.start)}', style: theme.textTheme.bodySmall),
        if (top.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 6, children: [for (final e in top.take(8)) HubPill('${names[e.key] ?? '?'} · ${e.value}', icon: Icons.headphones_rounded)]),
        ],
      ],
    );
  }
}

class _SongPage extends ConsumerWidget {
  const _SongPage({required this.id, required this.scroll});
  final String id;
  final ScrollController scroll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final lib = ref.watch(musicLibraryProvider).value ?? const MusicLibrary();
    final t = lib.track(id);
    if (t == null) return const SizedBox.shrink();
    final key = trackKey(t.title, t.artist);
    final events = [
      for (final e in ref.watch(listenEventsProvider))
        if (e.trackId == id || e.key == key) e,
    ];
    final ctx = SmartContext(events: ref.watch(listenEventsProvider), profiles: ref.watch(musicProfilesProvider), now: DateTime.now());
    final playlists = [
      for (final p in lib.playlists)
        if (playlistTracks(lib, p, ctx).any((x) => x.id == id)) p,
    ];
    final profiles = ref.watch(musicProfilesProvider);
    final names = ref.watch(memberNameMapProvider);
    final memories = [
      for (final m in ref.watch(musicMemoriesProvider))
        if (m.trackId == id) m,
    ];
    final versions = [
      for (final x in lib.tracks)
        if (x.id != id && trackKey(x.title, x.artist) == key) x,
    ];
    final heldBy = <String, List<String>>{};
    for (final p in profiles.values) {
      for (final (field, en, es) in profileTrackFields) {
        if (p.record.strings(field).contains(id) || (field == 'theme' && p.themeSong == id)) {
          heldBy.putIfAbsent(p.memberId, () => []).add(tr(context, en, es));
        }
      }
    }
    return ListView(
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
      children: [
        Center(child: TrackArt(track: t, size: 200, radius: 20)),
        const SizedBox(height: 14),
        Text(
          t.title,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        if (t.artist.isNotEmpty)
          Center(
            child: TextButtonLike(label: t.artist, onTap: () => showArtistPage(context, splitArtists(t.artist).first)),
          ),
        if (t.album.isNotEmpty)
          Center(
            child: TextButtonLike(label: t.album, onTap: () => showAlbumPage(context, t.album, t.artist)),
          ),
        const SizedBox(height: 4),
        Center(
          child: Wrap(
            spacing: 8,
            children: [
              SourceMark(t.source, label: true),
              if (t.durationMs > 0) Text(formatTrackTime(t.duration), style: theme.textTheme.labelSmall),
              if (t.year != null) Text('${t.year}', style: theme.textTheme.labelSmall),
              if (t.genre.isNotEmpty) Text(t.genre, style: theme.textTheme.labelSmall),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: PrismButton(
                label: t.playable ? tr(context, 'Play', 'Reproducir') : tr(context, 'Open in ${mxSource(t.source).name}', 'Abrir en ${mxSource(t.source).name}'),
                tone: PrismButtonTone.filled,
                expanded: true,
                onPressed: () => mxPlay(context, ref, [t], 0),
              ),
            ),
            const SizedBox(width: 8),
            PrismButton(label: t.favorite ? context.l10n.musUnfavorite : context.l10n.musFavorite, onPressed: () => ref.read(musicLibraryProvider.notifier).toggleFavorite(t.id)),
          ],
        ),
        if (versions.isNotEmpty) ...[
          HmLabelText(tr(context, 'Also in your library', 'También en tu biblioteca')),
          for (final v in versions) MxTrackRow(track: v, subtitle: mxSource(v.source).name, onTap: () => mxPlay(context, ref, [v], 0)),
        ],
        HmLabelText(tr(context, 'Your listening', 'Tus escuchas')),
        _ListenFacts(events: events),
        if (heldBy.isNotEmpty) ...[
          HmLabelText(tr(context, 'Special to', 'Especial para')),
          for (final e in heldBy.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text('${names[e.key] ?? '?'} — ${e.value.join(', ')}', style: theme.textTheme.bodyMedium),
            ),
        ],
        if (playlists.isNotEmpty) ...[
          HmLabelText(tr(context, 'In playlists', 'En listas')),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [for (final p in playlists) HubPill(p.name, icon: Icons.queue_music_rounded, onTap: () => showPlaylist(context, p.id))],
          ),
        ],
        if (t.note != null && t.note!.isNotEmpty) ...[HmLabelText(tr(context, 'Notes', 'Notas')), Text(t.note!)],
        if (t.tags.isNotEmpty) ...[
          HmLabelText(tr(context, 'Tags', 'Etiquetas')),
          Wrap(spacing: 6, runSpacing: 6, children: [for (final x in t.tags) HubPill('#$x')]),
        ],
        HmLabelText(tr(context, 'Memories', 'Recuerdos')),
        for (final m in memories) MemoryTile(memory: m),
        HubDashedButton(
          label: tr(context, 'Add a memory', 'Añadir un recuerdo'),
          icon: Icons.bookmark_add_outlined,
          onTap: () => showMemoryEditor(context, trackId: id),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: PrismButton(
                label: tr(context, 'Recommend', 'Recomendar'),
                expanded: true,
                onPressed: () => showRecommend(context, trackId: id),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: PrismButton(label: tr(context, 'Edit', 'Editar'), expanded: true, onPressed: () => showTrackEditor(context, id)),
            ),
          ],
        ),
        if (t.url != null && !t.byAddress) ...[
          const SizedBox(height: 8),
          Text(
            tr(
              context,
              'Plays in ${mxSource(t.source).name}. Prism can’t time listening there, so log it by hand in History if you want it counted.',
              'Se reproduce en ${mxSource(t.source).name}. Prism no puede cronometrar la escucha ahí; regístrala a mano en Historial si quieres que cuente.',
            ),
            style: theme.textTheme.bodySmall,
          ),
        ],
      ],
    );
  }
}

/// A section label for sheets.
class HmLabelText extends StatelessWidget {
  const HmLabelText(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 8),
      child: Text(
        text.toUpperCase(),
        style: theme.textTheme.labelMedium?.copyWith(letterSpacing: 1.1, fontWeight: FontWeight.w700, color: theme.colorScheme.onSurfaceVariant),
      ),
    );
  }
}

class _ArtistPage extends ConsumerWidget {
  const _ArtistPage({required this.artist, required this.scroll});
  final String artist;
  final ScrollController scroll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final lib = ref.watch(musicLibraryProvider).value ?? const MusicLibrary();
    final a = artist.toLowerCase();
    bool by(String s) => splitArtists(s).any((x) => x.toLowerCase() == a);
    final tracks = [
      for (final t in lib.tracks)
        if (by(t.artist)) t,
    ];
    final events = [
      for (final e in ref.watch(listenEventsProvider))
        if (by(e.artist)) e,
    ];
    final plays = <String, int>{};
    for (final e in events) {
      plays[e.key] = (plays[e.key] ?? 0) + 1;
    }
    tracks.sort((x, y) => (plays[trackKey(y.title, y.artist)] ?? 0).compareTo(plays[trackKey(x.title, x.artist)] ?? 0));
    final albums = <String>{
      for (final t in tracks)
        if (t.album.isNotEmpty) t.album,
    };
    final sources = {for (final t in tracks) t.source};
    final notInLib = <String, String>{};
    for (final e in events) {
      if (!tracks.any((t) => trackKey(t.title, t.artist) == e.key)) notInLib[e.key] = e.title;
    }
    return ListView(
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
      children: [
        Center(child: tracks.isEmpty ? const HubIconBadge(Icons.person_rounded, size: 120) : TrackArt(track: tracks.first, size: 160, radius: 80)),
        const SizedBox(height: 12),
        Text(
          artist,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        Center(child: Wrap(spacing: 8, children: [for (final s in sources) SourceMark(s, label: true)])),
        const SizedBox(height: 12),
        if (tracks.any((t) => t.playable))
          PrismButton(
            label: tr(context, 'Shuffle $artist', 'Aleatorio: $artist'),
            tone: PrismButtonTone.filled,
            expanded: true,
            onPressed: () => mxShuffle(ref, tracks, name: artist),
          ),
        HmLabelText(tr(context, 'Your listening', 'Tus escuchas')),
        _ListenFacts(events: events),
        HmLabelText(tr(context, 'Songs', 'Canciones')),
        if (tracks.isEmpty) Text(tr(context, 'None in your library.', 'Ninguna en tu biblioteca.'), style: theme.textTheme.bodySmall),
        for (var i = 0; i < tracks.length; i++)
          MxTrackRow(
            track: tracks[i],
            subtitle: [if (tracks[i].album.isNotEmpty) tracks[i].album, '${plays[trackKey(tracks[i].title, tracks[i].artist)] ?? 0}×'].join(' · '),
            onTap: () => mxPlay(context, ref, tracks, i, name: artist),
          ),
        if (notInLib.isNotEmpty) ...[
          HmLabelText(tr(context, 'Heard elsewhere', 'Escuchadas en otro sitio')),
          for (final t in notInLib.values.take(20)) Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('• $t')),
        ],
        if (albums.isNotEmpty) ...[
          HmLabelText(tr(context, 'Albums', 'Álbumes')),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [for (final al in albums) HubPill(al, icon: Icons.album_rounded, onTap: () => showAlbumPage(context, al, artist))],
          ),
        ],
        HmLabelText(tr(context, 'Find more', 'Buscar más')),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final s in mxSources)
              if (s.caps.searchOut) HubPill(s.name, icon: s.icon, onTap: () => openMusicLink(context, s.searchUri(artist).toString())),
          ],
        ),
      ],
    );
  }
}

class _AlbumPage extends ConsumerWidget {
  const _AlbumPage({required this.album, required this.artist, required this.scroll});
  final String album;
  final String artist;
  final ScrollController scroll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final lib = ref.watch(musicLibraryProvider).value ?? const MusicLibrary();
    final al = album.toLowerCase();
    final tracks = [
      for (final t in lib.tracks)
        if (t.album.toLowerCase() == al) t,
    ];
    final events = [
      for (final e in ref.watch(listenEventsProvider))
        if (e.album.toLowerCase() == al) e,
    ];
    final heard = {for (final e in events) e.key};
    final done = tracks.where((t) => heard.contains(trackKey(t.title, t.artist))).length;
    final total = tracks.fold<int>(0, (a, t) => a + t.durationMs);
    return ListView(
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
      children: [
        Center(child: tracks.isEmpty ? const HubIconBadge(Icons.album_rounded, size: 120) : TrackArt(track: tracks.first, size: 200, radius: 16)),
        const SizedBox(height: 12),
        Text(
          album,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        if (artist.isNotEmpty)
          Center(
            child: TextButtonLike(label: artist, onTap: () => showArtistPage(context, splitArtists(artist).first)),
          ),
        Center(
          child: Text(
            [
              tr(context, '${tracks.length} songs', '${tracks.length} canciones'),
              if (total > 0) formatTrackTime(Duration(milliseconds: total)),
              if (tracks.isNotEmpty) tr(context, '$done of ${tracks.length} heard', '$done de ${tracks.length} escuchadas'),
            ].join(' · '),
            style: theme.textTheme.bodySmall,
          ),
        ),
        const SizedBox(height: 12),
        if (tracks.any((t) => t.playable))
          PrismButton(
            label: tr(context, 'Play album', 'Reproducir álbum'),
            tone: PrismButtonTone.filled,
            expanded: true,
            onPressed: () => mxPlay(context, ref, tracks, 0, name: album),
          ),
        HmLabelText(tr(context, 'Tracks', 'Pistas')),
        for (var i = 0; i < tracks.length; i++)
          MxTrackRow(
            track: tracks[i],
            leading: Icon(heard.contains(trackKey(tracks[i].title, tracks[i].artist)) ? Icons.check_circle_rounded : Icons.circle_outlined, size: 16, color: theme.colorScheme.primary),
            onTap: () => mxPlay(context, ref, tracks, i, name: album),
          ),
        HmLabelText(tr(context, 'Your listening', 'Tus escuchas')),
        _ListenFacts(events: events),
      ],
    );
  }
}
