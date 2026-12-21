import 'dart:convert';

import 'package:http/http.dart' as http;

import 'package:prism_plurality/domain/models/fronting_session.dart';

/// One listen read from another service's history.
class ImportedListen {
  const ImportedListen({required this.title, required this.artist, required this.start, this.album = '', this.ms = 0, this.durationMs = 0, required this.source, this.url});

  final String title;
  final String artist;
  final String album;
  final DateTime start;

  /// Time played, when the export says (Spotify does; most don't).
  final int ms;
  final int durationMs;
  final String source;
  final String? url;
}

/// A playlist read from a file.
class ImportedPlaylist {
  const ImportedPlaylist(this.name, this.items);
  final String name;
  final List<({String title, String artist, String album, String source, String? url})> items;
}

class ImportParse {
  const ImportParse({this.format = '', this.listens = const [], this.playlist, this.skipped = 0});

  /// What was recognised, e.g. 'spotify', 'takeout', 'lastfm'.
  final String format;
  final List<ImportedListen> listens;
  final ImportedPlaylist? playlist;

  /// Entries left out (podcasts, videos, rows without a song name…).
  final int skipped;

  bool get empty => listens.isEmpty && (playlist?.items.isEmpty ?? true);
}

/// Recognises a file by its name and contents and reads it.
ImportParse parseMusicImport(String name, String text, {bool includeVideos = false}) {
  final lower = name.toLowerCase();
  final t = text.trimLeft().replaceFirst('\uFEFF', '');
  if (lower.endsWith('.m3u') || lower.endsWith('.m3u8') || t.startsWith('#EXTM3U')) {
    return ImportParse(format: 'm3u', playlist: parseM3u(_baseName(name), t));
  }
  if (lower.endsWith('.pls') || t.startsWith('[playlist]')) {
    return ImportParse(format: 'pls', playlist: parsePls(_baseName(name), t));
  }
  if (t.startsWith('[') || t.startsWith('{')) {
    Object? j;
    try {
      j = jsonDecode(t);
    } catch (_) {
      // ListenBrainz exports are one JSON object per line.
      final lines = [
        for (final l in const LineSplitter().convert(t))
          if (l.trim().startsWith('{')) l,
      ];
      try {
        j = [for (final l in lines) jsonDecode(l)];
      } catch (_) {
        return const ImportParse();
      }
    }
    if (j is Map && j['payload'] is Map) j = (j['payload'] as Map)['listens'];
    if (j is! List || j.isEmpty) return const ImportParse();
    final first = j.firstWhere((x) => x is Map, orElse: () => null);
    if (first is! Map) return const ImportParse();
    if (first.containsKey('ms_played') || first.containsKey('msPlayed')) return parseSpotify(j);
    if (first.containsKey('header') || first.containsKey('titleUrl')) return parseTakeout(j, includeVideos: includeVideos);
    if (first.containsKey('listened_at') || first.containsKey('track_metadata')) return parseListenBrainz(j);
    return const ImportParse();
  }
  return parseCsv(t);
}

String _baseName(String name) {
  final n = name.split(RegExp(r'[/\\]')).last;
  final i = n.lastIndexOf('.');
  return i > 0 ? n.substring(0, i) : n;
}

String? _s(Object? v) => v is String && v.trim().isNotEmpty ? v.trim() : null;

/// Spotify "Extended streaming history" (ts, ms_played, master_metadata_…)
/// and the shorter account-data StreamingHistory files (endTime, msPlayed).
ImportParse parseSpotify(List<Object?> rows) {
  final out = <ImportedListen>[];
  var skipped = 0;
  for (final r in rows) {
    if (r is! Map) continue;
    final title = _s(r['master_metadata_track_name']) ?? _s(r['trackName']);
    final artist = _s(r['master_metadata_album_artist_name']) ?? _s(r['artistName']) ?? '';
    final ms = (r['ms_played'] ?? r['msPlayed']) is num ? ((r['ms_played'] ?? r['msPlayed']) as num).toInt() : 0;
    DateTime? end;
    if (r['ts'] is String) end = DateTime.tryParse(r['ts'] as String);
    if (end == null && r['endTime'] is String) end = DateTime.tryParse('${(r['endTime'] as String).replaceFirst(' ', 'T')}Z');
    if (title == null || end == null || ms <= 0) {
      skipped++; // podcasts, audiobooks and empty rows
      continue;
    }
    final uri = _s(r['spotify_track_uri']);
    out.add(
      ImportedListen(
        title: title,
        artist: artist,
        album: _s(r['master_metadata_album_album_name']) ?? '',
        start: end.toLocal().subtract(Duration(milliseconds: ms)),
        ms: ms,
        source: 'spotify',
        url: uri == null ? null : 'https://open.spotify.com/track/${uri.split(':').last}',
      ),
    );
  }
  return ImportParse(format: 'spotify', listens: out, skipped: skipped);
}

