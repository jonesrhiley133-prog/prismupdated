import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/music/models/music_models.dart';
import 'package:prism_plurality/features/music/services/music_library.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';

/// Prism Music records. Listening history, headmate music profiles and
/// everything shared between headmates are tracker records, so they sync
/// and back up with the rest of Prism. Song files stay on the device.
abstract final class MxKind {
  /// One stretch of listening to one song.
  static const listen = 'music.listen';

  /// Music settings (a single record).
  static const settings = 'music.settings';

  /// A headmate's music profile (memberId = the headmate).
  static const profile = 'music.profile';

  /// A named listening session.
  static const session = 'music.session';

  /// A recommendation or dedication from one headmate to others.
  static const rec = 'music.rec';

  /// A song tied to a memory.
  static const memory = 'music.memory';
}

/// Where a listening record came from.
abstract final class MxOrigin {
  /// Played in Prism, timed by the player.
  static const played = 'played';

  /// Brought in from another service's history file or account.
  static const imported = 'imported';

  /// Logged by hand.
  static const manual = 'manual';

  /// Counted by older versions of Prism (start time only).
  static const legacy = 'legacy';

  /// Played in another app on this device and timed from what that app
  /// reported (Android, with notification access).
  static const external = 'external';
}

/// Who listening is credited to.
abstract final class MxListener {
  /// Whoever is fronting (co-fronters share it).
  static const fronting = 'front';

  /// Only the primary fronter.
  static const primary = 'primary';

  /// Headmates chosen by hand.
  static const chosen = 'members';

  /// The system as a whole.
  static const system = 'system';

  /// Nobody in particular.
  static const none = 'none';
}

/// What happens to credit when fronting changes mid-song.
abstract final class MxFrontChange {
  /// Whoever was listening when the song started keeps it.
  static const keep = 'keep';

  /// The song is split at the change.
  static const split = 'split';

  /// Whoever is fronting when the song ends gets it.
  static const latest = 'latest';
}

/// The Music pages, in their default order.
const mxPages = ['listen', 'discover', 'search', 'library', 'playlists', 'headmates', 'history', 'stats', 'sessions', 'inbox', 'memories', 'connections'];

const mxDefaultPrimaryPages = ['listen', 'discover', 'library', 'headmates', 'stats'];

/// Home sections, in their default order.
const mxHomeSections = ['now', 'hero', 'quick', 'recent', 'headmates', 'forgotten', 'replayed', 'newlyAdded', 'playlists', 'onThisDay', 'inbox'];

List<TrackerRecord> _kind(Ref ref, String k) => ref.watch(trackerKindProvider(k)).value ?? const <TrackerRecord>[];

// ---------------------------------------------------------------- settings

class MxSettings {
  const MxSettings(this.record);
  final TrackerRecord? record;

  String _s(String k, String d) => record?.str(k) ?? d;
  int _i(String k, int d) => record?.integer(k) ?? d;
  bool _b(String k, bool d) => record == null || !(record!.fieldsContain(k)) ? d : record!.flag(k);
  List<String> _l(String k) => record?.strings(k) ?? const [];

  /// Who listening is credited to (see [MxListener]).
  String get listener => _s('listener', MxListener.fronting);

  /// Headmates chosen when [listener] is [MxListener.chosen].
  List<String> get chosen => _l('chosen');

  String get frontChange => _s('frontChange', MxFrontChange.keep);

  /// Nothing is recorded while on.
  bool get private => _b('private', false);

  /// Minimum listening before a song counts, in seconds.
  int get minSeconds => _i('minSeconds', 30);

  /// Or this share of the song, whichever is shorter (0–100).
  int get minPercent => _i('minPercent', 50);

  /// Record songs skipped before the minimum (marked as skipped).
  bool get keepSkips => _b('keepSkips', false);

  /// Sources that are never recorded.
  List<String> get excludedSources => _l('excluded');

  /// Headmates whose listening is never recorded.
  List<String> get untracked => _l('untracked');

  List<String> get primaryPages {
    final l = _l('pages');
    return l.isEmpty
        ? mxDefaultPrimaryPages
        : [
            for (final p in l)
              if (mxPages.contains(p)) p,
          ];
  }

  List<String> get homeOrder {
    final l = [
      for (final s in _l('home'))
        if (mxHomeSections.contains(s)) s,
    ];
    return [
      ...l,
      for (final s in mxHomeSections)
        if (!l.contains(s)) s,
    ];
  }

  Set<String> get homeHidden => _l('homeHidden').toSet();

  /// When someone with a theme song switches in: 'off', 'ask' or 'play'.
  String get themeOnSwitch => _s('themeOnSwitch', 'ask');

  /// After a theme song, keep going with that headmate's favourites.
  bool get themeThenFavourites => _b('themeFavs', false);

  /// Greet the person listening by name on the home page.
  bool get greeting => _b('greeting', true);

  /// Bring up songs from this day in earlier years.
  bool get memories => _b('memories', true);

