import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

import 'package:prism_plurality/features/music/hub/mx_tracker.dart';
import 'package:prism_plurality/features/music/hub/mx_widgets.dart';
import 'package:prism_plurality/features/music/hub/mx_youtube.dart';
import 'package:prism_plurality/features/music/models/music_models.dart';
import 'package:prism_plurality/features/music/services/music_library.dart';
import 'package:prism_plurality/features/music/services/music_player.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_spinner.dart';

/// YouTube and SoundCloud songs play inside Prism through each service's
/// official embedded player, shown on screen as their terms require. Prism
/// times them from the player's own play/pause/end events, like its own
/// player. Audio doesn't continue in the background.

bool get embedSupported => !kIsWeb && (Platform.isAndroid || Platform.isIOS || Platform.isMacOS);

/// Which embedded player can play [t], if any: 'youtube' or 'soundcloud'.
String? embedKind(Track t) {
  final url = t.url;
  if (url == null) return null;
  if ((t.source == 'youtube' || t.source == 'youtubeMusic' || t.source == 'link') && youtubeVideoId(url) != null) return 'youtube';
  if (t.source == 'soundcloud' && Uri.tryParse(url)?.host.contains('soundcloud') == true) return 'soundcloud';
  return null;
}

bool canEmbed(Track t) => embedSupported && embedKind(t) != null;

/// Pages are loaded from this address so the players can identify the app
/// (YouTube's embedded player requires a referrer).
const embedOrigin = 'https://com.prismplural.prism';

String _esc(String s) => const HtmlEscape(HtmlEscapeMode.attribute).convert(s);

String youtubeEmbedHtml(String videoId) =>
    '''
<!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="referrer" content="strict-origin-when-cross-origin">
<style>html,body{margin:0;height:100%;background:#000;overflow:hidden}#p{position:absolute;inset:0;width:100%;height:100%}</style></head>
<body><div id="p"></div>
<script>
var player;
function send(t,v){var d=0;try{d=player.getDuration()||0}catch(_){} Prism.postMessage(JSON.stringify({t:t,v:v,d:d}));}
function onYouTubeIframeAPIReady(){
  player=new YT.Player('p',{width:'100%',height:'100%',videoId:'${_esc(videoId)}',
    playerVars:{autoplay:1,playsinline:1,rel:0,modestbranding:1,origin:'$embedOrigin',widget_referrer:'$embedOrigin'},
    events:{onReady:function(e){send('ready',0);e.target.playVideo();},
      onStateChange:function(e){send('state',e.data);},
      onError:function(e){send('error',e.data);}}});
}
function prismPlay(){try{player.playVideo()}catch(_){}}
function prismPause(){try{player.pauseVideo()}catch(_){}}
</script>
<script src="https://www.youtube.com/iframe_api"></script>
</body></html>''';

String soundcloudEmbedHtml(String url) =>
    '''
<!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1">
<style>html,body{margin:0;height:100%;background:#000;overflow:hidden}iframe{position:absolute;inset:0;width:100%;height:100%;border:0}</style></head>
<body><iframe id="sc" allow="autoplay" src="https://w.soundcloud.com/player/?url=${Uri.encodeComponent(url)}&auto_play=true&visual=true&show_comments=false&show_reposts=false"></iframe>
<script src="https://w.soundcloud.com/player/api.js"></script>
<script>
var w=SC.Widget(document.getElementById('sc'));
function send(t,v,d){Prism.postMessage(JSON.stringify({t:t,v:v,d:d||0}));}
w.bind(SC.Widget.Events.READY,function(){w.getDuration(function(d){send('ready',0,d/1000)});w.play();});
w.bind(SC.Widget.Events.PLAY,function(){w.getDuration(function(d){send('state',1,d/1000)});});
w.bind(SC.Widget.Events.PAUSE,function(){send('state',2)});
w.bind(SC.Widget.Events.FINISH,function(){send('state',0)});
w.bind(SC.Widget.Events.ERROR,function(){send('error',0)});
function prismPlay(){w.play()} function prismPause(){w.pause()}
</script></body></html>''';

