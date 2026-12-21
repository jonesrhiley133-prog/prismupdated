import 'dart:convert';
import 'dart:io';

import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import 'package:flutter/foundation.dart';
import 'package:prism_plurality/core/diagnostics/perf_probe.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'package:prism_plurality/features/music/models/music_models.dart';

const _uuid = Uuid();

/// Where Prism keeps imported music (its own copies, so tracks keep
/// working after the original file is moved or deleted).
final musicDirProvider = FutureProvider<Directory>((ref) async {
  // Profiling builds play a stand-in track; no folder (and none on web).
  if (kPerfMode) return Directory('perf-music');
  final base = await getApplicationSupportDirectory();
  final dir = Directory(p.join(base.path, 'music'));
  await Directory(p.join(dir.path, 'files')).create(recursive: true);
  await Directory(p.join(dir.path, 'art')).create(recursive: true);
  return dir;
});

/// Synchronous access once resolved (null on web or before first load).
final musicDirPathProvider = Provider<String?>(
  (ref) => ref.watch(musicDirProvider).value?.path,
);

String trackFilePath(String dir, Track t) => p.join(dir, 'files', t.file);
String? trackArtPath(String? dir, Track? t) =>
    dir == null || t?.art == null ? null : p.join(dir, 'art', t!.art!);

/// Result of an import: what was added and what could not be.
@immutable
class ImportResult {
  const ImportResult({
    this.added = const [],
    this.unsupported = const [],
    this.failed = const [],
  });

  final List<Track> added;

  /// File names with a format Prism does not offer.
  final List<String> unsupported;

  /// File names that could not be read or copied.
  final List<String> failed;
}

/// Tags read from an audio file.
typedef TrackTags = ({
  String? title,
  String? artist,
  String? album,
  int? durationMs,
  Uint8List? art,
  String? artMime,
});

typedef TagReader = TrackTags Function(File file);

TrackTags readTrackTags(File file) {
  try {
    final m = readMetadata(file, getImage: true);
    final pic = m.pictures.isEmpty ? null : m.pictures.first;
    return (
      title: m.title,
      artist: m.artist,
      album: m.album,
      durationMs: m.duration?.inMilliseconds,
      art: pic?.bytes,
      artMime: pic?.mimetype,
    );
  } catch (_) {
    // Unreadable or missing tags: the track still imports by file name.
    return (
      title: null,
      artist: null,
      album: null,
      durationMs: null,
      art: null,
      artMime: null,
    );
  }
}

final tagReaderProvider = Provider<TagReader>((ref) => readTrackTags);

String _titleFromFileName(String name) =>
    p.basenameWithoutExtension(name).replaceAll(RegExp(r'[_]+'), ' ').trim();

class MusicLibraryNotifier extends AsyncNotifier<MusicLibrary> {
  late Directory _dir;

  File get _file => File(p.join(_dir.path, 'library.json'));

  @override
  Future<MusicLibrary> build() async {
    if (kPerfMode) {
      return MusicLibrary(
        tracks: [
          Track(
            id: 'perf-track',
            file: 'perf.mp3',
            title: 'Profiling track',
            artist: 'Prism',
            durationMs: 30 * 60 * 1000,
            addedAt: DateTime.utc(2026),
          ),
        ],
      );
    }
    if (kIsWeb) return const MusicLibrary();
    _dir = await ref.watch(musicDirProvider.future);
    try {
      if (!await _file.exists()) return const MusicLibrary();
      return MusicLibrary.fromJson(jsonDecode(await _file.readAsString()));
    } catch (_) {
      return const MusicLibrary();
    }
  }

  Future<MusicLibrary> _cur() async => state.value ?? await future;

  Future<void> _save(MusicLibrary next) async {
    state = AsyncData(next);
    try {
      // Write-then-rename so a crash never leaves a half-written library.
      final tmp = File('${_file.path}.tmp');
      await tmp.writeAsString(jsonEncode(next.toJson()), flush: true);
      await tmp.rename(_file.path);
    } catch (_) {
      // Kept in memory for this session.
    }
  }

