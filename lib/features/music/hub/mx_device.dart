import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:prism_plurality/features/music/services/music_library.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';

/// Music already on the phone (Android). After the person allows access
/// once, Prism reads Android's music index and plays songs where they are:
/// nothing is copied, so there's no import to wait for. New and deleted
/// songs are picked up whenever Prism comes back to the foreground.

const _channel = MethodChannel('com.prismplural.prism/device_music');

bool get deviceMusicSupported => !kIsWeb && Platform.isAndroid;

class DeviceMusicState {
  const DeviceMusicState({this.on = false, this.asked = false, this.granted = false, this.scanning = false, this.count = 0, this.lastScan, this.loaded = false, this.lastAdded = 0});
  final bool on;
  final bool asked;
  final bool granted;
  final bool scanning;
  final int count;
  final DateTime? lastScan;
  final bool loaded;
  final int lastAdded;

  DeviceMusicState copyWith({bool? on, bool? asked, bool? granted, bool? scanning, int? count, DateTime? lastScan, bool? loaded, int? lastAdded}) => DeviceMusicState(
    on: on ?? this.on,
    asked: asked ?? this.asked,
    granted: granted ?? this.granted,
    scanning: scanning ?? this.scanning,
    count: count ?? this.count,
    lastScan: lastScan ?? this.lastScan,
    loaded: loaded ?? this.loaded,
    lastAdded: lastAdded ?? this.lastAdded,
  );
}

class DeviceMusicNotifier extends Notifier<DeviceMusicState> {
  static const _kOn = 'music_device_on', _kAsked = 'music_device_asked';
  AppLifecycleListener? _life;

  @override
  DeviceMusicState build() {
    if (!deviceMusicSupported) return const DeviceMusicState(loaded: true);
    _life = AppLifecycleListener(onResume: () => unawaited(_resume()));
    ref.onDispose(() => _life?.dispose());
    unawaited(_load());
    return const DeviceMusicState();
  }

  Future<Permission> _permission() async {
    try {
      final sdk = await _channel.invokeMethod<int>('sdk') ?? 33;
      return sdk >= 33 ? Permission.audio : Permission.storage;
    } catch (_) {
      return Permission.audio;
    }
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final on = p.getBool(_kOn) ?? false;
    final asked = p.getBool(_kAsked) ?? false;
    final granted = await (await _permission()).isGranted;
    if (!ref.mounted) return;
    state = state.copyWith(on: on, asked: asked, granted: granted, loaded: true);
    if (on && granted) unawaited(sync());
  }

  Future<void> _resume() async {
    if (!state.on) return;
    final granted = await (await _permission()).isGranted;
    if (!ref.mounted) return;
    state = state.copyWith(granted: granted);
    final last = state.lastScan;
    if (granted && (last == null || DateTime.now().difference(last) > const Duration(minutes: 2))) unawaited(sync());
  }

  Future<void> _markAsked() async {
    state = state.copyWith(asked: true);
    await (await SharedPreferences.getInstance()).setBool(_kAsked, true);
  }

  /// Not now: don't ask again on its own (it stays available in settings).
  Future<void> dismiss() => _markAsked();

  /// Asks Android for access and, when given, reads the phone's music.
  /// Returns false when access wasn't given ([permanentlyDenied] then
  /// means only Android's settings can change it).
  Future<({bool ok, bool permanentlyDenied})> enable() async {
    await _markAsked();
    final perm = await _permission();
    var status = await perm.status;
    if (!status.isGranted) status = await perm.request();
    if (!status.isGranted) return (ok: false, permanentlyDenied: status.isPermanentlyDenied);
    state = state.copyWith(on: true, granted: true);
    await (await SharedPreferences.getInstance()).setBool(_kOn, true);
    await sync();
    return (ok: true, permanentlyDenied: false);
  }

  /// Stops using the phone's music and takes those songs out of Prism.
  Future<void> disable() async {
    state = state.copyWith(on: false, count: 0);
    await (await SharedPreferences.getInstance()).setBool(_kOn, false);
    await ref.read(musicLibraryProvider.notifier).removeDeviceSongs();
  }

