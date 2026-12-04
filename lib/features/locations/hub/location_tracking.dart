import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:geolocator/geolocator.dart' as geo;
import 'package:native_geofence/native_geofence.dart' as gf;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:prism_plurality/core/database/database_providers.dart';
import 'package:prism_plurality/core/features/feature_state.dart';
import 'package:prism_plurality/domain/models/location.dart';
import 'package:prism_plurality/features/locations/hub/location_meta.dart';
import 'package:prism_plurality/features/locations/providers/location_providers.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

// Automatic visit logging, built on the operating system's geofencing:
// the phone wakes Prism only when it crosses the edge of a saved place, so
// there is no constant GPS polling. Everything stays on this device.
//
// The background callback can't open the encrypted database, so it only
// appends {place, type, time} to a small queue in SharedPreferences (and
// optionally posts a notification). The app turns the queue into visits
// the next time it runs, which also recovers visits after a restart.

const _queueKey = 'prism.locations.queue.v1';
const _candidatesKey = 'prism.locations.candidates.v1';
const _pendingKey = 'prism.locations.pending.v1';
const _namesKey = 'prism.locations.names.v1';
const _signatureKey = 'prism.locations.signature.v1';
const _notifChannel = 'prism_locations';

/// Two visits at the same place closer than this are treated as one.
const visitRejoinGap = Duration(minutes: 10);

bool get locationTrackingSupported =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

bool get currentPositionSupported =>
    kIsWeb ||
    defaultTargetPlatform == TargetPlatform.android ||
    defaultTargetPlatform == TargetPlatform.iOS ||
    defaultTargetPlatform == TargetPlatform.macOS;

// ───────────────────────── Background callback ─────────────────────────

@pragma('vm:entry-point')
Future<void> prismGeofenceCallback(gf.GeofenceCallbackParams params) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.reload();
  final at = params.triggeredAt ?? DateTime.now();
  final type = params.event.name; // enter | exit | dwell
  final queue = [...?prefs.getStringList(_queueKey)];
  for (final g in params.geofences) {
    queue.add(
      jsonEncode({
        'place': g.id,
        'type': type,
        'at': at.toIso8601String(),
        if (params.location != null) ...{
          'lat': params.location!.latitude,
          'lng': params.location!.longitude,
        },
      }),
    );
  }
  // Keep the queue small: the newest 500 events are plenty.
  final trimmed = queue.length > 500
      ? queue.sublist(queue.length - 500)
      : queue;
  await prefs.setStringList(_queueKey, trimmed);

  final tp = await readLocationPrefs(prefs);
  if (!tp.activeAt(at)) return;
  final arrive = type == 'enter' && tp.notifyArrive;
  final depart = type == 'exit' && tp.notifyDepart;
  if (!arrive && !depart) return;
  try {
    final names = _decodeNames(prefs.getString(_namesKey));
    final plugin = FlutterLocalNotificationsPlugin();
    await plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@drawable/ic_stat_prism'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
    for (final g in params.geofences) {
      final info = names[g.id];
      final name = tp.hideAddressInNotifications ? null : info?['name'];
      final greeting = tp.hideAddressInNotifications ? null : info?['greeting'];
      final reminder = tp.hideAddressInNotifications ? null : info?['reminder'];
      final title = arrive
          ? (name == null ? 'Arrived at a saved place' : 'Arrived: $name')
          : (name == null ? 'Left a saved place' : 'Left: $name');
      await plugin.show(
        id: 7300 + g.id.hashCode.abs() % 500,
        title: title,
        body: arrive && (greeting != null || reminder != null)
            ? [?greeting, ?reminder].join('\n')
            : 'Tap to review it in Locations.',
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            _notifChannel,
            'Locations',
            channelDescription: 'Optional arrival and departure notes',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        payload: 'prism:location:${g.id}',
      );
    }
  } catch (_) {
    // A notification failing must never lose the queued event.
  }
}