  /// Copies [paths] into the library and reads their tags.
  Future<ImportResult> importFiles(List<String> paths) async {
    final lib = await _cur();
    final reader = ref.read(tagReaderProvider);
    final added = <Track>[], unsupported = <String>[], failed = <String>[];
    for (final path in paths) {
      final name = p.basename(path);
      final ext = p.extension(path).replaceFirst('.', '').toLowerCase();
      if (!supportedAudioExtensions.contains(ext)) {
        unsupported.add(name);
        continue;
      }
      try {
        final src = File(path);
        if (!await src.exists() || await src.length() == 0) {
          failed.add(name);
          continue;
        }
        final id = _uuid.v4();
        final fileName = '$id.$ext';
        final dest = await src.copy(p.join(_dir.path, 'files', fileName));
        final tags = reader(dest);
        String? art;
        if (tags.art != null && tags.art!.isNotEmpty) {
          art = '$id.${(tags.artMime ?? '').contains('png') ? 'png' : 'jpg'}';
          await File(p.join(_dir.path, 'art', art)).writeAsBytes(tags.art!);
        }
        added.add(
          Track(
            id: id,
            file: fileName,
            title: (tags.title?.trim().isNotEmpty ?? false)
                ? tags.title!.trim()
                : _titleFromFileName(name),
            artist: tags.artist?.trim() ?? '',
            album: tags.album?.trim() ?? '',
            durationMs: tags.durationMs ?? 0,
            art: art,
            addedAt: DateTime.now(),
          ),
        );
      } catch (_) {
        failed.add(name);
      }
    }
    if (added.isNotEmpty)
      await _save(lib.copyWith(tracks: [...lib.tracks, ...added]));
    return ImportResult(added: added, unsupported: unsupported, failed: failed);
  }

  Future<void> updateTrack(Track t) async {
    final lib = await _cur();
    await _save(
      lib.copyWith(tracks: [for (final x in lib.tracks) x.id == t.id ? t : x]),
    );
  }

  Future<void> toggleFavorite(String id) async {
    final t = (await _cur()).track(id);
    if (t != null) await updateTrack(t.copyWith(favorite: !t.favorite));
  }

  /// Sets cover art from picked image bytes (null removes it).
  Future<void> setArt(String id, Uint8List? bytes) async {
    final t = (await _cur()).track(id);
    if (t == null) return;
    try {
      if (t.art != null) await File(p.join(_dir.path, 'art', t.art!)).delete();
    } catch (_) {}
    if (bytes == null) return updateTrack(t.copyWith(clearArt: true));
    // New name so cached images of the old cover are not reused.
    final name = '${t.id}-${DateTime.now().millisecondsSinceEpoch}.img';
    await File(p.join(_dir.path, 'art', name)).writeAsBytes(bytes);
    await updateTrack(t.copyWith(art: name));
  }

  /// Records a play: bumps the count and the recently-played list.
  Future<void> markPlayed(String id, {int? durationMs}) async {
    final lib = await _cur();
    final t = lib.track(id);
    if (t == null) return;
    final updated = t.copyWith(
      playCount: t.playCount + 1,
      lastPlayedAt: DateTime.now(),
      durationMs: (t.durationMs == 0 && durationMs != null) ? durationMs : null,
    );
    await _save(
      lib.copyWith(
        tracks: [for (final x in lib.tracks) x.id == id ? updated : x],
        recent: [id, ...lib.recent.where((r) => r != id)].take(50).toList(),
        plays: [
          ...lib.plays.skip(
            lib.plays.length >= 5000 ? lib.plays.length - 4999 : 0,
          ),
          (id, DateTime.now()),
        ],
      ),
    );
  }

