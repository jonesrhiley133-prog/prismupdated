import 'package:flutter_test/flutter_test.dart';
import 'package:prism_plurality/features/music/hub/mx_sources.dart';
import 'package:prism_plurality/features/music/models/music_models.dart';
import 'package:prism_plurality/features/music/services/music_library.dart';

DeviceSong _d(int id, String title, {String artist = 'Vela', int ms = 200000}) => DeviceSong(id: id, uri: 'content://media/external/audio/media/$id', title: title, artist: artist, durationMs: ms);

Track _t(String id, String title, {String source = 'device', String? url, String artist = 'Vela', int ms = 200000}) =>
    Track(id: id, file: source == 'local' ? '$id.mp3' : '', title: title, artist: artist, durationMs: ms, addedAt: DateTime(2026), source: source, url: url);

void main() {
  test('DeviceSong.fromMap reads the native scan and rejects junk', () {
    final s = DeviceSong.fromMap({'id': 7, 'uri': 'content://media/external/audio/media/7', 'title': ' Lantern ', 'artist': 'Vela', 'album': 'Night', 'duration': 181000, 'added': 1700000000, 'year': 2021, 'genre': 'Indie'})!;
    expect(s.title, 'Lantern');
    expect(s.durationMs, 181000);
    expect(s.added, DateTime.fromMillisecondsSinceEpoch(1700000000 * 1000));
    expect(s.year, 2021);
    expect(DeviceSong.fromMap({'id': 1}), isNull);
    expect(DeviceSong.fromMap('x'), isNull);
    expect(DeviceSong.fromMap({'id': 2, 'uri': 'content://x', 'title': 'A', 'year': 0})!.year, isNull);
  });

  test('device tracks play by address and are playable', () {
    final t = _t('a', 'Lantern', url: 'content://media/external/audio/media/1');
    expect(t.isDevice, isTrue);
    expect(t.byAddress, isTrue);
    expect(t.playable, isTrue);
    expect(t.isLocal, isFalse);
    expect(mxSource('device').name, 'On this phone');
    final round = Track.fromJson(t.toJson())!;
    expect(round.isDevice, isTrue);
    expect(round.url, t.url);
  });

  test('planDeviceSync adds new songs, skips clips, copies and hidden songs', () {
    final lib = MusicLibrary(tracks: [_t('l1', 'Copied', source: 'local')]);
    final plan = planDeviceSync(lib, [_d(1, 'New'), _d(2, 'Ringtone', ms: 8000), _d(3, 'Copied'), _d(4, 'Gone'), _d(5, '')], {'content://media/external/audio/media/4'});
    expect(plan.add.map((s) => s.title), ['New']);
    expect(plan.remove, isEmpty);
  });

  test('planDeviceSync removes deleted songs and keeps existing ones', () {
    final lib = MusicLibrary(tracks: [
      _t('d1', 'Stays', url: 'content://media/external/audio/media/1', ms: 0),
      _t('d2', 'Deleted', url: 'content://media/external/audio/media/2'),
      _t('d3', 'Hidden', url: 'content://media/external/audio/media/3'),
      _t('l1', 'Mine', source: 'local'),
    ]);
    final plan = planDeviceSync(lib, [_d(1, 'Stays', ms: 190000), _d(3, 'Hidden')], {'content://media/external/audio/media/3'});
    expect(plan.add, isEmpty);
    expect(plan.remove, {'d2', 'd3'});
    expect(plan.update.single.durationMs, 190000);
  });

  test('an unknown length is not mistaken for a short clip', () {
    final plan = planDeviceSync(const MusicLibrary(), [_d(1, 'No length', ms: 0)], const {});
    expect(plan.add, hasLength(1));
  });
}