  /// How adventurous mixes are, 0 (familiar) to 100 (mostly unplayed).
  int get discovery => _i('discovery', 30);
  List<String> get excludedArtists => _l('noArtists');
  String get preferredSource => _s('preferredSource', 'local');
  DateTime? get trackingSince {
    final v = record?.integer('since');
    return v == null ? null : DateTime.fromMillisecondsSinceEpoch(v);
  }
}

final mxSettingsProvider = Provider<MxSettings>((ref) {
  final l = _kind(ref, MxKind.settings);
  return MxSettings(l.isEmpty ? null : l.first);
});

/// Saves settings changes (creating the record the first time).
Future<void> saveMxSettings(WidgetRef ref, Map<String, Object?> changes) async {
  final n = ref.read(trackerNotifierProvider.notifier);
  final cur = ref.read(mxSettingsProvider).record;
  if (cur == null) {
    await n.create(kind: MxKind.settings, fields: {'since': DateTime.now().millisecondsSinceEpoch, ...changes});
  } else {
    await n.save(cur.withFields(changes));
  }
}

// ------------------------------------------------------------- listen events

class ListenEvent {
  const ListenEvent({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required this.start,
    this.end,
    this.trackId,
    this.source = 'local',
    this.listenedMs = 0,
    this.durationMs = 0,
    this.skipped = false,
    this.members = const [],
    this.origin = MxOrigin.played,
    this.sessionId,
    this.mood,
    this.activity,
    this.note,
    this.tags = const [],
    this.isPrivate = false,
    this.record,
  });

  factory ListenEvent.fromRecord(TrackerRecord r) => ListenEvent(
    id: r.id,
    title: r.title,
    artist: r.str('artist') ?? '',
    album: r.str('album') ?? '',
    start: (r.occurredAt ?? r.createdAt).toLocal(),
    end: r.endedAt?.toLocal(),
    trackId: r.str('track'),
    source: r.str('src') ?? 'local',
    listenedMs: r.integer('ms') ?? 0,
    durationMs: r.integer('dur') ?? 0,
    skipped: r.flag('skipped'),
    members: r.strings('members'),
    origin: r.str('origin') ?? MxOrigin.played,
    sessionId: r.str('session'),
    mood: r.str('mood'),
    activity: r.str('activity'),
    note: r.body,
    tags: r.tags,
    isPrivate: r.isPrivate,
    record: r,
  );

  final String id;
  final String title;
  final String artist;
  final String album;
  final DateTime start;
  final DateTime? end;
  final String? trackId;
  final String source;

  /// Time actually spent playing (pauses don't count). 0 when unknown.
  final int listenedMs;
  final int durationMs;
  final bool skipped;

  /// Headmates credited. Empty means the system / nobody in particular.
  final List<String> members;
  final String origin;
  final String? sessionId;
  final String? mood;
  final String? activity;
  final String? note;
  final List<String> tags;
  final bool isPrivate;
  final TrackerRecord? record;

  String get key => trackKey(title, artist);

  /// Listening time, estimating from the song's length when only a start
  /// time is known (marked as estimated in History).
  int get effectiveMs => listenedMs > 0 ? listenedMs : durationMs;
  bool get estimated => listenedMs == 0;

  /// Share of the song heard (0–1), when known.
  double? get completion => durationMs > 0 && listenedMs > 0 ? (listenedMs / durationMs).clamp(0, 1).toDouble() : null;
}

/// Plays counted by older Prism versions, shown as history (start time only)
/// for the time before listening records began.
List<ListenEvent> legacyEvents(MusicLibrary lib, DateTime? before) => [
  for (final (id, at) in lib.plays)
    if (before == null || at.isBefore(before))
      if (lib.track(id) case final t?)
        ListenEvent(
          id: 'legacy:$id:${at.millisecondsSinceEpoch}',
          title: t.title,
          artist: t.artist,
          album: t.album,
          start: at,
          trackId: id,
          source: t.source,
          durationMs: t.durationMs,
          origin: MxOrigin.legacy,
        ),
];

final listenRecordsProvider = Provider<List<ListenEvent>>((ref) => [for (final r in _kind(ref, MxKind.listen)) ListenEvent.fromRecord(r)]);

/// All listening, newest first, including older plays.
final listenEventsProvider = Provider<List<ListenEvent>>((ref) {
  final recs = ref.watch(listenRecordsProvider);
  final lib = ref.watch(musicLibraryProvider).value ?? const MusicLibrary();
  final since = ref.watch(mxSettingsProvider).trackingSince;
  return [...recs, ...legacyEvents(lib, since)]..sort((a, b) => b.start.compareTo(a.start));
});

/// Fields for a listening record.
Map<String, Object?> listenFields({
  String? trackId,
  required String artist,
  required String album,
  required String source,
  required int listenedMs,
  required int durationMs,
  required bool skipped,
  required List<String> members,
  required String origin,
  String? sessionId,
  String? mode,
}) => {
  'track': trackId,
  if (artist.isNotEmpty) 'artist': artist,
  if (album.isNotEmpty) 'album': album,
  'src': source,
  if (listenedMs > 0) 'ms': listenedMs,
  if (durationMs > 0) 'dur': durationMs,
  if (skipped) 'skipped': true,
  if (members.isNotEmpty) 'members': members,
  'origin': origin,
  'session': sessionId,
  'mode': mode,
};

