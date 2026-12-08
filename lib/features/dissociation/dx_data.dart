import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/dissociation/dx_library.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';

/// Dissociation tracker storage. Every record is a tracker record of one of
/// these kinds, so it stays local-first, goes into backups and encrypted
/// sync like the rest of Prism, and never reaches social or public surfaces.
abstract final class DxKind {
  static const entry = 'dx.entry';
  static const descriptor = 'dx.descriptor';
  static const template = 'dx.template';
  static const grounding = 'dx.grounding';
  static const feedback = 'dx.feedback';
  static const settings = 'dx.settings';

  static const all = [entry, descriptor, template, grounding, feedback, settings];
}

/// Bumped when the stored shape changes; readers accept every older version.
const dxSchemaVersion = 1;

Map<String, dynamic> _map(Object? v) => v is Map ? v.map((k, v) => MapEntry('$k', v)) : <String, dynamic>{};
List<Object?> _list(Object? v) => v is List ? v : const [];
int? _intN(Object? v) => v is num ? v.round() : null;
double? _dblN(Object? v) => v is num ? v.toDouble() : null;
String? _str(Object? v) => v is String && v.isNotEmpty ? v : null;
List<String> _strs(Object? v) => [
  for (final x in _list(v))
    if (x is String && x.isNotEmpty) x,
];
DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;

// ── Entries ──────────────────────────────────────────────────────────────────

/// How sure the logger is about a time. Approximate times are shown as such,
/// never as wrong.
enum DxCertainty { exact, approx, unknown }

DxCertainty _cert(Object? v) => DxCertainty.values.firstWhereOrNull((c) => c.name == v) ?? DxCertainty.exact;

enum DxWho { none, single, multi, fronter, subsystem, system, unknown }

class DxPause {
  const DxPause(this.from, this.to);
  final DateTime from;
  final DateTime? to;
  Map<String, Object?> toJson() => {'f': from.toUtc().toIso8601String(), 't': to?.toUtc().toIso8601String()};
  static DxPause? fromJson(Object? v) {
    final m = _map(v);
    final f = _date(m['f']);
    return f == null ? null : DxPause(f, _date(m['t']));
  }
}

class DxUpdate {
  const DxUpdate(this.at, this.text);
  final DateTime at;
  final String text;
  Map<String, Object?> toJson() => {'at': at.toUtc().toIso8601String(), 'text': text};
  static DxUpdate? fromJson(Object? v) {
    final m = _map(v);
    final at = _date(m['at']);
    final t = _str(m['text']);
    return at == null || t == null ? null : DxUpdate(at, t);
  }
}

class DxGroundingUse {
  const DxGroundingUse(this.activity, this.label, {this.feedback});
  final String activity;
  final String label;
  final String? feedback;
  Map<String, Object?> toJson() => {'a': activity, 'l': label, 'fb': feedback};
  static DxGroundingUse? fromJson(Object? v) {
    final m = _map(v);
    final a = _str(m['a']);
    return a == null ? null : DxGroundingUse(a, _str(m['l']) ?? a, feedback: _str(m['fb']));
  }
}

/// One logged experience (or a draft, or a running timer).
class DxEntry {
  DxEntry(this.record) : f = record.fields;
  final TrackerRecord record;
  final Map<String, dynamic> f;

  String get id => record.id;

  /// quick, detailed, ongoing or retro.
  String get mode => _str(f['mode']) ?? 'quick';

  /// complete, draft or ongoing.
  String get status => _str(f['status']) ?? 'complete';
  bool get isDraft => status == 'draft';
  bool get isOngoing => status == 'ongoing';
  bool get describeLater => f['later'] == true;

  DateTime? get start => record.occurredAt;
  DateTime? get end => record.endedAt;
  DateTime get sortTime => record.occurredAt ?? record.createdAt;
  DxCertainty get startCertainty => _cert(f['startC']);
  DxCertainty get endCertainty => _cert(f['endC']);

  /// Free text such as "sometime Tuesday afternoon".
  String? get timeNote => _str(f['timeNote']);
  bool get approxDate => f['approxDate'] == true;
  bool get isApproximate =>
      approxDate || startCertainty != DxCertainty.exact || endCertainty != DxCertainty.exact;

  List<String> get experiences => _strs(f['exp']);

  /// Label snapshot at save time, so later renames never alter history.
  Map<String, String> get labels => _map(f['labels']).map((k, v) => MapEntry(k, '$v'));

  String? get scale => _str(f['scale']);
  int? get intensity => _intN(f['int']);
  String? get intensityLabel => _str(f['intL']);

  Map<String, double> get measures => {
    for (final e in _map(f['measures']).entries)
      if (e.value is num) e.key: (e.value as num).toDouble(),
  };

  List<String> get context => _strs(f['ctx']);

