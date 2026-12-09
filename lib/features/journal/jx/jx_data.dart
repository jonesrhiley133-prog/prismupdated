// Data layer for the Journal & Dream Journal. Entries stay in the original
// `journal.entry` and `dream.entry` records; everything new is an optional
// field, so older entries read exactly as before.
import 'dart:convert';

import 'package:prism_plurality/core/database/database_providers.dart';
import 'package:prism_plurality/features/fronting_roles/roles_data.dart';
import 'package:prism_plurality/features/journal/jx/jx_library.dart';
import 'package:prism_plurality/features/journal/utils/journal_stats.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

const jxSchemaVersion = 2;

List<String> _strs(Object? v) => v is List
    ? [
        for (final x in v)
          if (x is String && x.isNotEmpty) x,
      ]
    : const [];
Map<String, dynamic> _map(Object? v) => v is Map ? v.map((k, v) => MapEntry('$k', v)) : <String, dynamic>{};
String? _str(Object? v) => v is String && v.trim().isNotEmpty ? v : null;
int? _int(Object? v) => v is int ? v : (v is num ? v.round() : null);
DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;
String _iso(DateTime d) => d.toUtc().toIso8601String();

/// Inline media is stored in the body as `![](prism-media:<encoded id>)`
/// (no authority part, so the id's case survives URI parsing).
final jxInlineMedia = RegExp(r'!\[[^\]]*\]\(prism-media:([^)\s]+)\)');
String jxMediaTag(String id) => '![](prism-media:${Uri.encodeComponent(id)})';

/// The plain text of a body: markdown, media tags and markers stripped.
String jxPlain(String body) => body
    .replaceAll(jxInlineMedia, '')
    .replaceAll(RegExp(r':::collapse[^\n]*\n|:::'), '')
    .replaceAll(RegExp(r'\{color:[^}]*\}|\{/color\}'), '')
    .replaceAll(RegExp(r'[#*_~>`|=\[\]]'), '')
    .replaceAll(RegExp(r'\n{2,}'), '\n')
    .trim();

int jxWordCount(String s) => RegExp(r"[\p{L}\p{N}']+", unicode: true).allMatches(s).length;

// ── Journal entries ──────────────────────────────────────────────────────────

class JxEntry {
  JxEntry(this.r) : f = r.fields;
  final TrackerRecord r;
  final Map<String, dynamic> f;

  String get id => r.id;
  String get title => r.title;
  String get body => r.body ?? '';
  DateTime get at => r.occurredAt ?? r.createdAt;
  DateTime get edited => r.modifiedAt;
  bool get anonymous => f['anon'] == true;

  /// Everyone credited. Older entries only had [TrackerRecord.memberId].
  List<String> get authors {
    if (anonymous) return const [];
    final a = _strs(f['authors']);
    if (a.isNotEmpty) return a;
    return r.memberId == null ? const [] : [r.memberId!];
  }

  String get type => _str(f['type']) ?? 'journal';
  String? get category => _str(f[JournalField.category]);
  String? get prompt => _str(f[JournalField.prompt]);
  int? get mood => _int(f[JournalField.mood]);
  int? get intensity => _int(f['intensity']);
  int? get energy => _int(f['energy']);
  String? get weather => _str(f['weather']);
  String? get location => _str(f['location']);
  String? get placeId => _str(f['placeId']);
  List<String> get activities => _strs(f['activities']);
  List<String> get people => _strs(f['people']);
  List<String> get fronting => _strs(f['fronting']);
  List<String> get sensations => _strs(f['sensations']);
  List<String> get wellbeing => _strs(f['wellbeing']);
  List<String> get collections => _strs(f['collections']);
  Map<String, String> get custom => _map(f['custom']).map((k, v) => MapEntry(k, '$v'));
  String? get cw => _str(f['cw']);
  String? get cover => _str(f['cover']);
  int? get color => _int(f[JournalField.color]);
  bool get favorite => f['fav'] == true;
  bool get pinned => r.isPinned;
  bool get archived => f['archived'] == true;
  bool get draft => f['draft'] == true;
  bool get isPrivate => r.isPrivate;
  bool get locked => f['locked'] == true;
  bool get noResurface => f['noResurface'] == true;
  DateTime? get deletedAt => _date(f['deletedAt']);
  bool get deleted => deletedAt != null;
  List<String> get tags => r.tags;
  List<JournalRevision> get history => journalHistory(r);

  /// Attached media (not inline) plus media placed inline in the body.
  List<String> get attached => _strs(f['media']);
  List<String> get inlineMedia => [
    for (final m in jxInlineMedia.allMatches(body)) Uri.decodeComponent(m[1]!),
  ];
  List<String> get allMedia => {
    ...?(cover == null ? null : [cover!]),
    ...attached,
    ...inlineMedia,
  }.toList();

  String get plain => jxPlain(body);
  int get words => jxWordCount('$title $plain');
  String get preview {
    final p = plain.replaceAll('\n', ' ');
    return p.length > 220 ? '${p.substring(0, 220)}…' : p;
  }

  String displayTitle(bool es) {
    if (title.trim().isNotEmpty) return title;
    final p = plain.split('\n').first.trim();
    if (p.isNotEmpty) return p.length > 60 ? '${p.substring(0, 60)}…' : p;
    return es ? 'Sin título' : 'Untitled';
  }
}

// ── Dreams ───────────────────────────────────────────────────────────────────

class JxScene {
  const JxScene({required this.id, this.title = '', this.text = '', this.place, this.media = const []});
  final String id;
  final String title;
  final String text;
  final String? place;
  final List<String> media;

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    if (text.isNotEmpty) 'text': text,
    'place': ?place,
    if (media.isNotEmpty) 'media': media,
  };

  static JxScene? fromJson(Object? v) {
    final m = _map(v);
    final id = _str(m['id']);
    if (id == null) return null;
    return JxScene(
      id: id,
      title: _str(m['title']) ?? '',
      text: _str(m['text']) ?? '',
      place: _str(m['place']),
      media: _strs(m['media']),
    );
  }

  JxScene copyWith({
    String? title,
    String? text,
    String? place,
    bool clearPlace = false,
    List<String>? media,
  }) => JxScene(
    id: id,
    title: title ?? this.title,
    text: text ?? this.text,
    place: clearPlace ? null : (place ?? this.place),
    media: media ?? this.media,
  );
}

class JxDream {
  JxDream(this.r) : f = r.fields;
  final TrackerRecord r;
  final Map<String, dynamic> f;

