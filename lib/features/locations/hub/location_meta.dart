import 'dart:convert';
import 'dart:math' as math;

import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'package:prism_plurality/domain/models/location.dart';
import 'package:prism_plurality/features/locations/providers/location_providers.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

const _uuid = Uuid();

// ───────────────────────────── Categories ─────────────────────────────

/// A place category. Built-ins have fixed ids; custom ones live in
/// [LocationSettings.customCategories].
class LocationCategory {
  const LocationCategory(this.id, this.emoji, this.en, this.es);
  final String id;
  final String emoji;
  final String en;
  final String es;
  String label(BuildContext c) => tr(c, en, es);
  bool get isCustom => !builtinLocationCategories.any((b) => b.id == id);

  Map<String, Object?> toJson() => {'id': id, 'emoji': emoji, 'name': en};
  static LocationCategory? fromJson(Object? j) {
    if (j is! Map || j['id'] is! String || j['name'] is! String) return null;
    final name = j['name'] as String;
    return LocationCategory(
      j['id'] as String,
      j['emoji'] is String ? j['emoji'] as String : '📁',
      name,
      name,
    );
  }
}

const builtinLocationCategories = <LocationCategory>[
  LocationCategory('residential', '🏠', 'Residential', 'Residencial'),
  LocationCategory('education', '🎓', 'Education', 'Educación'),
  LocationCategory('workplace', '💼', 'Workplace', 'Trabajo'),
  LocationCategory('shopping', '🛍️', 'Shopping', 'Compras'),
  LocationCategory('restaurants', '🍜', 'Restaurants', 'Restaurantes'),
  LocationCategory('outdoors', '🌳', 'Outdoors', 'Aire libre'),
  LocationCategory('music', '🎵', 'Music & Activities', 'Música y actividades'),
  LocationCategory('healthcare', '🏥', 'Healthcare', 'Salud'),
  LocationCategory('social', '🫂', 'Social Spaces', 'Espacios sociales'),
  LocationCategory('comfort', '🛋️', 'Comfort Spaces', 'Espacios de confort'),
  LocationCategory('entertainment', '🎮', 'Entertainment', 'Entretenimiento'),
  LocationCategory('transport', '🚆', 'Transportation', 'Transporte'),
  LocationCategory('vacation', '🏖️', 'Vacation', 'Vacaciones'),
  LocationCategory('custom', '📁', 'Custom', 'Personalizado'),
];

/// Sensory notes a person can tick for a place. Only what they choose.
const locationSensoryTags = <(String, String, String)>[
  ('quiet', '🤫 Quiet', '🤫 Tranquilo'),
  ('loud', '🔊 Loud', '🔊 Ruidoso'),
  ('bright', '💡 Bright lights', '💡 Luces fuertes'),
  ('dim', '🌙 Dim', '🌙 Tenue'),
  ('crowded', '👥 Crowded', '👥 Concurrido'),
  ('spacious', '🌬️ Spacious', '🌬️ Amplio'),
  ('smells', '👃 Strong smells', '👃 Olores fuertes'),
  ('warm', '🔥 Warm', '🔥 Cálido'),
  ('cold', '❄️ Cold', '❄️ Frío'),
  ('textures', '🧶 Textures', '🧶 Texturas'),
  ('music', '🎶 Background music', '🎶 Música de fondo'),
  ('safe', '🛡️ Feels safe', '🛡️ Se siente seguro'),
];

/// Arrive/leave helpers a person can switch on per place. None of them
/// guess a switch or a feeling: they only offer a shortcut.
const locationAutomationActions = <(String, String, String)>[
  ('welcome', '👋 Welcome message', '👋 Mensaje de bienvenida'),
  ('journal', '📓 Journal check-in', '📓 Registro en el diario'),
  ('mood', '🙂 Mood check-in', '🙂 Registro de ánimo'),
  ('notes', '📝 Notes shortcut', '📝 Atajo a notas'),
  ('grounding', '🖐️ Grounding resources', '🖐️ Recursos de anclaje'),
  ('school', '🎓 School Life shortcut', '🎓 Atajo a Vida escolar'),
  ('habits', '✅ Habit reminder', '✅ Recordatorio de hábitos'),
];

