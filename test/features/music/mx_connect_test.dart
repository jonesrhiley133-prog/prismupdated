import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:prism_plurality/features/music/hub/mx_data.dart';
import 'package:prism_plurality/features/music/hub/mx_embed.dart';
import 'package:prism_plurality/features/music/hub/mx_external.dart';
import 'package:prism_plurality/features/music/hub/mx_sources.dart';
import 'package:prism_plurality/features/music/hub/mx_youtube.dart';
import 'package:prism_plurality/features/music/models/music_models.dart';

ExternalListen _x(String title, DateTime start, {String pkg = 'com.spotify.music', int ms = 120000, int dur = 180000, String artist = 'Vela'}) => ExternalListen(
  pkg: pkg,
  app: 'Spotify',
  title: title,
  artist: artist,
  album: '',
  durationMs: dur,
  ms: ms,
  start: start,
  end: start.add(Duration(milliseconds: ms)),
);

void main() {
  group('YouTube links', () {
    test('video ids from every link shape', () {
      const id = 'dQw4w9WgXcQ';
      for (final u in [
        'https://www.youtube.com/watch?v=$id',
        'https://music.youtube.com/watch?v=$id&list=RDAMVM$id',
        'https://youtu.be/$id?si=abc',
        'https://m.youtube.com/watch?v=$id&t=30',
        'https://www.youtube.com/shorts/$id',
        'https://www.youtube.com/embed/$id',
        'https://www.youtube.com/live/$id',
      ]) {
        expect(youtubeVideoId(u), id, reason: u);
      }
      expect(youtubeVideoId('https://www.youtube.com/watch?v=short'), isNull);
      expect(youtubeVideoId('https://example.com/watch?v=dQw4w9WgXcQ'), isNull);
    });

    test('playlist ids, ignoring automatic mixes', () {
      expect(youtubePlaylistId('https://www.youtube.com/playlist?list=PL123abc'), 'PL123abc');
      expect(youtubePlaylistId('https://music.youtube.com/playlist?list=OLAK5uy_x'), 'OLAK5uy_x');
      expect(youtubePlaylistId('https://www.youtube.com/watch?v=x&list=RDx'), isNull);
      expect(youtubePlaylistId('https://youtu.be/x'), isNull);
    });

    test('ISO 8601 lengths', () {
      expect(parseIsoDuration('PT3M21S'), 201000);
      expect(parseIsoDuration('PT1H2M'), 3720000);
      expect(parseIsoDuration('PT45S'), 45000);
      expect(parseIsoDuration('P1DT1S'), 86401000);
      expect(parseIsoDuration('P0D'), 0);
      expect(parseIsoDuration('nonsense'), 0);
    });
  });

  group('YouTube API', () {
    final search = {
      'items': [
        {
          'id': {'kind': 'youtube#video', 'videoId': 'aaaaaaaaaaa'},
          'snippet': {
            'title': 'Vela - Orbit (Official Video)',
            'channelTitle': 'VelaVEVO',
            'thumbnails': {
              'high': {'url': 'https://i.ytimg.com/a.jpg'},
            },
          },
        },
        {
          'id': {'kind': 'youtube#channel', 'channelId': 'c'},
          'snippet': {'title': 'A channel'},
        },
        {
          'id': {'kind': 'youtube#video', 'videoId': 'bbbbbbbbbbb'},
          'snippet': {'title': 'Static Bloom', 'channelTitle': 'Vela - Topic'},
        },
      ],
    };

    test('search results become songs with lengths', () async {
      final seen = <Uri>[];
      final client = MockClient((r) async {
        seen.add(r.url);
        if (r.url.path.endsWith('/search')) return http.Response(jsonEncode(search), 200);
        return http.Response(
          jsonEncode({
            'items': [
              {
                'id': 'aaaaaaaaaaa',
                'contentDetails': {'duration': 'PT4M2S'},
              },
              {
                'id': 'bbbbbbbbbbb',
                'contentDetails': {'duration': 'PT3M21S'},
              },
            ],
          }),
          200,
        );
      });
      final r = await YouTubeApi('k', client: client).search('vela');
      expect(r, hasLength(2));
      expect((r.first.title, r.first.artist, r.first.durationMs), ('Orbit', 'Vela', 242000));
      expect(r.first.thumbnail, 'https://i.ytimg.com/a.jpg');
      expect((r.last.title, r.last.artist), ('Static Bloom', 'Vela'));
      expect(seen.first.queryParameters['key'], 'k');
      expect(seen.first.queryParameters['videoCategoryId'], '10');
      expect(seen.last.queryParameters['id'], 'aaaaaaaaaaa,bbbbbbbbbbb');
    });

    test('playlist pages are followed and removed videos skipped', () async {
      final client = MockClient((r) async {
        final p = r.url.path;
        if (p.endsWith('/playlists')) {
          return http.Response(
            jsonEncode({
              'items': [
                {
                  'snippet': {'title': 'Road trip'},
                },
              ],
            }),
            200,
          );
        }
        if (p.endsWith('/playlistItems')) {
          final second = r.url.queryParameters['pageToken'] == 'n2';
          Map item(String id, String title) => {
            'snippet': {
              'title': title,
              'videoOwnerChannelTitle': 'Lumen - Topic',
              'resourceId': {'videoId': id},
            },
          };
          return http.Response(
            jsonEncode(
              second
                  ? {
                      'items': [item('ccccccccccc', 'Glass')],
                    }
                  : {
                      'items': [item('aaaaaaaaaaa', 'Paper Moons'), item('bbbbbbbbbbb', 'Deleted video')],
                      'nextPageToken': 'n2',
                    },
            ),
            200,
          );
        }
        return http.Response(jsonEncode({'items': []}), 200);
      });
      final (title, videos) = await YouTubeApi('k', client: client).playlist('PL1');
      expect(title, 'Road trip');
      expect([for (final v in videos) v.title], ['Paper Moons', 'Glass']);
      expect(videos.first.artist, 'Lumen');
    });

    test('errors say whether it was the key or the quota', () async {
      Future<void> expectReason(int code, String reason, String expected) async {
        final client = MockClient(
          (_) async => http.Response(
            jsonEncode({
              'error': {
                'message': 'x',
                'errors': [
                  {'reason': reason},
                ],
              },
            }),
            code,
          ),
        );
        await expectLater(YouTubeApi('k', client: client).check(), throwsA(isA<YtException>().having((e) => e.reason, 'reason', expected)));
      }

      await expectReason(403, 'quotaExceeded', 'quota');
      await expectReason(400, 'keyInvalid', 'key');
      await expectReason(403, 'forbidden', 'key');
      await expectReason(500, 'backendError', 'other');
    });
  });

  group('embedded players', () {
    Track t(String source, String url) => Track(id: 'x', file: '', title: 'T', addedAt: DateTime(2026), source: source, url: url);

    test('which songs embed', () {
      expect(embedKind(t('youtube', 'https://youtu.be/dQw4w9WgXcQ')), 'youtube');
      expect(embedKind(t('youtubeMusic', 'https://music.youtube.com/watch?v=dQw4w9WgXcQ')), 'youtube');
      expect(embedKind(t('soundcloud', 'https://soundcloud.com/vela/orbit')), 'soundcloud');
      expect(embedKind(t('spotify', 'https://open.spotify.com/track/1')), isNull);
      expect(embedKind(t('youtube', 'https://www.youtube.com/playlist?list=PL1')), isNull);
    });

    test('player pages', () {
      final yt = youtubeEmbedHtml('dQw4w9WgXcQ');
      expect(yt, contains("videoId:'dQw4w9WgXcQ'"));
      expect(yt, contains('https://www.youtube.com/iframe_api'));
      expect(yt, contains(embedOrigin));
      final sc = soundcloudEmbedHtml('https://soundcloud.com/a b');
      expect(sc, contains(Uri.encodeComponent('https://soundcloud.com/a b')));
    });

    test('player messages', () {
      final m = parseEmbedMessage('{"t":"state","v":1,"d":201.5}')!;
      expect((m.kind, m.state, m.durationMs), ('state', 1, 201500));
      expect(parseEmbedMessage('nope'), isNull);
    });
  });

  group('other apps', () {
    test('queue parsing skips broken entries', () {
      final raw = jsonEncode([
        {'pkg': 'com.spotify.music', 'app': 'Spotify', 'title': 'Orbit', 'artist': 'Vela', 'album': 'N', 'dur': 180000, 'ms': 150000, 'start': 1700000000000, 'end': 1700000150000},
        {'pkg': 'x', 'title': '', 'ms': 1, 'start': 1, 'end': 2},
        'garbage',
      ]);
      final q = parseExternalQueue(raw);
      expect(q, hasLength(1));
      expect(q.single.source, 'spotify');
      expect(q.single.start, DateTime.fromMillisecondsSinceEpoch(1700000000000));
      expect(parseExternalQueue('not json'), isEmpty);
    });

    test('packages map to sources', () {
      expect(sourceForPackage('com.google.android.apps.youtube.music'), 'youtubeMusic');
      expect(sourceForPackage('com.soundcloud.android'), 'soundcloud');
      expect(sourceForPackage('com.example.player'), 'app');
      expect(mxSource('app').name, 'Other apps');
      expect(defaultTrackedApps.contains('com.google.android.youtube'), isFalse);
    });

    test('rules: minimum length, dedupe, exclusions, attribution', () {
      const s = MxSettings(null);
      final at = DateTime(2026, 5, 1, 10);
      final existing = [ListenEvent(id: 'e', title: 'Orbit', artist: 'Vela', album: '', start: at.add(const Duration(seconds: 30)))];
      final plan = planExternalListens(
        [
          _x('Orbit', at), // already recorded
          _x('Glass', at.add(const Duration(minutes: 5))),
          _x('Blip', at.add(const Duration(minutes: 9)), ms: 8000), // too short
        ],
        s,
        existing,
        (t) => t.isBefore(at.add(const Duration(minutes: 6))) ? ['m1'] : ['m2'],
      );
      expect(plan, hasLength(1));
      expect(plan.single.item.title, 'Glass');
      expect(plan.single.members, ['m1']);
      expect(plan.single.skipped, isFalse);
    });
  });
}