  String get id => r.id;
  String get title => r.title;
  String get body => r.body ?? '';
  DateTime get at => r.occurredAt ?? r.createdAt;
  DateTime? get awakeAt => _date(f['awakeAt']);
  String? get sleepId => _str(f['sleepId']);
  bool get nap => f['nap'] == true;
  String? get recall => _str(f['recall']);

  /// Classes, merged with the older `types` list.
  List<String> get classes => {..._strs(f['types']), ..._strs(f['classes'])}.toList();

  /// Headmates who appeared in the dream (older field `members`).
  List<String> get appearing => _strs(f['members']);
  List<String> get authors {
    final a = _strs(f['authors']);
    if (a.isNotEmpty) return a;
    return r.memberId == null ? const [] : [r.memberId!];
  }

  /// Emotions per phase. Older dreams only had `emotions`, read as "during".
  Map<String, List<String>> get emotionPhases {
    final m = _map(f['emo']).map((k, v) => MapEntry(k, _strs(v)));
    final legacy = _strs(f['emotions']);
    if (legacy.isNotEmpty) m['during'] = {...legacy, ...?m['during']}.toList();
    return m;
  }

  List<String> get allEmotions => {for (final l in emotionPhases.values) ...l}.toList();
  Map<String, int> get chars {
    final m = _map(f['chars']).map((k, v) => MapEntry(k, _int(v) ?? 0));
    final lucidity = _int(f['lucidity']);
    if (lucidity != null && !m.containsKey('lucidity')) m['lucidity'] = lucidity;
    return m;
  }

  Map<String, String> get sensory => _map(f['sensory']).map((k, v) => MapEntry(k, '$v'));
  List<JxScene> get scenes => [
    for (final s in (f['scenes'] is List ? f['scenes'] as List : const [])) ?JxScene.fromJson(s),
  ];
  bool get orderUncertain => f['orderU'] == true;
  List<String> get themes => _strs(f['themes']);

  /// Free-text symbols from older dreams.
  List<String> get symbolWords => _strs(f['symbols']);
  List<String> get symbolRefs => _strs(f['symRefs']);
  List<String> get personRefs => _strs(f['personRefs']);
  List<String> get placeRefs => _strs(f['placeRefs']);
  List<String> get recurringRefs => _strs(f['recurRefs']);
  List<String> get connections => _strs(f['connections']);
  List<String> get collections => _strs(f['collections']);
  int? get rating => _int(f['rating']);
  String? get interpretation => _str(f['interpretation']);
  String? get legacyReflection => _str(f['reflection']);
  List<String> get media => _strs(f['media']);
  String? get cover => _str(f['cover']) ?? media.firstOrNull;
  String? get cw => _str(f['cw']);
  bool get favorite => f['fav'] == true || r.isPinned;
  bool get archived => f['archived'] == true;
  bool get draft => f['draft'] == true;
  bool get isPrivate => r.isPrivate;
  DateTime? get deletedAt => _date(f['deletedAt']);
  bool get deleted => deletedAt != null;
  bool get isNightmare => classes.contains('nightmare');
  bool get isLucid => classes.contains('lucid') || (chars['lucidity'] ?? 0) >= 3;
  bool get isRecurring => classes.contains('recurring') || recurringRefs.isNotEmpty;
  List<String> get tags => r.tags;
  String get plain => jxPlain([body, for (final s in scenes) '${s.title}\n${s.text}'].join('\n'));
  int get words => jxWordCount('$title $plain');

  String displayTitle(bool es) {
    if (title.trim().isNotEmpty) return title;
    final p = plain.split('\n').where((l) => l.trim().isNotEmpty).firstOrNull?.trim() ?? '';
    if (p.isNotEmpty) return p.length > 60 ? '${p.substring(0, 60)}…' : p;
    return es ? 'Sueño sin título' : 'Untitled dream';
  }
}

// ── Library records ──────────────────────────────────────────────────────────

/// A simple named record (collection, symbol, person, place, …).
class JxItem {
  JxItem(this.r) : f = r.fields;
  final TrackerRecord r;
  final Map<String, dynamic> f;
  String get id => r.id;
  String get name => r.title;
  String get notes => r.body ?? '';
  String? get parent => r.parentId;
  String? get emoji => _str(f['emoji']);
  int? get color => _int(f['color']);
  String? get cover => _str(f['cover']);
  String? get category => _str(f['cat']);
  String? get memberId => _str(f['memberId']) ?? r.memberId;
  bool get isPrivate => r.isPrivate;
  bool get favorite => f['fav'] == true;
  bool get archived => f['archived'] == true;
  int get order => r.sortOrder;
  List<String> get links => _strs(f['links']);
  List<String> get aliases => _strs(f['aliases']);
  String? str(String k) => _str(f[k]);
}

class JxReflection {
  JxReflection(this.r) : f = r.fields;
  final TrackerRecord r;
  final Map<String, dynamic> f;
  String get id => r.id;
  String get kind => _str(f['rk']) ?? 'daily';
  String get title => r.title;
  String get body => r.body ?? '';
  DateTime get at => r.occurredAt ?? r.createdAt;
  String? get author => r.memberId;
  List<String> get links => _strs(f['links']);
  bool get favorite => f['fav'] == true;
  bool get isPrivate => r.isPrivate;
  bool get noResurface => f['noResurface'] == true;
  DateTime? get periodStart => _date(f['from']);
  DateTime? get periodEnd => _date(f['to']);
}

// ── Settings ─────────────────────────────────────────────────────────────────

class JxBanner {
  JxBanner(Map<String, dynamic> m) : f = m;
  final Map<String, dynamic> f;
  static final empty = JxBanner(const {});
  bool get visible => f['hidden'] != true;
  String? get title => _str(f['title']);
  String? get subtitle => _str(f['subtitle']);
  String? get image => _str(f['image']);
  String? get preset => _str(f['preset']);
  List<int> get colors => f['colors'] is List ? [for (final c in f['colors'] as List) ?_int(c)] : const [];
  bool get gradient => f['gradient'] != false;
  String get align => _str(f['align']) ?? 'start';
  int? get textColor => _int(f['textColor']);
  String? get font => _str(f['font']);
  List<String> get stickers => _strs(f['stickers']);
  double get height => (f['height'] is num ? (f['height'] as num).toDouble() : 150).clamp(90, 260).toDouble();
  double get imageY => (f['imageY'] is num ? (f['imageY'] as num).toDouble() : 0).clamp(-1, 1).toDouble();
  double get imageOpacity =>
      (f['imageOpacity'] is num ? (f['imageOpacity'] as num).toDouble() : 1).clamp(0.1, 1).toDouble();
  double get overlay =>
      (f['overlay'] is num ? (f['overlay'] as num).toDouble() : 0.25).clamp(0, 0.8).toDouble();
  bool get border => f['border'] == true;
  double get radius => (f['radius'] is num ? (f['radius'] as num).toDouble() : 20).clamp(0, 40).toDouble();
  bool get showStickers => f['noStickers'] != true;
}