/// Google Takeout "watch-history.json". YouTube Music entries only, unless
/// [includeVideos] (then every YouTube video counts too).
ImportParse parseTakeout(List<Object?> rows, {bool includeVideos = false}) {
  final out = <ImportedListen>[];
  var skipped = 0;
  for (final r in rows) {
    if (r is! Map) continue;
    final header = '${r['header'] ?? ''}';
    final music = header == 'YouTube Music';
    final at = r['time'] is String ? DateTime.tryParse(r['time'] as String) : null;
    var title = _s(r['title']);
    if ((!music && !includeVideos) || at == null || title == null || r['titleUrl'] == null) {
      skipped++;
      continue;
    }
    title = title.replaceFirst(RegExp(r'^(Watched|Visto|Has visto|Vu|Angesehen)\s+'), '');
    var artist = '';
    if (r['subtitles'] is List && (r['subtitles'] as List).isNotEmpty) {
      final s0 = (r['subtitles'] as List).first;
      if (s0 is Map) artist = (_s(s0['name']) ?? '').replaceFirst(RegExp(r'\s*-\s*Topic$'), '');
    }
    out.add(ImportedListen(title: title, artist: artist, start: at.toLocal(), source: music ? 'youtubeMusic' : 'youtube', url: _s(r['titleUrl'])));
  }
  return ImportParse(format: 'takeout', listens: out, skipped: skipped);
}

/// ListenBrainz export (JSON lines or an array) and API responses.
ImportParse parseListenBrainz(List<Object?> rows) {
  final out = <ImportedListen>[];
  var skipped = 0;
  for (final r in rows) {
    if (r is! Map || r['track_metadata'] is! Map) {
      skipped++;
      continue;
    }
    final m = r['track_metadata'] as Map;
    final title = _s(m['track_name']);
    final ts = r['listened_at'];
    if (title == null || ts is! num) {
      skipped++;
      continue;
    }
    final info = m['additional_info'] is Map ? m['additional_info'] as Map : const {};
    final dur = info['duration_ms'] is num ? (info['duration_ms'] as num).toInt() : (info['duration'] is num ? (info['duration'] as num).toInt() * 1000 : 0);
    out.add(
      ImportedListen(
        title: title,
        artist: _s(m['artist_name']) ?? '',
        album: _s(m['release_name']) ?? '',
        start: DateTime.fromMillisecondsSinceEpoch(ts.toInt() * 1000),
        durationMs: dur,
        source: 'listenbrainz',
        url: _s(info['origin_url']),
      ),
    );
  }
  return ImportParse(format: 'listenbrainz', listens: out, skipped: skipped);
}

/// Splits CSV text into rows, honouring quotes.
List<List<String>> csvRows(String text) {
  final rows = <List<String>>[];
  var row = <String>[], cell = StringBuffer();
  var quoted = false;
  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if (quoted) {
      if (c == '"') {
        if (i + 1 < text.length && text[i + 1] == '"') {
          cell.write('"');
          i++;
        } else {
          quoted = false;
        }
      } else {
        cell.write(c);
      }
    } else if (c == '"') {
      quoted = true;
    } else if (c == ',') {
      row.add(cell.toString());
      cell = StringBuffer();
    } else if (c == '\n' || c == '\r') {
      if (c == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
      row.add(cell.toString());
      cell = StringBuffer();
      if (row.any((x) => x.isNotEmpty)) rows.add(row);
      row = <String>[];
    } else {
      cell.write(c);
    }
  }
  row.add(cell.toString());
  if (row.any((x) => x.isNotEmpty)) rows.add(row);
  return rows;
}

