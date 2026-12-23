import 'dart:typed_data';
import 'package:prism_plurality/shared/widgets/member_dropdown.dart';
import 'dart:io';

import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;

import 'package:prism_plurality/features/headmates/headmate_tools.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/music/hub/mx_connect.dart';
import 'package:prism_plurality/features/music/hub/mx_data.dart';
import 'package:prism_plurality/features/music/hub/mx_theme_switch.dart' show ThemeOnSwitch;
import 'package:prism_plurality/features/music/hub/mx_device.dart';
import 'package:prism_plurality/features/music/hub/mx_external.dart';
import 'package:prism_plurality/features/music/hub/mx_youtube.dart';
import 'package:prism_plurality/features/music/hub/mx_history.dart';
import 'package:prism_plurality/features/music/hub/mx_import_parse.dart';
import 'package:prism_plurality/features/music/hub/mx_people.dart';
import 'package:prism_plurality/features/music/hub/mx_song.dart';
import 'package:prism_plurality/features/music/hub/mx_sources.dart';
import 'package:prism_plurality/features/music/hub/mx_tracker.dart';
import 'package:prism_plurality/features/music/hub/mx_widgets.dart';
import 'package:prism_plurality/features/music/models/music_models.dart';
import 'package:prism_plurality/features/music/services/music_library.dart';
import 'package:prism_plurality/features/music/services/music_player.dart';
import 'package:prism_plurality/features/music/views/music_screen.dart';
import 'package:prism_plurality/features/music/views/music_widgets.dart';
import 'package:prism_plurality/features/music/views/now_playing_screen.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/share_file.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_popup_menu.dart';
import 'package:prism_plurality/shared/widgets/prism_spinner.dart';

// ───────────────────────────── Add music ─────────────────────────────

Future<void> showAddMusic(BuildContext context) => PrismSheet.show<void>(context: context, builder: (_) => const _AddMusic());

class _AddMusic extends ConsumerWidget {
  const _AddMusic();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void go(Future<void> Function() f) {
      Navigator.of(context).pop();
      f();
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (deviceMusicSupported && !(ref.watch(deviceMusicProvider).on && ref.watch(deviceMusicProvider).granted))
            ListTileLike(
              icon: Icons.smartphone_rounded,
              label: tr(context, 'Music on this phone', 'Música de este teléfono'),
              subtitle: tr(context, 'Allow access once: every song appears, no importing.', 'Permite el acceso una vez: aparecen todas, sin importar.'),
              onTap: () async {
                await askForDeviceMusic(context, ref);
                if (context.mounted) Navigator.of(context).pop();
              },
            ),
          ListTileLike(
            icon: Icons.audio_file_rounded,
            label: tr(context, 'Audio files', 'Archivos de audio'),
            subtitle: tr(context, 'MP3, FLAC, M4A/ALAC, OGG, OPUS, WAV and more. Plays offline.', 'MP3, FLAC, M4A/ALAC, OGG, OPUS, WAV y más. Sin conexión.'),
            onTap: () => go(() => importMusic(context, ref)),
          ),
          ListTileLike(
            icon: Icons.link_rounded,
            label: tr(context, 'A link or stream', 'Un enlace o stream'),
            subtitle: tr(context, 'YouTube Music, SoundCloud, Spotify, Bandcamp, internet radio…', 'YouTube Music, SoundCloud, Spotify, Bandcamp, radio por internet…'),
            onTap: () => go(() => showAddLink(context)),
          ),
          ListTileLike(
            icon: Icons.download_rounded,
            label: tr(context, 'Listening history or a playlist file', 'Historial o archivo de lista'),
            subtitle: tr(context, 'Spotify, Google Takeout, Last.fm, ListenBrainz, M3U, PLS, CSV', 'Spotify, Google Takeout, Last.fm, ListenBrainz, M3U, PLS, CSV'),
            onTap: () => go(() => showMusicImport(context)),
          ),
        ],
      ),
    );
  }
}

Future<void> showAddLink(BuildContext context, {String? url}) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (_, scroll) => _AddLink(scroll: scroll, url: url),
);

class _AddLink extends ConsumerStatefulWidget {
  const _AddLink({required this.scroll, this.url});
  final ScrollController scroll;
  final String? url;
  @override
  ConsumerState<_AddLink> createState() => _AddLinkState();
}

class _AddLinkState extends ConsumerState<_AddLink> {
  late final _url = TextEditingController(text: widget.url ?? '');
  final _title = TextEditingController();
  final _artist = TextEditingController();
  final _album = TextEditingController();
  String? _source;
  bool _stream = false;
  bool _busy = false;
  List<int>? _art;
  int _durationMs = 0;

  @override
  void initState() {
    super.initState();
    if (widget.url != null) WidgetsBinding.instance.addPostFrameCallback((_) => _detect());
  }

  @override
  void dispose() {
    _url.dispose();
    _title.dispose();
    _artist.dispose();
    _album.dispose();
    super.dispose();
  }

  Future<void> _detect() async {
    final s = detectSource(_url.text);
    setState(() {
      _source = s;
      _stream = s == 'stream';
    });
    if (s == null || !mxSource(s).caps.linkDetails) return;
    setState(() => _busy = true);
    final (d, art) = await fetchLinkDetails(s, _url.text.trim());
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (d.title.isNotEmpty && _title.text.isEmpty) _title.text = d.title;
      if (d.artist.isNotEmpty && _artist.text.isEmpty) _artist.text = d.artist;
      _art = art;
    });
    // With a YouTube key, the exact length too (1 unit).
    final api = ref.read(youtubeApiProvider);
    final vid = youtubeVideoId(_url.text);
    if (api != null && vid != null) {
      try {
        final ms = await api.duration(vid);
        if (mounted) setState(() => _durationMs = ms);
      } catch (_) {}
    }
  }

  Future<void> _save() async {
    final src = _stream ? 'stream' : (_source == 'link' || _source == null ? 'link' : _source!);
    final t = await ref
        .read(musicLibraryProvider.notifier)
        .addLinkTrack(source: src, url: _url.text.trim(), title: _title.text, artist: _artist.text, album: _album.text, durationMs: _durationMs, art: _art == null ? null : Uint8List.fromList(_art!));
    if (mounted) {
      Navigator.of(context).pop();
      PrismToast.success(context, message: tr(context, 'Added “${t.title}”', 'Añadida «${t.title}»'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = _source == null ? null : mxSource(_source!);
    return ListView(
      controller: widget.scroll,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
      children: [
        HmSheetBar(title: tr(context, 'Add a link', 'Añadir un enlace'), canSave: _source != null && _title.text.trim().isNotEmpty && !_busy, onSave: _save),
        HmLabel(tr(context, 'Link', 'Enlace')),
        PrismTextField(controller: _url, hintText: 'https://…', keyboardType: TextInputType.url, onSubmitted: (_) => _detect(), onChanged: (_) => setState(() => _source = detectSource(_url.text))),
        const SizedBox(height: 8),
        if (s != null)
          HubInset(
            child: Row(
              children: [
                Icon(_stream ? Icons.radio_rounded : s.icon, color: s.color),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _stream
                        ? tr(context, 'Audio stream — plays in Prism', 'Stream de audio — suena en Prism')
                        : (_source == 'link'
                              ? tr(context, 'Web link — opens in your browser', 'Enlace web — se abre en el navegador')
                              : tr(context, '${s.name} — opens in ${s.name}', '${s.name} — se abre en ${s.name}')),
                  ),
                ),
                if (_busy) SizedBox(width: 18, height: 18, child: PrismSpinner(color: theme.colorScheme.primary, size: 18)),
              ],
            ),
          ),
        if (_source == 'link' || _source == 'stream')
          PrismSwitchRow(
            title: tr(context, 'This is a direct audio stream', 'Es un stream de audio directo'),
            subtitle: tr(context, 'Internet radio or an audio file’s address. Prism plays it itself.', 'Radio por internet o la dirección de un archivo de audio. Prism lo reproduce.'),
            value: _stream,
            onChanged: (v) => setState(() => _stream = v),
          ),
        if (youtubePlaylistId(_url.text) case final pid?)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: ref.watch(youtubeApiProvider) == null
                ? Text(
                    tr(context, 'This link has a playlist. Add a YouTube key in Music › Connections to import all of it.', 'Este enlace tiene una lista. Añade una clave de YouTube en Música › Conexiones para importarla entera.'),
                    style: theme.textTheme.bodySmall,
                  )
                : PrismButton(
                    label: tr(context, 'Import the whole playlist', 'Importar la lista entera'),
                    icon: Icons.playlist_add_rounded,
                    expanded: true,
                    onPressed: () {
                      Navigator.of(context).pop();
                      importYouTubePlaylist(context, ref, pid);
                    },
                  ),
          ),
        if (s != null && s.caps.linkDetails && !_busy)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButtonLike(label: tr(context, 'Fill in details from the link', 'Rellenar datos desde el enlace'), onTap: _detect),
          ),
        HmLabel(tr(context, 'Title', 'Título')),
        PrismTextField(controller: _title, onChanged: (_) => setState(() {})),
        HmLabel(tr(context, 'Artist', 'Artista')),
        PrismTextField(controller: _artist),
        HmLabel(tr(context, 'Album', 'Álbum')),
        PrismTextField(controller: _album),
        const SizedBox(height: 12),
        Text(
          tr(
            context,
            'Only the link is sent to the service to look up its details. Nothing about you or your system is shared.',
            'Solo se envía el enlace al servicio para buscar sus datos. No se comparte nada sobre ti ni tu sistema.',
          ),
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}

// ───────────────────────────── Library ─────────────────────────────

class MxLibraryPage extends ConsumerStatefulWidget {
  const MxLibraryPage({super.key});
  @override
  ConsumerState<MxLibraryPage> createState() => _MxLibraryPageState();
}

class _MxLibraryPageState extends ConsumerState<MxLibraryPage> {
  String _tab = 'songs';

  @override
  Widget build(BuildContext context) {
    final tabs = [
      ('songs', tr(context, 'Songs', 'Canciones')),
      ('artists', tr(context, 'Artists', 'Artistas')),
      ('albums', tr(context, 'Albums', 'Álbumes')),
      ('tidy', tr(context, 'Tidy up', 'Ordenar')),
    ];
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
          child: PrismSegmentedControl<String>(
            segments: [for (final (k, l) in tabs) PrismSegment(value: k, label: l)],
            selected: _tab,
            onChanged: (v) => setState(() => _tab = v),
          ),
        ),
        Expanded(
          child: switch (_tab) {
            'artists' => const _Artists(),
            'albums' => const _Albums(),
            'tidy' => const _TidyUp(),
            _ => const MusicLibraryView(),
          },
        ),
      ],
    );
  }
}