// ───────────────────────────── Place profile ─────────────────────────────

/// Everything a saved place has beyond the synced [SavedLocation] row.
class PlaceMeta {
  PlaceMeta(this.placeId, [this.record]);
  final String placeId;
  final TrackerRecord? record;

  Map<String, dynamic> get _f => record?.fields ?? const {};
  String? _s(String k) {
    final v = _f[k];
    return v is String && v.trim().isNotEmpty ? v : null;
  }

  double? _d(String k) {
    final v = _f[k];
    return v is num ? v.toDouble() : null;
  }

  int? _i(String k) {
    final v = _f[k];
    return v is num ? v.round() : null;
  }

  bool _b(String k, bool fallback) {
    final v = _f[k];
    return v is bool ? v : fallback;
  }

  List<String> _l(String k) {
    final v = _f[k];
    return v is List
        ? [
            for (final x in v)
              if (x is String) x,
          ]
        : const [];
  }

  double? get lat => _d('lat');
  double? get lng => _d('lng');
  bool get hasCoords => lat != null && lng != null;

  /// Geofence radius in metres.
  double get radius => (_d('radius') ?? 120).clamp(50, 2000).toDouble();
  String get categoryId => _s('category') ?? 'custom';
  String? get folderId => _s('folder');
  String? get banner => _s('banner');
  double get bannerAlign => _d('bannerAlign') ?? 0;
  List<String> get photos => _l('photos');
  String? get icon => _s('icon');
  String? get accentHex => _s('accent');
  String? get description => _s('description');

  // Tracking
  bool get autoDetect => _b('autoDetect', true);
  bool get excludeTracking => _b('excludeTracking', false);

  /// Minutes inside before a visit counts; null follows the device setting.
  int? get minStayMinutes => _i('minStay');
  bool? get confirm => _f['confirm'] is bool ? _f['confirm'] as bool : null;

  // Comfort
  int? get comfort => _i('comfort');
  List<String> get sensory => _l('sensory');
  String? get comfortNotes => _s('comfortNotes');

  // Memories
  String? get journal => _s('journal');
  String? get scrapbookId => _s('scrapbook');

  // Automation
  List<String> get arriveActions => _l('arrive');
  List<String> get leaveActions => _l('leave');
  String? get greeting => _s('greeting');
  String? get arrivalReminder => _s('reminder');
  List<String> get habitIds => _l('habits');

  // Privacy
  bool get hideAddress => _b('hideAddress', false);

  /// Days of visit history to keep for this place; null follows settings.
  int? get retentionDays => _i('retention');

  // People (Relationships hub ids, chosen by hand).
  List<String> get people => _l('people');

  bool get isTracked => hasCoords && autoDetect && !excludeTracking;
}

final placeMetaMapProvider = Provider<Map<String, PlaceMeta>>((ref) {
  final rows =
      ref.watch(trackerKindProvider(TrackerKind.locationPlace)).value ??
      const <TrackerRecord>[];
  final sorted = [...rows]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  final out = <String, PlaceMeta>{};
  for (final r in sorted) {
    final id = r.str('placeId');
    if (id != null) out.putIfAbsent(id, () => PlaceMeta(id, r));
  }
  return out;
});

final placeMetaProvider = Provider.family<PlaceMeta, String>(
  (ref, id) => ref.watch(placeMetaMapProvider)[id] ?? PlaceMeta(id),
);

// ───────────────────────────── Visit details ─────────────────────────────

