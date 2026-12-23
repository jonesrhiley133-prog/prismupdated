import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'package:prism_plurality/features/headmates/headmate_tools.dart';
import 'package:prism_plurality/features/music/hub/mx_external.dart';
import 'package:prism_plurality/features/music/hub/mx_youtube.dart';
import 'package:prism_plurality/features/music/models/music_models.dart';
import 'package:prism_plurality/features/music/services/music_library.dart';
import 'package:prism_plurality/features/music/hub/mx_song.dart';
import 'package:prism_plurality/features/music/hub/mx_widgets.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_spinner.dart';

/// Connections: recording other apps' listening (Android) and the optional
/// YouTube API key.

class OtherAppsStatusRow extends ConsumerWidget {
  const OtherAppsStatusRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final c = ref.watch(externalConfigProvider);
    final (bool? ok, String detail) = !externalMusicSupported
        ? (null, tr(context, 'Android only. On this device, import other apps’ history instead.', 'Solo en Android. En este dispositivo, importa el historial de otras apps.'))
        : !c.on
        ? (null, tr(context, 'Off. Turn it on below to record what you play in other apps.', 'Desactivado. Actívalo abajo para registrar lo que escuchas en otras apps.'))
        : !c.granted
        ? (false, tr(context, 'Waiting for notification access.', 'Esperando el acceso a notificaciones.'))
        : (true, tr(context, 'Working · ${c.apps.length} apps', 'Funciona · ${c.apps.length} apps'));
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(ok == null ? Icons.info_outline_rounded : (ok ? Icons.check_circle_rounded : Icons.pause_circle_rounded), size: 18, color: ok == null ? cs.outline : (ok ? cs.primary : cs.tertiary)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr(context, 'Other apps on this device', 'Otras apps del dispositivo'), style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                Text(detail, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class OtherAppsCard extends ConsumerStatefulWidget {
  const OtherAppsCard({super.key});
  @override
  ConsumerState<OtherAppsCard> createState() => _OtherAppsCardState();
}

class _OtherAppsCardState extends ConsumerState<OtherAppsCard> with WidgetsBindingObserver {
  Map<String, String> _apps = const {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadApps();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Coming back from Android's settings: check whether access was granted.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(externalConfigProvider.notifier).refresh();
      _loadApps();
    }
  }

  Future<void> _loadApps() async {
    final a = await ref.read(externalConfigProvider.notifier).apps();
    if (mounted) setState(() => _apps = a);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = ref.watch(externalConfigProvider);
    final n = ref.read(externalConfigProvider.notifier);
    final names = {..._apps};
    for (final p in c.apps) {
      names.putIfAbsent(p, () => p);
    }
    final keys = names.keys.toList()..sort((a, b) => names[a]!.toLowerCase().compareTo(names[b]!.toLowerCase()));
    return HubCard(
      title: tr(context, 'Listening in other apps', 'Escuchas en otras apps'),
      icon: Icons.phone_android_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            tr(
              context,
              'Record songs you play in Spotify, YouTube Music, SoundCloud and other apps on this phone. Prism only sees the song each app reports as playing; it never reads your notifications. Only time spent playing counts, and Music’s rules for who was listening apply.',
              'Registra las canciones que escuchas en Spotify, YouTube Music, SoundCloud y otras apps de este teléfono. Prism solo ve la canción que cada app indica que suena; nunca lee tus notificaciones. Solo cuenta el tiempo de reproducción, y se aplican las reglas de Música sobre quién escuchaba.',
            ),
            style: theme.textTheme.bodySmall,
          ),
          PrismSwitchRow(
            title: tr(context, 'Record other apps', 'Registrar otras apps'),
            subtitle: tr(context, 'Only on this phone', 'Solo en este teléfono'),
            value: c.on,
            onChanged: (v) async {
              await n.setOn(v);
              if (v && !c.granted && context.mounted) {
                final ok = await PrismDialog.confirm(
                  context: context,
                  title: tr(context, 'Allow notification access', 'Permitir acceso a notificaciones'),
                  message: tr(
                    context,
                    'Android only lets apps see what other apps are playing through notification access. On the next screen, find Prism and turn it on. Prism uses it only to see the song that’s playing, and you can turn it off at any time.',
                    'Android solo deja ver lo que suena en otras apps a través del acceso a notificaciones. En la siguiente pantalla, busca Prism y actívalo. Prism lo usa solo para ver la canción que suena, y puedes desactivarlo cuando quieras.',
                  ),
                  confirmLabel: tr(context, 'Open settings', 'Abrir ajustes'),
                  cancelLabel: tr(context, 'Not now', 'Ahora no'),
                );
                if (ok) await n.openSettings();
              }
            },
          ),
          if (c.on && !c.granted)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: PrismButton(label: tr(context, 'Allow notification access', 'Permitir acceso a notificaciones'), icon: Icons.lock_open_rounded, tone: PrismButtonTone.filled, expanded: true, onPressed: n.openSettings),
            ),
          if (c.on) ...[
            HmLabelText(tr(context, 'Apps to record', 'Apps que registrar')),
            if (keys.isEmpty)
              Text(tr(context, 'No music apps found yet. Apps appear here once they play something.', 'Aún no hay apps de música. Aparecen aquí cuando reproducen algo.'), style: theme.textTheme.bodySmall)
            else
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final p in keys)
                    PrismChip(
                      label: names[p]!,
                      selected: c.apps.contains(p),
                      onTap: () => n.setApps(c.apps.contains(p) ? ({...c.apps}..remove(p)) : {...c.apps, p}),
                    ),
                ],
              ),
            const SizedBox(height: 8),
            Text(
              tr(
                context,
                'Songs are saved on the phone while Prism is closed and recorded next time you open it. Video and podcast apps are off unless you pick them.',
                'Las canciones se guardan en el teléfono mientras Prism está cerrado y se registran la próxima vez que lo abras. Las apps de vídeo y pódcast están desactivadas salvo que las elijas.',
              ),
              style: theme.textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

class YouTubeKeyCard extends ConsumerWidget {
  const YouTubeKeyCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final key = ref.watch(youtubeKeyProvider);
    final has = key.value != null;
    return HubCard(
      title: tr(context, 'YouTube API key (optional)', 'Clave de API de YouTube (opcional)'),
      icon: Icons.key_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            tr(
              context,
              'With your own key, Prism can search YouTube, get exact song lengths and import YouTube playlists. It isn’t needed to play YouTube links. The key stays in this device’s secure storage: it isn’t synced, backed up or exported.',
              'Con tu propia clave, Prism puede buscar en YouTube, obtener duraciones exactas e importar listas de YouTube. No hace falta para reproducir enlaces de YouTube. La clave se queda en el almacenamiento seguro de este dispositivo: no se sincroniza, ni se copia, ni se exporta.',
            ),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          if (has)
            Row(
              children: [
                Icon(Icons.check_circle_rounded, size: 18, color: theme.colorScheme.primary),
                const SizedBox(width: 6),
                Expanded(child: Text(tr(context, 'Key added (…${key.value!.substring(key.value!.length - 4)})', 'Clave añadida (…${key.value!.substring(key.value!.length - 4)})'))),
                HubPill(tr(context, 'Change', 'Cambiar'), icon: Icons.edit_rounded, onTap: () => showYouTubeKeySheet(context)),
                const SizedBox(width: 6),
                HubPill(
                  tr(context, 'Remove', 'Quitar'),
                  icon: Icons.delete_outline_rounded,
                  onTap: () async {
                    final ok = await PrismDialog.confirm(
                      context: context,
                      title: tr(context, 'Remove the YouTube key?', '¿Quitar la clave de YouTube?'),
                      message: tr(context, 'YouTube links still play. Search and playlist import stop until you add a key again.', 'Los enlaces de YouTube siguen sonando. La búsqueda y la importación de listas se detienen hasta que añadas otra clave.'),
                      confirmLabel: tr(context, 'Remove', 'Quitar'),
                      cancelLabel: tr(context, 'Cancel', 'Cancelar'),
                      destructive: true,
                    );
                    if (ok) await ref.read(youtubeKeyProvider.notifier).remove();
                  },
                ),
              ],
            )
          else
            PrismButton(label: tr(context, 'Add a key', 'Añadir una clave'), icon: Icons.add_rounded, expanded: true, onPressed: () => showYouTubeKeySheet(context)),
        ],
      ),
    );
  }
}