class _Artists extends ConsumerWidget {
  const _Artists();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lib = ref.watch(musicLibraryProvider).value ?? const MusicLibrary();
    final counts = <String, int>{};
    for (final t in lib.tracks) {
      for (final a in splitArtists(t.artist)) {
        counts[a] = (counts[a] ?? 0) + 1;
      }
    }
    final names = counts.keys.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    if (names.isEmpty) return Center(child: Text(tr(context, 'No artists yet.', 'Aún no hay artistas.')));
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(16, 4, 16, 120 + NavBarInset.of(context)),
      itemCount: names.length,
      itemBuilder: (_, i) => ListTileLike(
        icon: Icons.person_rounded,
        label: names[i],
        subtitle: tr(context, '${counts[names[i]]} songs', '${counts[names[i]]} canciones'),
        onTap: () => showArtistPage(context, names[i]),
      ),
    );
  }
}

class _Albums extends ConsumerWidget {
  const _Albums();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lib = ref.watch(musicLibraryProvider).value ?? const MusicLibrary();
    final albums = <String, Track>{};
    for (final t in lib.tracks) {
      if (t.album.isNotEmpty) albums.putIfAbsent(t.album.toLowerCase(), () => t);
    }
    final list = albums.values.toList()..sort((a, b) => a.album.toLowerCase().compareTo(b.album.toLowerCase()));
    if (list.isEmpty)
      return Center(
        child: Text(tr(context, 'No albums yet. Songs with an album name appear here.', 'Aún no hay álbumes. Aquí aparecen las canciones con nombre de álbum.'), textAlign: TextAlign.center),
      );
    return GridView.builder(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 120 + NavBarInset.of(context)),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 170, mainAxisExtent: 210, crossAxisSpacing: 12, mainAxisSpacing: 8),
      itemCount: list.length,
      itemBuilder: (_, i) => LayoutBuilder(
        builder: (context, c) => MxCard(track: list[i], title: list[i].album, subtitle: list[i].artist, size: c.maxWidth, onTap: () => showAlbumPage(context, list[i].album, list[i].artist)),
      ),
    );
  }
}

class _TidyUp extends ConsumerWidget {
  const _TidyUp();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final lib = ref.watch(musicLibraryProvider).value ?? const MusicLibrary();
    final dir = ref.watch(musicDirPathProvider);
    final byKey = <String, List<Track>>{};
    for (final t in lib.tracks) {
      byKey.putIfAbsent(trackKey(t.title, t.artist), () => []).add(t);
    }
    final dupes = [
      for (final l in byKey.values)
        if (l.length > 1) l,
    ];
    final noArt = [
      for (final t in lib.tracks)
        if (t.art == null) t,
    ];
    final noArtist = [
      for (final t in lib.tracks)
        if (t.artist.isEmpty) t,
    ];
    final noAlbum = [
      for (final t in lib.tracks)
        if (t.album.isEmpty && t.isLocal) t,
    ];
    final noTags = [
      for (final t in lib.tracks)
        if (t.tags.isEmpty && t.genre.isEmpty) t,
    ];
    final missing = dir == null
        ? <Track>[]
        : [
            for (final t in lib.tracks)
              if (t.isLocal && !File(p.join(dir, 'files', t.file)).existsSync()) t,
          ];
    final inPlaylist = {for (final pl in lib.playlists) ...pl.trackIds};
    final loose = [
      for (final t in lib.tracks)
        if (!inPlaylist.contains(t.id) && !t.favorite) t,
    ];

    Widget group(String title, String sub, List<Track> list, IconData icon) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: HubInset(
        onTap: list.isEmpty ? null : () => _showTrackList(context, title, list),
        child: Row(
          children: [
            HubIconBadge(icon, size: 38, color: list.isEmpty ? theme.colorScheme.outline : null),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
                  Text(sub, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            Text(list.isEmpty ? '✓' : '${list.length}', style: theme.textTheme.titleMedium),
          ],
        ),
      ),
    );

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 120 + NavBarInset.of(context)),
      children: [
        Text(
          tr(context, '${lib.tracks.length} songs. Tap a group to fix things one by one.', '${lib.tracks.length} canciones. Toca un grupo para arreglarlas una a una.'),
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 12),
        group(tr(context, 'Missing files', 'Archivos que faltan'), tr(context, 'Local songs whose file is gone', 'Canciones locales sin su archivo'), missing, Icons.report_problem_rounded),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: HubInset(
            onTap: dupes.isEmpty ? null : () => _showTrackList(context, tr(context, 'Possible duplicates', 'Posibles duplicados'), [for (final l in dupes) ...l]),
            child: Row(
              children: [
                HubIconBadge(Icons.content_copy_rounded, size: 38, color: dupes.isEmpty ? theme.colorScheme.outline : null),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tr(context, 'Possible duplicates', 'Posibles duplicados'), style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
                      Text(tr(context, 'Same title and artist. Remixes and live versions are kept apart.', 'Mismo título y artista. Remixes y directos se separan.'), style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                Text(dupes.isEmpty ? '✓' : '${dupes.length}', style: theme.textTheme.titleMedium),
              ],
            ),
          ),
        ),
        group(
          tr(context, 'No cover art', 'Sin portada'),
          tr(context, 'Add a picture from the song’s menu › Edit', 'Añade una imagen desde el menú › Editar'),
          noArt,
          Icons.image_not_supported_rounded,
        ),
        group(tr(context, 'No artist', 'Sin artista'), tr(context, 'Makes stats and search less useful', 'Hace menos útiles las estadísticas y la búsqueda'), noArtist, Icons.person_off_rounded),
        group(tr(context, 'No album', 'Sin álbum'), tr(context, 'Local files without an album name', 'Archivos locales sin álbum'), noAlbum, Icons.album_outlined),
        group(
          tr(context, 'No genre or tags', 'Sin género ni etiquetas'),
          tr(context, 'Needed for genre mixes and smart playlists', 'Necesario para mezclas por género y listas inteligentes'),
          noTags,
          Icons.sell_outlined,
        ),
        group(tr(context, 'Not organised', 'Sin organizar'), tr(context, 'Not in any playlist and not a favourite', 'En ninguna lista y no favoritas'), loose, Icons.inbox_rounded),
      ],
    );
  }
}

Future<void> _showTrackList(BuildContext context, String title, List<Track> tracks) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => Consumer(
    builder: (context, ref, _) => Column(
      children: [
        PrismSheetTopBar(title: title),
        Expanded(
          child: ListView.builder(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            itemCount: tracks.length,
            itemBuilder: (_, i) => MxTrackRow(
              track: tracks[i],
              subtitle: [tracks[i].artist, sourceName(tracks[i].source), DateFormat.yMMMd(context.dateLocale).format(tracks[i].addedAt)].where((x) => x.isNotEmpty).join(' · '),
              onTap: () => showTrackEditor(context, tracks[i].id),
            ),
          ),
        ),
      ],
    ),
  ),
);

// ───────────────────────────── Playlists ─────────────────────────────

class MxPlaylistsPage extends ConsumerStatefulWidget {
  const MxPlaylistsPage({super.key});
  @override
  ConsumerState<MxPlaylistsPage> createState() => _MxPlaylistsPageState();
}