/// Whether a stretch of listening is long enough to count.
bool listenCounts(MxSettings s, int listenedMs, int durationMs) {
  final byTime = listenedMs >= s.minSeconds * 1000;
  final byShare = durationMs > 0 && s.minPercent > 0 && listenedMs >= durationMs * s.minPercent / 100;
  return byTime || byShare;
}

/// Drops imported events that repeat ones already recorded (same song
/// within two minutes of each other), and repeats within the import.
List<T> dedupeListens<T>(List<T> incoming, List<ListenEvent> existing, {required String Function(T) keyOf, required DateTime Function(T) startOf}) {
  final seen = <String, List<DateTime>>{};
  for (final e in existing) {
    seen.putIfAbsent(e.key, () => []).add(e.start);
  }
  bool near(String k, DateTime at) => (seen[k] ?? const []).any((d) => d.difference(at).inSeconds.abs() < 120);
  final out = <T>[];
  for (final i in incoming) {
    final k = keyOf(i), at = startOf(i);
    if (near(k, at)) continue;
    seen.putIfAbsent(k, () => []).add(at);
    out.add(i);
  }
  return out;
}

// ---------------------------------------------------------------- profiles

class MusicProfile {
  const MusicProfile(this.record);
  final TrackerRecord record;
  String get memberId => record.memberId ?? '';
  String? get bio => record.body;
  String? get themeSong => record.str('theme');
  String? get current => record.str('current');
  List<String> get favorites => record.strings('favs');
  List<String> get comfort => record.strings('comfort');
  List<String> get pinned => record.strings('pinned');
  List<String> get artists => record.strings('artists');
  List<String> get genres => record.strings('genres');
  List<String> get albums => record.strings('albums');
  String? get dislikes => record.str('dislikes');
  String? get platform => record.str('platform');
  int? get color => record.integer('color');
  List<String> get tags => record.tags;

  /// Sections hidden from this profile.
  Set<String> get hidden => record.strings('hidden').toSet();

  /// The whole profile is turned off.
  bool get off => record.flag('off');
}

final musicProfilesProvider = Provider<Map<String, MusicProfile>>(
  (ref) => {
    for (final r in _kind(ref, MxKind.profile))
      if (r.memberId != null) r.memberId!: MusicProfile(r),
  },
);

/// Changes [memberId]'s profile, creating it the first time.
Future<void> saveMusicProfile(WidgetRef ref, String memberId, Map<String, Object?> changes, {String? bio}) =>
    saveMusicProfileIn(ref.read(trackerNotifierProvider.notifier), ref.read(musicProfilesProvider), memberId, changes, bio: bio);

/// Same as [saveMusicProfile], for callers that no longer have a ref (a
/// sheet saving as it closes).
Future<void> saveMusicProfileIn(TrackerNotifier n, Map<String, MusicProfile> profiles, String memberId, Map<String, Object?> changes, {String? bio}) async {
  final cur = profiles[memberId];
  if (cur == null) {
    await n.create(kind: MxKind.profile, memberId: memberId, body: bio, fields: changes);
  } else {
    var r = cur.record.withFields(changes);
    if (bio != null) r = r.copyWith(body: bio);
    await n.save(r);
  }
}

/// Adds or removes [trackId] from a profile list field.
Future<void> toggleProfileTrack(WidgetRef ref, String memberId, String field, String trackId) async {
  final cur = ref.read(musicProfilesProvider)[memberId];
  final list = [...?cur?.record.strings(field)];
  list.contains(trackId) ? list.remove(trackId) : list.insert(0, trackId);
  await saveMusicProfile(ref, memberId, {field: list});
}

// ---------------------------------------------------------------- sessions

class ListeningSession {
  const ListeningSession(this.record);
  final TrackerRecord record;
  String get id => record.id;
  String get title => record.title;
  String get type => record.str('type') ?? 'custom';
  DateTime get start => (record.occurredAt ?? record.createdAt).toLocal();
  DateTime? get end => record.endedAt?.toLocal();
  bool get active => record.endedAt == null;
  List<String> get members => record.strings('members');
  String? get note => record.body;
  String? get mood => record.str('mood');
}

const mxSessionTypes = <(String, String, String)>[
  ('solo', 'Listening alone', 'Escuchar a solas'),
  ('shared', 'Shared listening', 'Escucha compartida'),
  ('cofront', 'Co-fronting', 'Co-frente'),
  ('study', 'Study', 'Estudio'),
  ('creative', 'Creative', 'Creatividad'),
  ('relax', 'Relaxing', 'Relajarse'),
  ('album', 'Album listen', 'Escuchar un álbum'),
  ('discover', 'Discovering', 'Descubrir'),
  ('playlist', 'Playlist', 'Lista'),
  ('custom', 'Other', 'Otra'),
];

