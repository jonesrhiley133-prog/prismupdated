import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:prism_plurality/domain/models/mood_entry.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/fitness/health/health_sync.dart' show dayKey, mergeDailyRows;
import 'package:prism_plurality/features/health/health_model.dart';
import 'package:prism_plurality/features/health/hub/health_hub_data.dart';
import 'package:prism_plurality/features/health/symptom_catalog.dart';
import 'package:prism_plurality/features/mood/providers/mood_providers.dart';
import 'package:prism_plurality/features/nutrition/nutrition_data.dart';
import 'package:prism_plurality/features/sleep_log/providers/sleep_log_providers.dart';
import 'package:prism_plurality/features/sleep_log/utils/sleep_log.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';
import 'package:prism_plurality/features/trackers/tracker_kinds.dart';

DateTime _day(DateTime t) => DateTime(t.year, t.month, t.day);
bool _same(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// One day of the 7-day trend.
class DayTrend {
  const DayTrend({required this.day, required this.symptoms, this.severity, this.mood, this.energy, this.sleepHours});
  final DateTime day;

  /// Symptoms recorded that day.
  final int symptoms;

  /// Average recorded severity, 1 (mild) to 4 (very severe); null if none.
  final double? severity;

  /// Average mood / energy check-in (1–5); null if none.
  final double? mood;
  final double? energy;
  final double? sleepHours;
}

/// A factual note for the Insights card. Neutral wording: what was logged,
/// never a judgement or a score.
class HealthInsight {
  const HealthInsight(this.en, this.es, {this.kind = 'info'});
  final String en;
  final String es;

  /// symptoms, sleep, hydration, meds, activity, info: picks the icon and
  /// the page a tap opens.
  final String kind;
}

/// Everything the Overview shows, worked out from records already in the
/// app (Health, Mood, Sleep, Nutrition and Fitness). Nothing is invented.
class HealthDigest {
  const HealthDigest({
    required this.now,
    required this.symptomsToday,
    required this.checkinsToday,
    required this.doses,
    required this.nextAppt,
    required this.waterMl,
    required this.goalMl,
    required this.mealsToday,
    required this.sleepLast,
    required this.steps,
    required this.heartRate,
    required this.activeMinutes,
    required this.moodToday,
    required this.energyToday,
    required this.painToday,
    required this.temperature,
    required this.week,
    required this.breakdown,
    required this.topSymptoms,
    required this.logs7,
    required this.insights,
    required this.avgSleep,
    required this.hydrationDays,
    required this.mealsPerDay,
    required this.activityDays,
    required this.adherence,
    required this.stepsWeek,
    required this.sleepWeek,
  });

  final DateTime now;
  final int symptomsToday;
  final int checkinsToday;
  final ({int taken, int scheduled}) doses;
  final Appointment? nextAppt;
  final int waterMl;
  final int? goalMl;
  final int mealsToday;
  final Duration? sleepLast;
  final num? steps;
  final num? heartRate;
  final num? activeMinutes;
  final int? moodToday;
  final int? energyToday;
  final Severity? painToday;
  final String? temperature;
  final List<DayTrend> week;
  final Map<SymptomCategory, int> breakdown;
  final List<(String, int)> topSymptoms;
  final int logs7;
  final List<HealthInsight> insights;
  final Duration? avgSleep;
  final int hydrationDays;
  final double? mealsPerDay;
  final int activityDays;
  final ({int taken, int scheduled}) adherence;
  final List<int> stepsWeek;
  final List<int> sleepWeek;

  /// The checklist on "Today's Health": what has been logged today. A count
  /// of entries, not a rating of how anyone is doing.
  List<(String, bool)> get checklist => [
    ('meds', doses.scheduled > 0 && doses.taken >= doses.scheduled),
    ('hydration', goalMl != null ? waterMl >= goalMl! : waterMl > 0),
    ('meals', mealsToday > 0),
    ('sleep', sleepLast != null),
    ('activity', (steps ?? 0) > 0 || (activeMinutes ?? 0) > 0),
  ];
  int get loggedCount => checklist.where((c) => c.$2).length;
}

int _sev(Severity? s) => switch (s) {
  Severity.mild => 1,
  Severity.moderate => 2,
  Severity.severe => 3,
  Severity.verySevere => 4,
  _ => 0,
};

/// Pure: builds the digest. Kept separate from Riverpod so it is testable.
HealthDigest buildHealthDigest({
  required DateTime now,
  required List<TrackerRecord> checkins,
  List<MoodEntry> moods = const [],
  List<SleepNight> nights = const [],
  List<TrackerRecord> drinks = const [],
  List<TrackerRecord> meals = const [],
  int? goalMl,
  List<TrackerRecord> fitness = const [],
  List<Medication> meds = const [],
  List<MedEvent> medEvents = const [],
  List<Appointment> appts = const [],
  List<Measurement> measurements = const [],
}) {
  final today = _day(now);
  bool on(DateTime t, DateTime d) => _same(t.toLocal(), d);

  // Today.
  final todays = [for (final c in checkins) if (on(c.happenedAt, today)) c];
  final symptomsToday = todays.fold<int>(0, (n, c) => n + c.symptoms.length);
  Severity? pain;
  String? temp;
  for (final c in todays) {
    for (final s in c.symptoms) {
      if (s.severity != null && s.severity != Severity.unsure && _sev(s.severity) > _sev(pain)) pain = s.severity;
      if (s.tempValue != null) temp ??= '${s.tempValue!.toStringAsFixed(1)}°${s.tempUnit}';
    }
  }
  final temps = [for (final m in measurements) if (m.type == MeasureType.temperature && on(m.at, today)) m]..sort((a, b) => b.at.compareTo(a.at));
  if (temps.isNotEmpty) temp = temps.first.display;

  final water = drinks.where((d) => on((d.occurredAt ?? d.createdAt), today)).fold<int>(0, (n, d) => n + drinkMl(d));
  final mealsToday = meals.where((m) => on((m.occurredAt ?? m.createdAt), today)).length;

  Duration? sleepFor(DateTime d) {
    final ended = [for (final n in nights) if (n.end != null && on(n.end!, d)) n];
    if (ended.isEmpty) return null;
    return ended.fold<Duration>(Duration.zero, (a, n) => a + n.asleep);
  }

  Map<String, num?> fit(DateTime d) => mergeDailyRows(fitness.where((r) => (r.str('dayKey') ?? (r.occurredAt == null ? null : dayKey(r.occurredAt!))) == dayKey(d)));
  final fitToday = fit(today);
  final sleepLast = sleepFor(today) ?? (fitToday['sleepMinutes'] != null ? Duration(minutes: fitToday['sleepMinutes']!.round()) : null);

  final moodsToday = [for (final m in moods) if (on(m.recordedAt, today)) m]..sort((a, b) => b.recordedAt.compareTo(a.recordedAt));

  final doses = () {
    final slots = doseSchedule(meds, medEvents, today);
    return (taken: slots.where((s) => s.event != null && MedStatus.counts(s.event!.status)).length, scheduled: slots.length);
  }();

  final upcoming = [for (final a in appts) if (a.isUpcoming) a]..sort((a, b) => a.start.compareTo(b.start));

  // The week.
  final week = <DayTrend>[];
  final stepsWeek = <int>[];
  final sleepWeek = <int>[];
  var hydrationDays = 0, activityDays = 0, mealsTotal = 0, mealDays = 0;
  final sleeps = <Duration>[];
  for (var i = 6; i >= 0; i--) {
    final d = today.subtract(Duration(days: i));
    final cs = [for (final c in checkins) if (on(c.happenedAt, d)) c];
    final syms = [for (final c in cs) ...c.symptoms];
    final rated = [for (final s in syms) if (_sev(s.severity) > 0) _sev(s.severity)];
    final ms = [for (final m in moods) if (on(m.recordedAt, d)) m];
    final energies = [for (final m in ms) ?m.energy];
    final f = fit(d);
    final sl = sleepFor(d) ?? (f['sleepMinutes'] != null ? Duration(minutes: f['sleepMinutes']!.round()) : null);
    if (sl != null) sleeps.add(sl);
    week.add(DayTrend(
      day: d,
      symptoms: syms.length,
      severity: rated.isEmpty ? null : rated.reduce((a, b) => a + b) / rated.length,
      mood: ms.isEmpty ? null : ms.map((m) => m.mood).reduce((a, b) => a + b) / ms.length,
      energy: energies.isEmpty ? null : energies.reduce((a, b) => a + b) / energies.length,
      sleepHours: sl == null ? null : sl.inMinutes / 60,
    ));
    stepsWeek.add((f['steps'] ?? 0).round());
    sleepWeek.add(sl?.inMinutes ?? 0);
    final ml = drinks.where((x) => on((x.occurredAt ?? x.createdAt), d)).fold<int>(0, (n, x) => n + drinkMl(x));
    if (goalMl != null ? ml >= goalMl : ml > 0) hydrationDays++;
    if ((f['steps'] ?? 0) > 0 || (f['activeMinutes'] ?? 0) > 0) activityDays++;
    final mc = meals.where((x) => on((x.occurredAt ?? x.createdAt), d)).length;
    if (mc > 0) {
      mealsTotal += mc;
      mealDays++;
    }
  }

  final from7 = today.subtract(const Duration(days: 6));
  final from14 = today.subtract(const Duration(days: 13));
  final last7 = [for (final c in checkins) if (!c.happenedAt.isBefore(from7)) c];
  final prev7 = [for (final c in checkins) if (!c.happenedAt.isBefore(from14) && c.happenedAt.isBefore(from7)) c];
  final breakdown = <SymptomCategory, int>{};
  final byLabel = <String, int>{};
  for (final c in last7) {
    for (final s in c.symptoms) {
      breakdown[s.category] = (breakdown[s.category] ?? 0) + 1;
      byLabel[s.label] = (byLabel[s.label] ?? 0) + 1;
    }
  }
  final top = byLabel.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  final adherence = doseSummary(meds, medEvents, now);
  final avgSleep = sleeps.isEmpty ? null : Duration(minutes: sleeps.fold<int>(0, (n, s) => n + s.inMinutes) ~/ sleeps.length);

  // Insights: plain comparisons of what was written down.
  final insights = <HealthInsight>[];
  final n7 = last7.fold<int>(0, (n, c) => n + c.symptoms.length);
  final p7 = prev7.fold<int>(0, (n, c) => n + c.symptoms.length);
  if (n7 > 0 || p7 > 0) {
    if (p7 > 0 && n7 != p7) {
      final pct = ((n7 - p7).abs() * 100 / p7).round();
      insights.add(HealthInsight(
        n7 > p7
            ? 'Symptom entries went up $pct% compared with the week before ($n7 vs $p7).'
            : 'Symptom entries went down $pct% compared with the week before ($n7 vs $p7).',
        n7 > p7
            ? 'Los síntomas registrados subieron un $pct% respecto a la semana anterior ($n7 frente a $p7).'
            : 'Los síntomas registrados bajaron un $pct% respecto a la semana anterior ($n7 frente a $p7).',
        kind: 'symptoms',
      ));
    } else {
      insights.add(HealthInsight('$n7 symptom entries logged in the last 7 days.', '$n7 síntomas registrados en los últimos 7 días.', kind: 'symptoms'));
    }
  }
  if (top.isNotEmpty && top.first.value > 1) {
    insights.add(HealthInsight('Logged most often this week: ${top.first.key} (${top.first.value} times).',
        'Lo más registrado esta semana: ${top.first.key} (${top.first.value} veces).', kind: 'symptoms'));
  }
  if (avgSleep != null) {
    final h = avgSleep.inHours, m = avgSleep.inMinutes % 60;
    insights.add(HealthInsight('Sleep averaged ${h}h ${m}m over ${sleeps.length} recorded nights.',
        'El sueño promedió ${h}h ${m}m en ${sleeps.length} noches registradas.', kind: 'sleep'));
  }
  if (adherence.scheduled > 0) {
    insights.add(HealthInsight('${adherence.taken} of ${adherence.scheduled} scheduled doses were recorded as taken this week.',
        '${adherence.taken} de ${adherence.scheduled} dosis programadas se registraron como tomadas esta semana.', kind: 'meds'));
  }
  if (goalMl != null && drinks.isNotEmpty) {
    insights.add(HealthInsight('Your water goal was reached on $hydrationDays of the last 7 days.',
        'La meta de agua se alcanzó $hydrationDays de los últimos 7 días.', kind: 'hydration'));
  }

  return HealthDigest(
    now: now,
    symptomsToday: symptomsToday,
    checkinsToday: todays.length,
    doses: doses,
    nextAppt: upcoming.firstOrNull,
    waterMl: water,
    goalMl: goalMl,
    mealsToday: mealsToday,
    sleepLast: sleepLast,
    steps: fitToday['steps'],
    heartRate: fitToday['heartRateAvg'] ?? _latest(measurements, MeasureType.heartRate, today),
    activeMinutes: fitToday['activeMinutes'],
    moodToday: moodsToday.firstOrNull?.mood,
    energyToday: moodsToday.firstOrNull?.energy,
    painToday: pain,
    temperature: temp,
    week: week,
    breakdown: breakdown,
    topSymptoms: [for (final e in top.take(5)) (e.key, e.value)],
    logs7: last7.length,
    insights: insights,
    avgSleep: avgSleep,
    hydrationDays: hydrationDays,
    mealsPerDay: mealDays == 0 ? null : mealsTotal / mealDays,
    activityDays: activityDays,
    adherence: adherence,
    stepsWeek: stepsWeek,
    sleepWeek: sleepWeek,
  );
}

num? _latest(List<Measurement> all, String type, DateTime day) {
  final list = [for (final m in all) if (m.type == type && _same(m.at, day)) m]..sort((a, b) => b.at.compareTo(a.at));
  return list.firstOrNull?.value;
}

/// The digest for the check-ins the Overview is showing (watched from a
/// widget so the alter filter applies).
HealthDigest watchHealthDigest(WidgetRef ref, List<TrackerRecord> checkins) {
  return buildHealthDigest(
    now: DateTime.now(),
    checkins: checkins,
    moods: ref.watch(moodEntriesProvider).value ?? const [],
    nights: ref.watch(sleepNightsProvider).value ?? const [],
    drinks: ref.watch(drinksProvider),
    meals: ref.watch(mealsProvider),
    goalMl: ref.watch(nutriSettingsProvider).goalMl,
    fitness: ref.watch(trackerKindProvider(TrackerKind.fitnessDaily)).value ?? const [],
    meds: [for (final m in ref.watch(medicationsProvider)) if (!m.archived) m],
    medEvents: ref.watch(medEventsProvider),
    appts: ref.watch(appointmentsProvider),
    measurements: ref.watch(measurementsProvider),
  );
}

String moodWord(int v, bool es) => switch (v) {
  1 => es ? 'Muy bajo' : 'Very low',
  2 => es ? 'Bajo' : 'Low',
  3 => es ? 'Neutral' : 'Neutral',
  4 => es ? 'Bien' : 'Good',
  _ => es ? 'Muy bien' : 'Great',
};

String energyWord(int v, bool es) => switch (v) {
  1 => es ? 'Muy baja' : 'Very low',
  2 => es ? 'Baja' : 'Low',
  3 => es ? 'Media' : 'Medium',
  4 => es ? 'Alta' : 'High',
  _ => es ? 'Muy alta' : 'Very high',
};

String fmtDuration(Duration d) => '${d.inHours}h ${(d.inMinutes % 60).toString().padLeft(2, '0')}m';