Future<void> showYouTubeKeySheet(BuildContext context) =>
    PrismSheet.showFullScreen<void>(context: context, builder: (_, scroll) => _KeySheet(scroll: scroll));

class _KeySheet extends ConsumerStatefulWidget {
  const _KeySheet({required this.scroll});
  final ScrollController scroll;
  @override
  ConsumerState<_KeySheet> createState() => _KeySheetState();
}

class _KeySheetState extends ConsumerState<_KeySheet> {
  final _key = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(youtubeKeyProvider.notifier).save(_key.text);
      if (mounted) {
        Navigator.of(context).pop();
        PrismToast.success(context, message: tr(context, 'YouTube key added', 'Clave de YouTube añadida'));
      }
    } on YtException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = switch (e.reason) {
            'quota' => tr(context, 'This key has used up today’s YouTube quota. It resets at midnight Pacific time.', 'Esta clave agotó la cuota de YouTube de hoy. Se reinicia a medianoche (hora del Pacífico).'),
            'key' => tr(context, 'YouTube didn’t accept this key. Check it’s copied in full, that YouTube Data API v3 is turned on, and that its restrictions allow this app.', 'YouTube no aceptó esta clave. Comprueba que esté completa, que YouTube Data API v3 esté activada y que sus restricciones permitan esta app.'),
            _ => tr(context, 'Couldn’t reach YouTube. Check your connection and try again.', 'No se pudo conectar con YouTube. Revisa la conexión e inténtalo de nuevo.'),
          };
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget step(int n, String text) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(radius: 11, backgroundColor: theme.colorScheme.primaryContainer, child: Text('$n', style: theme.textTheme.labelSmall)),
          const SizedBox(width: 10),
          Expanded(child: Text(text)),
        ],
      ),
    );
    return ListView(
      controller: widget.scroll,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
      children: [
        HmSheetBar(title: tr(context, 'YouTube API key', 'Clave de API de YouTube'), canSave: _key.text.trim().length >= 20 && !_busy, onSave: _save),
        HubCard(
          title: tr(context, 'Getting a key', 'Conseguir una clave'),
          icon: Icons.help_outline_rounded,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              step(1, tr(context, 'Open Google Cloud Console and create a project (any name).', 'Abre Google Cloud Console y crea un proyecto (cualquier nombre).')),
              step(2, tr(context, 'In APIs & Services › Library, turn on “YouTube Data API v3”.', 'En APIs y servicios › Biblioteca, activa «YouTube Data API v3».')),
              step(3, tr(context, 'In Credentials, choose Create credentials › API key.', 'En Credenciales, elige Crear credenciales › Clave de API.')),
              step(4, tr(context, 'Edit the key: under API restrictions, allow only YouTube Data API v3.', 'Edita la clave: en Restricciones de API, permite solo YouTube Data API v3.')),
              step(5, tr(context, 'Copy the key and paste it below.', 'Copia la clave y pégala abajo.')),
              const SizedBox(height: 4),
              HubPill(tr(context, 'Open Google Cloud Console', 'Abrir Google Cloud Console'), icon: Icons.open_in_new_rounded, onTap: () => openMusicLink(context, 'https://console.cloud.google.com/apis/library/youtube.googleapis.com')),
            ],
          ),
        ),
        const SizedBox(height: 12),
        HmLabel(tr(context, 'Your key', 'Tu clave')),
        PrismTextField(controller: _key, hintText: 'AIza…', obscureText: true, autocorrect: false, onChanged: (_) => setState(() {})),
        if (_busy) Padding(padding: const EdgeInsets.only(top: 12), child: Center(child: PrismSpinner(color: theme.colorScheme.primary, size: 22))),
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_error!, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error))),
        const SizedBox(height: 12),
        Text(
          tr(
            context,
            'Free keys get 10,000 units a day: about 100 searches, while lengths and playlist pages cost 1 unit each. Prism checks the key once when you save it. Only searches, video ids and playlist ids are sent to YouTube.',
            'Las claves gratuitas tienen 10.000 unidades al día: unas 100 búsquedas, mientras que las duraciones y páginas de listas cuestan 1 unidad cada una. Prism comprueba la clave una vez al guardarla. Solo se envían a YouTube búsquedas e ids de vídeos y listas.',
          ),
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}