  /// Things the logger believes contributed (kept apart from "happened alongside").
  List<String> get contributing => _strs(f['contrib']);

  DxWho get who => DxWho.values.firstWhereOrNull((w) => w.name == f['who']) ?? DxWho.none;
  List<String> get members => _strs(f['members']);
  String? get subsystemId => _str(f['sub']);
  String? get placeId => _str(f['place']);
  String? get templateId => _str(f['tpl']);

  /// Custom question answers with the question snapshot that was asked.
  Map<String, Object?> get answers => _map(f['answers']).cast<String, Object?>();
  Map<String, Map<String, dynamic>> get questionSnap => _map(f['qsnap']).map((k, v) => MapEntry(k, _map(v)));

  List<DxPause> get pauses => [for (final p in _list(f['pauses'])) ?DxPause.fromJson(p)];
  List<DxUpdate> get updates => [for (final u in _list(f['updates'])) ?DxUpdate.fromJson(u)];
  List<DxGroundingUse> get grounding => [for (final g in _list(f['grounding'])) ?DxGroundingUse.fromJson(g)];
  Map<String, String> get links => _map(f['links']).map((k, v) => MapEntry(k, '$v'));

  bool get hidden => f['hidden'] == true;
  bool get archived => f['archived'] == true;
  bool get isPrivate => record.isPrivate;
  String? get note => record.body;

  /// Paused time is not counted. Null when there's no end and it isn't running.
  Duration? durationAt(DateTime now) {
    final s = start;
    if (s == null) return null;
    final e = end ?? (isOngoing ? now : null);
    if (e == null) return null;
    var d = e.difference(s);
    for (final p in pauses) {
      final pe = p.to ?? (isOngoing ? now : e);
      d -= pe.difference(p.from);
    }
    return d.isNegative ? Duration.zero : d;
  }

  bool get isPaused => isOngoing && pauses.isNotEmpty && pauses.last.to == null;
}

// ── Custom descriptors ───────────────────────────────────────────────────────

class DxCustomDescriptor {
  DxCustomDescriptor(this.record) : f = record.fields;
  final TrackerRecord record;
  final Map<String, dynamic> f;
  String get key => 'c:${record.id}';
  String get name => record.title;
  String? get description => record.body;
  String? get emoji => _str(f['emoji']);
  int? get iconCode => _intN(f['icon']);
  int? get color => _intN(f['color']);
  String get category => _str(f['cat']) ?? 'gen';
  String? get subcategory => _str(f['sub']);
  bool get favorite => f['fav'] == true;
  int get priority => _intN(f['prio']) ?? 0;
  String? get personalNote => _str(f['pnote']);
}

/// A descriptor as shown in pickers: built-in (possibly renamed) or custom.
class DxChoice {
  const DxChoice({
    required this.key,
    required this.label,
    required this.category,
    this.emoji,
    this.color,
    this.favorite = false,
    this.priority = 0,
    this.custom = false,
    this.subcategory,
    this.description,
  });
  final String key;
  final String label;
  final String category;
  final String? emoji;
  final int? color;
  final bool favorite;
  final int priority;
  final bool custom;
  final String? subcategory;
  final String? description;
}

// ── Templates ────────────────────────────────────────────────────────────────

/// A question the user added in the Log Builder.
class DxField {
  const DxField({
    required this.id,
    required this.type,
    required this.label,
    this.options = const [],
    this.placeholder,
    this.min = 0,
    this.max = 10,
    this.defaultValue,
    this.inQuick = false,
  });
  final String id;
  final String type;
  final String label;
  final List<String> options;
  final String? placeholder;
  final double min;
  final double max;
  final Object? defaultValue;
  final bool inQuick;

  Map<String, Object?> toJson() => {
    'id': id,
    'type': type,
    'label': label,
    'opts': options,
    'ph': placeholder,
    'min': min,
    'max': max,
    'def': defaultValue,
    'quick': inQuick,
  };

  static DxField? fromJson(Object? v) {
    final m = _map(v);
    final id = _str(m['id']);
    final type = _str(m['type']);
    if (id == null || type == null) return null;
    return DxField(
      id: id,
      type: type,
      label: _str(m['label']) ?? '',
      options: _strs(m['opts']),
      placeholder: _str(m['ph']),
      min: _dblN(m['min']) ?? 0,
      max: _dblN(m['max']) ?? 10,
      defaultValue: m['def'],
      inQuick: m['quick'] == true,
    );
  }

  DxField copyWith({
    String? label,
    List<String>? options,
    String? placeholder,
    double? min,
    double? max,
    Object? defaultValue,
    bool? inQuick,
  }) => DxField(
    id: id,
    type: type,
    label: label ?? this.label,
    options: options ?? this.options,
    placeholder: placeholder ?? this.placeholder,
    min: min ?? this.min,
    max: max ?? this.max,
    defaultValue: defaultValue ?? this.defaultValue,
    inQuick: inQuick ?? this.inQuick,
  );
}

