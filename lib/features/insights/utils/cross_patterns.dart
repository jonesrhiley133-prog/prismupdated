import 'dart:math' as math;

/// What one day looked like across trackers. Missing values mean "not
/// logged", never zero, so a day only counts where it has data.
class PatternDay {
  PatternDay();

  /// Hours slept the night before this day.
  double? sleepBefore;

  /// Front changes recorded (null when no fronting was logged).
  int? switches;

  /// Who fronted longest.
  String? topFronter;

  /// Dissociation entries (null when dissociation isn't included).
  int? dissociation;

  /// Average mood check-in (1–5).
  double? mood;

  /// Health check-ins logged (null when health isn't included).
  int? symptoms;
}

/// What a pattern measures on each side.
enum PatternMeasure { switches, dissociationShare, mood, symptomShare }

/// What splits the days into two groups.
enum PatternSplit { shortSleep, dissociation, busySwitching, symptoms, fronter }

/// One comparison: days with [split] against days without it.
class CrossPattern {
  const CrossPattern({
    required this.split,
    required this.measure,
    required this.withValue,
    required this.withoutValue,
    required this.withDays,
    required this.withoutDays,
    this.subject,
    this.threshold,
  });

  final PatternSplit split;
  final PatternMeasure measure;
  final double withValue;
  final double withoutValue;
  final int withDays;
  final int withoutDays;

  /// The headmate for [PatternSplit.fronter].
  final String? subject;

  /// The cut-off used (hours for sleep, switches for busy days).
  final double? threshold;

  /// How large the difference is, comparable across measures.
  double get strength {
    final d = (withValue - withoutValue).abs();
    return switch (measure) {
      PatternMeasure.mood => d / 1.5,
      PatternMeasure.switches => d / math.max(1, math.max(withValue, withoutValue)),
      _ => d,
    };
  }

  bool get higher => withValue > withoutValue;
}

/// Fewest days a group needs before a pattern is shown.
const patternMinDays = 4;

/// Finds the clearest day-level patterns across trackers, strongest first.
/// They describe what tended to happen together, not causes.
List<CrossPattern> findCrossPatterns(
  Map<DateTime, PatternDay> days, {
  double shortSleepHours = 6,
  int maxResults = 8,
}) {
  final out = <CrossPattern>[];
  final list = days.values.toList();

  double avg(Iterable<double> xs) => xs.isEmpty ? 0 : xs.reduce((a, b) => a + b) / xs.length;

  double? valueOf(PatternDay d, PatternMeasure m) => switch (m) {
    PatternMeasure.switches => d.switches?.toDouble(),
    PatternMeasure.dissociationShare => d.dissociation == null ? null : (d.dissociation! > 0 ? 1 : 0),
    PatternMeasure.mood => d.mood,
    PatternMeasure.symptomShare => d.symptoms == null ? null : (d.symptoms! > 0 ? 1 : 0),
  };

  bool clear(PatternMeasure m, double a, double b) {
    final d = (a - b).abs();
    return switch (m) {
      PatternMeasure.mood => d >= 0.3,
      PatternMeasure.switches => d >= 0.5 && d / math.max(a, b) >= 0.25,
      _ => d >= 0.15,
    };
  }

  void compare(
    PatternSplit split,
    bool? Function(PatternDay) inGroup,
    List<PatternMeasure> measures, {
    String? subject,
    double? threshold,
  }) {
    for (final m in measures) {
      final yes = <double>[], no = <double>[];
      for (final d in list) {
        final g = inGroup(d);
        final v = valueOf(d, m);
        if (g == null || v == null) continue;
        (g ? yes : no).add(v);
      }
      if (yes.length < patternMinDays || no.length < patternMinDays) continue;
      final a = avg(yes), b = avg(no);
      if (!clear(m, a, b)) continue;
      out.add(
        CrossPattern(
          split: split,
          measure: m,
          withValue: a,
          withoutValue: b,
          withDays: yes.length,
          withoutDays: no.length,
          subject: subject,
          threshold: threshold,
        ),
      );
    }
  }

  compare(
    PatternSplit.shortSleep,
    (d) => d.sleepBefore == null ? null : d.sleepBefore! < shortSleepHours,
    const [PatternMeasure.switches, PatternMeasure.dissociationShare, PatternMeasure.mood, PatternMeasure.symptomShare],
    threshold: shortSleepHours,
  );
  compare(
    PatternSplit.dissociation,
    (d) => d.dissociation == null ? null : d.dissociation! > 0,
    const [PatternMeasure.mood, PatternMeasure.switches],
  );
  compare(
    PatternSplit.symptoms,
    (d) => d.symptoms == null ? null : d.symptoms! > 0,
    const [PatternMeasure.switches, PatternMeasure.mood, PatternMeasure.dissociationShare],
  );

  // Busy days: switching at or above the upper quarter (at least 3).
  final counts = [for (final d in list) ?d.switches]..sort();
  if (counts.length >= patternMinDays * 2) {
    final busy = math.max(3, counts[(counts.length * 0.75).floor().clamp(0, counts.length - 1)]);
    compare(
      PatternSplit.busySwitching,
      (d) => d.switches == null ? null : d.switches! >= busy,
      const [PatternMeasure.dissociationShare, PatternMeasure.mood, PatternMeasure.symptomShare],
      threshold: busy.toDouble(),
    );
  }

  // Days each frequent fronter was out most.
  final fronterDays = <String, int>{};
  for (final d in list) {
    if (d.topFronter != null) fronterDays[d.topFronter!] = (fronterDays[d.topFronter!] ?? 0) + 1;
  }
  final top = (fronterDays.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).take(4);
  for (final e in top) {
    compare(
      PatternSplit.fronter,
      (d) => d.topFronter == null ? null : d.topFronter == e.key,
      const [PatternMeasure.dissociationShare, PatternMeasure.mood, PatternMeasure.symptomShare],
      subject: e.key,
    );
  }

  out.sort((a, b) => b.strength.compareTo(a.strength));
  return out.take(maxResults).toList();
}
