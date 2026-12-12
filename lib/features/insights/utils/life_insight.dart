import 'package:prism_plurality/domain/models/fronting_session.dart';
import 'package:prism_plurality/domain/models/habit.dart';
import 'package:prism_plurality/domain/models/habit_completion.dart';
import 'package:prism_plurality/domain/models/mood_entry.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/domain/models/work.dart';
import 'package:prism_plurality/features/fronting/services/front_stats.dart';
import 'package:prism_plurality/features/trackers/tracker_kinds.dart';

/// A day-level link between mood and something else that was logged
/// ("days with a workout averaged 3.9, other days 3.1").
class MoodLink {
  const MoodLink(
    this.key,
    this.withAvg,
    this.withoutAvg,
    this.withDays,
    this.withoutDays,
  );

  /// workout, journal, habit, study, water, work, cozy, sleep.
  final String key;
  final double withAvg;
  final double withoutAvg;
  final int withDays;
  final int withoutDays;
  double get diff => withAvg - withoutAvg;
}

/// Everything the Insights page shows about the last [days] days across
/// the whole app. Pure, so it can be tested; counts only what was logged.
class LifeInsight {
  const LifeInsight({
    required this.days,
    required this.frontMinutes,
    required this.frontChanges,
    required this.topFronters,
    required this.coFrontShare,
    required this.frontDayParts,
    required this.sleepHours,
    required this.sleepNights,
    required this.mood,
    required this.moodByWeekday,
    required this.moodByDayPart,
    required this.habitDone,
    required this.habitDays,
    required this.topHabit,
    required this.counts,
    required this.workoutMinutes,
    required this.waterMl,
    required this.spentCents,
    required this.earnedCents,
    required this.topSpend,
    required this.studyMinutes,
    required this.workMinutes,
    required this.healthShared,
    required this.topSymptoms,
    required this.links,
  });

  final int days;
  final int frontMinutes;
  final int frontChanges;
  final List<(String, int)> topFronters;
  final double coFrontShare;
  final List<int> frontDayParts;
  final double? sleepHours;
  final int sleepNights;
  final MoodSummary? mood;

  /// Average mood Monday..Sunday (null = fewer than 2 check-ins).
  final List<double?> moodByWeekday;
  final List<double?> moodByDayPart;
  final int habitDone;
  final int habitDays;
  final (String, int)? topHabit;

  /// Records logged per feature: journal, dreams, workouts, meals, drinks,
  /// transactions, assignmentsDone, studySessions, cozyPosts, healthCheckins,
  /// notes, scrapbook.
  final Map<String, int> counts;
  final int workoutMinutes;
  final int waterMl;
  final int spentCents;
  final int earnedCents;
  final (String, int)? topSpend;
  final int studyMinutes;
  final int workMinutes;
  final int healthShared;
  final List<(String, int)> topSymptoms;

  /// Strongest links first; only ones with enough days on both sides.
  final List<MoodLink> links;

  bool get isEmpty =>
      frontMinutes == 0 &&
      mood == null &&
      habitDone == 0 &&
      counts.values.every((v) => v == 0);
}

int _dayKey(DateTime t) =>
    DateTime(t.year, t.month, t.day).millisecondsSinceEpoch;

double? _avg(List<num> xs) =>
    xs.isEmpty ? null : xs.fold<num>(0, (a, b) => a + b) / xs.length;