class _MxPlaylistsPageState extends ConsumerState<MxPlaylistsPage> {
  bool _archived = false;
  Set<String> _who = {};
  final Set<String> _closed = {};

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lib = ref.watch(musicLibraryProvider).value ?? const MusicLibrary();
    final names = ref.watch(memberNameMapProvider);
    final ctx = SmartContext(events: ref.watch(listenEventsProvider), profiles: ref.watch(musicProfilesProvider), now: DateTime.now());
    final list = [
      for (final p in lib.playlists)
        if (p.archived == _archived && (_who.isEmpty || p.members.any(_who.contains))) p,
    ];
    final folders = <String, List<Playlist>>{};
    for (final p in list) {
      folders.putIfAbsent(p.folder, () => []).add(p);
    }
    final keys = folders.keys.toList()..sort();
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 120 + NavBarInset.of(context)),
      children: [
        Row(
          children: [
            Expanded(
              child: PrismButton(
                label: tr(context, 'New playlist', 'Nueva lista'),
                icon: Icons.add_rounded,
                tone: PrismButtonTone.filled,
                expanded: true,
                onPressed: () => showPlaylistEditor(context),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: PrismButton(
                label: tr(context, 'Smart playlist', 'Lista inteligente'),
                icon: Icons.auto_awesome_rounded,
                expanded: true,
                onPressed: () => showPlaylistEditor(context, smart: true),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        HmMemberChips(selected: _who, onChanged: (v) => setState(() => _who = v)),
        const SizedBox(height: 4),
        PrismChip(label: tr(context, 'Archived', 'Archivadas'), selected: _archived, onTap: () => setState(() => _archived = !_archived)),
        const SizedBox(height: 8),
        if (list.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 24),
            child: Center(child: Text(tr(context, 'No playlists here.', 'No hay listas aquí.'))),
          ),
        for (final f in keys) ...[
          if (f.isNotEmpty)
            InkWell(
              onTap: () => setState(() => _closed.contains(f) ? _closed.remove(f) : _closed.add(f)),
              child: Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 6),
                child: Row(
                  children: [
                    Icon(_closed.contains(f) ? Icons.folder_rounded : Icons.folder_open_rounded, size: 18, color: theme.colorScheme.primary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(f, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    ),
                    Icon(_closed.contains(f) ? Icons.expand_more_rounded : Icons.expand_less_rounded, size: 18),
                  ],
                ),
              ),
            ),
          if (!_closed.contains(f))
            for (final pl in folders[f]!)
              Builder(
                builder: (_) {
                  final tracks = playlistTracks(lib, pl, ctx);
                  final ms = tracks.fold<int>(0, (a, t) => a + t.durationMs);
                  final color = pl.color == null ? theme.colorScheme.primary : Color(pl.color!);
                  return Padding(
                    padding: EdgeInsets.only(bottom: 8, left: f.isEmpty ? 0 : 12),
                    child: HubInset(
                      onTap: () => showMxPlaylist(context, pl.id),
                      child: Row(
                        children: [
                          if (!pl.smart && tracks.isNotEmpty)
                            TrackArt(track: tracks.first, size: 52)
                          else
                            Container(
                              width: 52,
                              height: 52,
                              decoration: BoxDecoration(color: color.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(8)),
                              child: Icon(pl.smart ? Icons.auto_awesome_rounded : Icons.queue_music_rounded, color: color),
                            ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(pl.name, style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
                                Text(
                                  [
                                    if (pl.smart) tr(context, 'Smart', 'Inteligente'),
                                    tr(context, '${tracks.length} songs', '${tracks.length} canciones'),
                                    if (ms > 0) formatTrackTime(Duration(milliseconds: ms)),
                                    if (pl.members.isNotEmpty) pl.members.map((m) => names[m] ?? '?').join(', '),
                                  ].join(' · '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          Container(
                            width: 4,
                            height: 36,
                            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
        ],
      ],
    );
  }
}

Future<void> showMxPlaylist(BuildContext context, String id) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (_, scroll) => _PlaylistPage(id: id, scroll: scroll),
);

class _PlaylistPage extends ConsumerWidget {
  const _PlaylistPage({required this.id, required this.scroll});
  final String id;
  final ScrollController scroll;

  Future<void> _menu(BuildContext context, WidgetRef ref, Playlist pl, List<Track> tracks) async {
    final n = ref.read(musicLibraryProvider.notifier);
    final lib = ref.read(musicLibraryProvider).value ?? const MusicLibrary();
    final choice = await PrismSheet.show<String>(
      context: context,
      builder: (ctx) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTileLike(icon: Icons.edit_rounded, label: tr(context, 'Edit details', 'Editar detalles'), onTap: () => Navigator.of(ctx).pop('edit')),
            ListTileLike(icon: Icons.copy_rounded, label: tr(context, 'Duplicate', 'Duplicar'), onTap: () => Navigator.of(ctx).pop('dup')),
            if (!pl.smart) ...[
              ListTileLike(icon: Icons.cleaning_services_rounded, label: tr(context, 'Remove repeats', 'Quitar repetidas'), onTap: () => Navigator.of(ctx).pop('dedupe')),
              ListTileLike(icon: Icons.merge_rounded, label: tr(context, 'Merge another playlist in', 'Fusionar otra lista'), onTap: () => Navigator.of(ctx).pop('merge')),
            ],
            if (pl.smart) ListTileLike(icon: Icons.push_pin_rounded, label: tr(context, 'Save as a normal playlist', 'Guardar como lista normal'), onTap: () => Navigator.of(ctx).pop('freeze')),
            ListTileLike(icon: Icons.ios_share_rounded, label: tr(context, 'Export as M3U', 'Exportar como M3U'), onTap: () => Navigator.of(ctx).pop('export')),
            ListTileLike(
              icon: pl.archived ? Icons.unarchive_rounded : Icons.archive_rounded,
              label: pl.archived ? tr(context, 'Unarchive', 'Desarchivar') : tr(context, 'Archive', 'Archivar'),
              onTap: () => Navigator.of(ctx).pop('archive'),
            ),
            ListTileLike(icon: Icons.delete_outline_rounded, label: tr(context, 'Delete', 'Eliminar'), destructive: true, onTap: () => Navigator.of(ctx).pop('delete')),
          ],
        ),
      ),
    );
    if (!context.mounted) return;
    switch (choice) {
      case 'edit':
        await showPlaylistEditor(context, playlist: pl);
      case 'dup':
        await n.duplicatePlaylist(pl.id);
      case 'dedupe':
        final seen = <String>{};
        await n.updatePlaylist(
          pl.copyWith(
            trackIds: [
              for (final t in pl.trackIds)
                if (seen.add(t)) t,
            ],
            updatedAt: DateTime.now(),
          ),
        );
      case 'merge':
        final others = [
          for (final x in lib.playlists)
            if (x.id != pl.id && !x.smart) x,
        ];
        final pick = await PrismSheet.show<String>(
          context: context,
          builder: (ctx) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [for (final o in others) ListTileLike(icon: Icons.queue_music_rounded, label: o.name, onTap: () => Navigator.of(ctx).pop(o.id))],
            ),
          ),
        );
        if (pick != null) await n.mergePlaylists(pl.id, pick);
      case 'freeze':
        await n.createPlaylist('${pl.name} (${DateFormat.yMMMd().format(DateTime.now())})', trackIds: [for (final t in tracks) t.id], color: pl.color, members: pl.members);
      case 'export':
        final dir = ref.read(musicDirPathProvider);
        await shareTextFile(
          context,
          '${pl.name}.m3u8',
          writeM3u(pl.name, [for (final t in tracks) (title: t.title, artist: t.artist, durationMs: t.durationMs, location: t.url ?? (dir == null ? null : p.join(dir, 'files', t.file)))]),
        );
      case 'archive':
        await n.updatePlaylist(pl.copyWith(archived: !pl.archived));
      case 'delete':
        final ok = await PrismDialog.confirm(
          context: context,
          title: tr(context, 'Delete “${pl.name}”?', '¿Eliminar «${pl.name}»?'),
          message: tr(context, 'The songs stay in your library.', 'Las canciones se quedan en tu biblioteca.'),
          confirmLabel: tr(context, 'Delete', 'Eliminar'),
          cancelLabel: tr(context, 'Cancel', 'Cancelar'),
          destructive: true,
        );
        if (ok) {
          await n.deletePlaylist(pl.id);
          if (context.mounted) Navigator.of(context).pop();
        }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final lib = ref.watch(musicLibraryProvider).value ?? const MusicLibrary();
    final pl = lib.playlists.where((x) => x.id == id).firstOrNull;
    if (pl == null) return const SizedBox.shrink();
    final names = ref.watch(memberNameMapProvider);
    final ctx = SmartContext(events: ref.watch(listenEventsProvider), profiles: ref.watch(musicProfilesProvider), now: DateTime.now());
    final tracks = playlistTracks(lib, pl, ctx);
    final ms = tracks.fold<int>(0, (a, t) => a + t.durationMs);
    final color = pl.color == null ? cs.primary : Color(pl.color!);
    final n = ref.read(musicLibraryProvider.notifier);
    final missing = pl.smart ? 0 : pl.trackIds.where((t) => lib.track(t) == null).length;

    final header = Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [color.withValues(alpha: 0.4), color.withValues(alpha: 0)]),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (!pl.smart && tracks.isNotEmpty)
                TrackArt(track: tracks.first, size: 96, radius: 14)
              else
                HubIconBadge(pl.smart ? Icons.auto_awesome_rounded : Icons.queue_music_rounded, size: 96, color: color),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pl.smart ? tr(context, 'SMART PLAYLIST', 'LISTA INTELIGENTE') : tr(context, 'PLAYLIST', 'LISTA'),
                      style: theme.textTheme.labelSmall?.copyWith(letterSpacing: 1.2, fontWeight: FontWeight.w700),
                    ),
                    Text(pl.name, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                    Text(
                      [
                        tr(context, '${tracks.length} songs', '${tracks.length} canciones'),
                        if (ms > 0) formatTrackTime(Duration(milliseconds: ms)),
                        if (pl.members.isNotEmpty) pl.members.map((m) => names[m] ?? '?').join(', '),
                      ].join(' · '),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              IconButton(tooltip: tr(context, 'More', 'Más'), icon: const Icon(Icons.more_vert_rounded), onPressed: () => _menu(context, ref, pl, tracks)),
            ],
          ),
          if (pl.description.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(pl.description)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: PrismButton(
                  label: tr(context, 'Play', 'Reproducir'),
                  icon: Icons.play_arrow_rounded,
                  tone: PrismButtonTone.filled,
                  expanded: true,
                  enabled: tracks.isNotEmpty,
                  onPressed: () => mxPlay(context, ref, tracks, 0, name: pl.name),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: PrismButton(
                  label: tr(context, 'Shuffle', 'Aleatorio'),
                  icon: Icons.shuffle_rounded,
                  expanded: true,
                  enabled: tracks.isNotEmpty,
                  onPressed: () => mxShuffle(ref, tracks, name: pl.name),
                ),
              ),
            ],
          ),
          if (missing > 0)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                tr(context, '$missing songs were removed from the library.', '$missing canciones se quitaron de la biblioteca.'),
                style: theme.textTheme.bodySmall?.copyWith(color: cs.error),
              ),
            ),
          if (!pl.smart)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: HubDashedButton(
                label: tr(context, 'Add songs', 'Añadir canciones'),
                icon: Icons.add_rounded,
                onTap: () async {
                  final tid = await pickTrack(context);
                  if (tid != null) await n.updatePlaylist(pl.copyWith(trackIds: [...pl.trackIds, tid], updatedAt: DateTime.now()));
                },
              ),
            ),
        ],
      ),
    );

    if (pl.smart) {
      return ListView.builder(
        controller: scroll,
        padding: const EdgeInsets.only(bottom: 40),
        itemCount: tracks.length + 1,
        itemBuilder: (_, i) => i == 0
            ? header
            : Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: MxTrackRow(
                  track: tracks[i - 1],
                  onTap: () => mxPlay(context, ref, tracks, i - 1, name: pl.name),
                  trailing: IconButton(
                    tooltip: tr(context, 'Leave out', 'Excluir'),
                    icon: const Icon(Icons.remove_circle_outline_rounded, size: 20),
                    onPressed: () {
                      final ex = [if (pl.rules!['exclude'] is List) ...(pl.rules!['exclude'] as List).whereType<String>(), tracks[i - 1].id];
                      n.updatePlaylist(pl.copyWith(rules: {...pl.rules!, 'exclude': ex}));
                    },
                  ),
                ),
              ),
      );
    }
    return CustomScrollView(
      controller: scroll,
      slivers: [
        SliverToBoxAdapter(child: header),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
          sliver: SliverReorderableList(
            itemCount: tracks.length,
            onReorder: (a, b) {
              final ids = [...pl.trackIds.where((t) => lib.track(t) != null)];
              final x = ids.removeAt(a);
              ids.insert(b > a ? b - 1 : b, x);
              n.updatePlaylist(pl.copyWith(trackIds: ids, updatedAt: DateTime.now()));
            },
            itemBuilder: (_, i) {
              final t = tracks[i];
              final note = pl.notes[t.id];
              return ReorderableDelayedDragStartListener(
                key: ValueKey('$i-${t.id}'),
                index: i,
                child: Material(
                  type: MaterialType.transparency,
                  child: MxTrackRow(
                    track: t,
                    subtitle: note == null ? null : '“$note”',
                    onTap: () => mxPlay(context, ref, tracks, i, name: pl.name),
                    trailing: PrismPopupMenu<String>(
                      tooltip: tr(context, 'More', 'Más'),
                      icon: Icons.more_vert_rounded,
                      items: [
                        PrismMenuItem(value: 'note', label: tr(context, 'Note', 'Nota'), icon: Icons.sticky_note_2_outlined),
                        PrismMenuItem(value: 'remove', label: tr(context, 'Remove from playlist', 'Quitar de la lista'), icon: Icons.remove_circle_outline_rounded),
                      ],
                      onSelected: (v) async {
                        if (v == 'remove') {
                          final ids = [...pl.trackIds];
                          ids.removeAt(ids.indexOf(t.id));
                          await n.updatePlaylist(pl.copyWith(trackIds: ids, updatedAt: DateTime.now()));
                        } else {
                          final c = TextEditingController(text: note ?? '');
                          final v2 = await PrismDialog.show<String>(
                            context: context,
                            title: tr(context, 'Note for this song', 'Nota para esta canción'),
                            builder: (ctx) => Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                PrismTextField(controller: c, autofocus: true, maxLines: 3),
                                const SizedBox(height: 12),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: PrismButton(label: tr(context, 'Save', 'Guardar'), tone: PrismButtonTone.filled, onPressed: () => Navigator.of(ctx).pop(c.text)),
                                ),
                              ],
                            ),
                          );
                          if (v2 != null) {
                            final notes = {...pl.notes};
                            v2.trim().isEmpty ? notes.remove(t.id) : notes[t.id] = v2.trim();
                            await n.updatePlaylist(pl.copyWith(notes: notes));
                          }
                        }
                      },
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

const mxColors = [0xFF8FA8FF, 0xFFFF8FB1, 0xFF7FD1AE, 0xFFFFC36B, 0xFFB68CFF, 0xFFFF7A6B, 0xFF6BCBFF, 0xFFA0A0A0];

Future<void> showPlaylistEditor(BuildContext context, {Playlist? playlist, bool smart = false}) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (_, scroll) => _PlaylistEditor(scroll: scroll, playlist: playlist, smart: smart || (playlist?.smart ?? false)),
);

class _PlaylistEditor extends ConsumerStatefulWidget {
  const _PlaylistEditor({required this.scroll, this.playlist, required this.smart});
  final ScrollController scroll;
  final Playlist? playlist;
  final bool smart;
  @override
  ConsumerState<_PlaylistEditor> createState() => _PlaylistEditorState();
}

class _PlaylistEditorState extends ConsumerState<_PlaylistEditor> {
  Playlist? get _p => widget.playlist;
  late final _name = TextEditingController(text: _p?.name ?? '');
  late final _desc = TextEditingController(text: _p?.description ?? '');
  late final _folder = TextEditingController(text: _p?.folder ?? '');
  late int? _color = _p?.color;
  late Set<String> _members = {...?_p?.members};
  late String _match = '${_p?.rules?['match'] ?? 'all'}';
  late String _sort = '${_p?.rules?['sort'] ?? 'title'}';
  late final _limit = TextEditingController(text: _p?.rules?['limit'] is int ? '${_p!.rules!['limit']}' : '');
  late final List<SmartRule> _rules = [
    if (_p?.rules?['rules'] is List)
      for (final r in _p!.rules!['rules'] as List) ?SmartRule.fromJson(r),
  ];

  @override
  void dispose() {
    _name.dispose();
    _desc.dispose();
    _folder.dispose();
    _limit.dispose();
    super.dispose();
  }

  Map<String, Object?> get _ruleMap => {
    'match': _match,
    'rules': [for (final r in _rules) r.toJson()],
    'sort': _sort,
    if (int.tryParse(_limit.text) case final l?) 'limit': l,
    if (_p?.rules?['exclude'] is List) 'exclude': _p!.rules!['exclude'],
  };

  Future<void> _save() async {
    final n = ref.read(musicLibraryProvider.notifier);
    final p0 = _p;
    if (p0 == null) {
      await n.createPlaylist(_name.text, description: _desc.text.trim(), members: _members.toList(), color: _color, folder: _folder.text.trim(), rules: widget.smart ? _ruleMap : null);
    } else {
      await n.updatePlaylist(
        p0.copyWith(
          name: _name.text.trim(),
          description: _desc.text.trim(),
          members: _members.toList(),
          color: _color,
          clearColor: _color == null,
          folder: _folder.text.trim(),
          rules: widget.smart ? _ruleMap : null,
          updatedAt: DateTime.now(),
        ),
      );
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _addRule() async {
    final f = await PrismSheet.show<String>(
      context: context,
      builder: (ctx) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [for (final (k, en, es, _) in smartFields) ListTileLike(icon: Icons.rule_rounded, label: tr(context, en, es), onTap: () => Navigator.of(ctx).pop(k))],
        ),
      ),
    );
    if (f == null) return;
    final kind = smartFields.firstWhere((x) => x.$1 == f).$4;
    setState(
      () => _rules.add(
        SmartRule(f, f == 'plays' ? 'gt' : 'is', switch (kind) {
          'number' => f == 'plays' ? 5 : (f == 'shorterThan' ? 4 : 30),
          'bool' => true,
          'member' => hmMembers(ref).firstOrNull?.id,
          'source' => 'local',
          _ => '',
        }),
      ),
    );
  }

  Widget _ruleRow(int i) {
    final r = _rules[i];
    final (_, en, es, kind) = smartFields.firstWhere((x) => x.$1 == r.field, orElse: () => (r.field, r.field, r.field, 'text'));
    Widget value = switch (kind) {
      'number' => SizedBox(
        width: 90,
        child: PrismTextField(
          controller: TextEditingController(text: '${r.value ?? ''}'),
          keyboardType: TextInputType.number,
          onChanged: (v) => _rules[i] = SmartRule(r.field, r.op, int.tryParse(v) ?? 0),
        ),
      ),
      'bool' => PrismChip(
        label: r.value == false ? tr(context, 'No', 'No') : tr(context, 'Yes', 'Sí'),
        selected: true,
        onTap: () => setState(() => _rules[i] = SmartRule(r.field, r.op, r.value == false)),
      ),
      'member' => MemberDropdown.single(
        value: r.value is String ? r.value as String : null,
        onChanged: (v) {
          if (v != null) setState(() => _rules[i] = SmartRule(r.field, r.op, v));
        },
        members: hmMembers(ref),
        compact: true,
      ),
      'source' => Wrap(
        spacing: 4,
        runSpacing: 4,
        children: [
          for (final s in mxSources)
            if (s.caps.playsInPrism || s.caps.links) PrismChip(label: s.name, selected: r.value == s.key, onTap: () => setState(() => _rules[i] = SmartRule(r.field, r.op, s.key))),
        ],
      ),
      _ => SizedBox(
        width: 160,
        child: PrismTextField(
          controller: TextEditingController(text: '${r.value ?? ''}'),
          onChanged: (v) => _rules[i] = SmartRule(r.field, r.op, v),
        ),
      ),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: HubInset(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(tr(context, en, es), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                ),
                IconButton(tooltip: tr(context, 'Remove', 'Quitar'), icon: const Icon(Icons.close_rounded, size: 18), onPressed: () => setState(() => _rules.removeAt(i))),
              ],
            ),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (r.field == 'plays')
                  for (final (op, l) in const [('gt', 'more than'), ('lt', 'fewer than'), ('eq', 'exactly')])
                    PrismChip(label: l, selected: r.op == op, onTap: () => setState(() => _rules[i] = SmartRule(r.field, op, r.value))),
                value,
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lib = ref.watch(musicLibraryProvider).value ?? const MusicLibrary();
    final preview = widget.smart ? smartTracks(lib, _ruleMap, SmartContext(events: ref.watch(listenEventsProvider), profiles: ref.watch(musicProfilesProvider), now: DateTime.now())).length : null;
    return ListView(
      controller: widget.scroll,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
      children: [
        HmSheetBar(
          title: _p == null ? (widget.smart ? tr(context, 'New smart playlist', 'Nueva lista inteligente') : tr(context, 'New playlist', 'Nueva lista')) : tr(context, 'Edit playlist', 'Editar lista'),
          canSave: _name.text.trim().isNotEmpty,
          onSave: _save,
        ),
        HmLabel(tr(context, 'Name', 'Nombre')),
        PrismTextField(controller: _name, autofocus: _p == null, onChanged: (_) => setState(() {})),
        HmLabel(tr(context, 'Description', 'Descripción')),
        PrismTextField(controller: _desc, maxLines: 3, minLines: 1),
        HmLabel(tr(context, 'Belongs to (none = the whole system)', 'Es de (nadie = todo el sistema)')),
        HmMemberChips(selected: _members, onChanged: (v) => setState(() => _members = v)),
        HmLabel(tr(context, 'Folder (use " / " for subfolders)', 'Carpeta (usa " / " para subcarpetas)')),
        PrismTextField(controller: _folder, hintText: tr(context, 'e.g. Moods / Calm', 'p. ej. Ánimos / Calma')),
        HmLabel(tr(context, 'Colour', 'Color')),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final c in mxColors)
              Semantics(
                button: true,
                selected: _color == c,
                child: GestureDetector(
                  onTap: () => setState(() => _color = _color == c ? null : c),
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: Color(c),
                      shape: BoxShape.circle,
                      border: Border.all(color: _color == c ? Theme.of(context).colorScheme.onSurface : Colors.transparent, width: 2),
                    ),
                  ),
                ),
              ),
          ],
        ),
        if (widget.smart) ...[
          HmLabel(tr(context, 'Rules', 'Reglas')),
          Wrap(
            spacing: 6,
            children: [
              PrismChip(label: tr(context, 'Match all', 'Cumplir todas'), selected: _match == 'all', onTap: () => setState(() => _match = 'all')),
              PrismChip(label: tr(context, 'Match any', 'Cumplir alguna'), selected: _match == 'any', onTap: () => setState(() => _match = 'any')),
            ],
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < _rules.length; i++) _ruleRow(i),
          HubDashedButton(label: tr(context, 'Add a rule', 'Añadir regla'), icon: Icons.add_rounded, onTap: _addRule),
          HmLabel(tr(context, 'Order', 'Orden')),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final (k, en, es) in const [
                ('title', 'Title', 'Título'),
                ('plays', 'Most played', 'Más escuchadas'),
                ('recent', 'Recently played', 'Escuchadas hace poco'),
                ('added', 'Recently added', 'Añadidas hace poco'),
                ('random', 'Shuffle', 'Aleatorio'),
              ])
                PrismChip(label: tr(context, en, es), selected: _sort == k, onTap: () => setState(() => _sort = k)),
            ],
          ),
          HmLabel(tr(context, 'At most (songs)', 'Como máximo (canciones)')),
          SizedBox(
            width: 120,
            child: PrismTextField(controller: _limit, keyboardType: TextInputType.number, hintText: '∞', onChanged: (_) => setState(() {})),
          ),
          const SizedBox(height: 10),
          Text(
            tr(
              context,
              'Matches $preview songs right now. It updates by itself as you listen and add music.',
              'Ahora coincide con $preview canciones. Se actualiza sola mientras escuchas y añades música.',
            ),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          TextButtonLike(label: tr(context, 'Refresh count', 'Actualizar recuento'), onTap: () => setState(() {})),
        ],
      ],
    );
  }
}