/// A player event: kind ('ready', 'state', 'error'), state and duration.
/// States follow YouTube: 1 playing, 2 paused, 0 ended, 3 buffering.
({String kind, int state, int durationMs})? parseEmbedMessage(String raw) {
  try {
    final j = jsonDecode(raw);
    if (j is! Map || j['t'] is! String) return null;
    final d = j['d'] is num ? ((j['d'] as num) * 1000).round() : 0;
    return (kind: j['t'] as String, state: j['v'] is num ? (j['v'] as num).toInt() : -1, durationMs: d);
  } catch (_) {
    return null;
  }
}

/// Plays [tracks] from [index] in the embedded player. Songs it can't embed
/// are skipped over.
Future<void> showEmbedPlayer(BuildContext context, List<Track> tracks, int index, {String? name}) {
  final list = [
    for (final t in tracks)
      if (embedKind(t) != null) t,
  ];
  final start = list.indexWhere((t) => t.id == tracks[index].id);
  if (list.isEmpty || start < 0) return Future.value();
  return PrismSheet.showFullScreen<void>(context: context, builder: (_, scroll) => _EmbedPlayer(tracks: list, start: start, name: name));
}

class _EmbedPlayer extends ConsumerStatefulWidget {
  const _EmbedPlayer({required this.tracks, required this.start, this.name});
  final List<Track> tracks;
  final int start;
  final String? name;
  @override
  ConsumerState<_EmbedPlayer> createState() => _EmbedPlayerState();
}

class _EmbedPlayerState extends ConsumerState<_EmbedPlayer> {
  late int _i = widget.start;
  late final WebViewController _web;
  late final ListenTracker _tracker = ref.read(listenTrackerProvider.notifier);
  late final MusicLibraryNotifier _lib = ref.read(musicLibraryProvider.notifier);
  bool _playing = false;
  bool _loading = true;
  String? _error;
  int _duration = 0;

  Track get _track => widget.tracks[_i];