/// Extra details for one [LocationSession].
class VisitMeta {
  VisitMeta(this.sessionId, [this.record]);
  final String sessionId;
  final TrackerRecord? record;
  Map<String, dynamic> get _f => record?.fields ?? const {};

  /// 'manual', 'auto' (geofence) or 'edited'.
  String get source =>
      _f['source'] is String ? _f['source'] as String : 'manual';
  bool get isAuto => source == 'auto';
  List<String> get headmates => _f['headmates'] is List
      ? [
          for (final x in _f['headmates'] as List)
            if (x is String) x,
        ]
      : const [];
  bool get bookmarked => _f['bookmark'] == true;

  /// GPS accuracy in metres when the visit was detected, if known.
  double? get accuracy =>
      _f['accuracy'] is num ? (_f['accuracy'] as num).toDouble() : null;
  String? get privateNote =>
      _f['private'] is String && (_f['private'] as String).isNotEmpty
      ? _f['private'] as String
      : null;
  double? get lat => _f['lat'] is num ? (_f['lat'] as num).toDouble() : null;
  double? get lng => _f['lng'] is num ? (_f['lng'] as num).toDouble() : null;
}

final visitMetaMapProvider = Provider<Map<String, VisitMeta>>((ref) {
  final rows =
      ref.watch(trackerKindProvider(TrackerKind.locationVisit)).value ??
      const <TrackerRecord>[];
  final out = <String, VisitMeta>{};
  for (final r in rows) {
    final id = r.str('sessionId');
    if (id != null) out.putIfAbsent(id, () => VisitMeta(id, r));
  }
  return out;
});

final visitMetaProvider = Provider.family<VisitMeta, String>(
  (ref, id) => ref.watch(visitMetaMapProvider)[id] ?? VisitMeta(id),
);

// ───────────────────────────── Shared settings ─────────────────────────────

class LocationFolder {
  const LocationFolder(this.id, this.name, this.categoryId);
  final String id;
  final String name;
  final String categoryId;
  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'category': categoryId,
  };
  static LocationFolder? fromJson(Object? j) {
    if (j is! Map || j['id'] is! String || j['name'] is! String) return null;
    return LocationFolder(
      j['id'] as String,
      j['name'] as String,
      j['category'] is String ? j['category'] as String : 'custom',
    );
  }
}

/// Synced settings: custom categories, folders, category banners, order
/// and the history retention.
class LocationSettings {
  LocationSettings([this.record]);
  final TrackerRecord? record;
  Map<String, dynamic> get _f => record?.fields ?? const {};

  List<LocationCategory> get customCategories => [
    for (final j in (_f['categories'] is List ? _f['categories'] as List : []))
      ?LocationCategory.fromJson(j),
  ];
  List<LocationFolder> get folders => [
    for (final j in (_f['folders'] is List ? _f['folders'] as List : []))
      ?LocationFolder.fromJson(j),
  ];
  Map<String, String> get categoryBanners => {
    if (_f['banners'] is Map)
      for (final e in (_f['banners'] as Map).entries)
        if (e.key is String && e.value is String)
          e.key as String: e.value as String,
  };

  /// Category ids in the person's order; unknown ones follow.
  List<String> get categoryOrder => _f['order'] is List
      ? [
          for (final x in _f['order'] as List)
            if (x is String) x,
        ]
      : const [];

  /// Days to keep visit history; 0 keeps everything.
  int get retentionDays =>
      _f['retention'] is num ? (_f['retention'] as num).round() : 0;

  /// Store the coordinates a visit was detected at (off by default).
  bool get storePrecise => _f['precise'] == true;

  /// Visit templates: name + category + emoji for quick place creation.
  List<LocationCategory> get allCategories {
    final all = [...builtinLocationCategories, ...customCategories];
    final order = categoryOrder;
    if (order.isEmpty) return all;
    int rank(LocationCategory c) {
      final i = order.indexOf(c.id);
      return i < 0 ? order.length + all.indexOf(c) : i;
    }

    return all..sort((a, b) => rank(a).compareTo(rank(b)));
  }