// ───────────────────────────── Sessions ─────────────────────────────

String sessionTypeLabel(BuildContext c, String k) {
  for (final (key, en, es) in mxSessionTypes) {
    if (key == k) return tr(c, en, es);
  }
  return k;
}

class MxSessionsPage extends ConsumerWidget {
  const MxSessionsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final sessions = ref.watch(musicSessionsProvider);
    final active = ref.watch(activeMusicSessionProvider);
    final events = ref.watch(listenEventsProvider);
    final names = ref.watch(memberNameMapProvider);
    final df = DateFormat.yMMMd(context.dateLocale).add_jm();
    final n = ref.read(trackerNotifierProvider.notifier);
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 120 + NavBarInset.of(context)),
      children: [
        Text(
          tr(
            context,
            'A session gathers everything played between start and end: a study block, an album listen, time spent together. Songs played during it are added automatically.',
            'Una sesión reúne todo lo que suena entre el inicio y el fin: un rato de estudio, escuchar un álbum, tiempo juntos. Las canciones se añaden solas.',
          ),
          style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 10),
        if (active == null)
          PrismButton(
            label: tr(context, 'Start a session', 'Empezar una sesión'),
            icon: Icons.play_circle_rounded,
            tone: PrismButtonTone.filled,
            expanded: true,
            onPressed: () => showSessionEditor(context),
          )
        else
          HubCard(
            title: active.title,
            icon: Icons.radio_button_checked_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('${sessionTypeLabel(context, active.type)} · ${tr(context, 'since', 'desde')} ${DateFormat.jm(context.dateLocale).format(active.start)}'),
                Text(
                  tr(context, '${events.where((e) => e.sessionId == active.id).length} songs so far', '${events.where((e) => e.sessionId == active.id).length} canciones hasta ahora'),
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: PrismButton(
                        label: tr(context, 'End session', 'Terminar sesión'),
                        tone: PrismButtonTone.filled,
                        expanded: true,
                        onPressed: () async {
                          await ref.read(listenTrackerProvider.notifier).flush();
                          await n.save(active.record.copyWith(endedAt: DateTime.now()));
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: PrismButton(
                        label: tr(context, 'Edit', 'Editar'),
                        expanded: true,
                        onPressed: () => showSessionEditor(context, session: active),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        const SizedBox(height: 8),
        for (final s in sessions)
          if (!s.active)
            Builder(
              builder: (_) {
                final mine = [
                  for (final e in events)
                    if (e.sessionId == s.id) e,
                ];
                final ms = mine.fold<int>(0, (a, e) => a + e.effectiveMs);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: HubInset(
                    onTap: () => showSessionRecap(context, s),
                    child: Row(
                      children: [
                        const HubIconBadge(Icons.album_rounded, size: 40),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(s.title, style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
                              Text(
                                [
                                  sessionTypeLabel(context, s.type),
                                  df.format(s.start),
                                  tr(context, '${mine.length} songs', '${mine.length} canciones'),
                                  formatListenTime(ms),
                                  if (s.members.isNotEmpty) s.members.map((m) => names[m] ?? '?').join(', '),
                                ].join(' · '),
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
      ],
    );
  }
}

Future<void> showSessionEditor(BuildContext context, {ListeningSession? session}) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (_, scroll) => _SessionEditor(scroll: scroll, session: session),
);

class _SessionEditor extends ConsumerStatefulWidget {
  const _SessionEditor({required this.scroll, this.session});
  final ScrollController scroll;
  final ListeningSession? session;
  @override
  ConsumerState<_SessionEditor> createState() => _SessionEditorState();
}

class _SessionEditorState extends ConsumerState<_SessionEditor> {
  ListeningSession? get _s => widget.session;
  late final _title = TextEditingController(text: _s?.title ?? '');
  late final _note = TextEditingController(text: _s?.note ?? '');
  late String _type = _s?.type ?? 'solo';
  late Set<String> _members = {...?_s?.members};

  @override
  void initState() {
    super.initState();
    if (_s == null) _members = ref.read(mxListenersNowProvider).toSet();
  }

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final n = ref.read(trackerNotifierProvider.notifier);
    final title = _title.text.trim().isEmpty ? sessionTypeLabel(context, _type) : _title.text.trim();
    final s = _s;
    if (s == null) {
      await ref.read(listenTrackerProvider.notifier).flush();
      await n.create(kind: MxKind.session, title: title, body: _note.text.trim(), occurredAt: DateTime.now(), fields: {'type': _type, 'members': _members.toList()});
      // Session listening is credited to its participants.
      if (_members.isNotEmpty) await saveMxSettings(ref, {'listener': MxListener.chosen, 'chosen': _members.toList()});
    } else {
      await n.save(s.record.copyWith(title: title, body: _note.text.trim()).withFields({'type': _type, 'members': _members.toList()}));
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => ListView(
    controller: widget.scroll,
    padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
    children: [
      HmSheetBar(title: _s == null ? tr(context, 'Start a session', 'Empezar sesión') : tr(context, 'Session', 'Sesión'), canSave: true, onSave: _save),
      HmLabel(tr(context, 'Name', 'Nombre')),
      PrismTextField(controller: _title, hintText: tr(context, 'e.g. Sunday album club', 'p. ej. Club del álbum del domingo')),
      HmLabel(tr(context, 'Kind', 'Tipo')),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [for (final (k, en, es) in mxSessionTypes) PrismChip(label: tr(context, en, es), selected: _type == k, onTap: () => setState(() => _type = k))],
      ),
      HmLabel(tr(context, 'Who’s listening', 'Quién escucha')),
      HmMemberChips(selected: _members, onChanged: (v) => setState(() => _members = v)),
      if (_s == null && _members.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            tr(context, 'Songs in this session are credited to them. Fronting isn’t changed.', 'Las canciones de esta sesión se les atribuyen. El frente no cambia.'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      HmLabel(tr(context, 'Notes', 'Notas')),
      PrismTextField(controller: _note, maxLines: 4, minLines: 2),
    ],
  );
}

Future<void> showSessionRecap(BuildContext context, ListeningSession s) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (_, scroll) => Consumer(
    builder: (context, ref, _) {
      final theme = Theme.of(context);
      final lib = ref.watch(musicLibraryProvider).value ?? const MusicLibrary();
      final events = [
        for (final e in ref.watch(listenEventsProvider))
          if (e.sessionId == s.id) e,
      ]..sort((a, b) => a.start.compareTo(b.start));
      final tracks = [for (final e in events) ?lib.track(e.trackId)];
      final ms = events.fold<int>(0, (a, e) => a + e.effectiveMs);
      final artists = <String, int>{};
      for (final e in events) {
        for (final a in splitArtists(e.artist)) {
          artists[a] = (artists[a] ?? 0) + 1;
        }
      }
      final top = (artists.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).take(3).map((e) => e.key).join(', ');
      return ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
        children: [
          PrismSheetTopBar(title: s.title),
          HubCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr(context, 'Session recap', 'Resumen de la sesión'), style: theme.textTheme.labelLarge),
                const SizedBox(height: 4),
                Text(
                  tr(context, '${events.length} songs · ${formatListenTime(ms)}', '${events.length} canciones · ${formatListenTime(ms)}'),
                  style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
                if (top.isNotEmpty) Text(tr(context, 'Mostly $top', 'Sobre todo $top')),
                if (s.note != null && s.note!.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(s.note!)),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: PrismButton(
                  label: tr(context, 'Save as playlist', 'Guardar como lista'),
                  expanded: true,
                  enabled: tracks.isNotEmpty,
                  onPressed: () async {
                    final seen = <String>{};
                    await ref
                        .read(musicLibraryProvider.notifier)
                        .createPlaylist(
                          s.title,
                          trackIds: [
                            for (final t in tracks)
                              if (seen.add(t.id)) t.id,
                          ],
                          members: s.members,
                        );
                    if (context.mounted) PrismToast.success(context, message: tr(context, 'Playlist saved', 'Lista guardada'));
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: PrismButton(
                  label: tr(context, 'Share tracklist', 'Compartir lista'),
                  expanded: true,
                  onPressed: () => shareTextFile(context, '${s.title}.txt', [s.title, '', for (final e in events) '${e.title}${e.artist.isEmpty ? '' : ' — ${e.artist}'}'].join('\n')),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final e in events)
            if (lib.track(e.trackId) case final t?)
              MxTrackRow(track: t, subtitle: '${t.artist} · ${DateFormat.jm(context.dateLocale).format(e.start)}', onTap: () => mxPlay(context, ref, [t], 0))
            else
              ListTileLike(icon: Icons.music_note_rounded, label: e.title, subtitle: e.artist, onTap: () {}),
          const SizedBox(height: 12),
          PrismButton(
            label: tr(context, 'Delete session', 'Eliminar sesión'),
            tone: PrismButtonTone.destructive,
            expanded: true,
            onPressed: () async {
              await ref.read(trackerNotifierProvider.notifier).delete(s.id, children: false);
              if (context.mounted) Navigator.of(context).pop();
            },
          ),
        ],
      );
    },
  ),
);

// ───────────────────────────── Connections ─────────────────────────────

class MxConnectionsPage extends ConsumerWidget {
  const MxConnectionsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final lib = ref.watch(musicLibraryProvider).value ?? const MusicLibrary();
    final events = ref.watch(listenRecordsProvider);
    final settings = ref.watch(mxSettingsProvider);
    final now = DateTime.now();
    final played = [
      for (final e in events)
        if (e.origin == MxOrigin.played) e,
    ];
    final last = played.isEmpty ? null : played.reduce((a, b) => a.start.isAfter(b.start) ? a : b);
    final day = played.where((e) => now.difference(e.start).inHours < 24).length;

    Widget cap(bool on, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(on ? Icons.check_circle_rounded : Icons.remove_circle_outline_rounded, size: 14, color: on ? cs.primary : cs.outline),
        const SizedBox(width: 4),
        Text(label, style: theme.textTheme.labelSmall?.copyWith(color: on ? null : cs.outline)),
      ],
    );

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 120 + NavBarInset.of(context)),
      children: [
        HubCard(
          title: tr(context, 'Tracking status', 'Estado del registro'),
          icon: Icons.monitor_heart_rounded,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _StatusRow(
                ok: !settings.private,
                label: tr(context, 'Prism player', 'Reproductor de Prism'),
                detail: settings.private
                    ? tr(context, 'Paused: private listening is on', 'En pausa: la escucha privada está activada')
                    : tr(context, 'Working · $day listens in the last 24 hours', 'Funciona · $day escuchas en las últimas 24 horas'),
              ),
              if (last != null)
                _StatusRow(ok: true, label: tr(context, 'Last recorded', 'Último registro'), detail: '${last.title} · ${DateFormat.MMMd(context.dateLocale).add_jm().format(last.start)}'),
              const OtherAppsStatusRow(),
              _StatusRow(
                ok: null,
                label: tr(context, 'Scrobbling out', 'Enviar scrobbles'),
                detail: tr(
                  context,
                  'Not available yet. Prism keeps your listening on this device and in your synced data only.',
                  'Aún no disponible. Prism guarda tus escuchas solo en este dispositivo y en tus datos sincronizados.',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (deviceMusicSupported) ...[const DeviceMusicCard(), const SizedBox(height: 12)],
        if (externalMusicSupported) ...[const OtherAppsCard(), const SizedBox(height: 12)],
        const YouTubeKeyCard(),
        const SizedBox(height: 12),
        for (final s in mxSources)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: HubCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      HubIconBadge(s.icon, color: s.color, size: 38),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s.name, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                            Text(
                              tr(
                                context,
                                '${lib.tracks.where((t) => t.source == s.key).length} in library · ${events.where((e) => e.source == s.key).length} listens',
                                '${lib.tracks.where((t) => t.source == s.key).length} en biblioteca · ${events.where((e) => e.source == s.key).length} escuchas',
                              ),
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(tr(context, s.noteEn, s.noteEs), style: theme.textTheme.bodySmall),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      cap(s.caps.playsInPrism || s.caps.embed, s.caps.embed ? tr(context, 'Plays in Prism (their player)', 'Suena en Prism (su reproductor)') : tr(context, 'Plays in Prism', 'Suena en Prism')),
                      if (s.caps.otherApp) cap(externalMusicSupported, tr(context, 'Records their app (Android)', 'Registra su app (Android)')),
                      if (s.caps.api) cap(true, tr(context, 'Search with your key', 'Buscar con tu clave')),
                      cap(s.caps.links, tr(context, 'Save links', 'Guardar enlaces')),
                      cap(s.caps.linkDetails, tr(context, 'Auto details', 'Datos automáticos')),
                      cap(s.caps.historyFile || s.caps.historyOnline, tr(context, 'Import history', 'Importar historial')),
                      cap(s.caps.account, tr(context, 'Account sign-in', 'Inicio de sesión')),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (s.key == 'local') HubPill(tr(context, 'Add files', 'Añadir archivos'), icon: Icons.add_rounded, onTap: () => importMusic(context, ref)),
                      if (s.caps.links && s.key != 'local') HubPill(tr(context, 'Add a link', 'Añadir enlace'), icon: Icons.link_rounded, onTap: () => showAddLink(context)),
                      if (s.caps.historyFile || s.caps.historyOnline || s.caps.playlistFile)
                        HubPill(tr(context, 'Import', 'Importar'), icon: Icons.download_rounded, onTap: () => showMusicImport(context)),
                      if (s.caps.searchOut)
                        HubPill(
                          tr(context, 'Open', 'Abrir'),
                          icon: Icons.open_in_new_rounded,
                          onTap: () => openMusicLink(context, s.searchUri('').toString().replaceAll(RegExp(r'[?&/]?(q|term|search_query)=?$'), '')),
                        ),
                      PrismChip(
                        label: settings.excludedSources.contains(s.key) ? tr(context, 'Not recorded', 'Sin registrar') : tr(context, 'Recorded', 'Registrada'),
                        selected: !settings.excludedSources.contains(s.key),
                        onTap: () => saveMxSettings(ref, {
                          'excluded': settings.excludedSources.contains(s.key)
                              ? [
                                  for (final x in settings.excludedSources)
                                    if (x != s.key) x,
                                ]
                              : [...settings.excludedSources, s.key],
                        }),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({required this.ok, required this.label, required this.detail});
  final bool? ok;
  final String label;
  final String detail;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(ok == null ? Icons.info_outline_rounded : (ok! ? Icons.check_circle_rounded : Icons.pause_circle_rounded), size: 18, color: ok == null ? cs.outline : (ok! ? cs.primary : cs.tertiary)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                Text(detail, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────────── Settings ─────────────────────────────

Future<void> showMusicSettings(BuildContext context) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (_, scroll) => _Settings(scroll: scroll),
);

String mxPageLabel(BuildContext c, String k) => switch (k) {
  'listen' => tr(c, 'Listen', 'Escuchar'),
  'discover' => tr(c, 'Discover', 'Descubrir'),
  'search' => tr(c, 'Search', 'Buscar'),
  'library' => tr(c, 'Library', 'Biblioteca'),
  'playlists' => tr(c, 'Playlists', 'Listas'),
  'headmates' => tr(c, 'Headmates', 'Headmates'),
  'history' => tr(c, 'History', 'Historial'),
  'stats' => tr(c, 'Stats', 'Estadísticas'),
  'sessions' => tr(c, 'Sessions', 'Sesiones'),
  'inbox' => tr(c, 'Inbox', 'Buzón'),
  'memories' => tr(c, 'Memories', 'Recuerdos'),
  'connections' => tr(c, 'Connections', 'Conexiones'),
  _ => k,
};

IconData mxPageIcon(String k) => switch (k) {
  'listen' => Icons.home_rounded,
  'discover' => Icons.explore_rounded,
  'search' => Icons.search_rounded,
  'library' => Icons.library_music_rounded,
  'playlists' => Icons.queue_music_rounded,
  'headmates' => Icons.groups_rounded,
  'history' => Icons.history_rounded,
  'stats' => Icons.insights_rounded,
  'sessions' => Icons.album_rounded,
  'inbox' => Icons.mail_rounded,
  'memories' => Icons.bookmark_rounded,
  _ => Icons.hub_rounded,
};

class _Settings extends ConsumerStatefulWidget {
  const _Settings({required this.scroll});
  final ScrollController scroll;
  @override
  ConsumerState<_Settings> createState() => _SettingsState();
}

class _SettingsState extends ConsumerState<_Settings> {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = ref.watch(mxSettingsProvider);
    final c = ref.read(musicControllerProvider.notifier);
    final names = ref.watch(memberNameMapProvider);
    Widget chips<T>(List<(T, String)> opts, T current, void Function(T) on) => Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [for (final (v, l) in opts) PrismChip(label: l, selected: v == current, onTap: () => on(v))],
    );
    return ListView(
      controller: widget.scroll,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
      children: [
        PrismSheetTopBar(title: tr(context, 'Music settings', 'Ajustes de Música')),
        if (deviceMusicSupported) ...[const DeviceMusicCard(), const SizedBox(height: 8)],
        // Playback
        MxHeading(tr(context, 'Playback', 'Reproducción'), top: 4),
        HmLabel(tr(context, 'Speed (local files)', 'Velocidad (archivos locales)'), top: 0),
        chips<double>([(0.75, '0.75×'), (1.0, '1×'), (1.25, '1.25×'), (1.5, '1.5×'), (2.0, '2×')], c.speed, (v) async {
          await c.setSpeed(v);
          setState(() {});
        }),
        HmLabel(tr(context, 'Sleep timer', 'Temporizador')),
        chips<String>(
          [('off', tr(context, 'Off', 'No')), ('15', '15m'), ('30', '30m'), ('45', '45m'), ('60', '1h'), ('end', tr(context, 'End of song', 'Fin de canción'))],
          c.sleepAtTrackEnd ? 'end' : (c.sleepAt == null ? 'off' : 'on'),
          (v) {
            if (v == 'off') {
              c.setSleepTimer(null);
            } else if (v == 'end') {
              c.setSleepTimer(null, endOfTrack: true);
            } else {
              c.setSleepTimer(Duration(minutes: int.parse(v)));
            }
            setState(() {});
            PrismToast.show(context, message: v == 'off' ? tr(context, 'Sleep timer off', 'Temporizador desactivado') : tr(context, 'Sleep timer set', 'Temporizador activado'));
          },
        ),
        if (c.sleepAt != null)
          Text(
            tr(context, 'Pausing at ${DateFormat.jm(context.dateLocale).format(c.sleepAt!)}, fading out.', 'Pausa a las ${DateFormat.jm(context.dateLocale).format(c.sleepAt!)}, con fundido.'),
            style: theme.textTheme.bodySmall,
          ),
        const SizedBox(height: 8),
        ListTileLike(
          icon: Icons.palette_rounded,
          label: tr(context, 'Player look', 'Aspecto del reproductor'),
          subtitle: tr(context, 'Bar, bubble or hidden; artwork background', 'Barra, burbuja u oculto; fondo de portada'),
          onTap: () => showPlayerLookSheet(context),
        ),
        // Tracking
        MxHeading(tr(context, 'Tracking', 'Registro'), top: 18),
        HmLabel(tr(context, 'A song counts after', 'Una canción cuenta tras'), top: 0),
        chips<int>([(10, '10s'), (30, '30s'), (60, '1m'), (120, '2m')], s.minSeconds, (v) => saveMxSettings(ref, {'minSeconds': v})),
        HmLabel(tr(context, '…or this much of the song', '…o esta parte de la canción')),
        chips<int>([(0, tr(context, 'Off', 'No')), (25, '25%'), (50, '50%'), (75, '75%')], s.minPercent, (v) => saveMxSettings(ref, {'minPercent': v})),
        PrismSwitchRow(
          title: tr(context, 'Keep skipped songs', 'Guardar canciones saltadas'),
          subtitle: tr(context, 'Recorded and marked as skipped, so skip rates are accurate.', 'Se guardan marcadas como saltadas, para que la tasa de saltos sea exacta.'),
          value: s.keepSkips,
          onChanged: (v) => saveMxSettings(ref, {'keepSkips': v}),
        ),
        PrismSwitchRow(
          title: tr(context, 'Private listening', 'Escucha privada'),
          subtitle: tr(context, 'Nothing is recorded while on.', 'No se registra nada mientras esté activada.'),
          value: s.private,
          onChanged: (v) => saveMxSettings(ref, {'private': v}),
        ),
        Text(
          tr(
            context,
            'Paused time never counts. A song is recorded once, even if it’s also imported later.',
            'El tiempo en pausa nunca cuenta. Una canción se registra una vez, aunque se importe después.',
          ),
          style: theme.textTheme.bodySmall,
        ),
        // Plurality
        MxHeading(tr(context, 'Plurality', 'Pluralidad'), top: 18),
        ListTileLike(
          icon: Icons.headphones_rounded,
          label: tr(context, 'Listening as', 'Escuchando como'),
          subtitle: listeningAsLabel(context, ref, s, ref.watch(mxListenersNowProvider)),
          onTap: () => showListeningAsSheet(context),
        ),
        HmLabel(tr(context, 'When fronting changes mid-song', 'Si el frente cambia a mitad de canción')),
        chips<String>(
          [
            (MxFrontChange.keep, tr(context, 'Keep the first listener', 'Mantener el primero')),
            (MxFrontChange.split, tr(context, 'Split the song', 'Dividir la canción')),
            (MxFrontChange.latest, tr(context, 'Give it to the new front', 'Dársela al nuevo frente')),
          ],
          s.frontChange,
          (v) => saveMxSettings(ref, {'frontChange': v}),
        ),
        Text(
          tr(
            context,
            'Music never stops when fronting changes, and what’s playing is never used to guess who is fronting.',
            'La música nunca se detiene cuando cambia el frente, y lo que suena nunca se usa para adivinar quién está al frente.',
          ),
          style: theme.textTheme.bodySmall,
        ),
        HmLabel(tr(context, 'Never record listening for', 'Nunca registrar las escuchas de')),
        HmMemberChips(selected: s.untracked.toSet(), onChanged: (v) => saveMxSettings(ref, {'untracked': v.toList()})),
        // Pages
        MxHeading(
          tr(context, 'Pages', 'Páginas'),
          top: 18,
          subtitle: tr(context, 'Pinned pages sit in Music’s top bar; the rest are under More.', 'Las páginas fijadas van en la barra de Música; el resto en Más.'),
        ),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final k in mxPages)
              PrismChip(
                label: mxPageLabel(context, k),
                selected: s.primaryPages.contains(k),
                onTap: () {
                  final cur = [...s.primaryPages];
                  if (cur.contains(k)) {
                    if (cur.length > 1) cur.remove(k);
                  } else {
                    cur.add(k);
                  }
                  saveMxSettings(ref, {
                    'pages': [
                      for (final p in mxPages)
                        if (cur.contains(p)) p,
                    ],
                  });
                },
              ),
          ],
        ),
        // Theme songs on switch
        MxHeading(tr(context, 'Theme songs', 'Canciones tema'), top: 18),
        Text(
          tr(context, 'When someone with a theme song switches in:', 'Cuando alguien con canción tema entra al frente:'),
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final (k, en, es) in [
              (ThemeOnSwitch.off, 'Do nothing', 'Nada'),
              (ThemeOnSwitch.ask, 'Offer to play it', 'Ofrecer reproducirla'),
              (ThemeOnSwitch.play, 'Play it', 'Reproducirla'),
            ])
              PrismChip(label: tr(context, en, es), selected: s.themeOnSwitch == k, onTap: () => saveMxSettings(ref, {'themeOnSwitch': k})),
          ],
        ),
        if (s.themeOnSwitch != ThemeOnSwitch.off)
          PrismSwitchRow(
            title: tr(context, 'Then play their favourites', 'Luego sus favoritas'),
            subtitle: tr(context, 'Music that’s already playing is never interrupted.', 'Nunca se interrumpe la música que ya suena.'),
            value: s.themeThenFavourites,
            onChanged: (v) => saveMxSettings(ref, {'themeFavs': v}),
          ),
        // Home and discovery
        MxHeading(tr(context, 'Home and discovery', 'Inicio y descubrimiento'), top: 18),
        PrismSwitchRow(title: tr(context, 'Greet the listener by name', 'Saludar por nombre'), value: s.greeting, onChanged: (v) => saveMxSettings(ref, {'greeting': v})),
        PrismSwitchRow(
          title: tr(context, 'Bring back songs from this day', 'Recordar canciones de este día'),
          subtitle: tr(context, 'On this day and memories on the home page', 'Un día como hoy y recuerdos en el inicio'),
          value: s.memories,
          onChanged: (v) => saveMxSettings(ref, {'memories': v}),
        ),
        HmLabel(tr(context, 'How adventurous mixes are', 'Lo atrevidas que son las mezclas')),
        chips<int>(
          [
            (0, tr(context, 'Familiar', 'Conocidas')),
            (30, tr(context, 'A little new', 'Algo nuevo')),
            (60, tr(context, 'Half new', 'Mitad nuevas')),
            (90, tr(context, 'Mostly new', 'Casi todo nuevo')),
          ],
          s.discovery,
          (v) => saveMxSettings(ref, {'discovery': v}),
        ),
        HmLabel(tr(context, 'Artists to leave out of mixes', 'Artistas excluidos de las mezclas')),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final a in s.excludedArtists)
              HubPill(
                a,
                icon: Icons.close_rounded,
                onTap: () => saveMxSettings(ref, {
                  'noArtists': [
                    for (final x in s.excludedArtists)
                      if (x != a) x,
                  ],
                }),
              ),
            HubPill(
              tr(context, 'Add', 'Añadir'),
              icon: Icons.add_rounded,
              onTap: () async {
                final ctl = TextEditingController();
                final v = await PrismDialog.show<String>(
                  context: context,
                  title: tr(context, 'Artist', 'Artista'),
                  builder: (ctx) => Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      PrismTextField(controller: ctl, autofocus: true, onSubmitted: (x) => Navigator.of(ctx).pop(x)),
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerRight,
                        child: PrismButton(label: tr(context, 'Add', 'Añadir'), tone: PrismButtonTone.filled, onPressed: () => Navigator.of(ctx).pop(ctl.text)),
                      ),
                    ],
                  ),
                );
                if (v != null && v.trim().isNotEmpty)
                  await saveMxSettings(ref, {
                    'noArtists': [...s.excludedArtists, v.trim()],
                  });
              },
            ),
          ],
        ),
        // Data
        MxHeading(tr(context, 'Your data', 'Tus datos'), top: 18),
        ListTileLike(icon: Icons.download_rounded, label: tr(context, 'Import history or playlists', 'Importar historial o listas'), onTap: () => showMusicImport(context)),
        ListTileLike(
          icon: Icons.ios_share_rounded,
          label: tr(context, 'Export listening history', 'Exportar historial'),
          onTap: () => exportListenHistory(context, ref, ref.read(listenEventsProvider)),
        ),
        ListTileLike(
          icon: Icons.person_remove_rounded,
          label: tr(context, 'Delete one headmate’s listening', 'Eliminar las escuchas de un headmate'),
          onTap: () async {
            var who = <String>{};
            final ok = await PrismDialog.show<bool>(
              context: context,
              title: tr(context, 'Whose listening?', '¿De quién?'),
              builder: (ctx) => StatefulBuilder(
                builder: (ctx, set) => Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    HmMemberChips(selected: who, multi: false, onChanged: (v) => set(() => who = v)),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerRight,
                      child: PrismButton(label: tr(context, 'Delete', 'Eliminar'), tone: PrismButtonTone.destructive, onPressed: () => Navigator.of(ctx).pop(true)),
                    ),
                  ],
                ),
              ),
            );
            if (ok != true || who.isEmpty) return;
            final n = ref.read(trackerNotifierProvider.notifier);
            var count = 0;
            for (final e in ref.read(listenRecordsProvider)) {
              if (e.members.length == 1 && e.members.first == who.first) {
                await n.delete(e.id);
                count++;
              } else if (e.members.contains(who.first) && e.record != null) {
                final rest = [
                  for (final m in e.members)
                    if (m != who.first) m,
                ];
                await n.save(e.record!.copyWith(memberId: rest.firstOrNull).withFields({'members': rest}));
              }
            }
            if (context.mounted) PrismToast.success(context, message: tr(context, 'Removed $count listens for ${names[who.first] ?? '?'}', 'Eliminadas $count escuchas de ${names[who.first] ?? '?'}'));
          },
        ),
        ListTileLike(
          icon: Icons.delete_forever_rounded,
          label: tr(context, 'Delete all listening history', 'Eliminar todo el historial'),
          destructive: true,
          onTap: () async {
            final ok = await PrismDialog.confirm(
              context: context,
              title: tr(context, 'Delete all listening history?', '¿Eliminar todo el historial?'),
              message: tr(
                context,
                'Every listen, imported or recorded, is removed. Songs, playlists and profiles stay.',
                'Se eliminan todas las escuchas, importadas o registradas. Las canciones, listas y perfiles se quedan.',
              ),
              confirmLabel: tr(context, 'Delete', 'Eliminar'),
              cancelLabel: tr(context, 'Cancel', 'Cancelar'),
              destructive: true,
            );
            if (!ok) return;
            final n = ref.read(trackerNotifierProvider.notifier);
            for (final e in ref.read(listenRecordsProvider)) {
              await n.delete(e.id);
            }
            await saveMxSettings(ref, {'since': DateTime.now().millisecondsSinceEpoch});
          },
        ),
        const SizedBox(height: 8),
        Text(
          tr(
            context,
            'Listening history, profiles and playlists’ owners are stored with the rest of your Prism data and follow its backup and sync. Song files stay on this device. Nothing is shared with music services.',
            'El historial, los perfiles y los dueños de las listas se guardan con el resto de tus datos de Prism y siguen su copia y sincronización. Los archivos de música se quedan en este dispositivo. No se comparte nada con servicios de música.',
          ),
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}
