import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:health/health.dart';
import 'package:permission_handler/permission_handler.dart';

import 'package:prism_plurality/core/database/database_providers.dart';
import 'package:prism_plurality/core/features/feature_state.dart';
import 'package:prism_plurality/features/cycle/utils/cycle_import.dart';
import 'package:prism_plurality/features/fitness/utils/fitness.dart';
import 'package:prism_plurality/features/fronting/providers/sleep_providers.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

// Why imports used to fail (kept here so it isn't reintroduced):
//
// * On Health Connect the plugin reads a workout's distance, total calories
//   and steps alongside the exercise session. Prism only asked for exercise
//   access, so every workout read hit a SecurityException — which the plugin
//   swallows and turns into an EMPTY list. Workouts never arrived and no
//   error was shown.
// * A partly granted request (e.g. steps allowed, heart rate denied) was
//   stored as "not connected", so nothing synced at all.
// * Calories were read as "active calories", which Samsung Health doesn't
//   write to Health Connect (it writes total calories), so they stayed empty.
// * Daily totals were matched against a list that might not have loaded
//   yet, which could create duplicate days.
//
// Now each category is requested, checked, read and saved on its own, with
// its own progress cursor; results report exactly what came back per type.

/// Categories the user can choose to import.
enum HealthCategory {
  workouts,
  steps,
  distance,
  calories,
  heartRate,
  activeMinutes,
  sleep,
  cycle,
  restingHeartRate,
  hrv,
  bloodOxygen,
  respiratoryRate,
  skinTemperature,
  floors,
  sleepStages,
}

/// Categories added with wearable support; never switched on for people who
/// set up syncing before they existed.
const healthWearableCategories = {
  HealthCategory.restingHeartRate,
  HealthCategory.hrv,
  HealthCategory.bloodOxygen,
  HealthCategory.respiratoryRate,
  HealthCategory.skinTemperature,
  HealthCategory.floors,
  HealthCategory.sleepStages,
};

String healthCategoryText(BuildContext c, HealthCategory k) => switch (k) {
  HealthCategory.workouts => tr(c, 'Workouts & exercise sessions', 'Entrenamientos y sesiones'),
  HealthCategory.steps => tr(c, 'Steps', 'Pasos'),
  HealthCategory.distance => tr(c, 'Distance', 'Distancia'),
  HealthCategory.calories => tr(c, 'Calories burned', 'Calorías quemadas'),
  HealthCategory.heartRate => tr(c, 'Heart rate', 'Frecuencia cardiaca'),
  HealthCategory.activeMinutes => tr(c, 'Active minutes', 'Minutos activos'),
  HealthCategory.sleep => tr(c, 'Sleep (separate opt-in)', 'Sueño (opcional aparte)'),
  HealthCategory.cycle => tr(c, 'Periods (separate opt-in)', 'Periodos (opcional aparte)'),
  HealthCategory.restingHeartRate => tr(c, 'Resting heart rate', 'Frecuencia en reposo'),
  HealthCategory.hrv => tr(c, 'Heart rate variability', 'Variabilidad de la frecuencia'),
  HealthCategory.bloodOxygen => tr(c, 'Blood oxygen', 'Oxígeno en sangre'),
  HealthCategory.respiratoryRate => tr(c, 'Respiratory rate', 'Frecuencia respiratoria'),
  HealthCategory.skinTemperature => tr(c, 'Skin temperature', 'Temperatura de la piel'),
  HealthCategory.floors => tr(c, 'Floors climbed', 'Pisos subidos'),
  HealthCategory.sleepStages => tr(c, 'Sleep stages', 'Fases del sueño'),
};

String healthCategoryWhy(BuildContext c, HealthCategory k) => switch (k) {
  HealthCategory.workouts => tr(
    c,
    'Type, start and end time, duration, distance and calories of each workout.',
    'Tipo, inicio y fin, duración, distancia y calorías de cada entrenamiento.',
  ),
  HealthCategory.steps => tr(c, 'Your daily step count.', 'Tus pasos diarios.'),
  HealthCategory.distance => tr(c, 'Daily distance walked or run.', 'Distancia diaria caminada o corrida.'),
  HealthCategory.calories => tr(
    c,
    'Daily calories burned, as recorded by the source app.',
    'Calorías diarias quemadas, según la app de origen.',
  ),
  HealthCategory.heartRate => tr(c, 'Average heart rate per day.', 'Frecuencia media por día.'),
  HealthCategory.activeMinutes => tr(c, 'Minutes of exercise per day.', 'Minutos de ejercicio al día.'),
  HealthCategory.sleep => tr(
    c,
    'Nightly sleep: totals in Fitness, and each night added to your Sleep log.',
    'Sueño: totales en Ejercicio y cada noche en tu registro de sueño.',
  ),
  HealthCategory.cycle => tr(
    c,
    'Period days and flow, added to Cycle. Days you logged yourself are never overwritten.',
    'Días de periodo y flujo, en Ciclo. Lo que registraste tú nunca se sobrescribe.',
  ),
  HealthCategory.restingHeartRate => tr(
    c,
    'Resting heart rate per day, as your watch or app reports it.',
    'Frecuencia en reposo por día, según tu reloj o app.',
  ),
  HealthCategory.hrv => tr(
    c,
    'Average heart rate variability per day (milliseconds). Shown as recorded, without scores.',
    'Variabilidad media por día (milisegundos). Se muestra tal cual, sin puntuaciones.',
  ),
  HealthCategory.bloodOxygen => tr(
    c,
    'Average blood oxygen per day (%), when your device measures it.',
    'Oxígeno medio por día (%), si tu dispositivo lo mide.',
  ),
  HealthCategory.respiratoryRate => tr(
    c,
    'Average breaths per minute per day, usually measured during sleep.',
    'Respiraciones por minuto de media al día, normalmente durante el sueño.',
  ),
  HealthCategory.skinTemperature => tr(
    c,
    'Overnight skin or wrist temperature, or its change from your baseline.',
    'Temperatura nocturna de piel o muñeca, o su cambio respecto a tu referencia.',
  ),
  HealthCategory.floors => tr(c, 'Floors climbed per day.', 'Pisos subidos al día.'),
  HealthCategory.sleepStages => tr(
    c,
    'Minutes of deep, light, REM and awake time per night.',
    'Minutos de sueño profundo, ligero, REM y despierto por noche.',
  ),
};

