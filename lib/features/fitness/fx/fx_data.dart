// Data for the Fitness screen: workouts, merged daily health values,
// templates/routines, custom categories, settings and attribution to who
// was fronting when something was recorded. Nothing here invents values:
// every number comes from a saved record or a health-app reading.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:prism_plurality/core/database/database_providers.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/fitness/health/health_sync.dart';
import 'package:prism_plurality/features/fitness/utils/fitness.dart';
import 'package:prism_plurality/features/fitness/views/fitness_labels.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';
import 'package:prism_plurality/features/trackers/tracker_kinds.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/l10n/tr.dart';

abstract final class FxKind {
  static const template = 'fitness.template';
  static const category = 'fitness.category';
  static const settings = 'fitness.settings';
}

/// Prefix of activity keys that point at a custom category record.
const fxCustomPrefix = 'cat_';

DateTime fxDay(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime fxWhen(TrackerRecord r) => r.occurredAt ?? r.createdAt;

bool fxIsLive(TrackerRecord w) => w.flag('live') && w.endedAt == null;

/// Time a live workout has been running, minus paused time.
Duration fxElapsed(TrackerRecord w, DateTime now) {
  final start = w.occurredAt ?? w.createdAt;
  final pausedAt = DateTime.tryParse(w.str('pausedAt') ?? '');
  final end = pausedAt ?? now;
  final pausedMs = w.integer('pausedMs') ?? 0;
  final d = end.difference(start) - Duration(milliseconds: pausedMs);
  return d.isNegative ? Duration.zero : d;
}

String fxClock(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return h > 0 ? '$h:$m:$s' : '$m:$s';
}

// ---------------------------------------------------------------- settings

class FxSettings {
  const FxSettings([this.r]);
  final TrackerRecord? r;
  Map<String, dynamic> get f => r?.fields ?? const {};

  /// Gentle recovery notes ("shorter sleep than usual"). Off hides them.
  bool get recommendations => f['recommendations'] != false;

  /// Offer to attribute imported workouts to whoever was fronting at the
  /// time they were recorded. Off by default: imports are shared-body.
  bool get attributeImports => f['attributeImports'] == true;

  int get restSeconds => (f['restSeconds'] as num?)?.toInt() ?? 90;
  int get intervalWork => (f['intervalWork'] as num?)?.toInt() ?? 40;
  int get intervalRest => (f['intervalRest'] as num?)?.toInt() ?? 20;
  int get intervalRounds => (f['intervalRounds'] as num?)?.toInt() ?? 8;

  /// Health metrics the person chose to hide from Overview and Health.
  Set<String> get hiddenMetrics => {for (final m in (f['hiddenMetrics'] as List?) ?? const []) '$m'};
}

final fxSettingsProvider = Provider<FxSettings>((ref) {
  final rows = ref.watch(trackerKindProvider(FxKind.settings)).value ?? const <TrackerRecord>[];
  final sorted = [...rows]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  return FxSettings(sorted.firstOrNull);
});

Future<void> fxSaveSettings(WidgetRef ref, Map<String, Object?> changes) async {
  final n = ref.read(trackerNotifierProvider.notifier);
  final cur = ref.read(fxSettingsProvider).r;
  if (cur == null) {
    await n.create(kind: FxKind.settings, title: 'settings', fields: changes);
  } else {
    await n.save(cur.withFields(changes));
  }
}

// ---------------------------------------------------------------- workouts

final fxAllWorkoutsProvider = Provider<List<TrackerRecord>>(
  (ref) => ref.watch(trackerKindProvider(TrackerKind.fitnessWorkout)).value ?? const <TrackerRecord>[],
);

/// Finished workouts, newest first.
final fxWorkoutsProvider = Provider<List<TrackerRecord>>((ref) {
  final all = [
    for (final w in ref.watch(fxAllWorkoutsProvider))
      if (!fxIsLive(w)) w,
  ]..sort((a, b) => fxWhen(b).compareTo(fxWhen(a)));
  return all;
});

final fxLiveProvider = Provider<List<TrackerRecord>>(
  (ref) => [
    for (final w in ref.watch(fxAllWorkoutsProvider))
      if (fxIsLive(w)) w,
  ],
);

// ---------------------------------------------------------------- daily

/// One day of imported health values, merged across imports, with the app
/// each value came from.
class FxDay {
  const FxDay(this.key, this.day, this.values, this.sources, this.platforms);
  final String key;
  final DateTime day;
  final Map<String, num> values;
  final Map<String, String> sources;
  final Set<String> platforms;
  num? operator [](String k) => values[k];
}

Map<String, FxDay> fxBuildDays(Iterable<TrackerRecord> rows) {
  final by = <String, List<TrackerRecord>>{};
  for (final r in rows) {
    final k = r.str('dayKey') ?? (r.occurredAt == null ? null : dayKey(r.occurredAt!));
    if (k != null) (by[k] ??= []).add(r);
  }
  final out = <String, FxDay>{};
  for (final e in by.entries) {
    final merged = mergeDailyRows(e.value);
    final values = <String, num>{
      for (final m in merged.entries)
        if (m.value != null) m.key: m.value!,
    };
    final sources = <String, String>{};
    for (final f in values.keys) {
      for (final r in e.value) {
        if (r.fields[f] == values[f]) {
          final stage = f != 'sleepMinutes' && f.startsWith('sleep');
          final src = r.str('${stage ? 'sleepStages' : f}Source');
          sources[f] =
              src ??
              (r.str('platform') == 'healthkit' ? 'Apple Health' : (r.str('fileSource') ?? 'Health Connect'));
          break;
        }
      }
    }
    final p = e.key.split('-').map(int.parse).toList();
    out[e.key] = FxDay(e.key, DateTime(p[0], p[1], p[2]), values, sources, {
      for (final r in e.value) r.str('platform') ?? 'healthconnect',
    });
  }
  return out;
}

final fxDaysProvider = Provider<Map<String, FxDay>>(
  (ref) =>
      fxBuildDays(ref.watch(trackerKindProvider(TrackerKind.fitnessDaily)).value ?? const <TrackerRecord>[]),
);

// ---------------------------------------------------------------- metrics

/// A health metric shown in charts: what it is, its unit and where it can
/// come from. Labels describe; they never interpret.
class FxMetric {
  const FxMetric(
    this.key,
    this.en,
    this.es,
    this.unit,
    this.icon, {
    this.decimals = 0,
    this.category,
    this.note,
  });
  final String key;
  final String en;
  final String es;
  final String unit;
  final IconData icon;
  final int decimals;
  final HealthCategory? category;
  final (String, String)? note;

  String label(BuildContext c) => tr(c, en, es);
  String format(num v) => key.startsWith('sleep') ? fxHm(v.round()) : v.toStringAsFixed(decimals);
  String withUnit(num v) => key.startsWith('sleep') ? format(v) : '${format(v)} $unit';
}

String fxHm(int minutes) => minutes >= 60 ? '${minutes ~/ 60}h ${minutes % 60}m' : '${minutes}m';

const fxMetrics = <FxMetric>[
  FxMetric('steps', 'Steps', 'Pasos', 'steps', Icons.directions_walk, category: HealthCategory.steps),
  FxMetric(
    'distanceKm',
    'Distance',
    'Distancia',
    'km',
    Icons.straighten,
    decimals: 1,
    category: HealthCategory.distance,
  ),
  FxMetric(
    'activeMinutes',
    'Active minutes',
    'Minutos activos',
    'min',
    Icons.timer_outlined,
    category: HealthCategory.activeMinutes,
  ),
  FxMetric(
    'floors',
    'Floors climbed',
    'Pisos subidos',
    'floors',
    Icons.stairs_outlined,
    category: HealthCategory.floors,
  ),
  FxMetric(
    'heartRateAvg',
    'Average heart rate',
    'Frecuencia cardiaca media',
    'bpm',
    Icons.favorite_border,
    category: HealthCategory.heartRate,
  ),
  FxMetric(
    'restingHr',
    'Resting heart rate',
    'Frecuencia en reposo',
    'bpm',
    Icons.favorite_outline,
    category: HealthCategory.restingHeartRate,
  ),
  FxMetric(
    'hrvMs',
    'Heart rate variability',
    'Variabilidad cardiaca',
    'ms',
    Icons.monitor_heart_outlined,
    category: HealthCategory.hrv,
    note: (
      'Android reports RMSSD and Apple Health reports SDNN; the two are not directly comparable.',
      'Android informa RMSSD y Apple Health SDNN; no se comparan directamente.',
    ),
  ),
  FxMetric(
    'spo2',
    'Blood oxygen',
    'Oxígeno en sangre',
    '%',
    Icons.water_drop_outlined,
    category: HealthCategory.bloodOxygen,
  ),
  FxMetric(
    'respRate',
    'Respiratory rate',
    'Frecuencia respiratoria',
    'br/min',
    Icons.air,
    decimals: 1,
    category: HealthCategory.respiratoryRate,
  ),
  FxMetric(
    'skinTemp',
    'Skin temperature',
    'Temperatura de la piel',
    '°C',
    Icons.thermostat_outlined,
    decimals: 2,
    category: HealthCategory.skinTemperature,
    note: (
      'Health Connect reports the change from your own baseline, not an absolute temperature.',
      'Health Connect informa el cambio respecto a tu propia base, no una temperatura absoluta.',
    ),
  ),
  FxMetric('sleepMinutes', 'Sleep', 'Sueño', 'min', Icons.bedtime_outlined, category: HealthCategory.sleep),
  FxMetric(
    'sleepDeep',
    'Deep sleep',
    'Sueño profundo',
    'min',
    Icons.nights_stay_outlined,
    category: HealthCategory.sleepStages,
  ),
  FxMetric(
    'sleepLight',
    'Light sleep',
    'Sueño ligero',
    'min',
    Icons.nights_stay_outlined,
    category: HealthCategory.sleepStages,
  ),
  FxMetric(
    'sleepRem',
    'REM sleep',
    'Sueño REM',
    'min',
    Icons.nights_stay_outlined,
    category: HealthCategory.sleepStages,
  ),
  FxMetric(
    'sleepAwake',
    'Awake in bed',
    'Despierto en cama',
    'min',
    Icons.nights_stay_outlined,
    category: HealthCategory.sleepStages,
  ),
  FxMetric(
    'calories',
    'Active energy',
    'Energía activa',
    'kcal',
    Icons.local_fire_department_outlined,
    category: HealthCategory.calories,
  ),
];

FxMetric? fxMetric(String key) => fxMetrics.where((m) => m.key == key).firstOrNull;

/// Daily values of [key] from [days] within the last [n] days, oldest first.
List<(DateTime, num, String?)> fxSeries(Map<String, FxDay> days, String key, DateTime now, int n) {
  final out = <(DateTime, num, String?)>[];
  for (var i = n - 1; i >= 0; i--) {
    final d = fxDay(now).subtract(Duration(days: i));
    final day = days[dayKey(d)];
    final v = day?[key];
    if (v != null) out.add((d, v, day!.sources[key]));
  }
  return out;
}

/// Average of [key] over the [n] days before [now] (today excluded), with
/// how many days had a value.
(double, int)? fxBaseline(Map<String, FxDay> days, String key, DateTime now, {int n = 30}) {
  var sum = 0.0, count = 0;
  for (var i = 1; i <= n; i++) {
    final v = days[dayKey(fxDay(now).subtract(Duration(days: i)))]?[key];
    if (v != null) {
      sum += v;
      count++;
    }
  }
  return count == 0 ? null : (sum / count, count);
}

// ---------------------------------------------------------------- categories

class FxCategory {
  const FxCategory(this.r);
  final TrackerRecord r;
  String get key => '$fxCustomPrefix${r.id}';
  String get name => r.title;
  int? get color => r.integer('color');
  String? get icon => r.str('icon');
  bool get distance => r.flag('distance');
}

final fxCategoriesProvider = Provider<List<FxCategory>>((ref) {
  final rows = ref.watch(trackerKindProvider(FxKind.category)).value ?? const <TrackerRecord>[];
  return [for (final r in rows) FxCategory(r)]
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
});

String fxActivityLabel(BuildContext context, WidgetRef ref, String key) {
  if (key.startsWith(fxCustomPrefix)) {
    for (final c in ref.read(fxCategoriesProvider)) {
      if (c.key == key) return c.name;
    }
    return tr(context, 'Removed category', 'Categoría eliminada');
  }
  return fitnessActivityLabel(context.l10n, key);
}

String fxWorkoutTitle(BuildContext context, WidgetRef ref, TrackerRecord w) =>
    w.title.isNotEmpty ? w.title : fxActivityLabel(context, ref, workoutActivity(w));

// ---------------------------------------------------------------- templates

class FxTemplate {
  const FxTemplate(this.r);
  final TrackerRecord r;
  String get name => r.title;
  String get activity => r.str(FitField.activity) ?? 'strength';
  List<ExerciseSet> get sets => workoutSets(r);
  int? get minutes => r.integer(FitField.minutes);
  int? get restSeconds => r.integer('restSeconds');

  /// Weekdays (1 = Monday) this routine is planned for; empty means any day.
  Set<int> get days => {for (final d in (r.fields['days'] as List?) ?? const []) (d as num).toInt()};
  bool plannedOn(DateTime d) => days.contains(d.weekday);
}

final fxTemplatesProvider = Provider<List<FxTemplate>>((ref) {
  final rows = ref.watch(trackerKindProvider(FxKind.template)).value ?? const <TrackerRecord>[];
  return [for (final r in rows) FxTemplate(r)]..sort((a, b) => a.r.sortOrder.compareTo(b.r.sortOrder));
});

// ---------------------------------------------------------------- goals

/// Progress toward a goal in its current period. Steps and active minutes
/// come from imported daily values; the rest from workouts.
(num, num) fxGoalProgress(
  TrackerRecord goal,
  List<TrackerRecord> workouts,
  Map<String, FxDay> days,
  DateTime now,
) {
  final metric = goal.str(FitField.metric) ?? 'workouts';
  if (metric != 'steps' && metric != 'activeMinutes') return goalProgress(goal, workouts, now);
  final period = goal.str(FitField.period) ?? 'week';
  final from = period == 'month'
      ? DateTime(now.year, now.month)
      : period == 'day'
      ? fxDay(now)
      : weekStart(now);
  num sum = 0;
  for (var d = from; !d.isAfter(fxDay(now)); d = DateTime(d.year, d.month, d.day + 1)) {
    sum += days[dayKey(d)]?[metric] ?? 0;
  }
  return (sum, goal.number(FitField.target) ?? 0);
}

String fxGoalMetricLabel(BuildContext c, String m) => switch (m) {
  'steps' => tr(c, 'Steps', 'Pasos'),
  'activeMinutes' => tr(c, 'Active minutes', 'Minutos activos'),
  _ => fitnessMetricLabel(c.l10n, m),
};

/// Weeks in the last [n] with at least one workout. Counted, never
/// chained: a quiet week does not reset anything.
int fxActiveWeeks(List<TrackerRecord> workouts, DateTime now, {int n = 8}) {
  final weeks = {for (final w in workouts) weekStart(fxWhen(w))};
  var count = 0;
  for (var i = 0; i < n; i++) {
    if (weeks.contains(weekStart(now).subtract(Duration(days: 7 * i)))) count++;
  }
  return count;
}

// ---------------------------------------------------------------- attribution

/// A fronting span, reduced to what attribution needs.
typedef FxFront = ({DateTime start, DateTime? end, String? memberId});

/// Who was fronting at [at]: the most recently started span covering it.
String? fxFronterAt(List<FxFront> spans, DateTime at) {
  FxFront? best;
  for (final s in spans) {
    if (s.memberId == null || s.start.isAfter(at)) continue;
    if (s.end != null && !s.end!.isAfter(at)) continue;
    if (best == null || s.start.isAfter(best.start)) best = s;
  }
  return best?.memberId;
}

/// Imported workouts without a headmate, each paired with whoever was
/// fronting when it was recorded (its start time, never the sync time).
Future<List<(TrackerRecord, String)>> fxAttributionPlan(WidgetRef ref, List<TrackerRecord> workouts) async {
  final todo = [
    for (final w in workouts)
      if (w.flag('imported') && w.memberId == null && w.occurredAt != null) w,
  ];
  if (todo.isEmpty) return const [];
  final from = todo.map((w) => w.occurredAt!).reduce((a, b) => a.isBefore(b) ? a : b);
  final to = todo.map((w) => w.occurredAt!).reduce((a, b) => a.isAfter(b) ? a : b);
  final sessions = await ref.read(frontingSessionsDaoProvider).getSessionsInRange(from, to);
  final spans = [for (final s in sessions) (start: s.startTime, end: s.endTime, memberId: s.memberId)];
  return [
    for (final w in todo)
      if (fxFronterAt(spans, w.occurredAt!) case final m?) (w, m),
  ];
}