class JxSettings {
  JxSettings(this.record, {this.memberId}) : f = record?.fields ?? const {};
  final TrackerRecord? record;
  final Map<String, dynamic> f;

  /// The headmate whose overrides apply (normally the current fronter).
  final String? memberId;

  Map<String, dynamic> get _member => memberId == null ? const {} : _map(_map(f['per'])[memberId]);
  Object? _get(String k) => _member.containsKey(k) ? _member[k] : f[k];
  bool hasOverride(String k) => _member.containsKey(k);

  // Banners.
  JxBanner banner(String tab) => JxBanner(_map(_get('banner.$tab')));

  // Layout.
  JxLayout get layout => JxLayout.named(_str(_get('layout')));
  JxSort get sort => JxSort.named(_str(_get('sort')));
  JxLayout get dreamLayout => JxLayout.named(_str(_get('dreamLayout')));
  bool get statsCollapsed => _get('statsOpen') != true;
  bool get dreamStatsCollapsed => _get('dreamStatsOpen') != true;
  bool get compactActions => _get('compactActions') == true;
  List<String> actionOrder(String tab) => _strs(_get('actions.$tab'));
  Set<String> hiddenActions(String tab) => _strs(_get('hideActions.$tab')).toSet();
  bool get showQuickWrite => _get('noQuickWrite') != true;
  bool get showOnThisDay => _get('noOnThisDay') != true;
  bool get showPills => _get('noPills') != true;
  bool get lowLight => _get('lowLight') == true;
  bool get autoLowLight => _get('autoLowLight') == true;

  // Writing.
  List<String> get placeholders {
    final p = _strs(_get('placeholders'));
    return p.isEmpty ? jxPlaceholders : p;
  }

  String get defaultType => _str(_get('defaultType')) ?? 'journal';
  String get authorMode => _str(_get('authorMode')) ?? 'fronter';
  bool get defaultPrivate => _get('defaultPrivate') == true;
  bool get autosave => _get('noAutosave') != true;
  Set<String> get hiddenMeta => _strs(_get('hideMeta')).toSet();
  Set<String> get hiddenDreamSections => _strs(_get('hideDream')).toSet();
  bool get wordCount => _get('noWordCount') != true;
  double get editorScale =>
      (_get('editorScale') is num ? (_get('editorScale') as num).toDouble() : 1).clamp(0.8, 1.6).toDouble();
  String? get editorFont => _str(_get('editorFont'));
  int get versionsKept => (_int(_get('versions')) ?? journalHistoryLimit).clamp(1, 100);

  // Dreams.
  int get charMax => (_int(_get('charMax')) ?? 5).clamp(3, 10);
  Map<String, String> get charLabels => _map(_get('charLabels')).map((k, v) => MapEntry(k, '$v'));
  Set<String> get hiddenChars => _strs(_get('hideChars')).toSet();
  Set<String> get hiddenClasses => _strs(_get('hideClasses')).toSet();
  bool get suggestConnections => _get('noSuggest') != true;
  bool get nightmareCw => _get('nightmareCw') != false;

  // Prompts.
  Set<String> get hiddenPromptCats => _strs(_get('hidePromptCats')).toSet();
  Set<String> get favoritePrompts => _strs(_get('favPrompts')).toSet();
  List<String> get recentPrompts => _strs(_get('recentPrompts'));
  Set<String> get hiddenPrompts => _strs(_get('hidePrompts')).toSet();
  int? get promptDepth => _int(_get('promptDepth'));
  bool get dailyPrompt => _get('noDailyPrompt') != true;

  // Privacy and resurfacing.
  bool get hidePreviews => _get('hidePreviews') == true;
  bool get lock => f['lock'] == true;
  bool get resurfacing => _get('noResurface') != true;
  bool get blurPrivate => _get('blurPrivate') != false;
  int get trashDays => (_int(f['trashDays']) ?? 30).clamp(1, 365);

  // Custom field definitions.
  List<String> get customFields => _strs(f['customFields']);
}

// ── Filters ──────────────────────────────────────────────────────────────────

class JxFilter {
  const JxFilter({
    this.query = '',
    this.members = const {},
    this.types = const {},
    this.tags = const {},
    this.collections = const {},
    this.moods = const {},
    this.from,
    this.to,
    this.favorites = false,
    this.media = false,
    this.privateOnly = false,
    this.pinned = false,
  });

  final String query;
  final Set<String> members;
  final Set<String> types;
  final Set<String> tags;
  final Set<String> collections;
  final Set<int> moods;
  final DateTime? from;
  final DateTime? to;
  final bool favorites;
  final bool media;
  final bool privateOnly;
  final bool pinned;

  bool get isEmpty =>
      query.trim().isEmpty &&
      members.isEmpty &&
      types.isEmpty &&
      tags.isEmpty &&
      collections.isEmpty &&
      moods.isEmpty &&
      from == null &&
      to == null &&
      !favorites &&
      !media &&
      !privateOnly &&
      !pinned;

  int get activeCount => [
    members.isNotEmpty,
    types.isNotEmpty,
    tags.isNotEmpty,
    collections.isNotEmpty,
    moods.isNotEmpty,
    from != null || to != null,
    favorites,
    media,
    privateOnly,
    pinned,
  ].where((b) => b).length;

  JxFilter copyWith({
    String? query,
    Set<String>? members,
    Set<String>? types,
    Set<String>? tags,
    Set<String>? collections,
    Set<int>? moods,
    DateTime? from,
    DateTime? to,
    bool clearDates = false,
    bool? favorites,
    bool? media,
    bool? privateOnly,
    bool? pinned,
  }) => JxFilter(
    query: query ?? this.query,
    members: members ?? this.members,
    types: types ?? this.types,
    tags: tags ?? this.tags,
    collections: collections ?? this.collections,
    moods: moods ?? this.moods,
    from: clearDates ? null : (from ?? this.from),
    to: clearDates ? null : (to ?? this.to),
    favorites: favorites ?? this.favorites,
    media: media ?? this.media,
    privateOnly: privateOnly ?? this.privateOnly,
    pinned: pinned ?? this.pinned,
  );