  LocationCategory category(String id) => allCategories.firstWhere(
    (c) => c.id == id,
    orElse: () => builtinLocationCategories.last,
  );
}

final locationSettingsProvider = Provider<LocationSettings>((ref) {
  final rows =
      ref.watch(trackerKindProvider(TrackerKind.locationSettings)).value ??
      const <TrackerRecord>[];
  if (rows.isEmpty) return LocationSettings();
  final sorted = [...rows]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  return LocationSettings(sorted.first);
});

// ───────────────────────── Device tracking prefs ─────────────────────────

/// Settings that belong to this phone only (never synced): whether
/// automatic detection is on, notifications, schedule and layout.
class LocationTrackingPrefs {
  const LocationTrackingPrefs({
    this.enabled = false,
    this.autoArrive = true,
    this.autoDepart = true,
    this.confirm = false,
    this.notifyArrive = false,
    this.notifyDepart = false,
    this.hideAddressInNotifications = true,
    this.batterySaver = true,
    this.minStayMinutes = 5,
    this.pausedUntil,
    this.scheduleOn = false,
    this.scheduleStart = 7,
    this.scheduleEnd = 22,
    this.scheduleDays = const [1, 2, 3, 4, 5, 6, 7],
    this.layout = 'list',
    this.mapTiles = false,
    this.collapsed = const [],
  });

  final bool enabled;
  final bool autoArrive;
  final bool autoDepart;
  final bool confirm;
  final bool notifyArrive;
  final bool notifyDepart;
  final bool hideAddressInNotifications;
  final bool batterySaver;
  final int minStayMinutes;
  final DateTime? pausedUntil;
  final bool scheduleOn;
  final int scheduleStart;
  final int scheduleEnd;
  final List<int> scheduleDays;

  /// 'list', 'compact', 'banner' or 'map'.
  final String layout;

  /// Load OpenStreetMap tiles on the map (sends map area requests online).
  final bool mapTiles;
  final List<String> collapsed;

  bool pausedAt(DateTime now) =>
      pausedUntil != null && pausedUntil!.isAfter(now);

  /// Whether [now] falls inside the tracking schedule.
  bool inSchedule(DateTime now) {
    if (!scheduleOn) return true;
    if (!scheduleDays.contains(now.weekday)) return false;
    final h = now.hour;
    return scheduleStart <= scheduleEnd
        ? h >= scheduleStart && h < scheduleEnd
        : h >= scheduleStart || h < scheduleEnd;
  }

  bool activeAt(DateTime now) => enabled && !pausedAt(now) && inSchedule(now);

  Map<String, Object?> toJson() => {
    'enabled': enabled,
    'autoArrive': autoArrive,
    'autoDepart': autoDepart,
    'confirm': confirm,
    'notifyArrive': notifyArrive,
    'notifyDepart': notifyDepart,
    'hideAddress': hideAddressInNotifications,
    'battery': batterySaver,
    'minStay': minStayMinutes,
    'pausedUntil': pausedUntil?.toIso8601String(),
    'scheduleOn': scheduleOn,
    'scheduleStart': scheduleStart,
    'scheduleEnd': scheduleEnd,
    'scheduleDays': scheduleDays,
    'layout': layout,
    'mapTiles': mapTiles,
    'collapsed': collapsed,
  };