/// Most custom questions one template may hold.
const dxMaxFields = 60;

/// A logging template: which sections show, in what order, their names, and
/// any custom questions. Built from a preset or saved by the user.
class DxTemplate {
  DxTemplate({
    required this.id,
    required this.name,
    required this.sections,
    this.quickSections = const ['experience', 'intensity', 'time', 'who'],
    this.renames = const {},
    this.placeholders = const {},
    this.categories = const [],
    this.measures = const [],
    this.fields = const [],
    this.memberId,
    this.preset,
    this.record,
  });
  final String id;
  final String name;
  final List<String> sections;
  final List<String> quickSections;
  final Map<String, String> renames;
  final Map<String, String> placeholders;
  final List<String> categories;
  final List<String> measures;
  final List<DxField> fields;
  final String? memberId;
  final String? preset;
  final TrackerRecord? record;

  bool get builtIn => record == null;

  factory DxTemplate.fromPreset(DxPreset p, {bool es = false}) => DxTemplate(
    id: 'preset:${p.key}',
    name: es ? p.es : p.en,
    sections: p.sections,
    categories: p.categories,
    measures: p.measures.isEmpty ? dxMeasures.take(3).map((m) => m.key).toList() : p.measures,
    preset: p.key,
  );

  factory DxTemplate.fromRecord(TrackerRecord r) {
    final f = r.fields;
    return DxTemplate(
      id: r.id,
      name: r.title,
      sections: _strs(f['sections']),
      quickSections: f['quick'] is List
          ? _strs(f['quick'])
          : const ['experience', 'intensity', 'time', 'who'],
      renames: _map(f['renames']).map((k, v) => MapEntry(k, '$v')),
      placeholders: _map(f['ph']).map((k, v) => MapEntry(k, '$v')),
      categories: _strs(f['cats']),
      measures: _strs(f['measures']),
      fields: [for (final x in _list(f['fields']).take(dxMaxFields)) ?DxField.fromJson(x)],
      memberId: _str(f['member']),
      preset: _str(f['preset']),
      record: r,
    );
  }

  Map<String, Object?> toFields() => {
    'sections': sections,
    'quick': quickSections,
    'renames': renames,
    'ph': placeholders,
    'cats': categories,
    'measures': measures,
    'fields': [for (final x in fields.take(dxMaxFields)) x.toJson()],
    'member': memberId,
    'preset': preset,
  };

  String sectionName(String key, bool es) {
    final r = renames[key];
    if (r != null && r.trim().isNotEmpty) return r;
    final s = dxSections.firstWhereOrNull((s) => s.key == key);
    return s == null ? key : (es ? s.es : s.en);
  }

  DxTemplate copyWith({
    String? name,
    List<String>? sections,
    List<String>? quickSections,
    Map<String, String>? renames,
    Map<String, String>? placeholders,
    List<String>? categories,
    List<String>? measures,
    List<DxField>? fields,
    String? memberId,
    bool clearMember = false,
  }) => DxTemplate(
    id: id,
    name: name ?? this.name,
    sections: sections ?? this.sections,
    quickSections: quickSections ?? this.quickSections,
    renames: renames ?? this.renames,
    placeholders: placeholders ?? this.placeholders,
    categories: categories ?? this.categories,
    measures: measures ?? this.measures,
    fields: fields ?? this.fields,
    memberId: clearMember ? null : (memberId ?? this.memberId),
    preset: preset,
    record: record,
  );
}

// ── Grounding ────────────────────────────────────────────────────────────────

/// A grounding card the user made.
class DxCard {
  DxCard(this.record) : f = record.fields;
  final TrackerRecord record;
  final Map<String, dynamic> f;
  String get key => 'c:${record.id}';
  String get title => record.title;
  String? get text => record.body;
  List<String> get steps => _strs(f['steps']);
  String get group => _str(f['group']) ?? 'soothing';
  int? get color => _intN(f['color']);
  String? get image => _str(f['image']);
  String? get audio => _str(f['audio']);
  String? get contactId => _str(f['contact']);
  String? get noteId => _str(f['noteId']);
  int? get iconCode => _intN(f['icon']);
}

/// A grounding activity as listed: built-in or a card.
class DxActivity {
  const DxActivity({
    required this.key,
    required this.title,
    required this.description,
    required this.group,
    required this.steps,
    this.iconCode,
    this.color,
    this.card,
  });
  final String key;
  final String title;
  final String description;
  final String group;
  final List<String> steps;
  final int? iconCode;
  final int? color;
  final DxCard? card;
}

class DxFeedbackRecord {
  DxFeedbackRecord(this.record) : f = record.fields;
  final TrackerRecord record;
  final Map<String, dynamic> f;
  String get activity => _str(f['a']) ?? '';
  String get feedback => _str(f['fb']) ?? 'unsure';
  String? get entryId => _str(f['entry']);
  DateTime get at => record.occurredAt ?? record.createdAt;
}