  Map<String, Object?> toJson() => {
    if (query.trim().isNotEmpty) 'q': query.trim(),
    if (members.isNotEmpty) 'members': members.toList(),
    if (types.isNotEmpty) 'types': types.toList(),
    if (tags.isNotEmpty) 'tags': tags.toList(),
    if (collections.isNotEmpty) 'cols': collections.toList(),
    if (moods.isNotEmpty) 'moods': moods.toList(),
    if (from != null) 'from': _iso(from!),
    if (to != null) 'to': _iso(to!),
    if (favorites) 'fav': true,
    if (media) 'media': true,
    if (privateOnly) 'private': true,
    if (pinned) 'pinned': true,
  };

  static JxFilter fromJson(Map<String, dynamic> m) => JxFilter(
    query: _str(m['q']) ?? '',
    members: _strs(m['members']).toSet(),
    types: _strs(m['types']).toSet(),
    tags: _strs(m['tags']).toSet(),
    collections: _strs(m['cols']).toSet(),
    moods: {
      if (m['moods'] is List)
        for (final x in m['moods'] as List) ?_int(x),
    },
    from: _date(m['from']),
    to: _date(m['to']),
    favorites: m['fav'] == true,
    media: m['media'] == true,
    privateOnly: m['private'] == true,
    pinned: m['pinned'] == true,
  );

  /// Whether [e] passes. `__anon` in [members] matches anonymous entries.
  bool matches(JxEntry e, {Map<String, String> names = const {}}) {
    if (members.isNotEmpty) {
      final a = e.authors;
      final hit = a.any(members.contains) || (members.contains('__anon') && a.isEmpty);
      if (!hit) return false;
    }
    if (types.isNotEmpty && !types.contains(e.type)) return false;
    if (tags.isNotEmpty && !e.tags.any(tags.contains)) return false;
    if (collections.isNotEmpty && !e.collections.any(collections.contains)) return false;
    if (moods.isNotEmpty && (e.mood == null || !moods.contains(e.mood))) return false;
    final day = DateTime(e.at.year, e.at.month, e.at.day);
    if (from != null && day.isBefore(DateTime(from!.year, from!.month, from!.day))) return false;
    if (to != null && day.isAfter(DateTime(to!.year, to!.month, to!.day))) return false;
    if (favorites && !e.favorite) return false;
    if (pinned && !e.pinned) return false;
    if (media && e.allMedia.isEmpty) return false;
    if (privateOnly && !e.isPrivate) return false;
    return jxQueryMatches(e, query, names: names);
  }
}

/// Search over title, text, tags, type, people, places and authors. Words
/// are matched independently; `"quoted phrases"` must appear as written and
/// `-word` excludes.
bool jxQueryMatches(JxEntry e, String query, {Map<String, String> names = const {}}) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return true;
  final hay = [
    e.title,
    e.plain,
    e.tags.join(' '),
    e.type,
    e.people.join(' '),
    e.location ?? '',
    e.activities.join(' '),
    e.custom.values.join(' '),
    for (final a in e.authors) names[a] ?? '',
  ].join('\n').toLowerCase();
  for (final t in jxQueryTerms(q)) {
    if (t.startsWith('-') && t.length > 1) {
      if (hay.contains(t.substring(1))) return false;
    } else if (!hay.contains(t)) {
      return false;
    }
  }
  return true;
}

List<String> jxQueryTerms(String q) {
  final out = <String>[];
  for (final m in RegExp(r'"([^"]+)"|(\S+)').allMatches(q)) {
    final t = m[1] ?? m[2]!;
    if (t.isNotEmpty) out.add(t);
  }
  return out;
}

List<JxEntry> jxSort(List<JxEntry> list, JxSort sort, {Map<String, String> names = const {}}) {
  final out = [...list];
  int newest(JxEntry a, JxEntry b) => b.at.compareTo(a.at);
  switch (sort) {
    case JxSort.newest:
      out.sort(newest);
    case JxSort.oldest:
      out.sort((a, b) => a.at.compareTo(b.at));
    case JxSort.edited:
      out.sort((a, b) => b.edited.compareTo(a.edited));
    case JxSort.alpha:
      out.sort((a, b) => a.displayTitle(false).toLowerCase().compareTo(b.displayTitle(false).toLowerCase()));
    case JxSort.longest:
      out.sort((a, b) => b.words.compareTo(a.words));
    case JxSort.shortest:
      out.sort((a, b) => a.words.compareTo(b.words));
    case JxSort.author:
      String n(JxEntry e) =>
          e.authors.isEmpty ? '￿' : (names[e.authors.first] ?? e.authors.first).toLowerCase();
      out.sort((a, b) {
        final c = n(a).compareTo(n(b));
        return c != 0 ? c : newest(a, b);
      });
    case JxSort.custom:
      out.sort((a, b) {
        final c = a.r.sortOrder.compareTo(b.r.sortOrder);
        return c != 0 ? c : newest(a, b);
      });
  }
  // Pinned entries stay on top for date sorts.
  if (sort == JxSort.newest || sort == JxSort.oldest) {
    final pinned = out.where((e) => e.pinned).toList();
    out.removeWhere((e) => e.pinned);
    out.insertAll(0, pinned);
  }
  return out;
}

/// Groups entries by month, keeping order.
List<(DateTime, List<JxEntry>)> jxByMonth(List<JxEntry> list) {
  final out = <(DateTime, List<JxEntry>)>[];
  for (final e in list) {
    final m = DateTime(e.at.year, e.at.month);
    if (out.isNotEmpty && out.last.$1 == m) {
      out.last.$2.add(e);
    } else {
      out.add((m, [e]));
    }
  }
  return out;
}

/// Entries written on this calendar day in earlier years.
List<JxEntry> jxOnThisDay(List<JxEntry> list, DateTime now) => [
  for (final e in list)
    if (e.at.month == now.month &&
        e.at.day == now.day &&
        e.at.year < now.year &&
        !e.noResurface &&
        !e.isPrivate)
      e,
];

/// The day's prompt, stable for the date and skipping hidden categories.
JxPrompt? jxDailyPrompt(List<JxPrompt> all, DateTime day, JxSettings s) {
  final pool = [
    for (final p in all)
      if (!s.hiddenPromptCats.contains(p.category) && !s.hiddenPrompts.contains(p.id)) p,
  ];
  if (pool.isEmpty) return null;
  final seed = day.year * 372 + day.month * 31 + day.day;
  return pool[seed % pool.length];
}

// ── Providers ────────────────────────────────────────────────────────────────