  static LocationTrackingPrefs fromJson(Map<String, dynamic> j) {
    bool b(String k, bool d) => j[k] is bool ? j[k] as bool : d;
    int i(String k, int d) => j[k] is num ? (j[k] as num).round() : d;
    return LocationTrackingPrefs(
      enabled: b('enabled', false),
      autoArrive: b('autoArrive', true),
      autoDepart: b('autoDepart', true),
      confirm: b('confirm', false),
      notifyArrive: b('notifyArrive', false),
      notifyDepart: b('notifyDepart', false),
      hideAddressInNotifications: b('hideAddress', true),
      batterySaver: b('battery', true),
      minStayMinutes: i('minStay', 5).clamp(0, 240),
      pausedUntil: DateTime.tryParse('${j['pausedUntil']}'),
      scheduleOn: b('scheduleOn', false),
      scheduleStart: i('scheduleStart', 7).clamp(0, 23),
      scheduleEnd: i('scheduleEnd', 22).clamp(0, 24),
      scheduleDays: j['scheduleDays'] is List
          ? [
              for (final d in j['scheduleDays'] as List)
                if (d is int) d,
            ]
          : const [1, 2, 3, 4, 5, 6, 7],
      layout: j['layout'] is String ? j['layout'] as String : 'list',
      mapTiles: b('mapTiles', false),
      collapsed: j['collapsed'] is List
          ? [
              for (final c in j['collapsed'] as List)
                if (c is String) c,
            ]
          : const [],
    );
  }

  LocationTrackingPrefs copyWith(Map<String, Object?> changes) {
    final j = {...toJson(), ...changes};
    return fromJson(j);
  }
}

const locationPrefsKey = 'prism.locations.tracking.v1';

Future<LocationTrackingPrefs> readLocationPrefs([SharedPreferences? p]) async {
  final prefs = p ?? await SharedPreferences.getInstance();
  final raw = prefs.getString(locationPrefsKey);
  if (raw == null) return const LocationTrackingPrefs();
  try {
    final v = jsonDecode(raw);
    return v is Map<String, dynamic>
        ? LocationTrackingPrefs.fromJson(v)
        : const LocationTrackingPrefs();
  } on FormatException {
    return const LocationTrackingPrefs();
  }
}

class LocationPrefsNotifier extends Notifier<LocationTrackingPrefs> {
  @override
  LocationTrackingPrefs build() {
    _load();
    return const LocationTrackingPrefs();
  }

  bool _loaded = false;
  bool _touched = false;
  bool get loaded => _loaded;

  Future<void> _load() async {
    try {
      final p = await readLocationPrefs();
      _loaded = true;
      // An update made while loading wins over the stored copy.
      if (!_touched) state = p;
    } catch (_) {
      _loaded = true;
    }
  }

  Future<void> update(Map<String, Object?> changes) async {
    _touched = true;
    state = state.copyWith(changes);
    try {
      await (await SharedPreferences.getInstance()).setString(
        locationPrefsKey,
        jsonEncode(state.toJson()),
      );
    } catch (_) {}
  }
}

final locationPrefsProvider =
    NotifierProvider<LocationPrefsNotifier, LocationTrackingPrefs>(
      LocationPrefsNotifier.new,
    );

// ───────────────────────────── Helpers ─────────────────────────────

/// Great-circle distance in metres.
double distanceMetres(double lat1, double lng1, double lat2, double lng2) {
  const r = 6371000.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLng = rad(lng2 - lng1);
  final a =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(rad(lat1)) *
          math.cos(rad(lat2)) *
          math.sin(dLng / 2) *
          math.sin(dLng / 2);
  return 2 * r * math.asin(math.sqrt(a));
}

/// Short human duration: "2h 05m", "14m", "45s".
String shortDuration(Duration d) {
  if (d.inHours > 0) {
    return '${d.inHours}h ${(d.inMinutes % 60).toString().padLeft(2, '0')}m';
  }
  if (d.inMinutes > 0) return '${d.inMinutes}m';
  return '${d.inSeconds}s';
}

/// Writes to place/visit metadata and the shared settings.
class LocationHubActions {
  LocationHubActions(this.ref);
  final Ref ref;
  TrackerNotifier get _t => ref.read(trackerNotifierProvider.notifier);