// ── Settings ─────────────────────────────────────────────────────────────────

class DxSettings {
  DxSettings(this.record) : f = record?.fields ?? const {};
  final TrackerRecord? record;
  final Map<String, dynamic> f;

  // Terminology and appearance.
  String term(String key, String fallback) => _str(_map(f['terms'])[key]) ?? fallback;
  String featureName(bool es) => term('feature', es ? 'Disociación' : 'Dissociation');
  String episodeWord(bool es) => term('episode', es ? 'experiencia' : 'experience');
  String groundingWord(bool es) => term('grounding', es ? 'Anclaje' : 'Grounding');
  Map<String, String> get navLabels => _map(f['nav']).map((k, v) => MapEntry(k, '$v'));
  int? get accent => _intN(f['accent']);
  bool get h24 => f['h24'] == true;
  String get cardStyle => _str(f['cardStyle']) ?? 'comfortable';
  String get timelineStyle => _str(f['tlStyle']) ?? 'cards';

  // Logging.
  String get scale => _str(f['scale']) ?? 'labels';
  List<String> get customScale => _strs(f['customScale']);
  String get defaultTemplate => _str(f['tpl']) ?? 'preset:general';
  String get defaultMode => _str(f['mode']) ?? 'quick';
  bool get autoFronter => f['autoFronter'] == true;
  List<String> get categoryOrder => _strs(f['catOrder']);

  /// Built-in descriptor tweaks: key → {name, hidden, fav, prio}.
  Map<String, Map<String, dynamic>> get descriptorPrefs =>
      _map(f['desc']).map((k, v) => MapEntry(k, _map(v)));
  Set<String> get hiddenCategories => _strs(f['hideCats']).toSet();
  List<String> get customContexts => _strs(f['ctxCustom']);

  // Overview.
  List<String> get overviewOrder {
    final saved = _strs(f['ovOrder']).where(dxOverviewSections.containsKey).toList();
    return [...saved, ...dxOverviewSections.keys.where((k) => !saved.contains(k))];
  }

  Set<String> get overviewHidden => _strs(f['ovHide']).toSet();

  /// compact or large per section.
  Map<String, String> get overviewSizes => _map(f['ovSize']).map((k, v) => MapEntry(k, '$v'));
  Set<String> get collapsed => _strs(f['collapsed']).toSet();
  String? get personalNote => _str(f['note']);
  bool get showNote => f['showNote'] != false;

  // Display and comfort.
  bool get lowStim => f['lowStim'] == true;
  bool get lowStimHideCharts => f['lsCharts'] != false;
  bool get lowStimLargeButtons => f['lsLarge'] != false;
  bool get lowStimHighContrast => f['lsContrast'] == true;
  bool get lowStimMuteNotifications => f['lsMute'] != false;
  bool get reducedMotion => f['motion'] == true;
  bool get showCharts => f['charts'] != false;
  bool get showNumbers => f['numbers'] != false;
  bool get hideHistory => f['hideHist'] == true;
  bool get showGroundingHistory => f['groundHist'] != false;

  // Grounding.
  List<String> get groundingOrder => _strs(f['gOrder']);
  Set<String> get groundingHidden => _strs(f['gHide']).toSet();
  Set<String> get groundingFavorites => _strs(f['gFav']).toSet();
  bool get askFeedback => f['gFeedback'] != false;
  List<String> get trustedContacts => _strs(f['contacts']);

  // Privacy.
  bool get lock => f['lock'] == true;
  bool get hideInExports => f['noExport'] == true;
  bool get excludeFromBackup => f['noBackup'] == true;
  int? get retentionDays => _intN(f['retain']);
  bool get widgetsDiscreet => f['widgetDiscreet'] != false;
  bool get showPrivate => f['showPrivate'] == true;

  // Notifications: all off by default.
  bool get remindCheckIn => f['nCheck'] == true;
  List<String> get checkInTimes => _strs(f['nTimes']);
  List<int> get checkInDays => [
    for (final d in _list(f['nDays']))
      if (d is num) d.toInt(),
  ];
  bool get remindDrafts => f['nDraft'] == true;
  bool get remindGrounding => f['nGround'] == true;
  String? get groundingTime => _str(f['nGroundTime']);
  String? get quietFrom => _str(f['qFrom']);
  String? get quietTo => _str(f['qTo']);
  bool get discreetNotifications => f['nDiscreet'] != false;
  String? get notificationTitle => _str(f['nTitle']);
  String? get notificationBody => _str(f['nBody']);
}

// ── Providers ────────────────────────────────────────────────────────────────

List<TrackerRecord> _kind(Ref ref, String kind) => ref.watch(trackerKindProvider(kind)).value ?? const [];