/// Types read for a category.
List<HealthDataType> healthTypesFor(HealthCategory c, {required bool ios}) => switch (c) {
  HealthCategory.workouts => [HealthDataType.WORKOUT],
  HealthCategory.steps => [HealthDataType.STEPS],
  HealthCategory.distance => [ios ? HealthDataType.DISTANCE_WALKING_RUNNING : HealthDataType.DISTANCE_DELTA],
  HealthCategory.calories =>
    ios
        ? [HealthDataType.ACTIVE_ENERGY_BURNED]
        : [HealthDataType.TOTAL_CALORIES_BURNED, HealthDataType.ACTIVE_ENERGY_BURNED],
  HealthCategory.heartRate => [HealthDataType.HEART_RATE],
  HealthCategory.activeMinutes => ios ? [HealthDataType.EXERCISE_TIME] : [HealthDataType.WORKOUT],
  HealthCategory.sleep => [ios ? HealthDataType.SLEEP_ASLEEP : HealthDataType.SLEEP_SESSION],
  HealthCategory.cycle => [HealthDataType.MENSTRUATION_FLOW],
  HealthCategory.restingHeartRate => [HealthDataType.RESTING_HEART_RATE],
  HealthCategory.hrv => [
    ios ? HealthDataType.HEART_RATE_VARIABILITY_SDNN : HealthDataType.HEART_RATE_VARIABILITY_RMSSD,
  ],
  HealthCategory.bloodOxygen => [HealthDataType.BLOOD_OXYGEN],
  HealthCategory.respiratoryRate => [HealthDataType.RESPIRATORY_RATE],
  HealthCategory.skinTemperature => [
    ios ? HealthDataType.SLEEP_WRIST_TEMPERATURE : HealthDataType.SKIN_TEMPERATURE,
  ],
  HealthCategory.floors => [HealthDataType.FLIGHTS_CLIMBED],
  HealthCategory.sleepStages => [
    HealthDataType.SLEEP_DEEP,
    HealthDataType.SLEEP_LIGHT,
    HealthDataType.SLEEP_REM,
    HealthDataType.SLEEP_AWAKE,
  ],
};

/// Types that must be granted before a category can be read. On Health
/// Connect a workout read also reads distance, total calories and steps.
List<HealthDataType> requiredTypesFor(HealthCategory c, {required bool ios}) => switch (c) {
  HealthCategory.workouts || HealthCategory.activeMinutes when !ios => [
    HealthDataType.WORKOUT,
    HealthDataType.DISTANCE_DELTA,
    HealthDataType.TOTAL_CALORIES_BURNED,
    HealthDataType.STEPS,
  ],
  HealthCategory.calories when !ios => [HealthDataType.TOTAL_CALORIES_BURNED],
  _ => healthTypesFor(c, ios: ios),
};

/// Prism activity for a platform workout type.
String mapWorkoutActivity(String type) {
  final t = type.toLowerCase();
  if (t.contains('walk')) return 'walk';
  if (t.contains('run') || t.contains('jog')) return 'run';
  if (t.contains('bik') || t.contains('cycl')) return 'cycle';
  if (t.contains('swim')) return 'swim';
  if (t.contains('strength') || t.contains('weight') || t.contains('calisthenics')) return 'strength';
  if (t.contains('yoga') || t.contains('pilates')) return 'yoga';
  if (t.contains('interval') || t.contains('hiit')) return 'hiit';
  if (t.contains('hik')) return 'hike';
  if (t.contains('danc')) return 'dance';
  if (t.contains('climb')) return 'climb';
  if (t.contains('row')) return 'row';
  if (t.contains('stretch') || t.contains('flexibility')) return 'stretch';
  if (const [
    'ball',
    'tennis',
    'soccer',
    'football',
    'hockey',
    'golf',
    'rugby',
    'cricket',
    'badminton',
    'volley',
    'squash',
    'boxing',
    'martial',
    'skat',
    'ski',
    'surf',
  ].any(t.contains)) {
    return 'sports';
  }
  return 'other';
}

/// Friendly names for common source apps (package names otherwise).
String sourceAppName(String raw) {
  const known = {
    'com.sec.android.app.shealth': 'Samsung Health',
    'com.google.android.apps.fitness': 'Google Fit',
    'com.google.android.apps.healthdata': 'Health Connect',
    'com.fitbit.FitbitMobile': 'Fitbit',
    'com.strava': 'Strava',
    'com.garmin.android.apps.connectmobile': 'Garmin Connect',
    'com.huawei.health': 'Huawei Health',
    'com.xiaomi.hm.health': 'Zepp Life',
    'com.ouraring.oura': 'Oura',
  };
  return known[raw] ?? raw;
}