Map<String, Map<String, String>> _decodeNames(String? raw) {
  if (raw == null) return const {};
  try {
    final v = jsonDecode(raw);
    if (v is! Map) return const {};
    return {
      for (final e in v.entries)
        if (e.key is String && e.value is Map)
          e.key as String: {
            for (final f in (e.value as Map).entries)
              if (f.key is String && f.value is String)
                f.key as String: f.value as String,
          },
    };
  } on FormatException {
    return const {};
  }
}

// ───────────────────────── Queue model ─────────────────────────

class GeofenceEventRecord {
  const GeofenceEventRecord(
    this.placeId,
    this.type,
    this.at, {
    this.lat,
    this.lng,
  });
  final String placeId;
  final String type;
  final DateTime at;
  final double? lat;
  final double? lng;

  static GeofenceEventRecord? parse(String raw) {
    try {
      final j = jsonDecode(raw);
      if (j is! Map || j['place'] is! String || j['type'] is! String) {
        return null;
      }
      final at = DateTime.tryParse('${j['at']}');
      if (at == null) return null;
      return GeofenceEventRecord(
        j['place'] as String,
        j['type'] as String,
        at,
        lat: j['lat'] is num ? (j['lat'] as num).toDouble() : null,
        lng: j['lng'] is num ? (j['lng'] as num).toDouble() : null,
      );
    } on FormatException {
      return null;
    }
  }
}

/// A detected visit waiting for the person to confirm it.
class PendingVisit {
  const PendingVisit(this.id, this.placeId, this.start, this.end);
  final String id;
  final String placeId;
  final DateTime start;
  final DateTime? end;
  Map<String, Object?> toJson() => {
    'id': id,
    'place': placeId,
    'start': start.toIso8601String(),
    'end': end?.toIso8601String(),
  };
  static PendingVisit? fromJson(Object? j) {
    if (j is! Map || j['place'] is! String) return null;
    final s = DateTime.tryParse('${j['start']}');
    if (s == null) return null;
    return PendingVisit(
      '${j['id'] ?? s.microsecondsSinceEpoch}',
      j['place'] as String,
      s,
      DateTime.tryParse('${j['end']}'),
    );
  }

  PendingVisit ended(DateTime at) => PendingVisit(id, placeId, start, at);
}

/// Something that just happened, shown on the Locations page with the
/// place's shortcuts. It never says how anyone feels or who is fronting.
class LocationMoment {
  const LocationMoment(this.placeId, this.arrived, this.at);
  final String placeId;
  final bool arrived;
  final DateTime at;
}

class LocationMomentNotifier extends Notifier<LocationMoment?> {
  @override
  LocationMoment? build() => null;
  void show(LocationMoment m) => state = m;
  void dismiss() => state = null;
}

final locationMomentProvider =
    NotifierProvider<LocationMomentNotifier, LocationMoment?>(
      LocationMomentNotifier.new,
    );

class PendingVisitsNotifier extends Notifier<List<PendingVisit>> {
  @override
  List<PendingVisit> build() {
    _load();
    return const [];
  }

  bool _touched = false;

  Future<void> _load() async {
    try {
      final p = await SharedPreferences.getInstance();
      if (!_touched) state = _decodePending(p.getString(_pendingKey));
    } catch (_) {}
  }

  Future<void> reload() async {
    _touched = false;
    await _load();
  }

  Future<void> _save(List<PendingVisit> list) async {
    _touched = true;
    state = list;
    try {
      await (await SharedPreferences.getInstance()).setString(
        _pendingKey,
        jsonEncode([for (final v in list) v.toJson()]),
      );
    } catch (_) {}
  }

  Future<void> remove(String id) => _save([
    for (final v in state)
      if (v.id != id) v,
  ]);

  Future<void> clear() => _save(const []);
}

List<PendingVisit> _decodePending(String? raw) {
  if (raw == null) return const [];
  try {
    final v = jsonDecode(raw);
    return v is List
        ? [for (final j in v) ?PendingVisit.fromJson(j)]
        : const [];
  } on FormatException {
    return const [];
  }
}

final pendingVisitsProvider =
    NotifierProvider<PendingVisitsNotifier, List<PendingVisit>>(
      PendingVisitsNotifier.new,
    );