final musicSessionsProvider = Provider<List<ListeningSession>>((ref) => [for (final r in _kind(ref, MxKind.session)) ListeningSession(r)]..sort((a, b) => b.start.compareTo(a.start)));

final activeMusicSessionProvider = Provider<ListeningSession?>((ref) => ref.watch(musicSessionsProvider).where((s) => s.active).firstOrNull);

// ------------------------------------------------------- recommendations

class MusicRec {
  const MusicRec(this.record);
  final TrackerRecord record;
  String get id => record.id;
  String? get from => record.memberId;

  /// Recipients (member ids); empty = everyone.
  List<String> get to => record.strings('to');
  String? get trackId => record.str('track');
  String get title => record.title;
  String get artist => record.str('artist') ?? '';
  String? get url => record.str('url');
  String? get message => record.body;
  bool get dedication => record.flag('dedication');
  String? get reaction => record.str('reaction');
  bool get saved => record.flag('saved');
  bool get seen => record.flag('seen');
  DateTime get at => (record.occurredAt ?? record.createdAt).toLocal();
}

final musicRecsProvider = Provider<List<MusicRec>>((ref) => [for (final r in _kind(ref, MxKind.rec)) MusicRec(r)]..sort((a, b) => b.at.compareTo(a.at)));

// ---------------------------------------------------------------- memories

class MusicMemory {
  const MusicMemory(this.record);
  final TrackerRecord record;
  String get id => record.id;
  String get title => record.title;
  String? get body => record.body;
  DateTime get date => (record.occurredAt ?? record.createdAt).toLocal();
  String? get trackId => record.str('track');
  String get trackTitle => record.str('trackTitle') ?? '';
  String get artist => record.str('artist') ?? '';

  /// Position in the song this memory is about, in seconds.
  int? get at => record.integer('at');
  List<String> get members => record.strings('members');
  List<String> get tags => record.tags;
}

final musicMemoriesProvider = Provider<List<MusicMemory>>((ref) => [for (final r in _kind(ref, MxKind.memory)) MusicMemory(r)]..sort((a, b) => b.date.compareTo(a.date)));

// ------------------------------------------------------- smart playlists

/// One smart playlist rule: a field, a test and a value.
class SmartRule {
  const SmartRule(this.field, this.op, this.value);
  final String field;
  final String op;
  final Object? value;

  Map<String, Object?> toJson() => {'f': field, 'op': op, 'v': value};
  static SmartRule? fromJson(Object? j) => j is Map && j['f'] is String ? SmartRule(j['f'] as String, '${j['op'] ?? 'is'}', j['v']) : null;
}

/// Fields a rule can test: (key, English, Spanish, kind).
const smartFields = <(String, String, String, String)>[
  ('plays', 'Times played', 'Veces escuchada', 'number'),
  ('notPlayedDays', 'Not played in (days)', 'Sin escuchar en (días)', 'number'),
  ('addedDays', 'Added in the last (days)', 'Añadida en los últimos (días)', 'number'),
  ('firstHeardDays', 'First heard in the last (days)', 'Escuchada por primera vez en (días)', 'number'),
  ('shorterThan', 'Shorter than (minutes)', 'Más corta que (minutos)', 'number'),
  ('favorite', 'Is a favourite', 'Es favorita', 'bool'),
  ('favBy', 'Favourite of', 'Favorita de', 'member'),
  ('heardBy', 'Listened to by', 'Escuchada por', 'member'),
  ('source', 'Comes from', 'Viene de', 'source'),
  ('artist', 'Artist contains', 'Artista contiene', 'text'),
  ('album', 'Album contains', 'Álbum contiene', 'text'),
  ('genre', 'Genre contains', 'Género contiene', 'text'),
  ('tag', 'Has tag', 'Tiene etiqueta', 'text'),
];

class SmartContext {
  const SmartContext({required this.events, required this.profiles, required this.now});
  final List<ListenEvent> events;
  final Map<String, MusicProfile> profiles;
  final DateTime now;
}