List<TrackerRecord> _kind(Ref ref, String kind) => ref.watch(trackerKindProvider(kind)).value ?? const [];

final jxSettingsRecordProvider = Provider<TrackerRecord?>((ref) => _kind(ref, JxKind.settings).firstOrNull);

/// Settings with the current fronter's overrides applied.
final jxSettingsProvider = Provider<JxSettings>((ref) {
  String? member;
  try {
    member = ref.watch(primaryFronterIdProvider);
  } catch (_) {}
  return JxSettings(ref.watch(jxSettingsRecordProvider), memberId: member);
});

/// Every journal entry, including drafts, archived and deleted ones.
final jxAllEntriesProvider = Provider<List<JxEntry>>(
  (ref) => [for (final r in _kind(ref, JxKind.entry)) JxEntry(r)],
);

/// Published entries: not drafts, archived or deleted.
final jxEntriesProvider = Provider<List<JxEntry>>(
  (ref) => [
    for (final e in ref.watch(jxAllEntriesProvider))
      if (!e.deleted && !e.draft && !e.archived) e,
  ],
);

final jxDraftsProvider = Provider<List<JxEntry>>(
  (ref) => [
    for (final e in ref.watch(jxAllEntriesProvider))
      if (e.draft && !e.deleted) e,
  ]..sort((a, b) => b.edited.compareTo(a.edited)),
);

final jxArchivedProvider = Provider<List<JxEntry>>(
  (ref) => [
    for (final e in ref.watch(jxAllEntriesProvider))
      if (e.archived && !e.deleted) e,
  ],
);

final jxDeletedProvider = Provider<List<JxEntry>>(
  (ref) => [
    for (final e in ref.watch(jxAllEntriesProvider))
      if (e.deleted) e,
  ]..sort((a, b) => b.deletedAt!.compareTo(a.deletedAt!)),
);

final jxAllDreamsProvider = Provider<List<JxDream>>(
  (ref) => [for (final r in _kind(ref, JxKind.dream)) JxDream(r)],
);

final jxDreamsProvider = Provider<List<JxDream>>(
  (ref) => [
    for (final d in ref.watch(jxAllDreamsProvider))
      if (!d.deleted && !d.draft && !d.archived) d,
  ],
);

final jxDreamDraftsProvider = Provider<List<JxDream>>(
  (ref) => [
    for (final d in ref.watch(jxAllDreamsProvider))
      if (d.draft && !d.deleted) d,
  ],
);

final jxDeletedDreamsProvider = Provider<List<JxDream>>(
  (ref) => [
    for (final d in ref.watch(jxAllDreamsProvider))
      if (d.deleted) d,
  ],
);

/// Library records of one kind, by sort order then name.
final jxItemsProvider = Provider.family<List<JxItem>, String>((ref, kind) {
  final list = [for (final r in _kind(ref, kind)) JxItem(r)];
  list.sort((a, b) {
    final c = a.order.compareTo(b.order);
    return c != 0 ? c : a.name.toLowerCase().compareTo(b.name.toLowerCase());
  });
  return list;
});

final jxReflectionsProvider = Provider<List<JxReflection>>(
  (ref) => [for (final r in _kind(ref, JxKind.reflection)) JxReflection(r)],
);

/// Built-in templates plus the user's own, in the user's order.
final jxTemplatesProvider = Provider<List<JxTemplate>>((ref) {
  final custom = ref.watch(jxItemsProvider(JxKind.template));
  final hidden = <String>{};
  final overrides = <String, JxItem>{};
  final out = <JxTemplate>[];
  for (final c in custom) {
    final base = c.str('base');
    if (base != null) {
      if (c.archived) {
        hidden.add(base);
      } else {
        overrides[base] = c;
      }
      continue;
    }
    if (c.archived) continue;
    out.add(
      JxTemplate(c.id, c.category ?? 'custom', c.name, c.emoji ?? '⭐', c.str('type') ?? 'journal', c.notes),
    );
  }
  for (final t in jxBuiltinTemplates) {
    if (hidden.contains(t.id)) continue;
    final o = overrides[t.id];
    out.add(
      o == null
          ? t
          : JxTemplate(
              t.id,
              o.category ?? t.category,
              o.name.isEmpty ? t.name : o.name,
              o.emoji ?? t.emoji,
              o.str('type') ?? t.type,
              o.notes.isEmpty ? t.body : o.notes,
            ),
    );
  }
  return out;
});

/// Built-in entry types plus custom ones.
final jxTypesProvider = Provider<List<JxOption>>((ref) {
  final custom = ref.watch(jxItemsProvider(JxKind.type));
  return [
    ...jxEntryTypes,
    for (final c in custom)
      if (!c.archived) JxOption(c.id, c.name, c.name, c.emoji ?? '🔖'),
  ];
});

final jxDreamClassesProvider = Provider<List<JxOption>>((ref) {
  final custom = ref.watch(jxItemsProvider(JxKind.dreamClass));
  return [
    ...jxDreamClasses,
    for (final c in custom)
      if (!c.archived) JxOption(c.id, c.name, c.name, c.emoji ?? '✳️'),
  ];
});

final jxPromptsProvider = Provider<List<JxPrompt>>((ref) {
  final custom = ref.watch(jxItemsProvider(JxKind.prompt));
  return [
    for (final c in custom)
      if (!c.archived)
        JxPrompt(c.id, c.category ?? 'custom', c.name, depth: int.tryParse(c.str('depth') ?? '') ?? 1),
    ...jxBuiltinPrompts,
  ];
});

// ── Actions ──────────────────────────────────────────────────────────────────

final jxActionsProvider = Provider<JxActions>(JxActions.new);

class JxActions {
  JxActions(this.ref);
  final Ref ref;

  TrackerNotifier get _t => ref.read(trackerNotifierProvider.notifier);
  List<TrackerRecord> _rows(String kind) => ref.read(trackerKindProvider(kind)).value ?? const [];

  Future<void> saveSettings(Map<String, Object?> changes, {String? memberId}) async {
    final rows = _rows(JxKind.settings);
    final current = rows.firstOrNull;
    if (memberId != null) {
      final per = _map(current?.fields['per']);
      final mine = _map(per[memberId]);
      changes.forEach((k, v) => v == null ? mine.remove(k) : mine[k] = v);
      if (mine.isEmpty) {
        per.remove(memberId);
      } else {
        per[memberId] = mine;
      }
      changes = {'per': per.isEmpty ? null : per};
    }
    if (current == null) {
      await _t.create(
        kind: JxKind.settings,
        fields: {
          for (final e in changes.entries)
            if (e.value != null) e.key: e.value,
        },
      );
    } else {
      await _t.save(current.withFields(changes));
    }
  }