  Future<void> deleteTrack(String id) async {
    final lib = await _cur();
    final t = lib.track(id);
    if (t == null) return;
    // A song on the phone is only taken out of Prism, never deleted from
    // the phone, and stays out when the phone's music is read again.
    if (t.isDevice && t.url != null) await hideDeviceSong(t.url!);
    for (final f in [
      if (t.file.isNotEmpty) p.join(_dir.path, 'files', t.file),
      if (t.art != null) p.join(_dir.path, 'art', t.art!),
    ]) {
      try {
        await File(f).delete();
      } catch (_) {}
    }
    await _save(
      lib.copyWith(
        tracks: [
          for (final x in lib.tracks)
            if (x.id != id) x,
        ],
        playlists: [
          for (final pl in lib.playlists)
            pl.copyWith(
              trackIds: [
                for (final x in pl.trackIds)
                  if (x != id) x,
              ],
            ),
        ],
        recent: [
          for (final r in lib.recent)
            if (r != id) r,
        ],
      ),
    );
  }

  Future<Playlist> createPlaylist(
    String name, {
    List<String> trackIds = const [],
    String description = '',
    List<String> members = const [],
    Map<String, Object?>? rules,
    int? color,
    String folder = '',
  }) async {
    final lib = await _cur();
    final pl = Playlist(
      id: _uuid.v4(),
      name: name.trim(),
      trackIds: trackIds,
      description: description,
      members: members,
      rules: rules,
      color: color,
      folder: folder,
      updatedAt: DateTime.now(),
    );
    await _save(lib.copyWith(playlists: [...lib.playlists, pl]));
    return pl;
  }

  /// Adds a song that lives elsewhere: an audio stream Prism can play, or
  /// a link to a music service (opened in that service's app or site).
  Future<Track> addLinkTrack({
    required String source,
    required String url,
    required String title,
    String artist = '',
    String album = '',
    int durationMs = 0,
    Uint8List? art,
  }) async {
    final lib = await _cur();
    for (final t in lib.tracks) {
      if (t.url == url) return t;
    }
    final id = _uuid.v4();
    String? artName;
    if (art != null && art.isNotEmpty) {
      try {
        artName = '$id.img';
        await File(p.join(_dir.path, 'art', artName)).writeAsBytes(art);
      } catch (_) {
        artName = null;
      }
    }
    final t = Track(
      id: id,
      file: '',
      title: title.trim().isEmpty ? url : title.trim(),
      artist: artist.trim(),
      album: album.trim(),
      durationMs: durationMs,
      art: artName,
      addedAt: DateTime.now(),
      source: source,
      url: url,
    );
    await _save(lib.copyWith(tracks: [...lib.tracks, t]));
    return t;
  }

  /// Adds many service links at once (for imported playlists). Existing
  /// tracks with the same title and artist are reused, never duplicated.
  Future<List<String>> matchOrAdd(List<({String title, String artist, String album, String source, String? url})> items) async {
    var lib = await _cur();
    final byKey = {for (final t in lib.tracks) trackKey(t.title, t.artist): t.id};
    final added = <Track>[];
    final ids = <String>[];
    for (final it in items) {
      final k = trackKey(it.title, it.artist);
      final hit = byKey[k];
      if (hit != null) {
        ids.add(hit);
        continue;
      }
      final t = Track(
        id: _uuid.v4(),
        file: '',
        title: it.title,
        artist: it.artist,
        album: it.album,
        addedAt: DateTime.now(),
        source: it.source,
        url: it.url,
      );
      byKey[k] = t.id;
      added.add(t);
      ids.add(t.id);
    }
    if (added.isNotEmpty) {
      lib = lib.copyWith(tracks: [...lib.tracks, ...added]);
      await _save(lib);
    }
    return ids;
  }