  Future<void> savePlace(String placeId, Map<String, Object?> changes) async {
    final m = ref.read(placeMetaMapProvider)[placeId];
    if (m?.record == null) {
      await _t.create(
        kind: TrackerKind.locationPlace,
        fields: {
          'placeId': placeId,
          for (final e in changes.entries)
            if (e.value != null) e.key: e.value,
        },
      );
    } else {
      await _t.save(m!.record!.withFields(changes));
    }
  }

  Future<void> saveVisit(
    String sessionId,
    Map<String, Object?> changes, {
    DateTime? at,
  }) async {
    final m = ref.read(visitMetaMapProvider)[sessionId];
    if (m?.record == null) {
      await _t.create(
        kind: TrackerKind.locationVisit,
        occurredAt: at,
        fields: {
          'sessionId': sessionId,
          for (final e in changes.entries)
            if (e.value != null) e.key: e.value,
        },
      );
    } else {
      await _t.save(m!.record!.withFields(changes));
    }
  }

  Future<void> saveSettings(Map<String, Object?> changes) async {
    final s = ref.read(locationSettingsProvider);
    if (s.record == null) {
      await _t.create(
        kind: TrackerKind.locationSettings,
        fields: {
          for (final e in changes.entries)
            if (e.value != null) e.key: e.value,
        },
      );
    } else {
      await _t.save(s.record!.withFields(changes));
    }
  }

  Future<void> addCategory(String name, String emoji) {
    final s = ref.read(locationSettingsProvider);
    final cat = LocationCategory('c-${_uuid.v4()}', emoji, name, name);
    return saveSettings({
      'categories': [
        for (final c in s.customCategories) c.toJson(),
        cat.toJson(),
      ],
    });
  }

  Future<void> removeCategory(String id) {
    final s = ref.read(locationSettingsProvider);
    return saveSettings({
      'categories': [
        for (final c in s.customCategories)
          if (c.id != id) c.toJson(),
      ],
    });
  }

  Future<String> addFolder(String name, String categoryId) async {
    final s = ref.read(locationSettingsProvider);
    final f = LocationFolder(_uuid.v4(), name.trim(), categoryId);
    await saveSettings({
      'folders': [for (final x in s.folders) x.toJson(), f.toJson()],
    });
    return f.id;
  }

  Future<void> removeFolder(String id) async {
    final s = ref.read(locationSettingsProvider);
    await saveSettings({
      'folders': [
        for (final x in s.folders)
          if (x.id != id) x.toJson(),
      ],
    });
    for (final m in ref.read(placeMetaMapProvider).values) {
      if (m.folderId == id) await savePlace(m.placeId, {'folder': null});
    }
  }

  Future<void> setCategoryBanner(String categoryId, String? mediaId) {
    final b = {...ref.read(locationSettingsProvider).categoryBanners};
    if (mediaId == null) {
      b.remove(categoryId);
    } else {
      b[categoryId] = mediaId;
    }
    return saveSettings({'banners': b});
  }

  Future<void> moveCategory(String id, int delta) {
    final ids = [
      for (final c in ref.read(locationSettingsProvider).allCategories) c.id,
    ];
    final i = ids.indexOf(id);
    final j = (i + delta).clamp(0, ids.length - 1);
    if (i < 0 || i == j) return Future.value();
    ids.insert(j, ids.removeAt(i));
    return saveSettings({'order': ids});
  }

  /// Deletes a place, its profile and (optionally) its visit history.
  Future<void> deletePlace(String placeId, {bool history = false}) async {
    final n = ref.read(locationsNotifierProvider.notifier);
    if (history) {
      final sessions = ref.read(locationSessionsProvider).value ?? const [];
      for (final s in sessions.where((s) => s.locationId == placeId)) {
        await deleteVisit(s.id);
      }
    }
    final m = ref.read(placeMetaMapProvider)[placeId];
    if (m?.record != null) await _t.delete(m!.record!.id);
    await n.deleteLocation(placeId);
  }