final dxSettingsProvider = Provider<DxSettings>((ref) => DxSettings(_kind(ref, DxKind.settings).firstOrNull));

/// Every entry, newest first, including drafts, timers, hidden and archived.
final dxAllEntriesProvider = Provider<List<DxEntry>>((ref) {
  final list = [for (final r in _kind(ref, DxKind.entry)) DxEntry(r)];
  list.sort((a, b) => b.sortTime.compareTo(a.sortTime));
  return list;
});

/// Entries for normal views: complete, not hidden, not archived, and private
/// ones only when the viewer chose to show them.
final dxEntriesProvider = Provider<List<DxEntry>>((ref) {
  final s = ref.watch(dxSettingsProvider);
  return [
    for (final e in ref.watch(dxAllEntriesProvider))
      if (e.status == 'complete' && !e.hidden && !e.archived && (s.showPrivate || !e.isPrivate)) e,
  ];
});

final dxOngoingProvider = Provider<List<DxEntry>>(
  (ref) => [
    for (final e in ref.watch(dxAllEntriesProvider))
      if (e.isOngoing) e,
  ],
);

final dxDraftsProvider = Provider<List<DxEntry>>(
  (ref) => [
    for (final e in ref.watch(dxAllEntriesProvider))
      if (e.isDraft || e.describeLater) e,
  ],
);

final dxCustomDescriptorsProvider = Provider<List<DxCustomDescriptor>>(
  (ref) => [for (final r in _kind(ref, DxKind.descriptor)) DxCustomDescriptor(r)],
);

/// Every descriptor the pickers offer, favourites and priority first.
final dxChoicesProvider = Provider.family<List<DxChoice>, bool>((ref, es) {
  final s = ref.watch(dxSettingsProvider);
  final prefs = s.descriptorPrefs;
  final out = <DxChoice>[];
  for (final d in dxBuiltInDescriptors) {
    final p = prefs[d.key] ?? const {};
    if (p['hidden'] == true || s.hiddenCategories.contains(d.cat)) continue;
    out.add(
      DxChoice(
        key: d.key,
        label: _str(p['name']) ?? (es ? d.es : d.en),
        category: d.cat,
        emoji: d.emoji,
        favorite: p['fav'] == true,
        priority: _intN(p['prio']) ?? 0,
      ),
    );
  }
  for (final c in ref.watch(dxCustomDescriptorsProvider)) {
    if (s.hiddenCategories.contains(c.category)) continue;
    out.add(
      DxChoice(
        key: c.key,
        label: c.name,
        category: c.category,
        emoji: c.emoji,
        color: c.color,
        favorite: c.favorite,
        priority: c.priority,
        custom: true,
        subcategory: c.subcategory,
        description: c.description,
      ),
    );
  }
  out.sort((a, b) {
    if (a.favorite != b.favorite) return a.favorite ? -1 : 1;
    return b.priority.compareTo(a.priority);
  });
  return out;
});

/// The current label for a key, falling back to the entry's snapshot.
String dxLabel(
  String key,
  List<DxChoice> choices, {
  Map<String, String> snapshot = const {},
  bool es = false,
}) {
  final c = choices.firstWhereOrNull((c) => c.key == key);
  if (c != null) return c.label;
  final b = dxBuiltInDescriptors.firstWhereOrNull((d) => d.key == key);
  if (b != null) return es ? b.es : b.en;
  return snapshot[key] ?? (es ? 'Sin nombre' : 'Unnamed');
}

final dxTemplatesProvider = Provider.family<List<DxTemplate>, bool>((ref, es) {
  final saved = [for (final r in _kind(ref, DxKind.template)) DxTemplate.fromRecord(r)]
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return [...saved, for (final p in dxPresets) DxTemplate.fromPreset(p, es: es)];
});

DxTemplate dxTemplateById(List<DxTemplate> all, String? id) =>
    all.firstWhereOrNull((t) => t.id == id) ?? all.firstWhere((t) => t.id == 'preset:general');

final dxCardsProvider = Provider<List<DxCard>>(
  (ref) => [for (final r in _kind(ref, DxKind.grounding)) DxCard(r)],
);

final dxFeedbackProvider = Provider<List<DxFeedbackRecord>>(
  (ref) =>
      [for (final r in _kind(ref, DxKind.feedback)) DxFeedbackRecord(r)]
        ..sort((a, b) => b.at.compareTo(a.at)),
);