  /// Brings the library in line with the music on the phone: new songs are
  /// added, songs no longer there are removed. Edits made in Prism are kept.
  Future<({int added, int removed})> syncDeviceSongs(List<DeviceSong> songs) async {
    final lib = await _cur();
    final hidden = await hiddenDeviceSongs();
    final plan = planDeviceSync(lib, songs, hidden);
    if (plan.add.isEmpty && plan.remove.isEmpty && plan.update.isEmpty) return (added: 0, removed: 0);
    final now = DateTime.now();
    final added = [
      for (final d in plan.add)
        Track(
          id: _uuid.v4(),
          file: '',
          title: d.title,
          artist: d.artist,
          album: d.album,
          durationMs: d.durationMs,
          addedAt: d.added ?? now,
          source: 'device',
          url: d.uri,
          genre: d.genre,
          year: d.year,
        ),
    ];
    final updates = {for (final t in plan.update) t.id: t};
    await _save(
      lib.copyWith(
        tracks: [
          for (final t in lib.tracks)
            if (!plan.remove.contains(t.id)) updates[t.id] ?? t,
          ...added,
        ],
        playlists: [
          for (final pl in lib.playlists) pl.copyWith(trackIds: [for (final x in pl.trackIds) if (!plan.remove.contains(x)) x]),
        ],
      ),
    );
    for (final t in lib.tracks) {
      if (plan.remove.contains(t.id) && t.art != null) {
        try {
          await File(p.join(_dir.path, 'art', t.art!)).delete();
        } catch (_) {}
      }
    }
    return (added: added.length, removed: plan.remove.length);
  }

  /// Takes every phone song out of Prism (when access is turned off).
  Future<int> removeDeviceSongs() async {
    final lib = await _cur();
    final gone = {for (final t in lib.tracks) if (t.isDevice) t.id};
    if (gone.isEmpty) return 0;
    await _save(
      lib.copyWith(
        tracks: [for (final t in lib.tracks) if (!gone.contains(t.id)) t],
        playlists: [for (final pl in lib.playlists) pl.copyWith(trackIds: [for (final x in pl.trackIds) if (!gone.contains(x)) x])],
      ),
    );
    return gone.length;
  }

  /// Saves several covers at once (track id → image bytes).
  Future<void> setArtMany(Map<String, Uint8List> art) async {
    if (art.isEmpty) return;
    final lib = await _cur();
    final changed = <Track>[];
    for (final e in art.entries) {
      final t = lib.track(e.key);
      if (t == null || e.value.isEmpty) continue;
      final name = '${t.id}-${DateTime.now().millisecondsSinceEpoch}.img';
      try {
        await File(p.join(_dir.path, 'art', name)).writeAsBytes(e.value);
        changed.add(t.copyWith(art: name));
      } catch (_) {}
    }
    await updateTracks(changed);
  }

  Future<void> updateTracks(Iterable<Track> changed) async {
    final lib = await _cur();
    final m = {for (final t in changed) t.id: t};
    await _save(lib.copyWith(tracks: [for (final x in lib.tracks) m[x.id] ?? x]));
  }

  Future<Playlist> duplicatePlaylist(String id) async {
    final lib = await _cur();
    final src = lib.playlists.firstWhere((x) => x.id == id);
    final copy = Playlist.fromJson({...src.toJson(), 'id': _uuid.v4(), 'name': '${src.name} (2)'})!;
    await _save(lib.copyWith(playlists: [...lib.playlists, copy]));
    return copy;
  }

  /// Appends [fromId]'s songs (without repeats) to [intoId] and removes [fromId].
  Future<void> mergePlaylists(String intoId, String fromId) async {
    final lib = await _cur();
    final into = lib.playlists.firstWhere((x) => x.id == intoId);
    final from = lib.playlists.firstWhere((x) => x.id == fromId);
    final ids = [...into.trackIds, for (final t in from.trackIds) if (!into.trackIds.contains(t)) t];
    await _save(
      lib.copyWith(
        playlists: [
          for (final x in lib.playlists)
            if (x.id == intoId) x.copyWith(trackIds: ids, updatedAt: DateTime.now()) else if (x.id != fromId) x,
        ],
      ),
    );
  }

  Future<void> updatePlaylist(Playlist pl) async {
    final lib = await _cur();
    await _save(
      lib.copyWith(
        playlists: [for (final x in lib.playlists) x.id == pl.id ? pl : x],
      ),
    );
  }

  Future<void> deletePlaylist(String id) async {
    final lib = await _cur();
    await _save(
      lib.copyWith(
        playlists: [
          for (final x in lib.playlists)
            if (x.id != id) x,
        ],
      ),
    );
  }

  Future<void> reorderPlaylists(int from, int to) async {
    final lib = await _cur();
    final list = [...lib.playlists];
    final pl = list.removeAt(from);
    list.insert(to.clamp(0, list.length), pl);
    await _save(lib.copyWith(playlists: list));
  }