  /// Creates a journal entry and returns it.
  Future<TrackerRecord> createEntry({
    String title = '',
    String body = '',
    DateTime? at,
    List<String> authors = const [],
    bool anonymous = false,
    List<String> tags = const [],
    bool isPrivate = false,
    Map<String, Object?> fields = const {},
  }) {
    final main = anonymous ? null : authors.firstOrNull;
    return _t.create(
      kind: JxKind.entry,
      title: title,
      body: body,
      occurredAt: at ?? DateTime.now(),
      memberId: main,
      tags: tags,
      isPrivate: isPrivate,
      fields: {
        'v': jxSchemaVersion,
        if (authors.length > 1 && !anonymous) 'authors': authors,
        if (anonymous) 'anon': true,
        for (final e in fields.entries)
          if (e.value != null) e.key: e.value,
      },
    );
  }

  /// Saves an edited entry, keeping the previous text as a version.
  Future<void> saveEntry(TrackerRecord original, TrackerRecord edited, {int? keep}) async {
    var next = withRevision(original, edited, DateTime.now());
    if (keep != null) {
      final h = next.fields[JournalField.history];
      if (h is List && h.length > keep) {
        next = next.withFields({JournalField.history: h.sublist(h.length - keep)});
      }
    }
    await _t.save(next);
  }

  Future<void> setFlags(TrackerRecord r, Map<String, Object?> f) => _t.save(r.withFields(f));
  Future<void> favorite(TrackerRecord r, bool v) => setFlags(r, {'fav': v ? true : null});
  Future<void> archive(TrackerRecord r, bool v) => setFlags(r, {'archived': v ? true : null});
  Future<void> pin(TrackerRecord r, bool v) => _t.save(r.copyWith(isPinned: v));
  Future<void> setPrivate(TrackerRecord r, bool v) => _t.save(r.copyWith(isPrivate: v));

  /// Moves to Recently Deleted.
  Future<void> trash(TrackerRecord r) => setFlags(r, {'deletedAt': _iso(DateTime.now())});
  Future<void> restore(TrackerRecord r) => setFlags(r, {'deletedAt': null});
  Future<void> purge(String id) => _t.delete(id);

  /// Permanently removes trashed entries older than the retention window.
  Future<int> purgeExpired({DateTime? now}) async {
    final t = now ?? DateTime.now();
    final days = ref.read(jxSettingsProvider).trashDays;
    var n = 0;
    for (final kind in [JxKind.entry, JxKind.dream]) {
      for (final r in _rows(kind)) {
        final d = _date(r.fields['deletedAt']);
        if (d != null && t.difference(d).inDays >= days) {
          await _t.delete(r.id);
          n++;
        }
      }
    }
    return n;
  }

  Future<TrackerRecord> duplicate(TrackerRecord r) => _t.create(
    kind: r.kind,
    title: r.title.isEmpty ? r.title : '${r.title} (copy)',
    body: r.body,
    occurredAt: DateTime.now(),
    memberId: r.memberId,
    tags: r.tags,
    isPrivate: r.isPrivate,
    fields: {
      ...r.fields
        ..remove(JournalField.history)
        ..remove('deletedAt')
        ..remove('recordedBy'),
    },
  );

  /// Puts back an earlier version; the current text becomes a version too.
  Future<void> restoreVersion(TrackerRecord r, JournalRevision v) =>
      saveEntry(r, r.copyWith(title: v.title, body: v.body));

  Future<void> bulk(Iterable<TrackerRecord> list, Future<void> Function(TrackerRecord) op) async {
    for (final r in list) {
      await op(r);
    }
  }

  /// Adds or removes [entry] from a collection. Entries can sit in many
  /// collections; nothing is copied.
  Future<void> toggleCollection(TrackerRecord entry, String collectionId) {
    final cur = entry.strings('collections');
    final next = cur.contains(collectionId) ? (cur.toList()..remove(collectionId)) : [...cur, collectionId];
    return setFlags(entry, {'collections': next.isEmpty ? null : next});
  }

  // Library records.
  Future<TrackerRecord> createItem(
    String kind,
    String name, {
    String? notes,
    String? parentId,
    Map<String, Object?> fields = const {},
    bool isPrivate = false,
    String? memberId,
    int sortOrder = 0,
  }) => _t.create(
    kind: kind,
    title: name,
    body: notes,
    parentId: parentId,
    isPrivate: isPrivate,
    memberId: memberId,
    sortOrder: sortOrder,
    fields: {
      for (final e in fields.entries)
        if (e.value != null) e.key: e.value,
    },
  );

  Future<void> save(TrackerRecord r) => _t.save(r);

  /// Deletes a library record and removes references to it.
  Future<void> deleteItem(String kind, String id) async {
    final refKey = switch (kind) {
      JxKind.collection => 'collections',
      JxKind.dreamCollection => 'collections',
      JxKind.dreamSymbol => 'symRefs',
      JxKind.dreamPerson => 'personRefs',
      JxKind.dreamPlace => 'placeRefs',
      JxKind.dreamRecurring => 'recurRefs',
      _ => null,
    };
    if (refKey != null) {
      final target = kind == JxKind.collection ? JxKind.entry : JxKind.dream;
      for (final r in _rows(target)) {
        final cur = r.strings(refKey);
        if (cur.contains(id)) {
          final next = cur.toList()..remove(id);
          await _t.save(r.withFields({refKey: next.isEmpty ? null : next}));
        }
      }
    }
    // Child folders move up rather than vanish.
    for (final r in _rows(kind)) {
      if (r.parentId == id) await _t.save(r.copyWith(parentId: null));
    }
    await _t.delete(id, children: false);
  }

  Future<void> reorder(List<TrackerRecord> ordered) async {
    for (var i = 0; i < ordered.length; i++) {
      if (ordered[i].sortOrder != i) await _t.save(ordered[i].copyWith(sortOrder: i));
    }
  }

  Future<TrackerRecord> addReflection({
    required String kind,
    required String body,
    String title = '',
    List<String> links = const [],
    String? author,
    bool isPrivate = false,
    DateTime? from,
    DateTime? to,
  }) => _t.create(
    kind: JxKind.reflection,
    title: title,
    body: body,
    occurredAt: DateTime.now(),
    memberId: author,
    isPrivate: isPrivate,
    fields: {
      'rk': kind,
      if (links.isNotEmpty) 'links': links,
      if (from != null) 'from': _iso(from),
      if (to != null) 'to': _iso(to),
    },
  );