/// Grounding activities in the user's order, hidden ones removed unless [all].
final dxActivitiesProvider = Provider.family<List<DxActivity>, ({bool es, bool all})>((ref, a) {
  final s = ref.watch(dxSettingsProvider);
  final list = <DxActivity>[
    for (final c in ref.watch(dxCardsProvider))
      DxActivity(
        key: c.key,
        title: c.title,
        description: c.text ?? '',
        group: c.group,
        steps: c.steps,
        iconCode: c.iconCode,
        color: c.color,
        card: c,
      ),
    for (final g in dxGroundingBuiltIns)
      DxActivity(
        key: g.key,
        title: a.es ? g.es : g.en,
        description: g.descEn,
        group: g.group,
        steps: g.steps,
        iconCode: g.icon.codePoint,
      ),
  ];
  final order = s.groundingOrder;
  int rank(DxActivity x) {
    final i = order.indexOf(x.key);
    return i < 0 ? 1000 : i;
  }

  final fav = s.groundingFavorites;
  list.sort((x, y) {
    final fx = fav.contains(x.key), fy = fav.contains(y.key);
    if (fx != fy) return fx ? -1 : 1;
    return rank(x).compareTo(rank(y));
  });
  return a.all
      ? list
      : [
          for (final x in list)
            if (!s.groundingHidden.contains(x.key)) x,
        ];
});

// ── Draft (answers in progress) ──────────────────────────────────────────────

/// What a log form holds. Turned into fields with [toFields].
class DxDraft {
  DxDraft({
    this.experiences = const [],
    this.intensity,
    this.measures = const {},
    this.context = const [],
    this.contributing = const [],
    this.who = DxWho.none,
    this.members = const [],
    this.subsystemId,
    this.placeId,
    this.start,
    this.end,
    this.startCertainty = DxCertainty.exact,
    this.endCertainty = DxCertainty.exact,
    this.approxDate = false,
    this.timeNote,
    this.note,
    this.answers = const {},
    this.grounding = const [],
    this.links = const {},
    this.isPrivate = false,
    this.describeLater = false,
  });
  final List<String> experiences;
  final int? intensity;
  final Map<String, double> measures;
  final List<String> context;
  final List<String> contributing;
  final DxWho who;
  final List<String> members;
  final String? subsystemId;
  final String? placeId;
  final DateTime? start;
  final DateTime? end;
  final DxCertainty startCertainty;
  final DxCertainty endCertainty;
  final bool approxDate;
  final String? timeNote;
  final String? note;
  final Map<String, Object?> answers;
  final List<DxGroundingUse> grounding;
  final Map<String, String> links;
  final bool isPrivate;
  final bool describeLater;

  factory DxDraft.fromEntry(DxEntry e) => DxDraft(
    experiences: e.experiences,
    intensity: e.intensity,
    measures: e.measures,
    context: e.context,
    contributing: e.contributing,
    who: e.who,
    members: e.members,
    subsystemId: e.subsystemId,
    placeId: e.placeId,
    start: e.start,
    end: e.end,
    startCertainty: e.startCertainty,
    endCertainty: e.endCertainty,
    approxDate: e.approxDate,
    timeNote: e.timeNote,
    note: e.note,
    answers: e.answers,
    grounding: e.grounding,
    links: e.links,
    isPrivate: e.isPrivate,
    describeLater: e.describeLater,
  );

  bool get isEmpty => experiences.isEmpty && (note ?? '').trim().isEmpty && !describeLater;
}

// ── Actions ──────────────────────────────────────────────────────────────────

class DxActions {
  DxActions(this.ref);
  final Ref ref;

  TrackerNotifier get _t => ref.read(trackerNotifierProvider.notifier);

  Future<void> saveSettings(Map<String, Object?> changes) async {
    final rows = ref.read(trackerKindProvider(DxKind.settings)).value ?? const [];
    if (rows.isEmpty) {
      await _t.create(kind: DxKind.settings, fields: changes);
    } else {
      await _t.save(rows.first.withFields(changes));
    }
  }

  Map<String, Object?> _fields(
    DxDraft d, {
    required String mode,
    required String status,
    required List<DxChoice> choices,
    required String scale,
    String? intensityLabel,
    DxTemplate? template,
  }) => {
    'v': dxSchemaVersion,
    'mode': mode,
    'status': status,
    'later': d.describeLater ? true : null,
    'exp': d.experiences,
    'labels': {for (final k in d.experiences) k: dxLabel(k, choices)},
    'scale': d.intensity == null ? null : scale,
    'int': d.intensity,
    'intL': d.intensity == null ? null : intensityLabel,
    'measures': d.measures.isEmpty ? null : d.measures,
    'ctx': d.context.isEmpty ? null : d.context,
    'contrib': d.contributing.isEmpty ? null : d.contributing,
    'who': d.who == DxWho.none ? null : d.who.name,
    'members': d.members.isEmpty ? null : d.members,
    'sub': d.subsystemId,
    'place': d.placeId,
    'startC': d.startCertainty == DxCertainty.exact ? null : d.startCertainty.name,
    'endC': d.endCertainty == DxCertainty.exact ? null : d.endCertainty.name,
    'approxDate': d.approxDate ? true : null,
    'timeNote': (d.timeNote ?? '').trim().isEmpty ? null : d.timeNote!.trim(),
    'answers': d.answers.isEmpty ? null : d.answers,
    'qsnap': template == null || d.answers.isEmpty
        ? null
        : {
            for (final q in template.fields)
              if (d.answers.containsKey(q.id)) q.id: {'label': q.label, 'type': q.type, 'opts': q.options},
          },
    'tpl': template?.id,
    'grounding': d.grounding.isEmpty ? null : [for (final g in d.grounding) g.toJson()],
    'links': d.links.isEmpty ? null : d.links,
  };