// ───────────────────────── Permission ─────────────────────────

enum TrackingPermission {
  unsupported,
  servicesOff,
  denied,
  foregroundOnly,
  always,
}

Future<TrackingPermission> checkTrackingPermission() async {
  if (!locationTrackingSupported) return TrackingPermission.unsupported;
  try {
    if (!await geo.Geolocator.isLocationServiceEnabled()) {
      return TrackingPermission.servicesOff;
    }
    return switch (await geo.Geolocator.checkPermission()) {
      geo.LocationPermission.always => TrackingPermission.always,
      geo.LocationPermission.whileInUse => TrackingPermission.foregroundOnly,
      _ => TrackingPermission.denied,
    };
  } catch (_) {
    return TrackingPermission.unsupported;
  }
}

/// Asks for location access, step by step. Only called from a button the
/// person pressed after reading what it's for.
Future<TrackingPermission> requestTrackingPermission({
  bool background = true,
}) async {
  if (!locationTrackingSupported) return TrackingPermission.unsupported;
  try {
    if (!await geo.Geolocator.isLocationServiceEnabled()) {
      return TrackingPermission.servicesOff;
    }
    var p = await geo.Geolocator.checkPermission();
    if (p == geo.LocationPermission.denied) {
      p = await geo.Geolocator.requestPermission();
    }
    if (background && p == geo.LocationPermission.whileInUse) {
      // Second step: "Allow all the time" (Android 10+/iOS upgrade).
      p = await geo.Geolocator.requestPermission();
    }
    return switch (p) {
      geo.LocationPermission.always => TrackingPermission.always,
      geo.LocationPermission.whileInUse => TrackingPermission.foregroundOnly,
      _ => TrackingPermission.denied,
    };
  } catch (_) {
    return TrackingPermission.denied;
  }
}

Future<void> openLocationAppSettings() async {
  try {
    await geo.Geolocator.openAppSettings();
  } catch (_) {}
}

/// A one-off position fix for "use my location", the map dot and
/// "Where am I?". Never runs in the background.
Future<geo.Position?> currentPosition({bool precise = true}) async {
  if (!currentPositionSupported) return null;
  try {
    if (!await geo.Geolocator.isLocationServiceEnabled()) return null;
    var p = await geo.Geolocator.checkPermission();
    if (p == geo.LocationPermission.denied) {
      p = await geo.Geolocator.requestPermission();
    }
    if (p == geo.LocationPermission.denied ||
        p == geo.LocationPermission.deniedForever) {
      return null;
    }
    return await geo.Geolocator.getCurrentPosition(
      locationSettings: geo.LocationSettings(
        accuracy: precise
            ? geo.LocationAccuracy.high
            : geo.LocationAccuracy.low,
        timeLimit: const Duration(seconds: 20),
      ),
    );
  } catch (_) {
    try {
      return await geo.Geolocator.getLastKnownPosition();
    } catch (_) {
      return null;
    }
  }
}

// ───────────────────────── Engine ─────────────────────────

class LocationTrackingEngine {
  LocationTrackingEngine(this.ref);
  final Ref ref;
  bool _busy = false;
  bool _initialised = false;

  LocationHubActions get _actions => ref.read(locationHubActionsProvider);

  Future<bool> _init() async {
    if (_initialised) return true;
    try {
      await gf.NativeGeofenceManager.instance.initialize();
      _initialised = true;
    } catch (_) {}
    return _initialised;
  }