  /// Remembers a prompt as recently used (newest first, 20 kept).
  Future<void> usePrompt(String id) async {
    final s = ref.read(jxSettingsProvider);
    final recent = [id, ...s.recentPrompts.where((x) => x != id)].take(20).toList();
    await saveSettings({'recentPrompts': recent});
  }

  Future<void> toggleFavoritePrompt(String id) async {
    final fav = ref.read(jxSettingsProvider).favoritePrompts.toSet();
    fav.contains(id) ? fav.remove(id) : fav.add(id);
    await saveSettings({'favPrompts': fav.toList()});
  }

  // Dreams.
  Future<TrackerRecord> createDream({
    String title = '',
    String body = '',
    DateTime? at,
    List<String> authors = const [],
    bool isPrivate = false,
    Map<String, Object?> fields = const {},
  }) => _t.create(
    kind: JxKind.dream,
    title: title,
    body: body,
    occurredAt: at ?? DateTime.now(),
    memberId: authors.firstOrNull,
    isPrivate: isPrivate,
    fields: {
      'v': jxSchemaVersion,
      if (authors.length > 1) 'authors': authors,
      for (final e in fields.entries)
        if (e.value != null) e.key: e.value,
    },
  );

  /// Links two dreams both ways. Only called after the user approves.
  Future<void> connectDreams(JxDream a, JxDream b) async {
    if (!a.connections.contains(b.id)) {
      await _t.save(
        a.r.withFields({
          'connections': [...a.connections, b.id],
        }),
      );
    }
    if (!b.connections.contains(a.id)) {
      await _t.save(
        b.r.withFields({
          'connections': [...b.connections, a.id],
        }),
      );
    }
  }

  Future<void> disconnectDreams(JxDream a, JxDream b) async {
    List<String>? without(List<String> l, String id) {
      final n = l.where((x) => x != id).toList();
      return n.isEmpty ? null : n;
    }

    await _t.save(a.r.withFields({'connections': without(a.connections, b.id)}));
    await _t.save(b.r.withFields({'connections': without(b.connections, a.id)}));
  }

  /// Imports records from a native export. Records whose id already exists
  /// are skipped, so importing twice adds nothing.
  Future<int> importNative(String text) async {
    final data = jsonDecode(text);
    if (data is! Map || data['format'] != jxNativeFormat) {
      throw const FormatException('Not a Prism journal export');
    }
    final existing = {
      for (final k in _importable)
        for (final r in _rows(k)) r.id,
    };
    var n = 0;
    final repo = ref.read(trackerRecordRepositoryProvider);
    for (final raw in (data['records'] as List? ?? const [])) {
      if (raw is! Map) continue;
      final r = TrackerRecord.fromJson(raw.map((k, v) => MapEntry('$k', v)));
      if (existing.contains(r.id) || !_importable.contains(r.kind)) continue;
      await repo.create(r);
      n++;
    }
    return n;
  }

  /// Imports a plain text or markdown file as one entry. A leading `# `
  /// line becomes the title.
  Future<TrackerRecord> importText(String text, {String? fallbackTitle}) {
    var title = fallbackTitle ?? '';
    var body = text.trim();
    final first = body.split('\n').first;
    if (first.startsWith('# ')) {
      title = first.substring(2).trim();
      body = body.substring(first.length).trim();
    }
    return createEntry(title: title, body: body, authors: [?currentFronterIdFromRef(ref)]);
  }
}

const jxNativeFormat = 'prism.journal.v1';
final _importable = {JxKind.entry, JxKind.dream, JxKind.reflection, JxKind.category, ...JxKind.permanent}
  ..remove(JxKind.settings);

String? currentFronterIdFromRef(Ref ref) {
  try {
    return ref.read(primaryFronterIdProvider);
  } catch (_) {
    return null;
  }
}

// ── Export ───────────────────────────────────────────────────────────────────

