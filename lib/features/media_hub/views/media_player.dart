import 'dart:async';
import 'dart:io';

import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';

import 'package:prism_plurality/features/media_hub/media_data.dart';
import 'package:prism_plurality/features/media_hub/views/media_ops.dart';
import 'package:prism_plurality/features/media_hub/views/media_widgets.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Resolves a playable file path. Device files play in place (streamed by
/// the platform player, never read into memory); encrypted chat files are
/// decrypted once to a temporary file.
Future<String?> playablePath(WidgetRef ref, MediaEntry e) async {
  if (e.source == MediaSource.video ||
      e.source == MediaSource.audio ||
      e.source == MediaSource.file) {
    return localPathOf(e.src);
  }
  final bytes = await loadMediaBytes(ref, e);
  if (bytes == null) return null;
  final dir = await getTemporaryDirectory();
  final f = File(
    p.join(dir.path, 'prism-play-${e.src.hashCode}${extensionFor(e)}'),
  );
  if (!await f.exists() || await f.length() != bytes.length) {
    await f.writeAsBytes(bytes, flush: true);
  }
  return f.path;
}

/// Playback with speed, loop, mute and a non-destructive trim range that
/// is stored with the item and respected wherever it plays here.
class MediaPlayerView extends ConsumerStatefulWidget {
  const MediaPlayerView({super.key, required this.entry, this.editable = true});
  final MediaEntry entry;
  final bool editable;
  @override
  ConsumerState<MediaPlayerView> createState() => _MediaPlayerViewState();
}

class _MediaPlayerViewState extends ConsumerState<MediaPlayerView> {
  VideoPlayerController? _video;
  AudioPlayer? _audio;
  StreamSubscription<Duration>? _posSub;
  bool _failed = false;
  bool _loading = true;
  Duration _pos = Duration.zero;
  Duration _dur = Duration.zero;
  bool _playing = false;
  bool _loop = false;
  bool _muted = false;
  double _speed = 1;
  RangeValues? _trim;
  bool _trimming = false;

  bool get _isVideo => widget.entry.cls == MediaClass.video;

  Duration get _start =>
      Duration(milliseconds: widget.entry.meta?.integer('trimStart') ?? 0);
  Duration? get _end {
    final v = widget.entry.meta?.integer('trimEnd');
    return v == null ? null : Duration(milliseconds: v);
  }

  @override
  void initState() {
    super.initState();
    _loop = widget.entry.meta?.flag('loop') ?? false;
    _muted = widget.entry.meta?.flag('muted') ?? false;
    _speed = (widget.entry.meta?.fields['speed'] as num?)?.toDouble() ?? 1;
    _init();
  }

  Future<void> _init() async {
    final path = await playablePath(ref, widget.entry);
    if (!mounted) return;
    if (path == null) {
      setState(() {
        _failed = true;
        _loading = false;
      });
      return;
    }
    try {
      if (_isVideo) {
        final c = VideoPlayerController.file(File(path));
        _video = c;
        await c.initialize();
        await c.setVolume(_muted ? 0 : 1);
        await c.setPlaybackSpeed(_speed);
        c.addListener(_onVideo);
        _dur = c.value.duration;
        if (_start > Duration.zero) await c.seekTo(_start);
      } else {
        final a = AudioPlayer();
        _audio = a;
        final d = await a.setFilePath(path);
        _dur = d ?? Duration.zero;
        await a.setVolume(_muted ? 0 : 1);
        await a.setSpeed(_speed);
        if (_start > Duration.zero) await a.seek(_start);
        _posSub = a.positionStream.listen(_onPos);
        a.playerStateStream.listen((s) {
          if (!mounted) return;
          if (s.processingState == ProcessingState.completed) _onEnd();
          setState(
            () => _playing =
                s.playing && s.processingState != ProcessingState.completed,
          );
        });
      }
    } catch (_) {
      _failed = true;
    }
    if (mounted) setState(() => _loading = false);
  }

  void _onVideo() {
    final c = _video;
    if (c == null || !mounted) return;
    _onPos(c.value.position);
    if (c.value.isCompleted) _onEnd();
    if (_playing != c.value.isPlaying)
      setState(() => _playing = c.value.isPlaying);
  }

  void _onPos(Duration d) {
    final end = _end;
    if (end != null && d >= end && _playing) {
      _onEnd();
      return;
    }
    if (mounted) setState(() => _pos = d);
  }

  Future<void> _onEnd() async {
    if (_loop) {
      await _seek(_start);
      await _play();
    } else {
      await _pause();
      await _seek(_start);
    }
  }

  Future<void> _play() async {
    await _video?.play();
    // just_audio's play() completes when playback stops.
    unawaited(_audio?.play());
  }

  Future<void> _pause() async {
    await _video?.pause();
    await _audio?.pause();
  }

  Future<void> _seek(Duration d) async {
    await _video?.seekTo(d);
    await _audio?.seek(d);
  }

  Future<void> _persist(String key, Object? v) async {
    if (!widget.editable) return;
    await ref.read(mediaHubActionsProvider).setField(widget.entry.src, key, v);
  }

  @override
  void dispose() {
    _video?.removeListener(_onVideo);
    _video?.dispose();
    _posSub?.cancel();
    _audio?.dispose();
    super.dispose();
  }