  /// Registers one OS geofence per tracked place, or removes them all when
  /// automatic logging is off. Cheap to call: unchanged sets are skipped.
  Future<void> syncGeofences({bool force = false}) async {
    if (!locationTrackingSupported) return;
    final tp = ref.read(locationPrefsProvider);
    final places = await ref.read(savedLocationRepositoryProvider).getAll();
    await ref.read(trackerRecordsProvider.future);
    final metas = ref.read(placeMetaMapProvider);
    final prefs = await SharedPreferences.getInstance();

    final wanted = <SavedLocation, PlaceMeta>{
      if (tp.enabled && ref.read(featureEnabledProvider('locations')))
        for (final p in places)
          if (metas[p.id]?.isTracked ?? false) p: metas[p.id]!,
    };

    // Names for notifications are only kept when the person asked for
    // named notifications; otherwise nothing readable leaves the database.
    final named =
        (tp.notifyArrive || tp.notifyDepart) && !tp.hideAddressInNotifications;
    if (named) {
      await prefs.setString(
        _namesKey,
        jsonEncode({
          for (final e in wanted.entries)
            e.key.id: {
              'name': e.key.name,
              if (e.value.arriveActions.contains('welcome') &&
                  e.value.greeting != null)
                'greeting': e.value.greeting,
              if (e.value.arrivalReminder != null)
                'reminder': e.value.arrivalReminder,
            },
        }),
      );
    } else {
      await prefs.remove(_namesKey);
    }

    final signature = jsonEncode([
      tp.batterySaver,
      tp.minStayMinutes,
      for (final e in wanted.entries)
        [
          e.key.id,
          e.value.lat,
          e.value.lng,
          e.value.radius,
          e.value.minStayMinutes,
        ],
    ]);
    if (!force && prefs.getString(_signatureKey) == signature) return;
    if (!await _init()) return;
    final mgr = gf.NativeGeofenceManager.instance;
    try {
      final registered = await mgr.getRegisteredGeofenceIds();
      final wantedIds = {for (final p in wanted.keys) p.id};
      for (final id in registered) {
        if (!wantedIds.contains(id)) await mgr.removeGeofenceById(id);
      }
      if (wanted.isNotEmpty) {
        final perm = await checkTrackingPermission();
        if (perm != TrackingPermission.always &&
            perm != TrackingPermission.foregroundOnly) {
          return;
        }
      }
      final isAndroid = defaultTargetPlatform == TargetPlatform.android;
      for (final e in wanted.entries) {
        final minStay = e.value.minStayMinutes ?? tp.minStayMinutes;
        await mgr.createGeofence(
          gf.Geofence(
            id: e.key.id,
            location: gf.Location(
              latitude: e.value.lat!,
              longitude: e.value.lng!,
            ),
            radiusMeters: e.value.radius,
            triggers: {
              gf.GeofenceEvent.enter,
              gf.GeofenceEvent.exit,
              if (isAndroid) gf.GeofenceEvent.dwell,
            },
            iosSettings: const gf.IosGeofenceSettings(initialTrigger: true),
            androidSettings: gf.AndroidGeofenceSettings(
              initialTriggers: {gf.GeofenceEvent.enter},
              loiteringDelay: Duration(minutes: minStay.clamp(1, 240)),
              notificationResponsiveness: tp.batterySaver
                  ? const Duration(minutes: 5)
                  : const Duration(seconds: 30),
            ),
          ),
          prismGeofenceCallback,
        );
      }
      await prefs.setString(_signatureKey, signature);
    } catch (_) {
      // Registration fails without permission or Play Services; the
      // settings page shows the permission state so the person can fix it.
    }
  }