/// Tracks matching a smart playlist's [rules] map
/// ({match: all|any, rules: [...], sort, limit, exclude: [...]}).
List<Track> smartTracks(MusicLibrary lib, Map<String, Object?> rules, SmartContext ctx) {
  final list = [
    if (rules['rules'] is List)
      for (final r in rules['rules'] as List) ?SmartRule.fromJson(r),
  ];
  final any = rules['match'] == 'any';
  final exclude = {
    if (rules['exclude'] is List)
      for (final x in rules['exclude'] as List)
        if (x is String) x,
  };
  final plays = <String, int>{}, last = <String, DateTime>{}, first = <String, DateTime>{}, heard = <String, Set<String>>{};
  final idByKey = {for (final t in lib.tracks) trackKey(t.title, t.artist): t.id};
  for (final e in ctx.events) {
    final id = e.trackId ?? idByKey[e.key];
    if (id == null) continue;
    plays[id] = (plays[id] ?? 0) + 1;
    if (last[id] == null || e.start.isAfter(last[id]!)) last[id] = e.start;
    if (first[id] == null || e.start.isBefore(first[id]!)) first[id] = e.start;
    heard.putIfAbsent(id, () => {}).addAll(e.members);
  }
  num n(Object? v) => v is num ? v : num.tryParse('$v') ?? 0;
  bool cmp(num a, String op, num b) => switch (op) {
    'lt' => a < b,
    'eq' => a == b,
    _ => a > b,
  };
  bool test(Track t, SmartRule r) {
    final v = r.value;
    final days = n(v);
    final s = '$v'.toLowerCase();
    return switch (r.field) {
      'plays' => cmp(plays[t.id] ?? t.playCount, r.op, n(v)),
      'notPlayedDays' => last[t.id] == null || ctx.now.difference(last[t.id]!).inDays >= days,
      'addedDays' => ctx.now.difference(t.addedAt).inDays <= days,
      'firstHeardDays' => first[t.id] != null && ctx.now.difference(first[t.id]!).inDays <= days,
      'shorterThan' => t.durationMs > 0 && t.durationMs < days * 60000,
      'favorite' => t.favorite == (v != false),
      'favBy' => ctx.profiles['$v']?.favorites.contains(t.id) ?? false,
      'heardBy' => heard[t.id]?.contains('$v') ?? false,
      'source' => t.source == '$v',
      'artist' => t.artist.toLowerCase().contains(s),
      'album' => t.album.toLowerCase().contains(s),
      'genre' => t.genre.toLowerCase().contains(s),
      'tag' => t.tags.any((x) => x.toLowerCase() == s),
      _ => true,
    };
  }

  var out = [
    for (final t in lib.tracks)
      if (!exclude.contains(t.id) && (list.isEmpty || (any ? list.any((r) => test(t, r)) : list.every((r) => test(t, r))))) t,
  ];
  switch (rules['sort']) {
    case 'plays':
      out.sort((a, b) => (plays[b.id] ?? b.playCount).compareTo(plays[a.id] ?? a.playCount));
    case 'recent':
      out.sort((a, b) => (last[b.id] ?? DateTime(0)).compareTo(last[a.id] ?? DateTime(0)));
    case 'added':
      out.sort((a, b) => b.addedAt.compareTo(a.addedAt));
    case 'random':
      out.shuffle();
    default:
      out = filterTracks(out);
  }
  final limit = rules['limit'];
  return limit is int && limit > 0 ? out.take(limit).toList() : out;
}

/// The songs in [pl], resolving smart playlists.
List<Track> playlistTracks(MusicLibrary lib, Playlist pl, SmartContext ctx) => pl.smart ? smartTracks(lib, pl.rules!, ctx) : lib.resolve(pl.trackIds);

// ---------------------------------------------------------------- stats

class MxCount {
  MxCount(this.label, this.sub);
  final String label;
  final String sub;
  int plays = 0;
  int ms = 0;
  String? trackId;
}

class MxStats {
  MxStats({
    required this.events,
    required this.totalMs,
    required this.tracks,
    required this.artists,
    required this.albums,
    required this.sources,
    required this.members,
    required this.byHour,
    required this.byWeekday,
    required this.byDay,
    required this.skipRate,
    required this.completion,
    required this.newArtists,
    required this.newTracks,
    required this.streak,
    required this.longestSessionMs,
    required this.unattributedMs,
    required this.heat,
  });

  final int events;
  final int totalMs;

  /// Most played first.
  final List<MxCount> tracks;
  final List<MxCount> artists;
  final List<MxCount> albums;

  /// Source key → listening ms.
  final Map<String, int> sources;

  /// Member id → listening ms (shared listening counts for each).
  final Map<String, int> members;
  final List<int> byHour;

  /// Monday first.
  final List<int> byWeekday;
  final Map<DateTime, int> byDay;
  final double? skipRate;
  final double? completion;

  /// Artists and songs first heard in the range.
  final List<String> newArtists;
  final int newTracks;

  /// Days in a row with listening, ending on the range's last day.
  final int streak;

  /// Longest stretch of back-to-back listening (gaps under 10 minutes).
  final int longestSessionMs;
  final int unattributedMs;

  /// Listening by weekday (Monday first) × hour, 168 cells.
  final List<double> heat;

  int get uniqueTracks => tracks.length;
  int get uniqueArtists => artists.length;
  int get dayCount => byDay.length;
  int get averageDailyMs => byDay.isEmpty ? 0 : totalMs ~/ byDay.length;

  int? get busiestHour {
    var best = -1, at = -1;
    for (var h = 0; h < 24; h++) {
      if (byHour[h] > best) {
        best = byHour[h];
        at = h;
      }
    }
    return best > 0 ? at : null;
  }
}

