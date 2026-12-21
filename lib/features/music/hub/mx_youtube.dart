import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import 'package:prism_plurality/core/services/secure_storage.dart';
import 'package:prism_plurality/features/music/hub/mx_sources.dart';

/// YouTube helpers: reading video and playlist ids from links, and the
/// optional YouTube Data API (search, exact lengths, playlist import) using
/// a key the person adds themselves. The key stays in this device's secure
/// storage: it isn't synced, backed up or exported.

final _idRe = RegExp(r'^[A-Za-z0-9_-]{11}$');

/// The video id in a YouTube or YouTube Music link, or null.
String? youtubeVideoId(String url) {
  final u = Uri.tryParse(url.trim());
  if (u == null) return null;
  final host = u.host.toLowerCase();
  String? id;
  if (host == 'youtu.be') {
    id = u.pathSegments.firstOrNull;
  } else if (host.endsWith('youtube.com') || host.endsWith('youtube-nocookie.com')) {
    id = u.queryParameters['v'];
    if (id == null && u.pathSegments.length >= 2 && const ['embed', 'shorts', 'live', 'v'].contains(u.pathSegments.first)) {
      id = u.pathSegments[1];
    }
  }
  return id != null && _idRe.hasMatch(id) ? id : null;
}

/// The playlist id in a YouTube or YouTube Music link, or null. Mixes made
/// on the fly ("RD…") aren't real playlists and are ignored.
String? youtubePlaylistId(String url) {
  final u = Uri.tryParse(url.trim());
  if (u == null || !u.host.toLowerCase().contains('youtube.com')) return null;
  final id = u.queryParameters['list'];
  if (id == null || id.isEmpty || id.startsWith('RD')) return null;
  return id;
}

/// ISO 8601 durations such as PT1H2M3S, in milliseconds.
int parseIsoDuration(String s) {
  final m = RegExp(r'^P(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?)?$').firstMatch(s);
  if (m == null) return 0;
  int g(int i) => int.tryParse(m.group(i) ?? '') ?? 0;
  return (((g(1) * 24 + g(2)) * 60 + g(3)) * 60 + g(4)) * 1000;
}

class YtVideo {
  const YtVideo({required this.id, required this.title, required this.artist, this.durationMs = 0, this.thumbnail});
  final String id;
  final String title;
  final String artist;
  final int durationMs;
  final String? thumbnail;

  String get url => 'https://www.youtube.com/watch?v=$id';

  YtVideo withDuration(int ms) => YtVideo(id: id, title: title, artist: artist, durationMs: ms, thumbnail: thumbnail);
}

class YtException implements Exception {
  const YtException(this.reason, [this.message = '']);

  /// 'key' (missing, wrong or restricted), 'quota' or 'other'.
  final String reason;
  final String message;

  @override
  String toString() => 'YouTube: $reason $message';
}

String? _thumb(Object? snippet) {
  if (snippet is! Map || snippet['thumbnails'] is! Map) return null;
  final t = snippet['thumbnails'] as Map;
  for (final k in const ['high', 'medium', 'default']) {
    if (t[k] is Map && (t[k] as Map)['url'] is String) return (t[k] as Map)['url'] as String;
  }
  return null;
}

/// Splits a search or playlist result into song and artist, using the same
/// rules as pasted links ("Artist - Song", "Artist - Topic" channels).
YtVideo ytVideoFrom(String id, Map snippet, {String? channelKey}) {
  final channel = '${snippet[channelKey ?? 'channelTitle'] ?? snippet['channelTitle'] ?? ''}';
  final d = parseLinkTitle('youtube', _unescape('${snippet['title'] ?? ''}'), _unescape(channel));
  return YtVideo(id: id, title: d.title, artist: d.artist, thumbnail: _thumb(snippet));
}

String _unescape(String s) => s.replaceAll('&amp;', '&').replaceAll('&#39;', "'").replaceAll('&quot;', '"').replaceAll('&lt;', '<').replaceAll('&gt;', '>');

/// Search results (`search.list`) to videos, skipping anything that isn't one.
List<YtVideo> parseYtSearch(Map<String, Object?> j) => [
  for (final it in (j['items'] as List?) ?? const [])
    if (it is Map && it['id'] is Map && (it['id'] as Map)['videoId'] is String && it['snippet'] is Map) ytVideoFrom((it['id'] as Map)['videoId'] as String, it['snippet'] as Map),
];

/// Playlist items (`playlistItems.list`), skipping deleted and private videos.
List<YtVideo> parseYtPlaylistItems(Map<String, Object?> j) => [
  for (final it in (j['items'] as List?) ?? const [])
    if (it is Map && it['snippet'] is Map && ((it['snippet'] as Map)['resourceId'] as Map?)?['videoId'] is String && !const ['Deleted video', 'Private video'].contains((it['snippet'] as Map)['title']))
      ytVideoFrom(((it['snippet'] as Map)['resourceId'] as Map)['videoId'] as String, it['snippet'] as Map, channelKey: 'videoOwnerChannelTitle'),
];