  /// Removes every geofence at once ("disable tracking immediately").
  Future<void> stopAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_signatureKey);
    await prefs.remove(_namesKey);
    await prefs.remove(_candidatesKey);
    if (!locationTrackingSupported || !await _init()) return;
    try {
      final mgr = gf.NativeGeofenceManager.instance;
      for (final id in await mgr.getRegisteredGeofenceIds()) {
        await mgr.removeGeofenceById(id);
      }
    } catch (_) {}
  }

  /// Turns queued geofence events into visits. Safe to call often.
  Future<void> processQueue({DateTime? now}) async {
    if (_busy) return;
    _busy = true;
    try {
      await _process(now ?? DateTime.now());
    } finally {
      _busy = false;
    }
  }

  Future<void> _process(DateTime now) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final raw = prefs.getStringList(_queueKey) ?? const <String>[];
    await prefs.setStringList(_queueKey, const []);
    final events = [for (final r in raw) ?GeofenceEventRecord.parse(r)]
      ..sort((a, b) => a.at.compareTo(b.at));

    final candidates = <String, DateTime>{};
    try {
      final j = jsonDecode(prefs.getString(_candidatesKey) ?? '{}');
      if (j is Map) {
        for (final e in j.entries) {
          final t = DateTime.tryParse('${e.value}');
          if (e.key is String && t != null) candidates[e.key as String] = t;
        }
      }
    } on FormatException {
      // start fresh
    }

    final tp = ref.read(locationPrefsProvider);
    final placesById = {
      for (final p in await ref.read(savedLocationRepositoryProvider).getAll())
        p.id: p,
    };
    await ref.read(trackerRecordsProvider.future);
    final metas = ref.read(placeMetaMapProvider);
    final storePrecise = ref.read(locationSettingsProvider).storePrecise;

    Duration minStayFor(String id) =>
        Duration(minutes: metas[id]?.minStayMinutes ?? tp.minStayMinutes);
    bool confirmFor(String id) => metas[id]?.confirm ?? tp.confirm;

    for (final e in events) {
      final place = placesById[e.placeId];
      final meta = metas[e.placeId];
      if (place == null || meta == null || !meta.isTracked) continue;
      if (!tp.enabled || tp.pausedAt(e.at) || !tp.inSchedule(e.at)) continue;
      if (e.type == 'enter' || e.type == 'dwell') {
        if (!tp.autoArrive) continue;
        candidates.putIfAbsent(e.placeId, () => e.at);
        if (e.type == 'dwell') {
          // The OS confirmed the stay: log it straight away.
          final start = candidates.remove(e.placeId)!;
          await _arrive(
            place,
            start,
            confirm: confirmFor(place.id),
            lat: storePrecise ? e.lat : null,
            lng: storePrecise ? e.lng : null,
          );
        }
      } else if (e.type == 'exit') {
        final start = candidates.remove(e.placeId);
        if (start != null) {
          // Left before the minimum stay passed: not a visit.
          if (e.at.difference(start) < minStayFor(e.placeId)) continue;
          await _arrive(place, start, confirm: confirmFor(place.id));
        }
        if (tp.autoDepart) await _depart(place, e.at);
      }
    }

    // Stays that have now lasted long enough become visits.
    for (final id in [...candidates.keys]) {
      final place = placesById[id];
      if (place == null) {
        candidates.remove(id);
        continue;
      }
      if (now.difference(candidates[id]!) >= minStayFor(id)) {
        await _arrive(place, candidates.remove(id)!, confirm: confirmFor(id));
      }
    }

    await prefs.setString(
      _candidatesKey,
      jsonEncode({
        for (final e in candidates.entries) e.key: e.value.toIso8601String(),
      }),
    );
    await _actions.applyRetention(now: now);
  }

  Future<void> _arrive(
    SavedLocation place,
    DateTime at, {
    required bool confirm,
    double? lat,
    double? lng,
  }) async {
    final repo = ref.read(locationSessionRepositoryProvider);
    final sessions = await repo.getAll();
    // Duplicate prevention: already here, or only just left → carry on.
    if (sessions.any((s) => s.isActive && s.locationId == place.id)) return;
    final recent = sessions
        .where(
          (s) =>
              s.locationId == place.id &&
              s.endedAt != null &&
              !s.endedAt!.isAfter(at) &&
              at.difference(s.endedAt!) <= visitRejoinGap,
        )
        .toList();
    if (recent.isNotEmpty) {
      final s = recent.first;
      final open = !sessions.any((o) => o.isActive);
      if (open) {
        await repo.update(
          LocationSession(
            id: s.id,
            locationId: s.locationId,
            startedAt: s.startedAt,
            note: s.note,
            createdAt: s.createdAt,
            modifiedAt: DateTime.now(),
          ),
        );
        return;
      }
    }
    if (confirm) {
      final pending = ref.read(pendingVisitsProvider.notifier);
      final list = ref.read(pendingVisitsProvider);
      if (list.any((v) => v.placeId == place.id && v.end == null)) return;
      await pending._save([
        ...list,
        PendingVisit(
          '${place.id}-${at.millisecondsSinceEpoch}',
          place.id,
          at,
          null,
        ),
      ]);
      return;
    }
    await ref
        .read(locationsNotifierProvider.notifier)
        .startSession(place.id, at: at);
    final created = (await repo.getAll()).firstWhere(
      (s) => s.isActive && s.locationId == place.id,
      orElse: () => LocationSession(
        id: '',
        locationId: place.id,
        startedAt: at,
        createdAt: at,
        modifiedAt: at,
      ),
    );
    if (created.id.isNotEmpty) {
      await _actions.saveVisit(created.id, {
        'source': 'auto',
        'lat': ?lat,
        'lng': ?lng,
      }, at: at);
    }
    ref
        .read(locationMomentProvider.notifier)
        .show(LocationMoment(place.id, true, at));
  }

  Future<void> _depart(SavedLocation place, DateTime at) async {
    // A pending (unconfirmed) visit just gets its end time.
    final list = ref.read(pendingVisitsProvider);
    if (list.any((v) => v.placeId == place.id && v.end == null)) {
      await ref.read(pendingVisitsProvider.notifier)._save([
        for (final v in list)
          v.placeId == place.id && v.end == null ? v.ended(at) : v,
      ]);
      return;
    }
    final repo = ref.read(locationSessionRepositoryProvider);
    for (final s in await repo.getAll()) {
      if (s.isActive && s.locationId == place.id && !at.isBefore(s.startedAt)) {
        await repo.update(s.copyWith(endedAt: at, modifiedAt: DateTime.now()));
        ref
            .read(locationMomentProvider.notifier)
            .show(LocationMoment(place.id, false, at));
      }
    }
  }

  /// Saves a pending visit as a real visit.
  Future<void> confirmPending(PendingVisit v) async {
    final n = ref.read(locationsNotifierProvider.notifier);
    if (v.end == null) {
      await n.startSession(v.placeId, at: v.start);
    } else {
      await n.addPastSession(
        locationId: v.placeId,
        startedAt: v.start,
        endedAt: v.end!,
      );
    }
    final s = (await ref.read(locationSessionRepositoryProvider).getAll())
        .where((s) => s.locationId == v.placeId && s.startedAt == v.start)
        .firstOrNull;
    if (s != null) {
      await _actions.saveVisit(s.id, {'source': 'auto'}, at: v.start);
    }
    await ref.read(pendingVisitsProvider.notifier).remove(v.id);
  }
}