/// Listening statistics for [from]–[to]. With [member], only listening
/// credited to that headmate; with [members], to any of them.
MxStats mxStats(List<ListenEvent> all, DateTime from, DateTime to, {Set<String>? members}) {
  bool mine(ListenEvent e) => members == null || e.members.any(members.contains);
  final inRange = [
    for (final e in all)
      if (!e.start.isBefore(from) && e.start.isBefore(to) && mine(e)) e,
  ]..sort((a, b) => a.start.compareTo(b.start));
  final before = [
    for (final e in all)
      if (e.start.isBefore(from) && mine(e)) e,
  ];
  final tracks = <String, MxCount>{}, artists = <String, MxCount>{}, albums = <String, MxCount>{};
  final sources = <String, int>{}, memberMs = <String, int>{};
  final byHour = List.filled(24, 0), byWeekday = List.filled(7, 0);
  final byDay = <DateTime, int>{};
  final heat = List<double>.filled(168, 0);
  var total = 0, skips = 0, skipKnown = 0, unattributed = 0;
  var compSum = 0.0, compN = 0;
  for (final e in inRange) {
    final ms = e.effectiveMs;
    total += ms;
    final t = tracks.putIfAbsent(e.key, () => MxCount(e.title, e.artist)..trackId = e.trackId);
    t.plays++;
    t.ms += ms;
    if (e.artist.isNotEmpty) {
      for (final a in splitArtists(e.artist)) {
        final c = artists.putIfAbsent(a.toLowerCase(), () => MxCount(a, ''));
        c.plays++;
        c.ms += ms;
      }
    }
    if (e.album.isNotEmpty) {
      final c = albums.putIfAbsent('${e.album}|${e.artist}'.toLowerCase(), () => MxCount(e.album, e.artist));
      c.plays++;
      c.ms += ms;
    }
    sources[e.source] = (sources[e.source] ?? 0) + ms;
    if (e.members.isEmpty) unattributed += ms;
    for (final m in e.members) {
      memberMs[m] = (memberMs[m] ?? 0) + ms;
    }
    byHour[e.start.hour] += ms;
    byWeekday[e.start.weekday - 1] += ms;
    heat[(e.start.weekday - 1) * 24 + e.start.hour] += ms / 60000;
    final d = DateTime(e.start.year, e.start.month, e.start.day);
    byDay[d] = (byDay[d] ?? 0) + ms;
    if (e.origin == MxOrigin.played) {
      skipKnown++;
      if (e.skipped) skips++;
    }
    if (e.completion case final c?) {
      compSum += c;
      compN++;
    }
  }
  List<MxCount> top(Map<String, MxCount> m) => m.values.toList()..sort((a, b) => b.plays != a.plays ? b.plays.compareTo(a.plays) : b.ms.compareTo(a.ms));
  final knownArtists = {
    for (final e in before)
      for (final a in splitArtists(e.artist)) a.toLowerCase(),
  };
  final knownTracks = {for (final e in before) e.key};
  final newArtists = <String>[];
  for (final a in artists.entries) {
    if (!knownArtists.contains(a.key)) newArtists.add(a.value.label);
  }
  var streak = 0;
  var day = DateTime(to.year, to.month, to.day);
  if (!byDay.containsKey(day)) day = day.subtract(const Duration(days: 1));
  while (byDay.containsKey(day)) {
    streak++;
    day = DateTime(day.year, day.month, day.day - 1);
  }
  var longest = 0, run = 0;
  DateTime? runEnd;
  for (final e in inRange) {
    final end = e.end ?? e.start.add(Duration(milliseconds: e.effectiveMs));
    if (runEnd != null && e.start.difference(runEnd).inMinutes < 10) {
      run += e.effectiveMs;
    } else {
      run = e.effectiveMs;
    }
    runEnd = end;
    if (run > longest) longest = run;
  }
  return MxStats(
    events: inRange.length,
    totalMs: total,
    tracks: top(tracks),
    artists: top(artists),
    albums: top(albums),
    sources: sources,
    members: memberMs,
    byHour: byHour,
    byWeekday: byWeekday,
    byDay: byDay,
    skipRate: skipKnown == 0 ? null : skips / skipKnown,
    completion: compN == 0 ? null : compSum / compN,
    newArtists: newArtists,
    newTracks: tracks.keys.where((k) => !knownTracks.contains(k)).length,
    streak: streak,
    longestSessionMs: longest,
    unattributedMs: unattributed,
    heat: heat,
  );
}

/// "A, B & C" / "A feat. B" → individual artists.
List<String> splitArtists(String s) => [
  for (final a in s.split(RegExp(r'\s*(?:,|&|;| feat\.? | ft\.? | x | and )\s*', caseSensitive: false)))
    if (a.trim().isNotEmpty) a.trim(),
];