/// Video id → length, from `videos.list?part=contentDetails`.
Map<String, int> parseYtDurations(Map<String, Object?> j) => {
  for (final it in (j['items'] as List?) ?? const [])
    if (it is Map && it['id'] is String && it['contentDetails'] is Map) it['id'] as String: parseIsoDuration('${(it['contentDetails'] as Map)['duration'] ?? ''}'),
};

class YouTubeApi {
  YouTubeApi(this.key, {http.Client? client}) : _client = client ?? http.Client();
  final String key;
  final http.Client _client;

  Future<Map<String, Object?>> _get(String path, Map<String, String> q) async {
    final uri = Uri.https('www.googleapis.com', '/youtube/v3/$path', {...q, 'key': key});
    final http.Response r;
    try {
      r = await _client.get(uri).timeout(const Duration(seconds: 15));
    } catch (e) {
      throw YtException('other', '$e');
    }
    final body = r.body.isEmpty ? <String, Object?>{} : (jsonDecode(r.body) as Map).cast<String, Object?>();
    if (r.statusCode == 200) return body;
    final err = body['error'] is Map ? body['error'] as Map : const {};
    final reasons = [
      for (final e in (err['errors'] as List?) ?? const [])
        if (e is Map) '${e['reason']}',
    ];
    if (reasons.any((x) => x.contains('quota') || x == 'rateLimitExceeded')) throw YtException('quota', '${err['message'] ?? ''}');
    if (r.statusCode == 400 || r.statusCode == 403) throw YtException('key', '${err['message'] ?? ''}');
    throw YtException('other', '${r.statusCode} ${err['message'] ?? ''}');
  }

  /// Checks the key with the cheapest call there is (1 unit).
  Future<void> check() => _get('videos', {'part': 'id', 'id': 'jNQXAC9IVRw'});

  /// Music videos matching [q] (100 units), with their lengths (1 unit).
  Future<List<YtVideo>> search(String q, {int max = 15}) async {
    final j = await _get('search', {'part': 'snippet', 'type': 'video', 'videoCategoryId': '10', 'maxResults': '$max', 'q': q});
    return withDurations(parseYtSearch(j));
  }

  Future<List<YtVideo>> withDurations(List<YtVideo> videos) async {
    final out = <YtVideo>[];
    for (var i = 0; i < videos.length; i += 50) {
      final chunk = videos.sublist(i, i + 50 > videos.length ? videos.length : i + 50);
      final d = parseYtDurations(await _get('videos', {'part': 'contentDetails', 'id': chunk.map((v) => v.id).join(',')}));
      out.addAll([for (final v in chunk) v.withDuration(d[v.id] ?? 0)]);
    }
    return out;
  }

  /// Length of one video, or 0.
  Future<int> duration(String id) async => parseYtDurations(await _get('videos', {'part': 'contentDetails', 'id': id}))[id] ?? 0;

  /// A public or unlisted playlist's title and videos (up to [max]).
  Future<(String, List<YtVideo>)> playlist(String id, {int max = 500}) async {
    final meta = await _get('playlists', {'part': 'snippet', 'id': id});
    final items = (meta['items'] as List?) ?? const [];
    final title = items.isNotEmpty && items.first is Map ? '${((items.first as Map)['snippet'] as Map?)?['title'] ?? 'YouTube playlist'}' : 'YouTube playlist';
    final videos = <YtVideo>[];
    String? page;
    do {
      final j = await _get('playlistItems', {'part': 'snippet', 'maxResults': '50', 'playlistId': id, 'pageToken': ?page});
      videos.addAll(parseYtPlaylistItems(j));
      page = j['nextPageToken'] as String?;
    } while (page != null && videos.length < max);
    return (title, await withDurations(videos));
  }
}

// --------------------------------------------------------------- the key

const _keyName = 'prism_music_youtube_api_key';

class YouTubeKeyNotifier extends AsyncNotifier<String?> {
  @override
  Future<String?> build() async {
    final r = await safeSecureRead(_keyName);
    final v = r.value?.trim();
    return v == null || v.isEmpty ? null : v;
  }

  /// Checks [key] with YouTube, then keeps it on this device.
  Future<void> save(String key, {http.Client? client}) async {
    final k = key.trim();
    await YouTubeApi(k, client: client).check();
    await safeSecureWrite(_keyName, k);
    state = AsyncData(k);
  }

  Future<void> remove() async {
    await safeSecureDelete(_keyName);
    state = const AsyncData(null);
  }
}

final youtubeKeyProvider = AsyncNotifierProvider<YouTubeKeyNotifier, String?>(YouTubeKeyNotifier.new);

/// The API when a key has been added, otherwise null.
final youtubeApiProvider = Provider<YouTubeApi?>((ref) {
  final k = ref.watch(youtubeKeyProvider).value;
  return k == null ? null : YouTubeApi(k);
});
