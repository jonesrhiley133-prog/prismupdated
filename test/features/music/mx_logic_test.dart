import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:prism_plurality/domain/models/fronting_session.dart';
import 'package:prism_plurality/features/music/hub/mx_data.dart';
import 'package:prism_plurality/features/music/hub/mx_import_parse.dart';
import 'package:prism_plurality/features/music/hub/mx_sources.dart';
import 'package:prism_plurality/features/music/models/music_models.dart';
import 'package:prism_plurality/features/music/services/music_library.dart';

Track _t(String id, String title, {String artist = 'Lumen', String source = 'local', String? url, bool fav = false, int dur = 180000, DateTime? added}) => Track(
  id: id,
  file: source == 'local' ? '$id.mp3' : '',
  title: title,
  artist: artist,
  durationMs: dur,
  addedAt: added ?? DateTime(2026, 1, 1),
  favorite: fav,
  source: source,
  url: url,
);

ListenEvent _e(String title, DateTime at, {String artist = 'Lumen', String? trackId, int ms = 120000, List<String> members = const [], bool skipped = false, String source = 'local'}) => ListenEvent(
  id: '$title-${at.millisecondsSinceEpoch}',
  title: title,
  artist: artist,
  album: '',
  start: at,
  trackId: trackId,
  listenedMs: ms,
  durationMs: 180000,
  members: members,
  skipped: skipped,
  source: source,
);