// ----------------------------------------------------------- YouTube search

Future<Uint8List?> _thumbBytes(String? url) async {
  if (url == null) return null;
  try {
    final r = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 10));
    return r.statusCode == 200 && r.bodyBytes.length < 2 * 1024 * 1024 ? r.bodyBytes : null;
  } catch (_) {
    return null;
  }
}

/// Adds YouTube videos to the library as YouTube songs.
Future<List<Track>> addYouTubeVideos(WidgetRef ref, List<YtVideo> videos, {bool art = true}) async {
  final n = ref.read(musicLibraryProvider.notifier);
  return [
    for (final v in videos)
      await n.addLinkTrack(source: 'youtube', url: v.url, title: v.title, artist: v.artist, durationMs: v.durationMs, art: art ? await _thumbBytes(v.thumbnail) : null),
  ];
}

Track _transient(YtVideo v) => Track(id: 'yt:${v.id}', file: '', title: v.title, artist: v.artist, durationMs: v.durationMs, addedAt: DateTime.now(), source: 'youtube', url: v.url);

String ytErrorText(BuildContext context, Object e) => e is YtException && e.reason == 'quota'
    ? tr(context, 'Your YouTube key has used up today’s quota. It resets at midnight Pacific time.', 'Tu clave de YouTube agotó la cuota de hoy. Se reinicia a medianoche (hora del Pacífico).')
    : e is YtException && e.reason == 'key'
    ? tr(context, 'YouTube didn’t accept your key. Check it in Music › Connections.', 'YouTube no aceptó tu clave. Revísala en Música › Conexiones.')
    : tr(context, 'Couldn’t reach YouTube.', 'No se pudo conectar con YouTube.');