  /// Saves a new entry or updates [existing]. Returns the record id.
  Future<String> save(
    DxDraft d, {
    DxEntry? existing,
    String mode = 'detailed',
    String status = 'complete',
    required List<DxChoice> choices,
    String? intensityLabel,
    DxTemplate? template,
  }) async {
    final scale = ref.read(dxSettingsProvider).scale;
    final fields = _fields(
      d,
      mode: existing?.mode ?? mode,
      status: status,
      choices: choices,
      scale: scale,
      intensityLabel: intensityLabel,
      template: template,
    );
    final title = d.experiences.isEmpty ? '' : dxLabel(d.experiences.first, choices);
    if (existing != null) {
      // Keep fields this form doesn't know (pauses, updates, archived…).
      await _t.save(
        existing.record
            .copyWith(
              title: title,
              body: d.note,
              occurredAt: d.start ?? existing.start,
              endedAt: d.end,
              isPrivate: d.isPrivate,
            )
            .withFields(fields),
      );
      return existing.id;
    }
    final r = await _t.create(
      kind: DxKind.entry,
      title: title,
      body: d.note,
      occurredAt: d.start ?? DateTime.now(),
      endedAt: d.end,
      isPrivate: d.isPrivate,
      fields: fields,
    );
    return r.id;
  }

  /// Starts a timer. Nothing ever ends it except the user.
  Future<String> startOngoing({
    List<String> experiences = const [],
    DateTime? at,
    required List<DxChoice> choices,
  }) async {
    final r = await _t.create(
      kind: DxKind.entry,
      title: experiences.isEmpty ? '' : dxLabel(experiences.first, choices),
      occurredAt: at ?? DateTime.now(),
      fields: {
        'v': dxSchemaVersion,
        'mode': 'ongoing',
        'status': 'ongoing',
        'exp': experiences,
        'labels': {for (final k in experiences) k: dxLabel(k, choices)},
      },
    );
    return r.id;
  }

  Future<void> pause(DxEntry e) async {
    if (e.isPaused) return;
    await _t.save(
      e.record.withFields({
        'pauses': [...e.pauses.map((p) => p.toJson()), DxPause(DateTime.now(), null).toJson()],
      }),
    );
  }

  Future<void> resume(DxEntry e) async {
    if (!e.isPaused) return;
    final ps = e.pauses;
    ps[ps.length - 1] = DxPause(ps.last.from, DateTime.now());
    await _t.save(
      e.record.withFields({
        'pauses': [for (final p in ps) p.toJson()],
      }),
    );
  }

  Future<void> addUpdate(DxEntry e, String text) async {
    if (text.trim().isEmpty) return;
    await _t.save(
      e.record.withFields({
        'updates': [...e.updates.map((u) => u.toJson()), DxUpdate(DateTime.now(), text.trim()).toJson()],
      }),
    );
  }

  Future<void> correctTimes(DxEntry e, {DateTime? start, DateTime? end, bool clearEnd = false}) async {
    await _t.save(e.record.copyWith(occurredAt: start ?? e.start, endedAt: clearEnd ? null : (end ?? e.end)));
  }

  /// Stops a timer. [end] null saves it with no end time.
  Future<void> stop(DxEntry e, {DateTime? end, bool noEnd = false}) async {
    final ps = e.pauses;
    final now = DateTime.now();
    if (ps.isNotEmpty && ps.last.to == null) ps[ps.length - 1] = DxPause(ps.last.from, now);
    await _t.save(
      e.record.copyWith(endedAt: noEnd ? null : (end ?? now)).withFields({
        'status': 'complete',
        'endC': noEnd ? DxCertainty.unknown.name : null,
        'pauses': [for (final p in ps) p.toJson()],
      }),
    );
  }

  Future<void> setFlags(DxEntry e, {bool? hidden, bool? archived, bool? isPrivate}) async {
    var r = e.record;
    if (isPrivate != null) r = r.copyWith(isPrivate: isPrivate);
    await _t.save(r.withFields({'hidden': ?hidden, 'archived': ?archived}));
  }