/// Joins sleep segments (Apple Health stores a night as many pieces) into
/// nights: pieces less than an hour apart belong together. Nights shorter
/// than 30 minutes are dropped.
List<(DateTime, DateTime)> mergeSleepSegments(List<(DateTime, DateTime)> segments) {
  final sorted = [
    for (final x in segments)
      if (x.$2.isAfter(x.$1)) x,
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  final out = <(DateTime, DateTime)>[];
  for (final (a, b) in sorted) {
    if (out.isNotEmpty && a.difference(out.last.$2).inMinutes < 60) {
      final last = out.removeLast();
      out.add((last.$1, b.isAfter(last.$2) ? b : last.$2));
    } else {
      out.add((a, b));
    }
  }
  return [
    for (final x in out)
      if (x.$2.difference(x.$1).inMinutes >= 30) x,
  ];
}

/// A workout from a provider or file.
class ImportedWorkout {
  const ImportedWorkout({
    required this.sourceId,
    required this.source,
    required this.activity,
    required this.start,
    required this.end,
    this.distanceKm,
    this.calories,
    this.heartRate,
    this.rawType,
  });
  final String sourceId;
  final String source;
  final String activity;
  final DateTime start;
  final DateTime end;
  final double? distanceKm;
  final int? calories;
  final int? heartRate;
  final String? rawType;
  int get minutes => end.difference(start).inMinutes;
}

/// Splits incoming workouts into new ones and duplicates. A workout is a
/// duplicate when its source id was imported before, or when another
/// workout of the same activity overlaps it almost exactly (the same
/// session synced by two apps, or already logged by hand).
@visibleForTesting
(List<ImportedWorkout> fresh, int duplicates) dedupeWorkouts(
  List<TrackerRecord> existing,
  List<ImportedWorkout> incoming,
) {
  final ids = {for (final r in existing) ?r.str('sourceId')};
  final kept = <ImportedWorkout>[];
  var dups = 0;
  bool overlaps(DateTime s1, int m1, DateTime s2, int m2) =>
      s1.difference(s2).inMinutes.abs() <= 3 && (m1 - m2).abs() <= 3;
  for (final w in incoming) {
    if (ids.contains(w.sourceId)) {
      dups++;
      continue;
    }
    final clash =
        existing.any(
          (r) =>
              r.str(FitField.activity) == w.activity &&
              r.occurredAt != null &&
              overlaps(r.occurredAt!, r.integer(FitField.minutes) ?? 0, w.start, w.minutes),
        ) ||
        kept.any((k) => k.activity == w.activity && overlaps(k.start, k.minutes, w.start, w.minutes));
    if (clash) {
      dups++;
      continue;
    }
    kept.add(w);
    ids.add(w.sourceId);
  }
  return (kept, dups);
}

DateTime _day(DateTime t) => DateTime(t.year, t.month, t.day);

/// Local calendar day key: keeps a day's totals on the same record however
/// the time zone changes later.
String dayKey(DateTime t) {
  final d = t.toLocal();
  return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

/// Picks one source per day for summed metrics so two apps recording the
/// same walk aren't added together: the source with the largest total.
/// Returns (value, source).
///
/// When [priority] lists source names (as shown to the person), the first
/// listed source that has data wins instead.
(double, String)? pickDailySource(Map<String, double> bySource, {List<String> priority = const []}) {
  if (bySource.isEmpty) return null;
  for (final p in priority) {
    for (final e in bySource.entries) {
      if (sourceAppName(e.key) == p && e.value > 0) return (e.value, e.key);
    }
  }
  final best = bySource.entries.reduce((a, b) => b.value > a.value ? b : a);
  return (best.value, best.key);
}

/// Averages instant readings (heart rate, oxygen…) per day. Readings from
/// different sources are never mixed: the priority source wins, otherwise
/// the source with the most readings that day.
Map<String, (double, String, int)> averagePerDay(
  Iterable<(DateTime at, String source, double value)> readings, {
  List<String> priority = const [],
}) {
  final per = <String, Map<String, (double, int)>>{};
  for (final (at, src, v) in readings) {
    final m = per.putIfAbsent(dayKey(at), () => {});
    final c = m[src] ?? (0.0, 0);
    m[src] = (c.$1 + v, c.$2 + 1);
  }
  final out = <String, (double, String, int)>{};
  for (final e in per.entries) {
    MapEntry<String, (double, int)>? pick;
    for (final p in priority) {
      pick ??= e.value.entries.where((x) => sourceAppName(x.key) == p).firstOrNull;
    }
    pick ??= e.value.entries.reduce((a, b) => b.value.$2 > a.value.$2 ? b : a);
    out[e.key] = (pick.value.$1 / pick.value.$2, pick.key, pick.value.$2);
  }
  return out;
}

/// One past sync, kept in settings for the sync history list.
class HealthSyncLog {
  const HealthSyncLog(this.j);
  final Map j;
  DateTime? get at => DateTime.tryParse('${j['at'] ?? ''}');
  String get status => '${j['status'] ?? 'ok'}';
  int get created => (j['created'] as num?)?.toInt() ?? 0;
  int get updated => (j['updated'] as num?)?.toInt() ?? 0;
  int get duplicates => (j['dups'] as num?)?.toInt() ?? 0;
  int get days => (j['days'] as num?)?.toInt() ?? 0;
  String? get error => j['error'] as String?;
  String get trigger => '${j['trigger'] ?? 'manual'}';
  Map<String, String> get categories => {
    for (final e in ((j['cats'] as Map?) ?? const {}).entries) '${e.key}': '${e.value}',
  };
}

/// What Prism has seen from one source app or device.
class HealthSourceInfo {
  const HealthSourceInfo(this.name, this.j);
  final String name;
  final Map j;
  String? get raw => j['raw'] as String?;
  List<String> get metrics => [for (final m in (j['metrics'] as List?) ?? const []) '$m'];
  List<String> get devices => [for (final m in (j['devices'] as List?) ?? const []) '$m'];
  DateTime? get lastSeen => DateTime.tryParse('${j['last'] ?? ''}');
  int get records => (j['n'] as num?)?.toInt() ?? 0;
}

/// One value per metric for a day covered by several imports (live sync and
/// files): the largest, matching [pickDailySource].
Map<String, num?> mergeDailyRows(Iterable<TrackerRecord> rows) {
  const fields = [
    'steps',
    'distanceKm',
    'calories',
    'activeMinutes',
    'heartRateAvg',
    'sleepMinutes',
    'restingHr',
    'hrvMs',
    'spo2',
    'respRate',
    'skinTemp',
    'floors',
    'sleepDeep',
    'sleepLight',
    'sleepRem',
    'sleepAwake',
  ];
  final out = <String, num?>{};
  for (final f in fields) {
    num? best;
    for (final r in rows) {
      final v = r.fields[f];
      if (v is num && (best == null || v > best)) best = v;
    }
    out[f] = best;
  }
  return out;
}

/// Talks to Health Connect / HealthKit. Swapped for a fake in tests.
abstract class HealthGateway {
  bool get supported;
  bool get ios;
  Future<String> availability(); // available, notInstalled, updateRequired, unsupported
  Future<void> install();
  Future<bool> request(List<HealthDataType> types);

  /// True/false where the platform says; null where it won't tell (iOS
  /// never reveals read access).
  Future<bool?> has(List<HealthDataType> types);
  Future<bool> requestHistory();
  Future<void> revoke();
  Future<List<HealthDataPoint>> read(List<HealthDataType> types, DateTime from, DateTime to);
  Future<int?> steps(DateTime from, DateTime to);
}

class PluginHealthGateway implements HealthGateway {
  final Health _h = Health();
  bool _configured = false;
  Future<void> _cfg() async {
    if (_configured) return;
    await _h.configure();
    _configured = true;
  }

  @override
  bool get supported => !kIsWeb && (Platform.isAndroid || Platform.isIOS);
  @override
  bool get ios => !kIsWeb && Platform.isIOS;

  @override
  Future<String> availability() async {
    if (!supported) return 'unsupported';
    if (ios) return 'available';
    await _cfg();
    final s = await _h.getHealthConnectSdkStatus();
    return switch (s) {
      HealthConnectSdkStatus.sdkAvailable => 'available',
      HealthConnectSdkStatus.sdkUnavailableProviderUpdateRequired => 'updateRequired',
      _ => 'notInstalled',
    };
  }

  @override
  Future<void> install() async {
    await _cfg();
    await _h.installHealthConnect();
  }

  @override
  Future<bool> request(List<HealthDataType> types) async {
    await _cfg();
    if (!ios && types.any((t) => t == HealthDataType.STEPS || t == HealthDataType.WORKOUT)) {
      await Permission.activityRecognition.request();
    }
    return _h.requestAuthorization(types, permissions: [for (final _ in types) HealthDataAccess.READ]);
  }

  @override
  Future<bool?> has(List<HealthDataType> types) async {
    await _cfg();
    return _h.hasPermissions(types, permissions: [for (final _ in types) HealthDataAccess.READ]);
  }

  @override
  Future<bool> requestHistory() async {
    if (ios) return true;
    await _cfg();
    try {
      if (!await _h.isHealthDataHistoryAvailable()) return false;
      if (await _h.isHealthDataHistoryAuthorized()) return true;
      return await _h.requestHealthDataHistoryAuthorization();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> revoke() async {
    await _cfg();
    if (!ios) await _h.revokePermissions();
  }

  @override
  Future<List<HealthDataPoint>> read(List<HealthDataType> types, DateTime from, DateTime to) async {
    await _cfg();
    final pts = await _h.getHealthDataFromTypes(types: types, startTime: from, endTime: to);
    return _h.removeDuplicates(pts);
  }

  @override
  Future<int?> steps(DateTime from, DateTime to) async {
    await _cfg();
    return _h.getTotalStepsInInterval(from, to);
  }
}

final healthGatewayProvider = Provider<HealthGateway>((ref) => PluginHealthGateway());

/// Per-category outcome of the last sync.
class CategoryResult {
  const CategoryResult({
    required this.status,
    this.created = 0,
    this.updated = 0,
    this.duplicates = 0,
    this.error,
  });

  /// ok, empty, failed, denied
  final String status;
  final int created;
  final int updated;
  final int duplicates;
  final String? error;

  Map<String, Object?> toJson() =>
      {'status': status, 'created': created, 'updated': updated, 'duplicates': duplicates, 'error': error}
        ..removeWhere((k, v) => v == null);
  static CategoryResult fromJson(Map j) => CategoryResult(
    status: (j['status'] as String?) ?? 'ok',
    created: (j['created'] as num?)?.toInt() ?? 0,
    updated: (j['updated'] as num?)?.toInt() ?? 0,
    duplicates: (j['duplicates'] as num?)?.toInt() ?? 0,
    error: j['error'] as String?,
  );
}

/// Integration settings (one synced record).
class HealthSettings {
  const HealthSettings([this.r]);
  final TrackerRecord? r;
  Map<String, dynamic> get f => r?.fields ?? const {};
  bool get connected => f['connected'] == true;
  bool get autoSync => f['autoSync'] != false;
  bool get assistantSeen => f['assistantSeen'] == true;
  String? get defaultAlter => f['defaultAlter'] as String?;
  Set<HealthCategory> get categories {
    final raw = f['categories'];
    if (raw is! List)
      return {
        HealthCategory.workouts,
        HealthCategory.steps,
        HealthCategory.distance,
        HealthCategory.calories,
        HealthCategory.activeMinutes,
      };
    return {
      for (final c in HealthCategory.values)
        if (raw.contains(c.name)) c,
    };
  }

  Set<HealthCategory> _set(String key) => {
    for (final c in HealthCategory.values)
      if ((f[key] as List?)?.contains(c.name) ?? false) c,
  };

  /// Categories the platform confirmed as allowed / refused.
  Set<HealthCategory> get granted => _set('granted');
  Set<HealthCategory> get denied => _set('denied');

  /// Days of history for the first import.
  int get historyDays => (f['historyDays'] as num?)?.toInt() ?? 30;

  DateTime? get lastSync => DateTime.tryParse('${f['lastSync'] ?? ''}');
  DateTime? get lastAttempt => DateTime.tryParse('${f['lastAttempt'] ?? ''}');
  String? get lastError => f['lastError'] as String?;
  int get imported => (f['imported'] as num?)?.toInt() ?? 0;
  int get duplicates => (f['duplicates'] as num?)?.toInt() ?? 0;
  List<String> get sourcesSeen => [for (final s in (f['sources'] as List?) ?? const []) sourceAppName('$s')];

  /// Source names in the order the person prefers them when two apps
  /// report the same metric for the same day.
  List<String> get priority => [for (final s in (f['priority'] as List?) ?? const []) '$s'];

  /// Sync automatically when Prism opens (and every 30 minutes while open).
  bool get syncOnOpen => f['syncOnOpen'] != false;

  List<HealthSyncLog> get history => [
    for (final h in (f['history'] as List?) ?? const [])
      if (h is Map) HealthSyncLog(h),
  ];

  List<HealthSourceInfo> get sourceInfo => [
    for (final e in ((f['sourceInfo'] as Map?) ?? const {}).entries)
      if (e.value is Map) HealthSourceInfo('${e.key}', e.value as Map),
  ]..sort((a, b) => (b.lastSeen ?? DateTime(0)).compareTo(a.lastSeen ?? DateTime(0)));

  /// Where each category got to (only advanced after its data is saved).
  DateTime? cursor(HealthCategory c) => DateTime.tryParse('${(f['cursors'] as Map?)?[c.name] ?? ''}');

  Map<HealthCategory, CategoryResult> get lastResults => {
    for (final c in HealthCategory.values)
      if ((f['lastResult'] as Map?)?[c.name] is Map)
        c: CategoryResult.fromJson((f['lastResult'] as Map)[c.name] as Map),
  };
}

final healthSettingsProvider = Provider<HealthSettings>((ref) {
  final rows = ref.watch(trackerKindProvider(TrackerKind.fitnessSource)).value ?? const <TrackerRecord>[];
  return HealthSettings(_settingsRow(rows));
});

TrackerRecord? _settingsRow(Iterable<TrackerRecord> rows) {
  final list = [
    for (final r in rows)
      if (r.kind == TrackerKind.fitnessSource && r.title == 'health') r,
  ]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  if (list.isNotEmpty) return list.first;
  final any = [
    for (final r in rows)
      if (r.kind == TrackerKind.fitnessSource && r.str('fileSource') == null) r,
  ]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  return any.firstOrNull;
}

/// Result of one sync.
class HealthSyncResult {
  const HealthSyncResult({
    this.workouts = 0,
    this.updated = 0,
    this.duplicates = 0,
    this.days = 0,
    this.error,
    this.byCategory = const {},
  });
  final int workouts;
  final int updated;
  final int duplicates;
  final int days;
  final String? error;
  final Map<HealthCategory, CategoryResult> byCategory;
  bool get partial =>
      byCategory.values.any((r) => r.status == 'failed' || r.status == 'denied') &&
      byCategory.values.any((r) => r.status == 'ok' || r.status == 'empty');
}

/// Writes imported workouts and daily totals idempotently. Shared by live
/// sync and file import.
class FitnessWriter {
  FitnessWriter(this.ref);
  final Ref ref;
  TrackerNotifier get _t => ref.read(trackerNotifierProvider.notifier);

  Future<List<TrackerRecord>> _all() => ref.read(trackerRecordRepositoryProvider).getAll();

  /// Upserts workouts. A workout with a known source id is updated when the
  /// provider changed it (unless edited by hand in Prism); an almost
  /// identical session from another source is skipped as a duplicate.
  Future<(int created, int updated, int duplicates)> upsertWorkouts(
    List<ImportedWorkout> incoming, {
    required String platform,
    String? memberId,
  }) async {
    final existing = [
      for (final r in await _all())
        if (r.kind == TrackerKind.fitnessWorkout) r,
    ];
    final byId = {
      for (final r in existing)
        if (r.str('sourceId') != null) r.str('sourceId')!: r,
    };
    var created = 0, updated = 0, dups = 0;
    final fresh = <ImportedWorkout>[];
    for (final w in incoming) {
      final prev = byId[w.sourceId];
      if (prev == null) {
        fresh.add(w);
        continue;
      }
      final changed =
          prev.integer(FitField.minutes) != w.minutes ||
          prev.occurredAt?.toUtc() != w.start.toUtc() ||
          (w.distanceKm != null &&
              (prev.number(FitField.distanceKm) ?? -1) != double.parse(w.distanceKm!.toStringAsFixed(2))) ||
          (w.calories != null && prev.integer(FitField.calories) != w.calories);
      if (!changed || prev.flag('manualEdit')) {
        dups++;
        continue;
      }
      await _t.save(
        prev.copyWith(occurredAt: w.start, endedAt: w.end).withFields(_workoutFields(w, platform)),
      );
      updated++;
    }
    final (keep, d) = dedupeWorkouts(existing, fresh);
    dups += d;
    for (final w in keep) {
      await _t.create(
        kind: TrackerKind.fitnessWorkout,
        occurredAt: w.start,
        endedAt: w.end,
        memberId: memberId,
        fields: _workoutFields(w, platform),
      );
      created++;
    }
    return (created, updated, dups);
  }

  Map<String, Object?> _workoutFields(ImportedWorkout w, String platform) => {
    FitField.activity: w.activity,
    FitField.minutes: w.minutes,
    FitField.distanceKm: w.distanceKm == null ? null : double.parse(w.distanceKm!.toStringAsFixed(2)),
    FitField.calories: w.calories,
    'imported': true,
    'source': sourceAppName(w.source),
    'sourceId': w.sourceId,
    'sourceType': w.rawType,
    'platform': platform,
  };

  /// Merges daily values (field → value) into one record per local day and
  /// platform. Only the given fields change, so a failed category never
  /// wipes another's numbers.
  Future<int> upsertDaily(
    Map<String, Map<String, Object?>> byDay, {
    required String platform,
    String? memberId,
  }) async {
    if (byDay.isEmpty) return 0;
    final existing = <String, TrackerRecord>{};
    for (final r in await _all()) {
      if (r.kind != TrackerKind.fitnessDaily) continue;
      if ((r.str('platform') ?? platform) != platform) continue;
      final k = r.str('dayKey') ?? (r.occurredAt == null ? null : dayKey(r.occurredAt!));
      if (k != null) existing.putIfAbsent(k, () => r);
    }
    var n = 0;
    for (final e in byDay.entries) {
      final values = {...e.value}..removeWhere((k, v) => v == null);
      if (values.isEmpty) continue;
      final prev = existing[e.key];
      final parts = e.key.split('-').map(int.parse).toList();
      if (prev == null) {
        await _t.create(
          kind: TrackerKind.fitnessDaily,
          occurredAt: DateTime(parts[0], parts[1], parts[2]),
          memberId: memberId,
          fields: {...values, 'dayKey': e.key, 'platform': platform},
        );
      } else {
        await _t.save(prev.withFields({...values, 'dayKey': e.key}));
      }
      n++;
    }
    return n;
  }
}

final fitnessWriterProvider = Provider<FitnessWriter>(FitnessWriter.new);

class HealthSyncService {
  HealthSyncService(this.ref);
  final Ref ref;
  HealthGateway get _g => ref.read(healthGatewayProvider);
  TrackerNotifier get _t => ref.read(trackerNotifierProvider.notifier);
  FitnessWriter get _w => ref.read(fitnessWriterProvider);
  bool _running = false;

  String get _platform => _g.ios ? 'healthkit' : 'healthconnect';

  /// Settings read from storage (not from a stream that may not have
  /// delivered yet).
  Future<HealthSettings> _settingsNow() async =>
      HealthSettings(_settingsRow(await ref.read(trackerRecordRepositoryProvider).getAll()));

  Future<void> saveSettings(Map<String, Object?> changes) async {
    final s = (await _settingsNow()).r;
    if (s == null) {
      await _t.create(kind: TrackerKind.fitnessSource, title: 'health', fields: changes);
    } else {
      await _t.save(s.withFields(changes));
    }
  }

  List<HealthDataType> typesFor(Set<HealthCategory> cats) => {
    for (final c in cats) ...healthTypesFor(c, ios: _g.ios),
    for (final c in cats) ...requiredTypesFor(c, ios: _g.ios),
  }.toList();

  /// Asks for read access to [cats], then checks each category: a partial
  /// grant still connects, syncing what was allowed.
  Future<bool> connect(Set<HealthCategory> cats, {int? historyDays}) async {
    await _g.request(typesFor(cats));
    final granted = <HealthCategory>{}, denied = <HealthCategory>{};
    for (final c in cats) {
      final ok = await _g.has(requiredTypesFor(c, ios: _g.ios));
      if (ok == false) {
        denied.add(c);
      } else {
        granted.add(c);
      }
    }
    if ((historyDays ?? 30) > 30 && granted.isNotEmpty) await _g.requestHistory();
    final connected = granted.isNotEmpty;
    await saveSettings({
      'connected': connected,
      'categories': [for (final c in cats) c.name],
      'granted': [for (final c in granted) c.name],
      'denied': [for (final c in denied) c.name],
      'historyDays': ?historyDays,
      'lastError': connected ? null : 'denied',
    });
    return connected;
  }

  /// Stops syncing and (on Android) revokes Prism's Health Connect access.
  /// Imported records stay unless removed separately.
  Future<void> disconnect() async {
    try {
      await _g.revoke();
    } catch (_) {}
    await saveSettings({'connected': false, 'granted': const <String>[], 'cursors': null});
  }

  /// Imports new data. Each category is read and saved on its own; its
  /// cursor only moves forward once its records are stored.
  Future<HealthSyncResult> sync({DateTime? now, bool force = false, String trigger = 'manual'}) async {
    if (_running) return const HealthSyncResult();
    final s = await _settingsNow();
    if (!s.connected || !isFeatureOn(ref, 'healthIntegration') || !isFeatureOn(ref, 'fitness'))
      return const HealthSyncResult();
    _running = true;
    final end = now ?? DateTime.now();
    final ios = _g.ios;
    final results = <HealthCategory, CategoryResult>{};
    final cursors = Map<String, Object?>.of((s.f['cursors'] as Map?)?.cast<String, Object?>() ?? const {});
    final sources = {...((s.f['sources'] as List?) ?? const []).map((e) => '$e')};
    final info = <String, Map<String, Object?>>{
      for (final e in ((s.f['sourceInfo'] as Map?) ?? const {}).entries)
        if (e.value is Map) '${e.key}': Map<String, Object?>.from(e.value as Map),
    };
    void seen(HealthDataPoint p, String metric) {
      final name = sourceAppName(p.sourceName);
      if (name.trim().isEmpty) return;
      final m = info.putIfAbsent(name, () => {'raw': p.sourceName});
      final metrics = {...((m['metrics'] as List?) ?? const []).map((e) => '$e'), metric};
      m['metrics'] = metrics.toList()..sort();
      final model = p.deviceModel?.trim();
      if (model != null && model.isNotEmpty) {
        m['devices'] = {...((m['devices'] as List?) ?? const []).map((e) => '$e'), model}.toList();
      }
      final at = p.dateTo.toUtc().toIso8601String();
      if ('${m['last'] ?? ''}'.compareTo(at) < 0) m['last'] = at;
      m['n'] = ((m['n'] as num?) ?? 0) + 1;
    }

    final priority = s.priority;
    var created = 0, updated = 0, dups = 0, days = 0;
    try {
      await saveSettings({'lastAttempt': end.toIso8601String()});

      // Re-check access so a permission revoked in system settings shows up.
      final denied = <HealthCategory>{...s.denied};
      for (final c in s.categories) {
        try {
          final ok = await _g.has(requiredTypesFor(c, ios: ios));
          if (ok == false) {
            denied.add(c);
          } else if (ok == true) {
            denied.remove(c);
          }
        } catch (_) {}
      }

      DateTime startFor(HealthCategory c) {
        final cur = s.cursor(c);
        if (cur == null || force) return _day(end).subtract(Duration(days: s.historyDays));
        return _day(cur).subtract(const Duration(days: 1));
      }

      Future<void> run(HealthCategory c, Future<CategoryResult> Function(DateTime from) body) async {
        if (!s.categories.contains(c)) return;
        if (denied.contains(c)) {
          results[c] = const CategoryResult(status: 'denied');
          return;
        }
        try {
          final r = await body(startFor(c));
          results[c] = r;
          cursors[c.name] = end.toIso8601String();
        } catch (e) {
          results[c] = CategoryResult(status: 'failed', error: _short(e));
        }
      }

      final workouts = <ImportedWorkout>[];
      Future<void> readWorkouts(DateTime from) async {
        if (workouts.isNotEmpty) return;
        for (final p in await _g.read([HealthDataType.WORKOUT], from, end)) {
          final v = p.value;
          if (v is! WorkoutHealthValue) continue;
          sources.add(p.sourceName);
          seen(p, 'workouts');
          final dist = v.totalDistance == null
              ? null
              : switch (v.totalDistanceUnit) {
                  HealthDataUnit.MILE => v.totalDistance! * 1.609344,
                  _ => v.totalDistance! / 1000,
                };
          workouts.add(
            ImportedWorkout(
              sourceId: '$_platform:${p.uuid}',
              source: p.sourceName,
              activity: mapWorkoutActivity(v.workoutActivityType.name),
              rawType: v.workoutActivityType.name,
              start: p.dateFrom.toLocal(),
              end: p.dateTo.toLocal(),
              distanceKm: dist == null || dist <= 0 ? null : dist,
              calories: v.totalEnergyBurned == null || v.totalEnergyBurned! <= 0 ? null : v.totalEnergyBurned,
            ),
          );
        }
      }

      await run(HealthCategory.workouts, (from) async {
        await readWorkouts(from);
        if (workouts.isEmpty) return const CategoryResult(status: 'empty');
        final (cr, up, du) = await _w.upsertWorkouts(workouts, platform: _platform, memberId: s.defaultAlter);
        created += cr;
        updated += up;
        dups += du;
        return CategoryResult(status: 'ok', created: cr, updated: up, duplicates: du);
      });

      Future<CategoryResult> saveDaily(Map<String, Map<String, Object?>> byDay) async {
        if (byDay.isEmpty) return const CategoryResult(status: 'empty');
        final n = await _w.upsertDaily(byDay, platform: _platform, memberId: s.defaultAlter);
        days += n;
        return CategoryResult(status: 'ok', updated: n);
      }

      await run(HealthCategory.steps, (from) async {
        // The platform's aggregate already resolves overlapping sources.
        final byDay = <String, Map<String, Object?>>{};
        for (var d = _day(from); !d.isAfter(end); d = DateTime(d.year, d.month, d.day + 1)) {
          final next = DateTime(d.year, d.month, d.day + 1);
          final n = await _g.steps(d, next.isAfter(end) ? end : next);
          if (n != null && n > 0)
            byDay[dayKey(d)] = {'steps': n, 'stepsSource': ios ? 'Apple Health' : 'Health Connect'};
        }
        return saveDaily(byDay);
      });

      Future<Map<String, Map<String, Object?>>> summed(
        List<HealthDataType> types,
        DateTime from,
        String field,
        double Function(NumericHealthValue v, HealthDataUnit unit) value, {
        int digits = 0,
      }) async {
        final perDay = <String, Map<String, double>>{};
        for (final p in await _g.read(types, from, end)) {
          final v = p.value;
          if (v is! NumericHealthValue) continue;
          sources.add(p.sourceName);
          seen(p, field);
          final k = dayKey(p.dateFrom);
          final m = perDay.putIfAbsent(k, () => {});
          m[p.sourceName] = (m[p.sourceName] ?? 0) + value(v, p.unit);
        }
        return {
          for (final e in perDay.entries)
            if (pickDailySource(e.value, priority: priority) case (final total, final src) when total > 0)
              e.key: {
                field: digits == 0 ? total.round() : double.parse(total.toStringAsFixed(digits)),
                '${field}Source': sourceAppName(src),
              },
        };
      }

      Future<Map<String, Map<String, Object?>>> averaged(
        List<HealthDataType> types,
        DateTime from,
        String field,
        double Function(double v, HealthDataUnit unit) value, {
        int digits = 0,
        Map<String, Object?> extra = const {},
      }) async {
        final readings = <(DateTime, String, double)>[];
        for (final p in await _g.read(types, from, end)) {
          final v = p.value;
          if (v is! NumericHealthValue) continue;
          sources.add(p.sourceName);
          seen(p, field);
          readings.add((p.dateFrom, p.sourceName, value(v.numericValue.toDouble(), p.unit)));
        }
        return {
          for (final e in averagePerDay(readings, priority: priority).entries)
            e.key: {
              field: digits == 0 ? e.value.$1.round() : double.parse(e.value.$1.toStringAsFixed(digits)),
              '${field}Source': sourceAppName(e.value.$2),
              ...extra,
            },
        };
      }

      await run(
        HealthCategory.distance,
        (from) async => saveDaily(
          await summed(
            healthTypesFor(HealthCategory.distance, ios: ios),
            from,
            'distanceKm',
            (v, u) => switch (u) {
              HealthDataUnit.MILE => v.numericValue * 1.609344,
              _ => v.numericValue / 1000,
            },
            digits: 2,
          ),
        ),
      );

      await run(HealthCategory.calories, (from) async {
        // Samsung Health writes total calories; others may write active.
        var byDay = await summed(
          ios ? [HealthDataType.ACTIVE_ENERGY_BURNED] : [HealthDataType.TOTAL_CALORIES_BURNED],
          from,
          'calories',
          (v, u) => u == HealthDataUnit.JOULE ? v.numericValue / 4184 : v.numericValue.toDouble(),
        );
        if (byDay.isEmpty && !ios)
          byDay = await summed(
            [HealthDataType.ACTIVE_ENERGY_BURNED],
            from,
            'calories',
            (v, u) => v.numericValue.toDouble(),
          );
        return saveDaily(byDay);
      });

      await run(HealthCategory.heartRate, (from) async {
        return saveDaily(await averaged([HealthDataType.HEART_RATE], from, 'heartRateAvg', (v, _) => v));
      });

      await run(HealthCategory.activeMinutes, (from) async {
        if (ios)
          return saveDaily(
            await summed(
              [HealthDataType.EXERCISE_TIME],
              from,
              'activeMinutes',
              (v, u) => v.numericValue.toDouble(),
            ),
          );
        await readWorkouts(from);
        final perDay = <String, int>{};
        for (final w in workouts) {
          final k = dayKey(w.start);
          perDay[k] = (perDay[k] ?? 0) + w.minutes;
        }
        return saveDaily({
          for (final e in perDay.entries) e.key: {'activeMinutes': e.value},
        });
      });

      await run(HealthCategory.sleep, (from) async {
        final perDay = <String, Map<String, double>>{};
        final sleepPoints = await _g.read(healthTypesFor(HealthCategory.sleep, ios: ios), from, end);
        for (final p in sleepPoints) {
          final k = dayKey(p.dateTo);
          final m = perDay.putIfAbsent(k, () => {});
          m[p.sourceName] = (m[p.sourceName] ?? 0) + p.dateTo.difference(p.dateFrom).inMinutes;
          sources.add(p.sourceName);
          seen(p, 'sleepMinutes');
        }
        // Each night also goes into the Sleep log, unless a night that
        // overlaps it is already there (logged by hand or imported before).
        var nights = 0;
        if (s.f['sleepToLog'] != false) {
          try {
            final segments = [for (final p in sleepPoints) (p.dateFrom.toLocal(), p.dateTo.toLocal())];
            final existing = await ref
                .read(frontingSessionRepositoryProvider)
                .watchRecentSleepSessions(limit: 400)
                .first;
            final taken = [for (final x in existing) (x.startTime, x.endTime ?? x.startTime)];
            for (final (a, b) in mergeSleepSegments(segments)) {
              if (taken.any((t) => a.isBefore(t.$2) && b.isAfter(t.$1))) continue;
              await ref
                  .read(sleepNotifierProvider.notifier)
                  .logHistoricalSleep(startTime: a, endTime: b, notes: 'Imported from health data');
              taken.add((a, b));
              nights++;
            }
          } catch (_) {}
        }
        final daily = await saveDaily({
          for (final e in perDay.entries)
            if (pickDailySource(e.value, priority: priority) case (final total, final src))
              e.key: {'sleepMinutes': total.round(), 'sleepMinutesSource': sourceAppName(src)},
        });
        return nights == 0
            ? daily
            : CategoryResult(
                status: 'ok',
                created: daily.created + nights,
                updated: daily.updated,
                duplicates: daily.duplicates,
              );
      });

      await run(HealthCategory.cycle, (from) async {
        final days = <String, ImportedCycleDay>{};
        for (final p in await _g.read([HealthDataType.MENSTRUATION_FLOW], from, end)) {
          final v = p.value;
          if (v is! MenstruationFlowHealthValue) continue;
          final flow = switch (v.flow) {
            MenstrualFlow.spotting => 1,
            MenstrualFlow.light => 2,
            MenstrualFlow.medium || MenstrualFlow.unspecified || null => 3,
            MenstrualFlow.heavy => 4,
            MenstrualFlow.none => 0,
          };
          if (flow == 0) continue;
          sources.add(p.sourceName);
          seen(p, 'cycle');
          final d = p.dateFrom.toLocal();
          final day = ImportedCycleDay(
            DateTime(d.year, d.month, d.day),
            flow,
            source: sourceAppName(p.sourceName),
          );
          final prev = days[day.key];
          if (prev == null || prev.flow < flow) days[day.key] = day;
        }
        if (days.isEmpty) return const CategoryResult(status: 'empty');
        final (cr, up, same) = await ref
            .read(cycleImportWriterProvider)
            .apply(days.values.toList(), memberId: s.defaultAlter);
        created += cr;
        return CategoryResult(status: 'ok', created: cr, updated: up, duplicates: same);
      });

      await run(
        HealthCategory.restingHeartRate,
        (from) async =>
            saveDaily(await averaged([HealthDataType.RESTING_HEART_RATE], from, 'restingHr', (v, _) => v)),
      );

      await run(
        HealthCategory.hrv,
        (from) async => saveDaily(
          await averaged(
            healthTypesFor(HealthCategory.hrv, ios: ios),
            from,
            'hrvMs',
            (v, _) => v,
            digits: 1,
            extra: {'hrvKind': ios ? 'sdnn' : 'rmssd'},
          ),
        ),
      );

      await run(
        HealthCategory.bloodOxygen,
        (from) async => saveDaily(
          await averaged(
            [HealthDataType.BLOOD_OXYGEN],
            from,
            'spo2',
            // HealthKit reports a fraction (0.97); Health Connect a percent.
            (v, _) => v <= 1.0 ? v * 100 : v,
            digits: 1,
          ),
        ),
      );

      await run(
        HealthCategory.respiratoryRate,
        (from) async => saveDaily(
          await averaged([HealthDataType.RESPIRATORY_RATE], from, 'respRate', (v, _) => v, digits: 1),
        ),
      );

      await run(
        HealthCategory.skinTemperature,
        (from) async => saveDaily(
          await averaged(
            healthTypesFor(HealthCategory.skinTemperature, ios: ios),
            from,
            'skinTemp',
            (v, u) => u == HealthDataUnit.DEGREE_FAHRENHEIT ? (ios ? (v - 32) * 5 / 9 : v * 5 / 9) : v,
            digits: 2,
            // Health Connect gives the change from a baseline; HealthKit an
            // absolute overnight wrist temperature. Both in °C here.
            extra: {'skinTempKind': ios ? 'absolute' : 'delta'},
          ),
        ),
      );

      await run(
        HealthCategory.floors,
        (from) async => saveDaily(
          await summed([HealthDataType.FLIGHTS_CLIMBED], from, 'floors', (v, u) => v.numericValue.toDouble()),
        ),
      );

      await run(HealthCategory.sleepStages, (from) async {
        // Minutes per stage, per night (keyed by the morning), one source.
        final per = <String, Map<String, Map<String, double>>>{};
        const field = {
          HealthDataType.SLEEP_DEEP: 'sleepDeep',
          HealthDataType.SLEEP_LIGHT: 'sleepLight',
          HealthDataType.SLEEP_REM: 'sleepRem',
          HealthDataType.SLEEP_AWAKE: 'sleepAwake',
        };
        for (final p in await _g.read(field.keys.toList(), from, end)) {
          final f = field[p.type];
          if (f == null) continue;
          sources.add(p.sourceName);
          seen(p, 'sleepStages');
          final bySrc = per.putIfAbsent(dayKey(p.dateTo), () => {});
          final m = bySrc.putIfAbsent(p.sourceName, () => {});
          m[f] = (m[f] ?? 0) + p.dateTo.difference(p.dateFrom).inMinutes;
        }
        return saveDaily({
          for (final e in per.entries)
            if (pickDailySource({
                  for (final s in e.value.entries) s.key: s.value.values.fold<double>(0, (a, b) => a + b),
                }, priority: priority)
                case (_, final src))
              e.key: {
                for (final x in e.value[src]!.entries) x.key: x.value.round(),
                'sleepStagesSource': sourceAppName(src),
              },
        });
      });

      final anyOk = results.values.any((r) => r.status == 'ok' || r.status == 'empty');
      final firstError = results.values.where((r) => r.status == 'failed').map((r) => r.error).firstOrNull;
      await saveSettings({
        if (anyOk) 'lastSync': end.toIso8601String(),
        'lastError': anyOk
            ? null
            : (firstError ?? (results.values.every((r) => r.status == 'denied') ? 'denied' : null)),
        'imported': s.imported + created,
        'duplicates': s.duplicates + dups,
        'sources': sources.where((x) => x.trim().isNotEmpty).toList(),
        'cursors': cursors,
        'denied': [for (final c in denied) c.name],
        'granted': [
          for (final c in s.categories)
            if (!denied.contains(c)) c.name,
        ],
        'lastResult': {for (final e in results.entries) e.key.name: e.value.toJson()},
        'sourceInfo': info,
        'history': _withHistory(s, {
          'at': end.toIso8601String(),
          'trigger': trigger,
          'status': !anyOk
              ? 'failed'
              : results.values.any((r) => r.status == 'failed')
              ? 'partial'
              : 'ok',
          'created': created,
          'updated': updated,
          'dups': dups,
          'days': days,
          'error': ?(anyOk ? null : firstError),
          'cats': {for (final e in results.entries) e.key.name: e.value.status},
        }),
      });
      return HealthSyncResult(
        workouts: created,
        updated: updated,
        duplicates: dups,
        days: days,
        byCategory: results,
        error: anyOk ? null : firstError,
      );
    } catch (e) {
      await saveSettings({
        'lastError': _short(e),
        'history': _withHistory(s, {
          'at': end.toIso8601String(),
          'trigger': trigger,
          'status': 'failed',
          'error': _short(e),
        }),
      });
      return HealthSyncResult(error: _short(e), byCategory: results);
    } finally {
      _running = false;
    }
  }

  /// Newest first, capped so settings stay small.
  static List<Object?> _withHistory(HealthSettings s, Map<String, Object?> entry) => [
    entry,
    ...((s.f['history'] as List?) ?? const []).take(39),
  ];

  /// Error text without data: just the type and first line.
  static String _short(Object e) {
    final s = '$e'.split('\n').first;
    return s.length > 160 ? '${s.substring(0, 160)}…' : s;
  }

  /// Removes records imported from [platform] (all imports when null).
  /// Manual entries and hand-edited imports stay.
  Future<int> removeImported({String? platform}) async {
    final all = await ref.read(trackerRecordRepositoryProvider).getAll();
    var n = 0;
    for (final r in all) {
      final mine =
          platform == null ||
          (r.str('platform') ?? 'healthconnect') == platform ||
          (platform == 'healthconnect' && r.str('platform') == null);
      if (!mine) continue;
      if ((r.kind == TrackerKind.fitnessWorkout && r.flag('imported') && !r.flag('manualEdit')) ||
          r.kind == TrackerKind.fitnessDaily) {
        await _t.delete(r.id, children: false);
        n++;
      }
    }
    if (platform == null || platform == _platform)
      await saveSettings({'imported': 0, 'lastSync': null, 'cursors': null});
    return n;
  }
}

final healthSyncProvider = Provider<HealthSyncService>(HealthSyncService.new);

/// Removes workouts imported from one source app (by its shown name), for
/// the device page. Daily totals mix sources and stay; hand-edited
/// workouts stay too.
extension HealthSourceRemoval on HealthSyncService {
  Future<int> removeWorkoutsFrom(String sourceName) async {
    final all = await ref.read(trackerRecordRepositoryProvider).getAll();
    var n = 0;
    for (final r in all) {
      if (r.kind != TrackerKind.fitnessWorkout || !r.flag('imported') || r.flag('manualEdit')) continue;
      if (r.str('source') != sourceName) continue;
      await ref.read(trackerNotifierProvider.notifier).delete(r.id, children: false);
      n++;
    }
    return n;
  }
}

/// Syncs a few seconds after launch and every 30 minutes while Prism is
/// open, when connected with automatic sync on. "Sync now" always works.
final healthAutoSyncProvider = Provider<void>((ref) {
  Timer? periodic;
  final first = Timer(const Duration(seconds: 60), () {
    if (!ref.mounted) return;
    Future<void> tick() async {
      final s = ref.read(healthSettingsProvider);
      if (s.connected && s.autoSync && s.syncOnOpen) await ref.read(healthSyncProvider).sync(trigger: 'auto');
    }

    tick();
    periodic = Timer.periodic(const Duration(minutes: 30), (_) => tick());
  });
  ref.onDispose(() {
    first.cancel();
    periodic?.cancel();
  });
});