/// YouTube results on the Search page. Runs only when asked, since each
/// search uses about 1% of a free key's daily quota.
class YouTubeSearchSection extends ConsumerStatefulWidget {
  const YouTubeSearchSection({super.key, required this.query});
  final String query;
  @override
  ConsumerState<YouTubeSearchSection> createState() => _YouTubeSearchSectionState();
}

class _YouTubeSearchSectionState extends ConsumerState<YouTubeSearchSection> {
  String? _for;
  List<YtVideo>? _results;
  bool _busy = false;
  String? _error;
  final Set<String> _added = {};

  Future<void> _search(YouTubeApi api) async {
    final q = widget.query;
    setState(() {
      _busy = true;
      _error = null;
      _for = q;
    });
    try {
      final r = await api.search(q);
      if (mounted && _for == q) setState(() => _results = r);
    } catch (e) {
      if (mounted) setState(() => _error = ytErrorText(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final api = ref.watch(youtubeApiProvider);
    if (api == null || widget.query.isEmpty) return const SizedBox.shrink();
    final results = _for == widget.query ? _results : null;
    final videos = results ?? const <YtVideo>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MxHeading('YouTube', top: 18),
        if (results == null)
          PrismButton(
            label: tr(context, 'Search YouTube for “${widget.query}”', 'Buscar «${widget.query}» en YouTube'),
            icon: Icons.smart_display_rounded,
            expanded: true,
            enabled: !_busy,
            onPressed: () => _search(api),
          ),
        if (_busy) Padding(padding: const EdgeInsets.all(12), child: Center(child: PrismSpinner(color: theme.colorScheme.primary, size: 22))),
        if (_error != null) Text(_error!, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error)),
        if (results != null && results.isEmpty) Text(tr(context, 'No music videos found.', 'No se encontraron vídeos musicales.'), style: theme.textTheme.bodySmall),
        for (var i = 0; i < videos.length; i++)
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => mxPlay(context, ref, [for (final v in videos) _transient(v)], i, name: 'YouTube'),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox(
                      width: 80,
                      height: 45,
                      child: videos[i].thumbnail == null
                          ? ColoredBox(color: lookFillOf(context, theme.colorScheme.surfaceContainerHigh), child: const Icon(Icons.smart_display_rounded))
                          : Image.network(videos[i].thumbnail!, fit: BoxFit.cover, errorBuilder: (_, _, _) => const Icon(Icons.smart_display_rounded)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(videos[i].title, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyLarge),
                        Text(
                          [videos[i].artist, if (videos[i].durationMs > 0) formatTrackTime(Duration(milliseconds: videos[i].durationMs))].where((x) => x.isNotEmpty).join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: tr(context, 'Add to library', 'Añadir a la biblioteca'),
                    icon: Icon(_added.contains(videos[i].id) ? Icons.check_rounded : Icons.add_rounded),
                    onPressed: _added.contains(videos[i].id)
                        ? null
                        : () async {
                            setState(() => _added.add(videos[i].id));
                            await addYouTubeVideos(ref, [videos[i]]);
                            if (context.mounted) PrismToast.success(context, message: tr(context, 'Added “${videos[i].title}”', 'Añadida «${videos[i].title}»'));
                          },
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Imports a YouTube playlist link as a Prism playlist.
Future<void> importYouTubePlaylist(BuildContext context, WidgetRef ref, String playlistId) async {
  final api = ref.read(youtubeApiProvider);
  if (api == null) return;
  PrismToast.show(context, message: tr(context, 'Importing playlist…', 'Importando lista…'));
  try {
    final (title, videos) = await api.playlist(playlistId);
    final tracks = await addYouTubeVideos(ref, videos, art: videos.length <= 100);
    await ref.read(musicLibraryProvider.notifier).createPlaylist(title, trackIds: [for (final t in tracks) t.id], description: 'YouTube');
    if (context.mounted) PrismToast.success(context, message: tr(context, 'Imported “$title” · ${tracks.length} songs', 'Importada «$title» · ${tracks.length} canciones'));
  } catch (e) {
    if (context.mounted) PrismToast.error(context, message: ytErrorText(context, e));
  }
}