  Future<void> duplicate(DxEntry e) async {
    await _t.create(
      kind: DxKind.entry,
      title: e.record.title,
      body: e.note,
      occurredAt: DateTime.now(),
      isPrivate: e.isPrivate,
      fields: {
        ...e.f,
        'status': 'complete',
        'mode': e.mode == 'ongoing' ? 'detailed' : e.mode,
        'pauses': null,
        'updates': null,
      },
    );
  }

  /// Permanent. Linked-record edges go with it.
  Future<void> delete(String id) => _t.delete(id);

  Future<void> saveDescriptor({
    DxCustomDescriptor? existing,
    required String name,
    String? description,
    String? emoji,
    int? icon,
    int? color,
    required String category,
    String? subcategory,
    bool favorite = false,
    int priority = 0,
    String? personalNote,
  }) async {
    final fields = {
      'emoji': emoji,
      'icon': icon,
      'color': color,
      'cat': category,
      'sub': subcategory,
      'fav': favorite,
      'prio': priority,
      'pnote': personalNote,
    };
    if (existing == null) {
      await _t.create(kind: DxKind.descriptor, title: name, body: description, fields: fields);
    } else {
      await _t.save(existing.record.copyWith(title: name, body: description).withFields(fields));
    }
  }

  Future<void> setDescriptorPref(String key, Map<String, Object?> changes) async {
    final all = ref.read(dxSettingsProvider).descriptorPrefs;
    final cur = {...?all[key], ...changes}..removeWhere((k, v) => v == null);
    await saveSettings({
      'desc': {...all, key: cur},
    });
  }

  Future<String> saveTemplate(DxTemplate t, {bool asNew = false}) async {
    if (t.record != null && !asNew) {
      await _t.save(t.record!.copyWith(title: t.name).withFields(t.toFields()));
      return t.id;
    }
    final r = await _t.create(kind: DxKind.template, title: t.name, fields: t.toFields());
    return r.id;
  }

  Future<void> saveCard({
    DxCard? existing,
    required String title,
    String? text,
    List<String> steps = const [],
    String group = 'soothing',
    int? color,
    int? icon,
    String? image,
    String? audio,
    String? contact,
  }) async {
    final fields = {
      'steps': steps,
      'group': group,
      'color': color,
      'icon': icon,
      'image': image,
      'audio': audio,
      'contact': contact,
    };
    if (existing == null) {
      await _t.create(kind: DxKind.grounding, title: title, body: text, fields: fields);
    } else {
      await _t.save(existing.record.copyWith(title: title, body: text).withFields(fields));
    }
  }

  Future<void> recordFeedback(String activity, String feedback, {String? entryId}) async {
    await _t.create(
      kind: DxKind.feedback,
      title: '',
      occurredAt: DateTime.now(),
      isPrivate: true,
      fields: {'a': activity, 'fb': feedback, 'entry': entryId},
    );
  }

  /// Deletes entries older than the retention window. Never touches timers or drafts.
  Future<int> applyRetention() async {
    final days = ref.read(dxSettingsProvider).retentionDays;
    if (days == null || days <= 0) return 0;
    final cutoff = DateTime.now().subtract(Duration(days: days));
    var n = 0;
    for (final e in ref.read(dxAllEntriesProvider)) {
      if (e.status == 'complete' && e.sortTime.isBefore(cutoff)) {
        await _t.delete(e.id);
        n++;
      }
    }
    return n;
  }

  /// Removes every Dissociation record. Permanent.
  Future<void> deleteAll() async {
    for (final k in DxKind.all) {
      for (final r in ref.read(trackerKindProvider(k)).value ?? const <TrackerRecord>[]) {
        await _t.delete(r.id, children: false);
      }
    }
  }
}

final dxActionsProvider = Provider<DxActions>(DxActions.new);

// ── Pure helpers (tested) ────────────────────────────────────────────────────

DateTime dxDay(DateTime d) => DateTime(d.year, d.month, d.day);

/// Entries per day for the last [days] days ending today, oldest first.
/// A day with no entries means nothing was logged, not that nothing happened.
List<(DateTime, List<DxEntry>)> dxByDay(List<DxEntry> entries, DateTime now, {int days = 7}) {
  final today = dxDay(now);
  return [
    for (var i = days - 1; i >= 0; i--)
      (
        DateTime(today.year, today.month, today.day - i),
        [
          for (final e in entries)
            if (dxDay(e.sortTime) == DateTime(today.year, today.month, today.day - i)) e,
        ],
      ),
  ];
}

/// How often each key appears across [entries], most common first.
List<(String, int)> dxCounts(Iterable<List<String>> lists) {
  final m = <String, int>{};
  for (final l in lists) {
    for (final k in l.toSet()) {
      m[k] = (m[k] ?? 0) + 1;
    }
  }
  final out = [for (final e in m.entries) (e.key, e.value)]..sort((a, b) => b.$2.compareTo(a.$2));
  return out;
}

/// Insights need at least this many entries before they say anything.
const dxMinForInsights = 5;