  Future<void> addToPlaylist(String playlistId, String trackId) async {
    final lib = await _cur();
    await _save(
      lib.copyWith(
        playlists: [
          for (final x in lib.playlists)
            x.id == playlistId && !x.trackIds.contains(trackId)
                ? x.copyWith(trackIds: [...x.trackIds, trackId])
                : x,
        ],
      ),
    );
  }
}

/// Same recording, as far as names go: case and spacing don't matter, but
/// anything else (remix, live, sped up…) keeps songs apart.
/// A song in the phone's music index.
class DeviceSong {
  const DeviceSong({required this.id, required this.uri, required this.title, this.artist = '', this.album = '', this.durationMs = 0, this.added, this.year, this.genre = '', this.folder = ''});

  static DeviceSong? fromMap(Object? m) {
    if (m is! Map || m['uri'] is! String || m['id'] is! num) return null;
    int n(Object? v) => v is num ? v.toInt() : 0;
    final added = n(m['added']);
    final year = n(m['year']);
    return DeviceSong(
      id: n(m['id']),
      uri: m['uri'] as String,
      title: '${m['title'] ?? ''}'.trim(),
      artist: '${m['artist'] ?? ''}'.trim(),
      album: '${m['album'] ?? ''}'.trim(),
      durationMs: n(m['duration']),
      added: added > 0 ? DateTime.fromMillisecondsSinceEpoch(added * 1000) : null,
      year: year > 0 ? year : null,
      genre: '${m['genre'] ?? ''}'.trim(),
      folder: '${m['folder'] ?? ''}'.trim(),
    );
  }

  final int id;
  final String uri;
  final String title;
  final String artist;
  final String album;
  final int durationMs;
  final DateTime? added;
  final int? year;
  final String genre;
  final String folder;
}

/// What a phone-music sync changes. Short clips (under 30 seconds, mostly
/// ringtones and voice notes) are left out, as are songs the person took
/// out of Prism and songs already imported into Prism as files.
({List<DeviceSong> add, Set<String> remove, List<Track> update}) planDeviceSync(MusicLibrary lib, List<DeviceSong> songs, Set<String> hidden, {int minMs = 30000}) {
  final byUri = {for (final t in lib.tracks) if (t.isDevice && t.url != null) t.url!: t};
  final copies = {for (final t in lib.tracks) if (t.isLocal) trackKey(t.title, t.artist)};
  final keep = <String>{};
  final add = <DeviceSong>[];
  final update = <Track>[];
  for (final d in songs) {
    if (d.title.isEmpty || hidden.contains(d.uri) || (d.durationMs > 0 && d.durationMs < minMs)) continue;
    final have = byUri[d.uri];
    if (have != null) {
      keep.add(d.uri);
      if (have.durationMs == 0 && d.durationMs > 0) update.add(have.copyWith(durationMs: d.durationMs));
      continue;
    }
    if (copies.contains(trackKey(d.title, d.artist))) continue;
    add.add(d);
    keep.add(d.uri);
  }
  final remove = {for (final e in byUri.entries) if (!keep.contains(e.key)) e.value.id};
  return (add: add, remove: remove, update: update);
}

const _hiddenKey = 'music_device_hidden';

Future<Set<String>> hiddenDeviceSongs() async => ((await SharedPreferences.getInstance()).getStringList(_hiddenKey) ?? const []).toSet();

Future<void> hideDeviceSong(String uri) async {
  final p = await SharedPreferences.getInstance();
  await p.setStringList(_hiddenKey, {...?p.getStringList(_hiddenKey), uri}.toList());
}

Future<void> clearHiddenDeviceSongs() async => (await SharedPreferences.getInstance()).remove(_hiddenKey);

String trackKey(String title, String artist) =>
    '${title.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ')}|${artist.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ')}';

final musicLibraryProvider =
    AsyncNotifierProvider<MusicLibraryNotifier, MusicLibrary>(
      MusicLibraryNotifier.new,
    );