/// What two or more headmates' listening has in common: artists each
/// listened to, and songs more than one of them played. Descriptive only.
({List<String> sharedArtists, List<String> sharedTracks, Map<String, List<String>> only}) mxOverlap(List<ListenEvent> events, List<String> memberIds) {
  final artists = <String, Set<String>>{}, tracks = <String, Set<String>>{};
  final names = <String, String>{}, titles = <String, String>{};
  for (final e in events) {
    for (final m in e.members) {
      if (!memberIds.contains(m)) continue;
      for (final a in splitArtists(e.artist)) {
        artists.putIfAbsent(a.toLowerCase(), () => {}).add(m);
        names[a.toLowerCase()] = a;
      }
      tracks.putIfAbsent(e.key, () => {}).add(m);
      titles[e.key] = e.artist.isEmpty ? e.title : '${e.title} · ${e.artist}';
    }
  }
  final shared = [
    for (final e in artists.entries)
      if (e.value.length > 1) names[e.key]!,
  ];
  final sharedT = [
    for (final e in tracks.entries)
      if (e.value.length > 1) titles[e.key]!,
  ];
  final only = <String, List<String>>{
    for (final m in memberIds)
      m: [
        for (final e in artists.entries)
          if (e.value.length == 1 && e.value.first == m) names[e.key]!,
      ],
  };
  return (sharedArtists: shared, sharedTracks: sharedT, only: only);
}

/// Songs heard on this day in earlier years: (years ago, event).
List<(int, ListenEvent)> onThisDay(List<ListenEvent> events, DateTime today) {
  final out = <(int, ListenEvent)>[];
  final seen = <String>{};
  for (final e in events) {
    if (e.start.month == today.month && e.start.day == today.day && e.start.year < today.year) {
      if (seen.add('${e.start.year}|${e.key}')) out.add((today.year - e.start.year, e));
    }
  }
  return out;
}

/// Ranges for statistics: (key, English, Spanish).
const mxRanges = <(String, String, String)>[
  ('today', 'Today', 'Hoy'),
  ('yesterday', 'Yesterday', 'Ayer'),
  ('week', 'This week', 'Esta semana'),
  ('lastWeek', 'Last week', 'La semana pasada'),
  ('month', 'This month', 'Este mes'),
  ('lastMonth', 'Last month', 'El mes pasado'),
  ('30', 'Last 30 days', 'Últimos 30 días'),
  ('90', 'Last 90 days', 'Últimos 90 días'),
  ('year', 'This year', 'Este año'),
  ('lastYear', 'Last year', 'El año pasado'),
  ('all', 'All time', 'Todo'),
];

(DateTime, DateTime) mxRange(String key, DateTime now, {DateTime? earliest}) {
  final today = DateTime(now.year, now.month, now.day);
  final tomorrow = DateTime(now.year, now.month, now.day + 1);
  final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));
  return switch (key) {
    'today' => (today, tomorrow),
    'yesterday' => (DateTime(now.year, now.month, now.day - 1), today),
    'week' => (monday, tomorrow),
    'lastWeek' => (DateTime(monday.year, monday.month, monday.day - 7), monday),
    'month' => (DateTime(now.year, now.month), tomorrow),
    'lastMonth' => (DateTime(now.year, now.month - 1), DateTime(now.year, now.month)),
    '90' => (DateTime(now.year, now.month, now.day - 89), tomorrow),
    'year' => (DateTime(now.year), tomorrow),
    'lastYear' => (DateTime(now.year - 1), DateTime(now.year)),
    'all' => (earliest ?? DateTime(2000), tomorrow),
    _ => (DateTime(now.year, now.month, now.day - 29), tomorrow),
  };
}

String formatListenTime(int ms) {
  final m = ms ~/ 60000;
  if (m < 60) return '${m}m';
  final h = m ~/ 60;
  return h < 100 ? '${h}h ${m % 60}m' : '${h}h';
}

// ---------------------------------------------------------------- mixes

/// Mixes Prism can make from your own library and listening:
/// (key, English, Spanish, English blurb, Spanish blurb).
const mxMixKinds = <(String, String, String, String, String)>[
  ('daily', 'Daily Mix', 'Mezcla diaria', 'Favourites with a few you haven’t played much', 'Favoritas con algunas que apenas has escuchado'),
  ('system', 'System Radio', 'Radio del sistema', 'A little of everyone’s favourites', 'Un poco de las favoritas de todos'),
  ('shared', 'Shared Favourites', 'Favoritas compartidas', 'Songs more than one headmate plays', 'Canciones que escucha más de un headmate'),
  ('comfort', 'Comfort Mix', 'Mezcla de consuelo', 'Every headmate’s comfort songs', 'Las canciones de consuelo de cada headmate'),
  ('timeOfDay', 'Right Now', 'Ahora mismo', 'What you usually play at this hour', 'Lo que sueles escuchar a esta hora'),
  ('rediscover', 'Rediscover', 'Redescubre', 'Played a lot, then not for a while', 'Muy escuchadas, y luego olvidadas'),
  ('unplayed', 'Undiscovered Library', 'Biblioteca sin descubrir', 'In your library, never played', 'En tu biblioteca, nunca escuchadas'),
  ('recentAdds', 'Fresh Adds', 'Recién añadidas', 'Added in the last month', 'Añadidas en el último mes'),
  ('onRepeat', 'On Repeat', 'En bucle', 'Your most played lately', 'Lo más escuchado últimamente'),
];