/// Builds the export text. [format] is one of txt, md, json, html, native.
String jxExport(
  List<JxEntry> entries,
  String format, {
  List<JxDream> dreams = const [],
  List<TrackerRecord> extra = const [],
  Map<String, String> names = const {},
  bool es = false,
}) {
  String who(List<String> a) => a.map((id) => names[id] ?? '?').join(', ');
  String date(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')} '
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  String strip(String b) => b.replaceAll(jxInlineMedia, es ? '[imagen]' : '[media]');
  switch (format) {
    case 'native':
      return const JsonEncoder.withIndent(' ').convert({
        'format': jxNativeFormat,
        'exportedAt': _iso(DateTime.now()),
        'records': [
          for (final e in entries) e.r.toJson(),
          for (final d in dreams) d.r.toJson(),
          for (final r in extra) r.toJson(),
        ],
      });
    case 'json':
      return const JsonEncoder.withIndent('  ').convert({
        'entries': [
          for (final e in entries)
            {
              'title': e.title,
              'date': e.at.toIso8601String(),
              'authors': [for (final a in e.authors) names[a] ?? a],
              'type': e.type,
              if (e.mood != null) 'mood': e.mood,
              'tags': e.tags,
              'text': strip(e.body),
            },
        ],
        if (dreams.isNotEmpty)
          'dreams': [
            for (final d in dreams)
              {
                'title': d.title,
                'date': d.at.toIso8601String(),
                'classes': d.classes,
                'scenes': [
                  for (final s in d.scenes) {'title': s.title, 'text': s.text},
                ],
                'text': strip(d.body),
              },
          ],
      });
    case 'md':
      final b = StringBuffer();
      for (final e in entries) {
        b.writeln('# ${e.displayTitle(es)}');
        b.writeln();
        b.writeln('*${date(e.at)}${e.authors.isEmpty ? '' : ' · ${who(e.authors)}'}*');
        if (e.tags.isNotEmpty) b.writeln('\n${e.tags.map((t) => '#$t').join(' ')}');
        b.writeln();
        b.writeln(strip(e.body));
        b.writeln('\n---\n');
      }
      for (final d in dreams) {
        b.writeln('# 🌙 ${d.displayTitle(es)}');
        b.writeln('\n*${date(d.at)}*\n');
        if (d.body.isNotEmpty) b.writeln('${strip(d.body)}\n');
        for (final s in d.scenes) {
          b.writeln('## ${s.title}\n\n${s.text}\n');
        }
        b.writeln('---\n');
      }
      return b.toString();
    case 'html':
      String h(String s) => const HtmlEscape().convert(s);
      final b = StringBuffer(
        '<!doctype html><html><head><meta charset="utf-8"><title>Journal</title>'
        '<style>body{font-family:sans-serif;max-width:720px;margin:2em auto;padding:0 1em;line-height:1.5}'
        'article{border-bottom:1px solid #ccc;padding:1em 0}small{opacity:.7}</style></head><body>',
      );
      for (final e in entries) {
        b.write('<article><h2>${h(e.displayTitle(es))}</h2><small>${h(date(e.at))}');
        if (e.authors.isNotEmpty) b.write(' · ${h(who(e.authors))}');
        b.write('</small>');
        for (final p in strip(e.body).split(RegExp(r'\n\s*\n'))) {
          b.write('<p>${h(p).replaceAll('\n', '<br>')}</p>');
        }
        b.write('</article>');
      }
      for (final d in dreams) {
        b.write('<article><h2>🌙 ${h(d.displayTitle(es))}</h2><small>${h(date(d.at))}</small>');
        if (d.body.isNotEmpty) b.write('<p>${h(strip(d.body)).replaceAll('\n', '<br>')}</p>');
        for (final s in d.scenes) {
          b.write('<h3>${h(s.title)}</h3><p>${h(s.text).replaceAll('\n', '<br>')}</p>');
        }
        b.write('</article>');
      }
      b.write('</body></html>');
      return b.toString();
    default:
      final b = StringBuffer();
      for (final e in entries) {
        b.writeln(e.displayTitle(es));
        b.writeln('${date(e.at)}${e.authors.isEmpty ? '' : ' · ${who(e.authors)}'}');
        b.writeln();
        b.writeln(jxPlain(e.body.replaceAll(jxInlineMedia, es ? '(imagen)' : '(media)')));
        b.writeln('\n----------\n');
      }
      for (final d in dreams) {
        b.writeln(d.displayTitle(es));
        b.writeln(date(d.at));
        b.writeln();
        b.writeln(d.plain);
        b.writeln('\n----------\n');
      }
      return b.toString();
  }
}

// ── Insights (descriptive only) ──────────────────────────────────────────────

class JxInsights {
  JxInsights._(
    this.total,
    this.words,
    this.days,
    this.streak,
    this.byType,
    this.byAuthor,
    this.byMood,
    this.byWeekday,
    this.tags,
    this.byMonth,
  );
  final int total;
  final int words;
  final int days;
  final int streak;
  final Map<String, int> byType;
  final Map<String, int> byAuthor;
  final Map<int, int> byMood;
  final List<int> byWeekday;
  final Map<String, int> tags;
  final Map<DateTime, int> byMonth;

  static JxInsights of(List<JxEntry> list, DateTime now) {
    final byType = <String, int>{};
    final byAuthor = <String, int>{};
    final byMood = <int, int>{};
    final byWeekday = List.filled(7, 0);
    final tags = <String, int>{};
    final byMonth = <DateTime, int>{};
    final days = <DateTime>{};
    var words = 0;
    for (final e in list) {
      words += e.words;
      byType.update(e.type, (v) => v + 1, ifAbsent: () => 1);
      final a = e.authors;
      if (a.isEmpty) {
        byAuthor.update('__anon', (v) => v + 1, ifAbsent: () => 1);
      } else {
        for (final x in a) {
          byAuthor.update(x, (v) => v + 1, ifAbsent: () => 1);
        }
      }
      if (e.mood != null) byMood.update(e.mood!, (v) => v + 1, ifAbsent: () => 1);
      byWeekday[e.at.weekday - 1]++;
      for (final t in e.tags) {
        tags.update(t, (v) => v + 1, ifAbsent: () => 1);
      }
      byMonth.update(DateTime(e.at.year, e.at.month), (v) => v + 1, ifAbsent: () => 1);
      days.add(DateTime(e.at.year, e.at.month, e.at.day));
    }
    var streak = 0;
    var d = DateTime(now.year, now.month, now.day);
    if (!days.contains(d)) d = d.subtract(const Duration(days: 1));
    while (days.contains(d)) {
      streak++;
      d = DateTime(d.year, d.month, d.day - 1);
    }
    return JxInsights._(
      list.length,
      words,
      days.length,
      streak,
      byType,
      byAuthor,
      byMood,
      byWeekday,
      tags,
      byMonth,
    );
  }
}

class JxDreamInsights {
  JxDreamInsights._(
    this.total,
    this.lucid,
    this.nightmares,
    this.recurring,
    this.classes,
    this.emotions,
    this.symbols,
    this.people,
    this.places,
    this.themes,
    this.avgChars,
  );
  final int total;
  final int lucid;
  final int nightmares;
  final int recurring;
  final Map<String, int> classes;
  final Map<String, int> emotions;
  final Map<String, int> symbols;
  final Map<String, int> people;
  final Map<String, int> places;
  final Map<String, int> themes;
  final Map<String, double> avgChars;

  static JxDreamInsights of(List<JxDream> list) {
    void inc(Map<String, int> m, String k) => m.update(k, (v) => v + 1, ifAbsent: () => 1);
    final classes = <String, int>{}, emotions = <String, int>{}, symbols = <String, int>{};
    final people = <String, int>{}, places = <String, int>{}, themes = <String, int>{};
    final charSum = <String, int>{}, charN = <String, int>{};
    var lucid = 0, nightmares = 0, recurring = 0;
    for (final d in list) {
      if (d.isLucid) lucid++;
      if (d.isNightmare) nightmares++;
      if (d.isRecurring) recurring++;
      for (var c in d.classes) {
        inc(classes, c);
      }
      for (var c in d.allEmotions) {
        inc(emotions, c);
      }
      for (final s in {...d.symbolRefs, ...d.symbolWords.map((w) => 'w:${w.toLowerCase()}')}) {
        inc(symbols, s);
      }
      for (var c in d.personRefs) {
        inc(people, c);
      }
      for (var c in d.placeRefs) {
        inc(places, c);
      }
      for (var c in d.themes) {
        inc(themes, c.toLowerCase());
      }
      d.chars.forEach((k, v) {
        charSum.update(k, (x) => x + v, ifAbsent: () => v);
        inc(charN, k);
      });
    }
    return JxDreamInsights._(
      list.length,
      lucid,
      nightmares,
      recurring,
      classes,
      emotions,
      symbols,
      people,
      places,
      themes,
      {for (final k in charSum.keys) k: charSum[k]! / charN[k]!},
    );
  }
}

List<MapEntry<K, int>> jxTop<K>(Map<K, int> m, [int n = 8]) =>
    (m.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).take(n).toList();