  String _fmt(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (_loading) {
      return const SizedBox(
        height: 200,
        child: Center(child: PrismLoadingState(size: 32)),
      );
    }
    if (_failed) {
      return Container(
        height: 160,
        alignment: Alignment.center,
        child: Text(
          tr(
            context,
            'This file isn\'t on this device or can\'t be played here.',
            'Este archivo no está en el dispositivo o no se puede reproducir.',
          ),
          textAlign: TextAlign.center,
        ),
      );
    }
    final maxMs = _dur.inMilliseconds
        .toDouble()
        .clamp(1, double.infinity)
        .toDouble();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_isVideo && _video != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: AspectRatio(
              aspectRatio: _video!.value.aspectRatio == 0
                  ? 16 / 9
                  : _video!.value.aspectRatio,
              child: GestureDetector(
                onTap: () => _playing ? _pause() : _play(),
                child: VideoPlayer(_video!),
              ),
            ),
          )
        else
          Container(
            height: 120,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: LinearGradient(
                colors: [
                  theme.colorScheme.primary.withValues(alpha: 0.25),
                  theme.colorScheme.tertiary.withValues(alpha: 0.12),
                ],
              ),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (widget.entry.meta?.str('poster') != null)
                  Opacity(
                    opacity: 0.5,
                    child: MediaThumb(
                      entry: widget.entry,
                      size: 400,
                      radius: 16,
                      showType: false,
                    ),
                  ),
                Center(
                  child: Icon(
                    widget.entry.cls == MediaClass.music
                        ? Icons.music_note
                        : Icons.graphic_eq,
                    size: 48,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 8),
        Row(
          children: [
            PrismIconButton(
              icon: _playing ? Icons.pause : Icons.play_arrow,
              tooltip: _playing
                  ? tr(context, 'Pause', 'Pausa')
                  : tr(context, 'Play', 'Reproducir'),
              onPressed: () => _playing ? _pause() : _play(),
            ),
            Text(_fmt(_pos), style: theme.textTheme.labelSmall),
            Expanded(
              child: Slider(
                value: _pos.inMilliseconds.toDouble().clamp(0, maxMs),
                max: maxMs,
                onChanged: (v) => _seek(Duration(milliseconds: v.round())),
              ),
            ),
            Text(_fmt(_dur), style: theme.textTheme.labelSmall),
          ],
        ),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final sp in const [0.5, 0.75, 1.0, 1.25, 1.5, 2.0])
              PrismChip(
                label: '${sp}x',
                selected: _speed == sp,
                onTap: () async {
                  setState(() => _speed = sp);
                  await _video?.setPlaybackSpeed(sp);
                  await _audio?.setSpeed(sp);
                  await _persist('speed', sp == 1 ? null : sp);
                },
              ),
            PrismChip(
              label: tr(context, 'Loop', 'Repetir'),
              selected: _loop,
              avatar: const Icon(Icons.repeat, size: 16),
              onTap: () async {
                setState(() => _loop = !_loop);
                await _persist('loop', _loop ? true : null);
              },
            ),
            PrismChip(
              label: tr(context, 'Mute', 'Silenciar'),
              selected: _muted,
              avatar: const Icon(Icons.volume_off_outlined, size: 16),
              onTap: () async {
                setState(() => _muted = !_muted);
                await _video?.setVolume(_muted ? 0 : 1);
                await _audio?.setVolume(_muted ? 0 : 1);
                await _persist('muted', _muted ? true : null);
              },
            ),
            if (widget.editable)
              PrismChip(
                label: _end != null || _start > Duration.zero
                    ? '${tr(context, 'Trim', 'Recortar')} ${_fmt(_start)}–${_fmt(_end ?? _dur)}'
                    : tr(context, 'Trim', 'Recortar'),
                selected: _trimming,
                avatar: const Icon(Icons.content_cut, size: 16),
                onTap: () => setState(() {
                  _trimming = !_trimming;
                  _trim = RangeValues(
                    _start.inMilliseconds.toDouble().clamp(0, maxMs),
                    (_end ?? _dur).inMilliseconds.toDouble().clamp(0, maxMs),
                  );
                }),
              ),
          ],
        ),
        if (_trimming && _trim != null) ...[
          const SizedBox(height: 8),
          RangeSlider(
            values: _trim!,
            max: maxMs,
            labels: RangeLabels(
              _fmt(Duration(milliseconds: _trim!.start.round())),
              _fmt(Duration(milliseconds: _trim!.end.round())),
            ),
            onChanged: (v) => setState(() => _trim = v),
          ),
          Text(
            tr(
              context,
              'Trimming is non-destructive: the original file is kept and Prism plays only this range.',
              'El recorte no es destructivo: se conserva el original y Prism solo reproduce este rango.',
            ),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              PrismButton(
                label: tr(context, 'Reset', 'Restablecer'),
                density: PrismControlDensity.compact,
                onPressed: () async {
                  await _persist('trimStart', null);
                  await _persist('trimEnd', null);
                  setState(() => _trimming = false);
                },
              ),
              const SizedBox(width: 8),
              PrismButton(
                label: tr(context, 'Save range', 'Guardar rango'),
                tone: PrismButtonTone.filled,
                density: PrismControlDensity.compact,
                onPressed: () async {
                  final s = _trim!.start.round();
                  final e = _trim!.end.round();
                  await _persist('trimStart', s <= 0 ? null : s);
                  await _persist('trimEnd', e >= maxMs.round() ? null : e);
                  await _seek(Duration(milliseconds: s));
                  setState(() => _trimming = false);
                },
              ),
            ],
          ),
        ],
      ],
    );
  }
}