LifeInsight buildLifeInsight({
  required DateTime day,
  required DateTime now,
  int days = 30,
  List<FrontingSession> sessions = const [],
  List<MoodEntry> moods = const [],
  List<Habit> habits = const [],
  List<HabitCompletion> completions = const [],
  List<WorkSession> work = const [],
  Map<String, List<TrackerRecord>> records = const {},
}) {
  final end0 = DateTime(day.year, day.month, day.day + 1);
  final end = end0.isAfter(now) ? now : end0;
  final from = DateTime(day.year, day.month, day.day - (days - 1));
  bool inWin(DateTime t) => !t.isBefore(from) && t.isBefore(end);
  List<TrackerRecord> rec(String kind) => [
    for (final r in records[kind] ?? const <TrackerRecord>[])
      if (inWin(r.occurredAt ?? r.createdAt)) r,
  ];

  // Fronting.
  final spans = memberSpans(sessions, from: from, to: end);
  final perMember = <(String, int)>[
    for (final e in spans.entries)
      (e.key, e.value.fold(0, (a, s) => a + s.length.inMinutes)),
  ]..sort((a, b) => b.$2.compareTo(a.$2));
  final anyone = mergeSpans([for (final v in spans.values) ...v]);
  final frontMinutes = anyone.fold(0, (a, s) => a + s.length.inMinutes);
  // Minutes with two or more out: sweep start/end events.
  final events =
      <(DateTime, int)>[
        for (final v in spans.values)
          for (final s in v) ...[(s.start, 1), (s.end, -1)],
      ]..sort((a, b) {
        final c = a.$1.compareTo(b.$1);
        return c != 0 ? c : a.$2.compareTo(b.$2);
      });
  var open = 0;
  DateTime? last;
  var co = 0;
  for (final (t, d) in events) {
    if (last != null && open >= 2) co += t.difference(last).inMinutes;
    open += d;
    last = t;
  }
  final changes = sessions
      .where(
        (s) =>
            !s.isDeleted &&
            !s.isSleep &&
            s.memberId != null &&
            inWin(s.startTime),
      )
      .length;

  // Sleep.
  final nights = [
    for (final s in sessions)
      if (s.isSleep && !s.isDeleted && s.endTime != null && inWin(s.endTime!))
        s.endTime!.difference(s.startTime).inMinutes / 60,
  ];

  // Mood.
  final inMoods = [
    for (final m in moods)
      if (inWin(m.recordedAt)) m,
  ];
  List<double?> grouped(int n, int Function(MoodEntry) key) {
    final g = List.generate(n, (_) => <num>[]);
    for (final m in inMoods) {
      g[key(m)].add(m.mood);
    }
    return [for (final l in g) l.length < 2 ? null : _avg(l)];
  }

  final dayMood = <int, List<num>>{};
  for (final m in inMoods) {
    dayMood.putIfAbsent(_dayKey(m.recordedAt), () => []).add(m.mood);
  }
  final moodOfDay = {for (final e in dayMood.entries) e.key: _avg(e.value)!};

  // Habits.
  final inDone = [
    for (final c in completions)
      if (inWin(c.completedAt)) c,
  ];
  final byHabit = <String, int>{};
  for (final c in inDone) {
    byHabit[c.habitId] = (byHabit[c.habitId] ?? 0) + 1;
  }
  final names = {for (final h in habits) h.id: h.name};
  final topHabitE =
      (byHabit.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
          .where((e) => names.containsKey(e.key))
          .firstOrNull;

  // Features.
  final workouts = rec(TrackerKind.fitnessWorkout);
  final workoutMinutes = workouts.fold<int>(0, (a, r) {
    final m = r.number('minutes');
    if (m != null) return a + m.round();
    if (r.endedAt != null && r.occurredAt != null) {
      return a + r.endedAt!.difference(r.occurredAt!).inMinutes;
    }
    return a;
  });
  final drinks = rec(TrackerKind.nutriDrink);
  final txns = rec(TrackerKind.financeTxn);
  var spent = 0, earned = 0;
  final cat = <String, int>{};
  for (final t in txns) {
    final type = t.str('type') ?? 'expense';
    final a = t.amount ?? 0;
    if (type == 'expense') {
      spent += a;
      final c = t.str('category') ?? 'other';
      cat[c] = (cat[c] ?? 0) + a;
    } else if (type == 'income') {
      earned += a;
    }
  }
  final topSpendE =
      (cat.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
          .firstOrNull;
  final study = rec(TrackerKind.schoolStudy);
  final studyMinutes = study.fold<int>(0, (a, r) {
    final m = r.number('minutes');
    if (m != null) return a + m.round();
    if (r.endedAt != null && r.occurredAt != null) {
      return a + r.endedAt!.difference(r.occurredAt!).inMinutes;
    }
    return a;
  });
  final assignmentsDone = [
    for (final r
        in records[TrackerKind.schoolAssignment] ?? const <TrackerRecord>[])
      if (r.endedAt != null && inWin(r.endedAt!)) r,
  ];
  final health = rec(TrackerKind.healthCheckin);
  final shared = [
    for (final h in health)
      if (h.fields['visibility'] == 'system') h,
  ];
  final sym = <String, int>{};
  for (final h in shared) {
    for (final s in (h.fields['symptoms'] as List?) ?? const []) {
      final l = s is Map ? '${s['label'] ?? ''}'.trim() : '';
      if (l.isNotEmpty) sym[l] = (sym[l] ?? 0) + 1;
    }
  }
  final symTop = sym.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  final workMinutes = work.fold<int>(0, (a, w) {
    if (!inWin(w.startedAt)) return a;
    return a + (w.endedAt ?? now).difference(w.startedAt).inMinutes;
  });

  // Mood links: compare days with mood data that had X against days that didn't.
  Set<int> daysOf(Iterable<DateTime> ts) => {for (final t in ts) _dayKey(t)};
  final candidates = <String, Set<int>>{
    'workout': daysOf(workouts.map((r) => r.occurredAt ?? r.createdAt)),
    'journal': daysOf(
      rec(TrackerKind.journalEntry).map((r) => r.occurredAt ?? r.createdAt),
    ),
    'habit': daysOf(inDone.map((c) => c.completedAt)),
    'study': daysOf(study.map((r) => r.occurredAt ?? r.createdAt)),
    'water': daysOf(drinks.map((r) => r.occurredAt ?? r.createdAt)),
    'work': daysOf(work.map((w) => w.startedAt)),
    'cozy': daysOf(
      rec(TrackerKind.cozyPost).map((r) => r.occurredAt ?? r.createdAt),
    ),
    'dream': daysOf(
      rec(TrackerKind.dreamEntry).map((r) => r.occurredAt ?? r.createdAt),
    ),
  };
  final links = <MoodLink>[];
  for (final e in candidates.entries) {
    final withD = [
      for (final k in moodOfDay.keys)
        if (e.value.contains(k)) moodOfDay[k]!,
    ];
    final without = [
      for (final k in moodOfDay.keys)
        if (!e.value.contains(k)) moodOfDay[k]!,
    ];
    if (withD.length < 3 || without.length < 3) continue;
    final l = MoodLink(
      e.key,
      _avg(withD)!,
      _avg(without)!,
      withD.length,
      without.length,
    );
    if (l.diff.abs() >= 0.2) links.add(l);
  }
  links.sort((a, b) => b.diff.abs().compareTo(a.diff.abs()));

  return LifeInsight(
    days: days,
    frontMinutes: frontMinutes,
    frontChanges: changes,
    topFronters: perMember.take(5).toList(),
    coFrontShare: frontMinutes == 0 ? 0 : (co / frontMinutes).clamp(0, 1),
    frontDayParts: dayPartMinutes(anyone),
    sleepHours: nights.isEmpty ? null : _avg(nights),
    sleepNights: nights.length,
    mood: MoodSummary.of(
      inMoods,
      now: end.subtract(const Duration(minutes: 1)),
      days: days,
    ),
    moodByWeekday: grouped(7, (m) => m.recordedAt.weekday - 1),
    moodByDayPart: grouped(4, (m) => dayPart(m.recordedAt)),
    habitDone: inDone.length,
    habitDays: daysOf(inDone.map((c) => c.completedAt)).length,
    topHabit: topHabitE == null
        ? null
        : (names[topHabitE.key]!, topHabitE.value),
    counts: {
      'journal': rec(TrackerKind.journalEntry).length,
      'dreams': rec(TrackerKind.dreamEntry).length,
      'workouts': workouts.length,
      'meals': rec(TrackerKind.nutriMeal).length,
      'drinks': drinks.length,
      'transactions': txns.length,
      'assignmentsDone': assignmentsDone.length,
      'study': study.length,
      'cozy': rec(TrackerKind.cozyPost).length,
      'health': health.length,
      'notes': rec(TrackerKind.noteMeta).length,
      'scrapbook': rec(TrackerKind.scrapPage).length,
    },
    workoutMinutes: workoutMinutes,
    waterMl: drinks.fold(0, (a, r) => a + (r.number('ml') ?? 0).round()),
    spentCents: spent,
    earnedCents: earned,
    topSpend: topSpendE == null ? null : (topSpendE.key, topSpendE.value),
    studyMinutes: studyMinutes,
    workMinutes: workMinutes,
    healthShared: shared.length,
    topSymptoms: [for (final e in symTop.take(3)) (e.key, e.value)],
    links: links.take(5).toList(),
  );
}