final locationTrackingEngineProvider = Provider<LocationTrackingEngine>(
  LocationTrackingEngine.new,
);

/// Kept alive by the app: processes queued events on start, on resume and
/// every minute while open, and re-registers geofences when places or
/// settings change.
final locationTrackingBootProvider = Provider<void>((ref) {
  if (!locationTrackingSupported) return;
  final engine = ref.read(locationTrackingEngineProvider);
  Timer? debounce;
  void resync() {
    debounce?.cancel();
    debounce = Timer(const Duration(seconds: 2), () {
      if (ref.mounted) engine.syncGeofences();
    });
  }

  ref.listen(locationPrefsProvider, (prev, next) {
    if (prev?.enabled == true && !next.enabled) {
      engine.stopAll();
    } else {
      resync();
    }
  });
  ref.listen(placeMetaMapProvider, (_, _) => resync());
  ref.listen(savedLocationsProvider, (_, _) => resync());

  final first = Timer(const Duration(seconds: 6), () async {
    if (!ref.mounted) return;
    final tp = await readLocationPrefs();
    if (!ref.mounted || !tp.enabled) return;
    await engine.processQueue();
    await engine.syncGeofences();
  });
  final periodic = Timer.periodic(const Duration(minutes: 1), (_) {
    if (ref.mounted && ref.read(locationPrefsProvider).enabled) {
      engine.processQueue();
    }
  });
  final lifecycle = AppLifecycleListener(
    onResume: () {
      if (ref.mounted && ref.read(locationPrefsProvider).enabled) {
        engine.processQueue();
      }
    },
  );
  ref.onDispose(() {
    first.cancel();
    periodic.cancel();
    debounce?.cancel();
    lifecycle.dispose();
  });
});