const _months = {'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4, 'may': 5, 'jun': 6, 'jul': 7, 'aug': 8, 'sep': 9, 'oct': 10, 'nov': 11, 'dec': 12};

/// Dates as Last.fm ("31 Dec 2023 23:59", UTC), ISO, or Unix seconds.
DateTime? parseListenDate(String raw) {
  final s = raw.trim();
  if (s.isEmpty) return null;
  final n = int.tryParse(s);
  if (n != null) return DateTime.fromMillisecondsSinceEpoch(n > 100000000000 ? n : n * 1000);
  final iso = DateTime.tryParse(s.contains(' ') && !s.contains('T') && RegExp(r'^\d{4}-').hasMatch(s) ? s.replaceFirst(' ', 'T') : s);
  if (iso != null) return iso.toLocal();
  final m = RegExp(r'^(\d{1,2})\s+([A-Za-z]{3})\w*\s+(\d{4}),?\s+(\d{1,2}):(\d{2})').firstMatch(s);
  if (m != null) {
    final mo = _months[m.group(2)!.toLowerCase()];
    if (mo == null) return null;
    return DateTime.utc(int.parse(m.group(3)!), mo, int.parse(m.group(1)!), int.parse(m.group(4)!), int.parse(m.group(5)!)).toLocal();
  }
  return null;
}

/// Last.fm exports (artist, album, track, date — usually without a header)
/// and other CSVs with a header naming title/track, artist, album and a
/// date or time column.
ImportParse parseCsv(String text) {
  final rows = csvRows(text);
  if (rows.isEmpty) return const ImportParse();
  final head = [for (final h in rows.first) h.trim().toLowerCase()];
  int col(List<String> names) => head.indexWhere(names.contains);
  final hasHeader = col(['title', 'track', 'track name', 'song', 'name', 'artist', 'uts', 'utc_time']) >= 0;
  final out = <ImportedListen>[];
  var skipped = 0;
  if (!hasHeader && rows.first.length >= 4) {
    for (final r in rows) {
      final at = r.length > 3 ? parseListenDate(r[3]) : null;
      if (r.length < 4 || r[2].trim().isEmpty || at == null) {
        skipped++;
        continue;
      }
      out.add(ImportedListen(artist: r[0].trim(), album: r[1].trim(), title: r[2].trim(), start: at, source: 'lastfm'));
    }
    return ImportParse(format: 'lastfm', listens: out, skipped: skipped);
  }
  final ti = col(['title', 'track', 'track name', 'song', 'name']);
  final ai = col(['artist', 'artist name', 'artists']);
  final al = col(['album', 'album name', 'release']);
  final di = col(['uts', 'date', 'time', 'played_at', 'played at', 'timestamp', 'utc_time', 'listened_at', 'datetime']);
  final mi = col(['ms', 'ms_played', 'duration_ms', 'msplayed']);
  final si = col(['source', 'platform', 'service']);
  if (ti < 0 || di < 0) return const ImportParse(format: 'csv');
  for (final r in rows.skip(1)) {
    String at(int i) => i >= 0 && i < r.length ? r[i].trim() : '';
    final date = parseListenDate(at(di));
    if (at(ti).isEmpty || date == null) {
      skipped++;
      continue;
    }
    out.add(
      ImportedListen(
        title: at(ti),
        artist: at(ai),
        album: at(al),
        start: date,
        ms: int.tryParse(at(mi)) ?? 0,
        source: at(si).isEmpty ? (head.contains('uts') ? 'lastfm' : 'import') : at(si).toLowerCase(),
      ),
    );
  }
  return ImportParse(format: head.contains('uts') ? 'lastfm' : 'csv', listens: out, skipped: skipped);
}

String _sourceForEntry(String e) {
  final u = Uri.tryParse(e);
  if (u != null && (u.scheme == 'http' || u.scheme == 'https')) {
    final h = u.host;
    if (h.contains('youtube') || h == 'youtu.be') return h.startsWith('music.') ? 'youtubeMusic' : 'youtube';
    if (h.contains('soundcloud')) return 'soundcloud';
    if (h.contains('spotify')) return 'spotify';
    return 'stream';
  }
  return 'local';
}

({String title, String artist}) _splitDash(String s) {
  final m = RegExp(r'^(.+?)\s+[-–—]\s+(.+)$').firstMatch(s.trim());
  return m == null ? (title: s.trim(), artist: '') : (title: m.group(2)!.trim(), artist: m.group(1)!.trim());
}

/// M3U / M3U8: "#EXTINF:seconds,Artist - Title" then the path or address.
/// Local paths are matched to library songs by name later; web addresses
/// are kept as links.
ImportedPlaylist parseM3u(String name, String text) {
  final items = <({String title, String artist, String album, String source, String? url})>[];
  String? pending;
  var title = name;
  for (final raw in const LineSplitter().convert(text)) {
    final l = raw.trim();
    if (l.isEmpty) continue;
    if (l.startsWith('#PLAYLIST:')) {
      title = l.substring(10).trim();
    } else if (l.startsWith('#EXTINF')) {
      final i = l.indexOf(',');
      pending = i >= 0 ? l.substring(i + 1) : null;
    } else if (!l.startsWith('#')) {
      final src = _sourceForEntry(l);
      final fileName = l.split(RegExp(r'[/\\]')).last.replaceFirst(RegExp(r'\.[A-Za-z0-9]{2,5}$'), '');
      final n = _splitDash(pending ?? fileName);
      items.add((title: n.title, artist: n.artist, album: '', source: src, url: src == 'local' ? null : l));
      pending = null;
    }
  }
  return ImportedPlaylist(title, items);
}

ImportedPlaylist parsePls(String name, String text) {
  final files = <int, String>{}, titles = <int, String>{};
  for (final raw in const LineSplitter().convert(text)) {
    final m = RegExp(r'^(File|Title)(\d+)=(.*)$', caseSensitive: false).firstMatch(raw.trim());
    if (m == null) continue;
    final i = int.parse(m.group(2)!);
    (m.group(1)!.toLowerCase() == 'file' ? files : titles)[i] = m.group(3)!.trim();
  }
  final keys = files.keys.toList()..sort();
  return ImportedPlaylist(name, [
    for (final k in keys)
      () {
        final src = _sourceForEntry(files[k]!);
        final n = _splitDash(titles[k] ?? files[k]!.split(RegExp(r'[/\\]')).last.replaceFirst(RegExp(r'\.[A-Za-z0-9]{2,5}$'), ''));
        return (title: n.title, artist: n.artist, album: '', source: src, url: src == 'local' ? null : files[k]);
      }(),
  ]);
}

/// Writes an M3U8 playlist.
String writeM3u(String name, List<({String title, String artist, int durationMs, String? location})> items) {
  final b = StringBuffer('#EXTM3U\n#PLAYLIST:$name\n');
  for (final i in items) {
    b.writeln('#EXTINF:${i.durationMs > 0 ? i.durationMs ~/ 1000 : -1},${i.artist.isEmpty ? i.title : '${i.artist} - ${i.title}'}');
    b.writeln(i.location ?? '${i.artist.isEmpty ? '' : '${i.artist} - '}${i.title}');
  }
  return b.toString();
}

/// Who was fronting at [at], from fronting [sessions].
List<String> frontersAt(List<FrontingSession> sessions, DateTime at) => [
  for (final s in sessions)
    if (s.memberId != null && !s.startTime.isAfter(at) && (s.endTime == null || s.endTime!.isAfter(at))) s.memberId!,
];

/// Fetches public listens for a ListenBrainz [user], newest first, up to
/// [max]. Only the username is sent.
Future<ImportParse> fetchListenBrainz(String user, {int max = 5000, http.Client? client}) async {
  final c = client ?? http.Client();
  final all = <Object?>[];
  int? maxTs;
  try {
    while (all.length < max) {
      final res = await c
          .get(Uri.https('api.listenbrainz.org', '/1/user/${Uri.encodeComponent(user.trim())}/listens', {'count': '1000', 'max_ts': ?maxTs?.toString()}))
          .timeout(const Duration(seconds: 20));
      if (res.statusCode != 200) {
        if (all.isEmpty) throw http.ClientException('HTTP ${res.statusCode}');
        break;
      }
      final j = jsonDecode(res.body);
      final listens = j is Map && j['payload'] is Map ? (j['payload'] as Map)['listens'] : null;
      if (listens is! List || listens.isEmpty) break;
      all.addAll(listens);
      final last = listens.last;
      final ts = last is Map ? last['listened_at'] : null;
      if (ts is! num || listens.length < 1000) break;
      maxTs = ts.toInt();
    }
  } finally {
    if (client == null) c.close();
  }
  return parseListenBrainz(all);
}