  /// Brings songs back that were taken out of Prism one by one.
  Future<void> restoreHidden() async {
    await clearHiddenDeviceSongs();
    await sync();
  }

  Future<void> sync() async {
    if (state.scanning || !deviceMusicSupported) return;
    state = state.copyWith(scanning: true);
    try {
      final raw = await _channel.invokeListMethod<Object?>('scan') ?? const [];
      final songs = [for (final m in raw) ?DeviceSong.fromMap(m)];
      final lib = ref.read(musicLibraryProvider.notifier);
      final r = await lib.syncDeviceSongs(songs);
      if (!ref.mounted) return;
      final have = (ref.read(musicLibraryProvider).value?.tracks ?? const []).where((t) => t.isDevice).length;
      state = state.copyWith(scanning: false, count: have, lastScan: DateTime.now(), lastAdded: r.added);
      unawaited(_fetchArt(songs));
    } on PlatformException catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(scanning: false, granted: e.code == 'denied' ? false : null);
    } catch (_) {
      if (ref.mounted) state = state.copyWith(scanning: false);
    }
  }

  /// Covers, read from the phone a few at a time after the songs appear.
  Future<void> _fetchArt(List<DeviceSong> songs) async {
    final lib = ref.read(musicLibraryProvider).value;
    if (lib == null) return;
    final byUri = {for (final s in songs) s.uri: s.id};
    final missing = [
      for (final t in lib.tracks)
        if (t.isDevice && t.art == null && t.url != null && byUri[t.url] != null) (t.id, byUri[t.url]!),
    ];
    final p = await SharedPreferences.getInstance();
    final tried = {...?p.getStringList('music_device_art_tried')};
    final todo = [for (final m in missing) if (!tried.contains(m.$1)) m].take(400).toList();
    for (var i = 0; i < todo.length; i += 25) {
      if (!ref.mounted) return;
      final chunk = todo.sublist(i, i + 25 > todo.length ? todo.length : i + 25);
      try {
        final res = await _channel.invokeMapMethod<String, Uint8List>('art', {'ids': [for (final c in chunk) c.$2]}) ?? const {};
        final art = <String, Uint8List>{
          for (final c in chunk)
            if (res['${c.$2}'] case final b?) c.$1: b,
        };
        await ref.read(musicLibraryProvider.notifier).setArtMany(art);
      } catch (_) {}
      tried.addAll(chunk.map((c) => c.$1));
    }
    await p.setStringList('music_device_art_tried', tried.toList());
  }
}

final deviceMusicProvider = NotifierProvider<DeviceMusicNotifier, DeviceMusicState>(DeviceMusicNotifier.new);

/// Asks for access, explaining why, then reports how it went.
Future<void> askForDeviceMusic(BuildContext context, WidgetRef ref) async {
  final r = await ref.read(deviceMusicProvider.notifier).enable();
  if (!context.mounted) return;
  if (r.ok) {
    final n = ref.read(deviceMusicProvider).count;
    PrismToast.success(context, message: tr(context, n == 0 ? 'No music found on this phone yet' : '$n songs from this phone are ready', n == 0 ? 'Aún no hay música en este teléfono' : '$n canciones del teléfono están listas'));
  } else if (r.permanentlyDenied) {
    final open = await PrismDialog.confirm(
      context: context,
      title: tr(context, 'Allow music in Android settings', 'Permite la música en los ajustes de Android'),
      message: tr(context, 'Android won’t ask again. In Prism’s app settings, open Permissions › Music and audio and choose Allow.', 'Android no volverá a preguntar. En los ajustes de la app Prism, abre Permisos › Música y audio y elige Permitir.'),
      confirmLabel: tr(context, 'Open settings', 'Abrir ajustes'),
      cancelLabel: tr(context, 'Not now', 'Ahora no'),
    );
    if (open) await openAppSettings();
  }
}

/// The one-time question shown when Music opens on a phone that hasn't
/// been asked yet.
Future<void> maybeOfferDeviceMusic(BuildContext context, WidgetRef ref) async {
  final s = ref.read(deviceMusicProvider);
  if (!deviceMusicSupported || !s.loaded || s.asked || s.on) return;
  await ref.read(deviceMusicProvider.notifier).dismiss();
  if (!context.mounted) return;
  final yes = await PrismSheet.show<bool>(context: context, builder: (_) => const _Offer());
  if (yes == true && context.mounted) await askForDeviceMusic(context, ref);
}