/// Builds a mix from the library. [discovery] (0–100) sets how many
/// rarely-played songs join; [memberId] narrows to one headmate's
/// listening. Only songs that play in Prism are returned for queueing;
/// nothing here guesses anyone's mood or state.
List<Track> mxMix(
  String kind,
  MusicLibrary lib,
  List<ListenEvent> events,
  Map<String, MusicProfile> profiles, {
  required DateTime now,
  int discovery = 30,
  Set<String> excludedArtists = const {},
  String? memberId,
  int limit = 40,
  int? seed,
}) {
  final rng = seed == null ? null : _Lcg(seed);
  final idByKey = {for (final t in lib.tracks) trackKey(t.title, t.artist): t.id};
  final plays = <String, int>{}, recent = <String, int>{}, last = <String, DateTime>{}, hours = <String, int>{};
  final by = <String, Set<String>>{};
  for (final e in events) {
    if (memberId != null && !e.members.contains(memberId)) continue;
    final id = e.trackId ?? idByKey[e.key];
    if (id == null) continue;
    plays[id] = (plays[id] ?? 0) + 1;
    if (now.difference(e.start).inDays <= 14) recent[id] = (recent[id] ?? 0) + 1;
    if (last[id] == null || e.start.isAfter(last[id]!)) last[id] = e.start;
    final dh = (e.start.hour - now.hour).abs();
    if (dh <= 2 || dh >= 22) hours[id] = (hours[id] ?? 0) + 1;
    by.putIfAbsent(id, () => {}).addAll(e.members);
  }
  final pool = [
    for (final t in lib.tracks)
      if (t.playable && !splitArtists(t.artist).any((a) => excludedArtists.contains(a.toLowerCase()))) t,
  ];
  int p(Track t) => plays[t.id] ?? 0;
  List<Track> rank(Iterable<Track> l, int Function(Track) score) => l.toList()..sort((a, b) => score(b).compareTo(score(a)));
  List<Track> shuffled(List<Track> l) {
    final out = [...l];
    if (rng == null) {
      out.shuffle();
    } else {
      for (var i = out.length - 1; i > 0; i--) {
        final j = rng.next(i + 1);
        final tmp = out[i];
        out[i] = out[j];
        out[j] = tmp;
      }
    }
    return out;
  }

  final favIds = {
    for (final pr in profiles.values)
      if (memberId == null || pr.memberId == memberId) ...[...pr.favorites, ...pr.pinned, ?pr.themeSong, ?pr.current],
  };
  List<Track> out;
  switch (kind) {
    case 'system':
      out = shuffled([
        for (final t in pool)
          if (t.favorite || favIds.contains(t.id) || p(t) >= 3) t,
      ]);
    case 'shared':
      out = rank([
        for (final t in pool)
          if ((by[t.id]?.length ?? 0) > 1) t,
      ], p);
    case 'comfort':
      final ids = {for (final pr in profiles.values) ...pr.comfort};
      out = shuffled([
        for (final t in pool)
          if (ids.contains(t.id)) t,
      ]);
    case 'timeOfDay':
      out = rank([
        for (final t in pool)
          if ((hours[t.id] ?? 0) > 0) t,
      ], (t) => hours[t.id] ?? 0);
    case 'rediscover':
      out = rank([
        for (final t in pool)
          if (p(t) >= 3 && last[t.id] != null && now.difference(last[t.id]!).inDays >= 60) t,
      ], p);
    case 'unplayed':
      out = shuffled([
        for (final t in pool)
          if (p(t) == 0 && t.playCount == 0) t,
      ]);
    case 'recentAdds':
      out = [
        for (final t in pool)
          if (now.difference(t.addedAt).inDays <= 31) t,
      ]..sort((a, b) => b.addedAt.compareTo(a.addedAt));
    case 'onRepeat':
      out = rank([
        for (final t in pool)
          if ((recent[t.id] ?? 0) > 0) t,
      ], (t) => recent[t.id] ?? 0);
    default: // daily
      final known = shuffled([
        for (final t in pool)
          if (t.favorite || favIds.contains(t.id) || p(t) > 0) t,
      ]);
      final fresh = shuffled([
        for (final t in pool)
          if (p(t) == 0) t,
      ]);
      final nFresh = (limit * discovery / 100).round().clamp(0, fresh.length);
      out = [];
      var fi = 0, ki = 0;
      while (out.length < limit && (ki < known.length || fi < nFresh)) {
        final wantFresh = fi < nFresh && (ki >= known.length || (out.length + 1) * nFresh > (fi + 1) * limit * 0.9 || (rng?.next(100) ?? 50) < discovery);
        if (wantFresh) {
          out.add(fresh[fi++]);
        } else if (ki < known.length) {
          out.add(known[ki++]);
        } else {
          break;
        }
      }
  }
  return out.take(limit).toList();
}

/// Small seeded generator so mixes can be tested and stay stable for a day.
class _Lcg {
  _Lcg(int seed) : _s = seed & 0x7fffffff;
  int _s;
  int next(int max) {
    _s = (_s * 1103515245 + 12345) & 0x7fffffff;
    return _s % max;
  }
}