void main() {
  group('imports', () {
    test('Spotify extended history: start = end − played, podcasts skipped', () {
      final json = jsonEncode([
        {'ts': '2025-03-01T12:03:00Z', 'ms_played': 180000, 'master_metadata_track_name': 'Paper Moons', 'master_metadata_album_artist_name': 'Lumen', 'master_metadata_album_album_name': 'Tides', 'spotify_track_uri': 'spotify:track:abc'},
        {'ts': '2025-03-01T13:00:00Z', 'ms_played': 900000, 'episode_name': 'A podcast'},
      ]);
      final r = parseMusicImport('Streaming_History_Audio_2025.json', json);
      expect(r.format, 'spotify');
      expect(r.listens, hasLength(1));
      expect(r.skipped, 1);
      final l = r.listens.single;
      expect(l.title, 'Paper Moons');
      expect(l.album, 'Tides');
      expect(l.start.toUtc(), DateTime.utc(2025, 3, 1, 12));
      expect(l.url, 'https://open.spotify.com/track/abc');
    });

    test('Spotify short history format', () {
      final r = parseMusicImport('StreamingHistory0.json', jsonEncode([
        {'endTime': '2024-05-02 10:01', 'artistName': 'Lumen', 'trackName': 'Glass', 'msPlayed': 60000},
      ]));
      expect(r.listens.single.start.toUtc(), DateTime.utc(2024, 5, 2, 10));
    });

    test('Takeout keeps YouTube Music only unless videos are included', () {
      final rows = [
        {'header': 'YouTube Music', 'title': 'Watched Harbour Lights', 'titleUrl': 'https://music.youtube.com/watch?v=1', 'subtitles': [{'name': 'Lumen - Topic'}], 'time': '2025-01-01T10:00:00Z'},
        {'header': 'YouTube', 'title': 'Watched A cooking video', 'titleUrl': 'https://www.youtube.com/watch?v=2', 'time': '2025-01-01T11:00:00Z'},
      ];
      final music = parseMusicImport('watch-history.json', jsonEncode(rows));
      expect(music.format, 'takeout');
      expect(music.listens.single.title, 'Harbour Lights');
      expect(music.listens.single.artist, 'Lumen');
      expect(music.listens.single.source, 'youtubeMusic');
      expect(parseMusicImport('watch-history.json', jsonEncode(rows), includeVideos: true).listens, hasLength(2));
    });

    test('ListenBrainz JSON lines and API payloads', () {
      const line = '{"listened_at": 1700000000, "track_metadata": {"track_name": "Orbit", "artist_name": "Vela", "release_name": "Night", "additional_info": {"duration_ms": 200000}}}';
      final r = parseMusicImport('listens.jsonl', '$line\n$line');
      expect(r.format, 'listenbrainz');
      expect(r.listens, hasLength(2));
      expect(r.listens.first.durationMs, 200000);
      expect(r.listens.first.start, DateTime.fromMillisecondsSinceEpoch(1700000000 * 1000));
      final api = parseMusicImport('x.json', jsonEncode({'payload': {'listens': [jsonDecode(line)]}}));
      expect(api.listens.single.album, 'Night');
    });

    test('Last.fm CSV without a header', () {
      final r = parseMusicImport('scrobbles.csv', 'Lumen,Tides,"Paper Moons, Part 2",31 Dec 2023 23:59\nVela,,Orbit,01 Jan 2024 00:10\nbad row');
      expect(r.format, 'lastfm');
      expect(r.listens, hasLength(2));
      expect(r.listens.first.title, 'Paper Moons, Part 2');
      expect(r.listens.first.start.toUtc(), DateTime.utc(2023, 12, 31, 23, 59));
      expect(r.skipped, 1);
    });

    test('CSV with a header', () {
      final r = parseMusicImport('log.csv', 'Title,Artist,Date\nOrbit,Vela,2024-02-03 04:05\n,Nobody,2024-02-03');
      expect(r.listens.single.artist, 'Vela');
      expect(r.skipped, 1);
    });

    test('dates: unix seconds, unix ms, ISO', () {
      expect(parseListenDate('1700000000'), DateTime.fromMillisecondsSinceEpoch(1700000000000));
      expect(parseListenDate('1700000000000'), DateTime.fromMillisecondsSinceEpoch(1700000000000));
      expect(parseListenDate('2024-02-03T04:05:00Z')!.toUtc(), DateTime.utc(2024, 2, 3, 4, 5));
      expect(parseListenDate('nonsense'), isNull);
    });

    test('M3U and PLS playlists', () {
      final m = parseMusicImport('Road trip.m3u8', '#EXTM3U\n#EXTINF:200,Lumen - Paper Moons\n/music/a.mp3\n#EXTINF:100,Vela - Orbit\nhttps://soundcloud.com/vela/orbit\n');
      expect(m.format, 'm3u');
      expect(m.playlist!.name, 'Road trip');
      expect(m.playlist!.items.first.title, 'Paper Moons');
      expect(m.playlist!.items.first.artist, 'Lumen');
      expect(m.playlist!.items.first.source, 'local');
      expect(m.playlist!.items.last.source, 'soundcloud');
      final p = parseMusicImport('radio.pls', '[playlist]\nFile1=http://radio.example/stream.mp3\nTitle1=Night Radio\nNumberOfEntries=1');
      expect(p.playlist!.items.single.source, 'stream');
      expect(p.playlist!.items.single.title, 'Night Radio');
    });

    test('M3U written out reads back', () {
      final text = writeM3u('Mix', [(title: 'Orbit', artist: 'Vela', durationMs: 100000, location: '/x/orbit.mp3')]);
      final back = parseM3u('Mix', text);
      expect(back.items.single.title, 'Orbit');
      expect(back.items.single.artist, 'Vela');
    });
  });

  group('listening rules', () {
    test('minimum listen by time or share', () {
      const s = MxSettings(null); // defaults: 30 s or 50 %
      expect(listenCounts(s, 29000, 0), isFalse);
      expect(listenCounts(s, 30000, 0), isTrue);
      expect(listenCounts(s, 20000, 40000), isTrue);
      expect(listenCounts(s, 10000, 40000), isFalse);
    });

    test('imports already recorded nearby are dropped', () {
      final at = DateTime(2025, 6, 1, 12);
      final existing = [_e('Orbit', at, artist: 'Vela')];
      final incoming = [
        (k: trackKey('Orbit', 'Vela'), at: at.add(const Duration(seconds: 50))),
        (k: trackKey('orbit ', 'VELA'), at: at.add(const Duration(minutes: 10))),
        (k: trackKey('Orbit', 'Vela'), at: at.add(const Duration(minutes: 10, seconds: 30))),
        (k: trackKey('Orbit (Remix)', 'Vela'), at: at),
      ];
      final kept = dedupeListens(incoming, existing, keyOf: (x) => x.k, startOf: (x) => x.at);
      expect(kept, hasLength(2));
    });

    test('fronters at a moment', () {
      final sessions = [
        FrontingSession(id: 'a', startTime: DateTime(2025, 1, 1, 8), endTime: DateTime(2025, 1, 1, 10), memberId: 'm1'),
        FrontingSession(id: 'b', startTime: DateTime(2025, 1, 1, 9), memberId: 'm2'),
      ];
      expect(frontersAt(sessions, DateTime(2025, 1, 1, 9, 30)), ['m1', 'm2']);
      expect(frontersAt(sessions, DateTime(2025, 1, 1, 11)), ['m2']);
      expect(frontersAt(sessions, DateTime(2025, 1, 1, 7)), isEmpty);
    });
  });

  group('sources', () {
    test('detects services and streams', () {
      expect(detectSource('https://music.youtube.com/watch?v=x'), 'youtubeMusic');
      expect(detectSource('https://youtu.be/x'), 'youtube');
      expect(detectSource('https://soundcloud.com/a/b'), 'soundcloud');
      expect(detectSource('https://open.spotify.com/track/1'), 'spotify');
      expect(detectSource('https://radio.example/live.mp3'), 'stream');
      expect(detectSource('https://example.com/page'), 'link');
      expect(detectSource('not a link'), isNull);
    });

    test('splits service titles', () {
      final yt = parseLinkTitle('youtube', 'Vela - Orbit (Official Video)', 'VelaVEVO');
      expect((yt.title, yt.artist), ('Orbit', 'Vela'));
      final topic = parseLinkTitle('youtubeMusic', 'Orbit', 'Vela - Topic');
      expect(topic.artist, 'Vela');
      final sc = parseLinkTitle('soundcloud', 'Orbit by Vela', 'Vela');
      expect((sc.title, sc.artist), ('Orbit', 'Vela'));
    });

    test('every source has an honest note', () {
      for (final s in mxSources) {
        expect(s.noteEn, isNotEmpty, reason: s.key);
        expect(s.noteEs, isNotEmpty, reason: s.key);
      }
      expect(mxSource('youtubeMusic').caps.playsInPrism, isFalse);
      expect(mxSource('local').caps.playsInPrism, isTrue);
    });
  });

  group('stats', () {
    test('artists split on features and joins', () {
      expect(splitArtists('Lumen feat. Vela & Iris'), ['Lumen', 'Vela', 'Iris']);
      expect(splitArtists(''), isEmpty);
    });

    test('totals, tops and attribution', () {
      final d = DateTime(2025, 6, 2, 20);
      final events = [
        _e('Orbit', d, artist: 'Vela', members: ['m1']),
        _e('Orbit', d.add(const Duration(hours: 1)), artist: 'Vela', members: ['m1', 'm2']),
        _e('Glass', d.add(const Duration(days: 1)), members: const [], skipped: true, ms: 10000),
        _e('Old', DateTime(2024, 1, 1)),
      ];
      final s = mxStats(events, DateTime(2025, 6, 1), DateTime(2025, 7, 1));
      expect(s.events, 3);
      expect(s.totalMs, 250000);
      expect(s.tracks.first.label, 'Orbit');
      expect(s.tracks.first.plays, 2);
      expect(s.members['m1'], 240000);
      expect(s.members['m2'], 120000);
      expect(s.unattributedMs, 10000);
      expect(s.byHour[20], greaterThan(0));
      final m2 = mxStats(events, DateTime(2025, 6, 1), DateTime(2025, 7, 1), members: {'m2'});
      expect(m2.events, 1);
    });

    test('overlap is descriptive', () {
      final at = DateTime(2025, 1, 1);
      final o = mxOverlap([
        _e('Orbit', at, artist: 'Vela', members: ['a']),
        _e('Orbit', at, artist: 'Vela', members: ['b']),
        _e('Glass', at, artist: 'Lumen', members: ['a']),
      ], ['a', 'b']);
      expect(o.sharedArtists, ['Vela']);
      expect(o.sharedTracks, hasLength(1));
      expect(o.only['a'], ['Lumen']);
      expect(o.only['b'], isEmpty);
    });

    test('on this day finds earlier years only', () {
      final today = DateTime(2026, 12, 21);
      final r = onThisDay([_e('Orbit', DateTime(2024, 12, 21, 9)), _e('Glass', DateTime(2026, 12, 21, 9)), _e('Iris', DateTime(2025, 12, 20))], today);
      expect(r.single.$1, 2);
      expect(r.single.$2.title, 'Orbit');
    });
  });

  group('smart playlists and mixes', () {
    final lib = MusicLibrary(tracks: [
      _t('a', 'Orbit', artist: 'Vela', fav: true),
      _t('b', 'Glass', dur: 120000, added: DateTime(2026, 12, 20)),
      _t('c', 'Harbour', artist: 'Iris', source: 'youtube', url: 'https://youtu.be/x'),
      _t('d', 'Night', artist: 'Iris', source: 'stream', url: 'https://radio.example/a.mp3'),
    ]);
    final now = DateTime(2026, 12, 21);
    final events = [
      for (var i = 0; i < 4; i++) _e('Orbit', now.subtract(Duration(days: i + 1)), artist: 'Vela', trackId: 'a', members: ['m1']),
      _e('Glass', now.subtract(const Duration(days: 1)), trackId: 'b'),
    ];
    final ctx = SmartContext(events: events, profiles: const {}, now: now);

    List<String> ids(Map<String, Object?> rules) => [for (final t in smartTracks(lib, rules, ctx)) t.id];

    test('rules: all, any, exclude, sort and limit', () {
      expect(ids({'rules': [const SmartRule('plays', 'gt', 2).toJson()]}), ['a']);
      expect(ids({'rules': [const SmartRule('favorite', 'is', true).toJson()]}), ['a']);
      expect(ids({'rules': [const SmartRule('source', 'is', 'stream').toJson()]}), ['d']);
      expect(ids({'rules': [const SmartRule('shorterThan', 'is', 3).toJson()]}), ['b']);
      expect(ids({'rules': [const SmartRule('heardBy', 'is', 'm1').toJson()]}), ['a']);
      expect(
        ids({
          'match': 'any',
          'rules': [const SmartRule('artist', 'is', 'iris').toJson(), const SmartRule('favorite', 'is', true).toJson()],
        })..sort(),
        ['a', 'c', 'd'],
      );
      expect(ids({'rules': [const SmartRule('artist', 'is', 'iris').toJson()], 'exclude': ['c']}), ['d']);
      expect(ids({'rules': const [], 'sort': 'plays', 'limit': 2}), ['a', 'b']);
    });

    test('mixes only hold playable songs and are stable for a seed', () {
      for (final (k, _, _, _, _) in mxMixKinds) {
        final mix = mxMix(k, lib, events, const {}, now: now, seed: 7, memberId: 'm1');
        expect(mix.every((t) => t.playable), isTrue, reason: k);
        expect([for (final t in mix) t.id], [for (final t in mxMix(k, lib, events, const {}, now: now, seed: 7, memberId: 'm1')) t.id], reason: k);
      }
      final unplayed = mxMix('unplayed', lib, events, const {}, now: now, seed: 1);
      expect([for (final t in unplayed) t.id], ['d']);
      expect(mxMix('daily', lib, events, const {}, now: now, seed: 1, excludedArtists: {'vela'}).any((t) => t.id == 'a'), isFalse);
    });

    test('song keys keep remixes apart', () {
      expect(trackKey(' Orbit ', 'VELA'), trackKey('orbit', 'vela'));
      expect(trackKey('Orbit (Remix)', 'Vela'), isNot(trackKey('Orbit', 'Vela')));
    });

    test('formats listening time', () {
      expect(formatListenTime(0), isNotEmpty);
      expect(formatListenTime(2 * 3600000 + 5 * 60000), contains('2'));
    });
  });
}