class _Offer extends StatelessWidget {
  const _Offer();
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(child: HubIconBadge(Icons.library_music_rounded, size: 64)),
          const SizedBox(height: 14),
          Text(tr(context, 'Play the music on this phone?', '¿Reproducir la música de este teléfono?'), textAlign: TextAlign.center, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Text(
            tr(
              context,
              'Prism can use the songs already on your phone, with no importing: they appear in your library in a few seconds and play from where they are. New songs show up by themselves. Prism only reads music, never your other files.',
              'Prism puede usar las canciones que ya tienes en el teléfono, sin importar nada: aparecen en tu biblioteca en segundos y suenan desde donde están. Las nuevas aparecen solas. Prism solo lee música, nunca tus otros archivos.',
            ),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 18),
          PrismButton(
            label: tr(context, 'Allow music access', 'Permitir acceso a la música'),
            icon: Icons.check_rounded,
            tone: PrismButtonTone.filled,
            expanded: true,
            onPressed: () => Navigator.of(context).pop(true),
          ),
          const SizedBox(height: 8),
          PrismButton(label: tr(context, 'Not now', 'Ahora no'), expanded: true, onPressed: () => Navigator.of(context).pop(false)),
          const SizedBox(height: 6),
          Text(tr(context, 'You can change this any time in Music › Settings.', 'Puedes cambiarlo cuando quieras en Música › Ajustes.'), textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

/// Settings / Library card: status, rescan, turn off.
class DeviceMusicCard extends ConsumerWidget {
  const DeviceMusicCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!deviceMusicSupported) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final s = ref.watch(deviceMusicProvider);
    final n = ref.read(deviceMusicProvider.notifier);
    final working = s.on && s.granted;
    return HubCard(
      title: tr(context, 'Music on this phone', 'Música de este teléfono'),
      icon: Icons.smartphone_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            working
                ? (s.scanning
                      ? tr(context, 'Looking for music…', 'Buscando música…')
                      : tr(context, '${s.count} songs, played from where they are. New songs are added by themselves.', '${s.count} canciones, reproducidas desde donde están. Las nuevas se añaden solas.'))
                : s.on
                ? tr(context, 'Prism no longer has access to music on this phone.', 'Prism ya no tiene acceso a la música de este teléfono.')
                : tr(context, 'Use the songs already on this phone, with no importing.', 'Usa las canciones que ya hay en el teléfono, sin importar nada.'),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          if (!working)
            PrismButton(label: tr(context, 'Allow music access', 'Permitir acceso a la música'), icon: Icons.library_music_rounded, tone: PrismButtonTone.filled, expanded: true, onPressed: () => askForDeviceMusic(context, ref))
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                HubPill(tr(context, 'Check for new music', 'Buscar música nueva'), icon: Icons.refresh_rounded, onTap: s.scanning ? null : n.sync),
                HubPill(tr(context, 'Bring back removed songs', 'Recuperar canciones quitadas'), icon: Icons.restore_rounded, onTap: n.restoreHidden),
                HubPill(
                  tr(context, 'Stop using', 'Dejar de usar'),
                  icon: Icons.block_rounded,
                  onTap: () async {
                    final ok = await PrismDialog.confirm(
                      context: context,
                      title: tr(context, 'Stop using this phone’s music?', '¿Dejar de usar la música del teléfono?'),
                      message: tr(context, 'Those songs leave your Prism library and playlists. Nothing is deleted from the phone, and listening history stays.', 'Esas canciones salen de tu biblioteca y listas de Prism. No se borra nada del teléfono y el historial se mantiene.'),
                      confirmLabel: tr(context, 'Stop using', 'Dejar de usar'),
                      cancelLabel: tr(context, 'Cancel', 'Cancelar'),
                      destructive: true,
                    );
                    if (ok) await n.disable();
                  },
                ),
              ],
            ),
        ],
      ),
    );
  }
}