  Future<void> deleteVisit(String sessionId) async {
    final m = ref.read(visitMetaMapProvider)[sessionId];
    if (m?.record != null) await _t.delete(m!.record!.id);
    await ref.read(locationsNotifierProvider.notifier).deleteSession(sessionId);
  }

  /// Clears every visit and visit detail. Places stay.
  Future<int> clearHistory() async {
    final sessions = [...?ref.read(locationSessionsProvider).value];
    for (final s in sessions) {
      await deleteVisit(s.id);
    }
    return sessions.length;
  }

  /// Removes visits older than the retention window (global, or the
  /// place's own). Returns how many were removed.
  Future<int> applyRetention({DateTime? now, int? globalDays}) async {
    final t = now ?? DateTime.now();
    final global =
        globalDays ?? ref.read(locationSettingsProvider).retentionDays;
    final metas = ref.read(placeMetaMapProvider);
    var removed = 0;
    for (final s in [...?ref.read(locationSessionsProvider).value]) {
      if (s.isActive) continue;
      final days = metas[s.locationId]?.retentionDays ?? global;
      if (days <= 0) continue;
      if (s.endedAt!.isBefore(t.subtract(Duration(days: days)))) {
        await deleteVisit(s.id);
        removed++;
      }
    }
    return removed;
  }

  /// Splits a finished or open visit at [at] into two visits.
  Future<void> splitVisit(LocationSession s, DateTime at) async {
    if (!at.isAfter(s.startedAt)) return;
    if (s.endedAt != null && !at.isBefore(s.endedAt!)) return;
    final n = ref.read(locationsNotifierProvider.notifier);
    final end = s.endedAt;
    await n.saveSession(s.copyWith(endedAt: at));
    if (end == null) {
      await n.startSession(s.locationId, at: at);
    } else {
      await n.addPastSession(
        locationId: s.locationId,
        startedAt: at,
        endedAt: end,
      );
    }
  }

  /// Merges [b] into [a] (same place): one visit spanning both.
  Future<void> mergeVisits(LocationSession a, LocationSession b) async {
    if (a.locationId != b.locationId || a.id == b.id) return;
    final first = a.startedAt.isBefore(b.startedAt) ? a : b;
    final second = identical(first, a) ? b : a;
    final ends = [first.endedAt, second.endedAt];
    final DateTime? end = ends.contains(null)
        ? null
        : (ends[0]!.isAfter(ends[1]!) ? ends[0] : ends[1]);
    final notes = [?first.note, ?second.note];
    final n = ref.read(locationsNotifierProvider.notifier);
    await n.saveSession(
      first.copyWith(
        endedAt: end,
        note: notes.isEmpty ? null : notes.join('\n'),
      ),
    );
    final mb = ref.read(visitMetaMapProvider)[second.id];
    final ma = ref.read(visitMetaMapProvider)[first.id];
    if (mb != null) {
      await saveVisit(first.id, {
        'headmates': {...?ma?.headmates, ...mb.headmates}.toList(),
        if (mb.bookmarked) 'bookmark': true,
      });
    }
    await deleteVisit(second.id);
  }

  /// Adjacent visits at the same place with a gap of at most [gap].
  List<(LocationSession, LocationSession)> duplicates(
    List<LocationSession> sessions, {
    Duration gap = const Duration(minutes: 10),
  }) {
    final sorted = [...sessions]
      ..sort((a, b) => a.startedAt.compareTo(b.startedAt));
    final out = <(LocationSession, LocationSession)>[];
    for (var i = 1; i < sorted.length; i++) {
      final a = sorted[i - 1];
      final b = sorted[i];
      if (a.locationId != b.locationId || a.endedAt == null) continue;
      if (b.startedAt.difference(a.endedAt!) <= gap) out.add((a, b));
    }
    return out;
  }
}

final locationHubActionsProvider = Provider<LocationHubActions>(
  LocationHubActions.new,
);