  @override
  void initState() {
    super.initState();
    // Only one thing plays at a time.
    unawaited(ref.read(musicControllerProvider.notifier).pause());
    final PlatformWebViewControllerCreationParams params = WebViewPlatform.instance is WebKitWebViewPlatform
        ? WebKitWebViewControllerCreationParams(allowsInlineMediaPlayback: true, mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{})
        : const PlatformWebViewControllerCreationParams();
    _web = WebViewController.fromPlatformCreationParams(params)
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF000000))
      ..addJavaScriptChannel('Prism', onMessageReceived: (m) => _onMessage(m.message))
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (r) {
            // Links inside the player (the logo, "watch on YouTube") open
            // outside Prism instead of replacing the player.
            final u = Uri.tryParse(r.url);
            if (r.isMainFrame && u != null && !r.url.startsWith(embedOrigin) && !r.url.startsWith('about:')) {
              unawaited(openMusicLink(context, r.url));
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      );
    final platform = _web.platform;
    if (platform is AndroidWebViewController) {
      unawaited(platform.setMediaPlaybackRequiresUserGesture(false));
    }
    _load();
  }

  void _load() {
    setState(() {
      _loading = true;
      _error = null;
      _playing = false;
      _duration = _track.durationMs;
    });
    final t = _track;
    final html = embedKind(t) == 'youtube' ? youtubeEmbedHtml(youtubeVideoId(t.url!)!) : soundcloudEmbedHtml(t.url!);
    unawaited(_web.loadHtmlString(html, baseUrl: embedOrigin));
  }

  void _onMessage(String raw) {
    final e = parseEmbedMessage(raw);
    if (e == null || !mounted) return;
    if (e.durationMs > 0) _duration = e.durationMs;
    switch (e.kind) {
      case 'ready':
        setState(() => _loading = false);
      case 'error':
        _tracker.embedState(_track, false, durationMs: _duration);
        setState(() {
          _loading = false;
          _playing = false;
          _error = e.state == 101 || e.state == 150 || e.state == 152 || e.state == 153
              ? tr(context, 'The owner doesn’t allow this one to play outside their site.', 'El propietario no permite reproducirla fuera de su sitio.')
              : tr(context, 'This couldn’t be played here.', 'No se pudo reproducir aquí.');
        });
      case 'state':
        final playing = e.state == 1;
        _tracker.embedState(_track, playing, durationMs: _duration);
        setState(() {
          _loading = false;
          _playing = playing;
        });
        if (e.state == 0) {
          _rememberLength();
          _tracker.embedEnd();
          if (_i < widget.tracks.length - 1) _go(_i + 1);
        }
    }
  }

  /// Keeps the length the player reported, for stats and smart playlists.
  void _rememberLength() {
    final t = _track;
    if (t.durationMs == 0 && _duration > 0) unawaited(_lib.updateTrack(t.copyWith(durationMs: _duration)));
  }

  void _go(int i) {
    _rememberLength();
    _tracker.embedEnd();
    setState(() => _i = i);
    _load();
  }

  @override
  void dispose() {
    _rememberLength();
    _tracker.embedEnd();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = _track;
    final yt = embedKind(t) == 'youtube';
    return Column(
      children: [
        PrismSheetTopBar(title: widget.name ?? (yt ? 'YouTube' : 'SoundCloud')),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: AspectRatio(
              aspectRatio: yt ? 16 / 9 : 1,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  WebViewWidget(controller: _web),
                  if (_loading) Container(color: Colors.black54, alignment: Alignment.center, child: PrismSpinner(color: theme.colorScheme.primary)),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Column(
            children: [
              Text(t.title, textAlign: TextAlign.center, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
              if (t.artist.isNotEmpty) Text(t.artist, textAlign: TextAlign.center, style: theme.textTheme.bodyMedium),
              const SizedBox(height: 4),
              SourceMark(t.source, label: true),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(_error!, textAlign: TextAlign.center, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error)),
                ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(tooltip: tr(context, 'Previous', 'Anterior'), iconSize: 32, onPressed: _i > 0 ? () => _go(_i - 1) : null, icon: const Icon(Icons.skip_previous_rounded)),
                  const SizedBox(width: 12),
                  IconButton.filled(
                    tooltip: _playing ? tr(context, 'Pause', 'Pausa') : tr(context, 'Play', 'Reproducir'),
                    iconSize: 40,
                    onPressed: _error != null ? null : () => unawaited(_web.runJavaScript(_playing ? 'prismPause()' : 'prismPlay()')),
                    icon: Icon(_playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
                  ),
                  const SizedBox(width: 12),
                  IconButton(tooltip: tr(context, 'Next', 'Siguiente'), iconSize: 32, onPressed: _i < widget.tracks.length - 1 ? () => _go(_i + 1) : null, icon: const Icon(Icons.skip_next_rounded)),
                ],
              ),
              const SizedBox(height: 4),
              HubPill(tr(context, 'Open in ${yt ? 'YouTube' : 'SoundCloud'}', 'Abrir en ${yt ? 'YouTube' : 'SoundCloud'}'), icon: Icons.open_in_new_rounded, onTap: () => openMusicLink(context, t.url!)),
              const SizedBox(height: 10),
              Text(
                tr(context, 'Plays in the service’s own player, which needs the screen on. Prism times what you hear like any other song.', 'Suena en el reproductor del propio servicio, que necesita la pantalla encendida. Prism cronometra lo que escuchas como cualquier otra canción.'),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
        if (widget.tracks.length > 1)
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              itemCount: widget.tracks.length,
              itemBuilder: (_, i) => MxTrackRow(
                track: widget.tracks[i],
                onTap: () => _go(i),
                trailing: i == _i ? Icon(Icons.graphic_eq_rounded, color: theme.colorScheme.primary) : null,
              ),
            ),
          )
        else
          const Spacer(),
      ],
    );
  }
}
