import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'package:prism_plurality/domain/models/cycle_entry.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/cycle/cx/cx_catalog.dart';
import 'package:prism_plurality/features/cycle/utils/cycle_advanced.dart';
import 'package:prism_plurality/features/cycle/utils/cycle_stats.dart';

// Pure cycle calculations (no Flutter, no providers) so they can be tested
// directly. Everything here is an estimate from what was logged; nothing is
// presented as a confirmed biological event.

DateTime cxDay(DateTime d) => DateTime(d.year, d.month, d.day);
int cxDaysBetween(DateTime a, DateTime b) =>
    DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;
DateTime cxAdd(DateTime d, int days) => DateTime(d.year, d.month, d.day + days);

abstract final class CxKind {
  static const log = 'cycle.log';
  static const settings = 'cycle.settings';
  static const member = 'cycle.member';
  static const reminder = 'cycle.reminder';
}

/// One log: bleeding at a time, symptoms, feelings or other observations.
/// Several logs per day are allowed, each optionally attributed to a
/// headmate. The shared, physical day record stays in [CycleEntry].
class CxLog {
  const CxLog(this.record);
  final TrackerRecord record;

  String get id => record.id;

  /// `yyyy-MM-dd` of the day it belongs to.
  String get date => record.title;
  DateTime get day => DateTime.tryParse(date) ?? cxDay(record.occurredAt ?? record.createdAt);
  DateTime? get start => record.occurredAt?.toLocal();
  DateTime? get end => record.endedAt?.toLocal();
  String? get memberId => record.memberId;
  List<String> get members => {?memberId, ...record.strings('members')}.toList();
  String? get recordedBy => record.str('recordedBy');
  bool get isPrivate => record.isPrivate;
  String? get note => record.body;

  int? get flow => record.integer('flow');
  String? get flowDesc => record.str('flowDesc');

  /// Symptom key → severity 1–3.
  Map<String, int> get symptoms {
    final raw = record.fields['sym'];
    if (raw is! Map) return const {};
    return {
      for (final e in raw.entries)
        if (e.key is String)
          e.key as String: e.value is Map ? ((e.value as Map)['s'] as num?)?.toInt() ?? 1 : 1,
    };
  }

  int? symptomMinutes(String key) => (((record.fields['sym'] as Map?)?[key] as Map?)?['d'] as num?)?.toInt();
  List<String> symptomAreas(String key) => [
    for (final a in (((record.fields['sym'] as Map?)?[key] as Map?)?['a'] as List?) ?? const [])
      if (a is String) a,
  ];

  /// Feeling key → 1–5.
  Map<String, int> get feelings {
    final raw = record.fields['feel'];
    if (raw is! Map) return const {};
    return {
      for (final e in raw.entries)
        if (e.key is String && e.value is num) e.key as String: (e.value as num).toInt(),
    };
  }

  int? get sleepQuality => record.integer('sleepQ');
  int? get water => record.integer('water');
  String? get appetite => record.str('appetite');
  double? get temperature => record.number('temp');
  int? get activityMinutes => record.integer('activity');
  int? get functioning => record.integer('func');
  List<String> get care => record.strings('care');
  int? get discomfort => record.integer('discomfort');
  String? get observation => record.str('obs');
  String? get medication => record.str('med');

  /// Title of a custom calendar event, if this log is one.
  String? get event => record.str('event');

  bool visibleTo(String? viewer) {
    if (!isPrivate) return true;
    if (viewer == null) return false;
    return memberId == viewer || recordedBy == viewer || members.contains(viewer);
  }
}

/// Cycle settings (system-wide; one record).
class CxSettings {
  const CxSettings([this.record]);
  final TrackerRecord? record;
  Map<String, dynamic> get _f => record?.fields ?? const {};

  String _term(String k, String fallback) {
    final v = (_f['terms'] as Map?)?[k];
    return v is String && v.trim().isNotEmpty ? v.trim() : fallback;
  }

  String periodWord(String fallback) => _term('period', fallback);
  String cycleWord(String fallback) => _term('cycle', fallback);
  String menstruationWord(String fallback) => _term('menstruation', fallback);
  Map<String, String> get terms => {
    for (final e in ((_f['terms'] as Map?) ?? const {}).entries)
      if (e.key is String && e.value is String) e.key as String: e.value as String,
  };

  String? phaseName(String key) {
    final v = (_f['phaseNames'] as Map?)?[key];
    return v is String && v.trim().isNotEmpty ? v.trim() : null;
  }

  int? phaseColor(String key) => ((_f['phaseColors'] as Map?)?[key] as num?)?.toInt();

  Set<String> _set(String k, Iterable<String> fallback) {
    final v = _f[k];
    return v is List
        ? {
            for (final x in v)
              if (x is String) x,
          }
        : {...fallback};
  }

  Set<String> get indicators => _set('indicators', cxIndicators.keys);
  Set<String> get categories => _set('categories', cxLogCategories.keys);
  Set<String> get hiddenSections => _set('hidden', const []);
  Set<String> get hiddenSymptoms => _set('hiddenSym', const []);
  List<String> get sectionOrder => [
    for (final x in (_f['order'] as List?) ?? const [])
      if (x is String) x,
  ];
  bool get predictions => _f['predict'] != false;
  bool get fertile => _f['fertile'] != false;
  bool get phaseInfo => _f['phaseInfo'] != false;
  bool get autoAttribute => _f['autoAttr'] != false;
  bool get discreet => _f['discreet'] != false;
  bool get lock => _f['lock'] == true;
  int get firstWeekday => (_f['week'] as num?)?.toInt() ?? DateTime.monday;
  String get defaultView => _f['view'] as String? ?? 'month';
  String get tempUnit => _f['tempUnit'] as String? ?? 'C';
}

/// A headmate's own notes and comfort preferences for cycle days.
class CxMemberNotes {
  const CxMemberNotes(this.record);
  final TrackerRecord record;
  String? get memberId => record.memberId;
  String? get notes => record.body;
  List<String> get comfort => record.strings('comfort');
  bool get isPrivate => record.isPrivate;
}

/// A cycle reminder.
class CxReminder {
  const CxReminder(this.record);
  final TrackerRecord record;
  String get id => record.id;

  /// `period`, `daily`, `start`, `end`, `med`, `care`, `custom`.
  String get type => record.str('type') ?? 'custom';
  int get minutes => record.integer('min') ?? 20 * 60;
  int get daysBefore => record.integer('before') ?? 2;
  List<int> get weekdays => [
    for (final x in (record.fields['days'] as List?) ?? const [])
      if (x is num) x.toInt(),
  ];
  bool get enabled => record.fields['on'] != false;
  String get title => record.title;
  String? get body => record.body;
}

// ─────────────────────────────── Forecast ────────────────────────────────

enum CxConfidence { none, low, medium, high }

/// Why an estimate is uncertain.
enum CxReason { fewCycles, irregular, recentChange, ongoingPeriod, late, generic }

@immutable
class CxUpcoming {
  const CxUpcoming({
    required this.start,
    required this.earliest,
    required this.latest,
    required this.periodDays,
    this.ovulation,
    this.ovulationEarliest,
    this.ovulationLatest,
    this.fertileStart,
    this.fertileEnd,
  });
  final DateTime start;
  final DateTime earliest;
  final DateTime latest;
  final int periodDays;
  final DateTime? ovulation;
  final DateTime? ovulationEarliest;
  final DateTime? ovulationLatest;
  final DateTime? fertileStart;
  final DateTime? fertileEnd;
}

@immutable
class CxForecast {
  const CxForecast({
    required this.enabled,
    required this.lastStart,
    required this.cycleDay,
    required this.meanLength,
    required this.sd,
    required this.sample,
    required this.confidence,
    required this.reasons,
    required this.upcoming,
    required this.periodDays,
    required this.bleedingToday,
    required this.late,
  });

  final bool enabled;
  final DateTime? lastStart;
  final int? cycleDay;

  /// Weighted mean of recent cycle lengths.
  final double? meanLength;
  final double? sd;

  /// Completed cycles the estimate is based on.
  final int sample;
  final CxConfidence confidence;
  final List<CxReason> reasons;
  final List<CxUpcoming> upcoming;

  /// Estimated period length for future periods.
  final int periodDays;

  /// Flow level recorded today (0 if none).
  final int bleedingToday;

  /// Today is past the latest estimated start and no new period was logged.
  final bool late;

  CxUpcoming? get next => upcoming.firstOrNull;
  int? daysUntil(DateTime today) => next == null ? null : cxDaysBetween(cxDay(today), next!.start);

  /// Cycle length used to lay out phases (falls back to 28).
  int get layoutLength => (meanLength ?? 28).round().clamp(18, 50);

  static CxForecast compute({
    required CycleStats stats,
    required Map<String, CycleEntry> byDate,
    required DateTime today,
    bool enabled = true,
    bool fertile = true,
    int count = 3,
  }) {
    final t = cxDay(today);
    final lengths = stats.cycleLengths;
    final starts = stats.periodStarts.where((s) => !s.isAfter(t)).toList();
    final last = starts.lastOrNull;
    var day = last == null ? null : cxDaysBetween(last, t) + 1;
    if (day != null && day > 90) day = null;
    final periodDays = (stats.averagePeriodLength ?? 5).round().clamp(2, 10);
    final bleeding = byDate[CycleStats.dateKey(t)]?.flow ?? 0;

    if (!enabled || last == null || lengths.isEmpty) {
      return CxForecast(
        enabled: enabled,
        lastStart: last,
        cycleDay: day,
        meanLength: lengths.isEmpty ? null : lengths.reduce((a, b) => a + b) / lengths.length,
        sd: null,
        sample: lengths.length,
        confidence: CxConfidence.none,
        reasons: [if (lengths.isEmpty) CxReason.fewCycles],
        upcoming: const [],
        periodDays: periodDays,
        bleedingToday: bleeding,
        late: false,
      );
    }

    final reasons = <CxReason>[];
    var recent = lengths.length > 6 ? lengths.sublist(lengths.length - 6) : [...lengths];
    // A recent shift: the last two cycles both differ from the earlier ones
    // by more than five days in the same direction. Lean on recent cycles.
    if (lengths.length >= 5) {
      final older = lengths.sublist(0, lengths.length - 2);
      final om = older.reduce((a, b) => a + b) / older.length;
      final a = lengths[lengths.length - 2] - om, b = lengths.last - om;
      if (a.abs() > 5 && b.abs() > 5 && a.sign == b.sign) {
        reasons.add(CxReason.recentChange);
        recent = lengths.sublist(lengths.length - 3);
      }
    }
    // Recent cycles count more (weights 1..n).
    var ws = 0.0, sum = 0.0;
    for (var i = 0; i < recent.length; i++) {
      ws += i + 1;
      sum += recent[i] * (i + 1);
    }
    final mean = sum / ws;
    final plain = recent.reduce((a, b) => a + b) / recent.length;
    final sd = recent.length < 2
        ? null
        : math.sqrt(recent.fold(0.0, (s, l) => s + (l - plain) * (l - plain)) / recent.length);
    final sample = lengths.length;
    if (sample < 3) reasons.add(CxReason.fewCycles);
    if (sd != null && sd > 5) reasons.add(CxReason.irregular);
    final half = sample == 1
        ? 4
        : sample == 2
        ? 3
        : math.max(1, (sd ?? 2).round()).clamp(1, 10);
    final confidence = sample >= 4 && (sd ?? 9) <= 2.5
        ? CxConfidence.high
        : sample >= 2 && (sd ?? 9) <= 5
        ? CxConfidence.medium
        : CxConfidence.low;

    final len = mean.round();
    final upcoming = <CxUpcoming>[];
    var start = cxAdd(last, len);
    // If the estimate is already in the past, keep the range honest: the
    // next period hasn't been logged yet, so it can't be before tomorrow.
    final late = cxAdd(start, half).isBefore(t);
    if (late) reasons.add(CxReason.late);
    if (!start.isAfter(t)) start = cxAdd(t, 1);
    for (var i = 0; i < count; i++) {
      final s = i == 0 ? start : cxAdd(start, len * i);
      final spread = half + i; // uncertainty grows further out
      final earliest = i == 0 && late ? s : cxAdd(s, -spread);
      DateTime? ov, ovE, ovL, fs, fe;
      if (fertile) {
        // Ovulation is commonly estimated about two weeks before the next
        // period. This is a calendar estimate, not a detection.
        ov = cxAdd(s, -14);
        ovE = cxAdd(ov, -(2 + (half ~/ 2)));
        ovL = cxAdd(ov, 2 + (half ~/ 2));
        fs = cxAdd(ovE, -3);
        fe = cxAdd(ovL, 1);
      }
      upcoming.add(
        CxUpcoming(
          start: s,
          earliest: earliest.isBefore(t) ? cxAdd(t, 1) : earliest,
          latest: cxAdd(s, spread),
          periodDays: periodDays,
          ovulation: ov,
          ovulationEarliest: ovE,
          ovulationLatest: ovL,
          fertileStart: fs,
          fertileEnd: fe,
        ),
      );
    }
    if (bleeding >= 2 && day != null && day <= periodDays + 2) reasons.add(CxReason.ongoingPeriod);
    reasons.add(CxReason.generic);
    return CxForecast(
      enabled: true,
      lastStart: last,
      cycleDay: day,
      meanLength: mean,
      sd: sd,
      sample: sample,
      confidence: confidence,
      reasons: reasons,
      upcoming: upcoming,
      periodDays: periodDays,
      bleedingToday: bleeding,
      late: late,
    );
  }

  /// True when [d] falls in an estimated (not recorded) period.
  bool estimatedPeriodOn(DateTime d) {
    for (final u in upcoming) {
      if (!d.isBefore(u.start) && d.isBefore(cxAdd(u.start, u.periodDays))) return true;
    }
    return false;
  }

  bool fertileOn(DateTime d) {
    for (final u in upcoming) {
      if (u.fertileStart != null && !d.isBefore(u.fertileStart!) && !d.isAfter(u.fertileEnd!)) return true;
    }
    return false;
  }

  bool ovulationOn(DateTime d) => upcoming.any((u) => u.ovulation != null && cxDay(u.ovulation!) == cxDay(d));
}

/// Phases laid out for a cycle of the forecast's length, with the user's
/// names and colours applied.
List<CyclePhase> cxPhases({
  required CxForecast forecast,
  required double? averagePeriod,
  required Map<String, String> defaultNames,
  required CxSettings settings,
  List<CyclePhase>? custom,
}) {
  final base =
      custom ??
      defaultPhases(
        averageCycle: forecast.layoutLength.toDouble(),
        averagePeriod: averagePeriod,
        names: defaultNames,
      );
  return [
    for (final p in base)
      CyclePhase(
        key: p.key,
        name: settings.phaseName(p.key) ?? p.name,
        startDay: p.startDay,
        endDay: p.endDay,
        color: settings.phaseColor(p.key) ?? p.color,
        record: p.record,
      ),
  ];
}

/// The phase for [cycleDay]; a day past the last phase (a long cycle) stays
/// in the last phase rather than being dropped.
CyclePhase? cxPhaseFor(int? cycleDay, List<CyclePhase> phases) {
  if (cycleDay == null || phases.isEmpty) return null;
  return phaseFor(cycleDay, phases) ?? (cycleDay > phases.last.endDay ? phases.last : null);
}

// ─────────────────────────────── Cycles ──────────────────────────────────

/// One cycle from a period start to the day before the next start.
@immutable
class CxCycle {
  const CxCycle({required this.start, required this.end, required this.length, required this.periodDays});
  final DateTime start;

  /// Last day (inclusive); null for the current, unfinished cycle.
  final DateTime? end;
  final int? length;
  final int periodDays;
  bool get current => end == null;
  bool contains(DateTime d) => !d.isBefore(start) && (end == null || !d.isAfter(end!));
}

/// Cycles oldest first, from period starts and recorded bleeding.
List<CxCycle> cxCycles(CycleStats stats, Map<String, CycleEntry> byDate) {
  final s = stats.periodStarts;
  return [
    for (var i = 0; i < s.length; i++)
      () {
        // Period days: consecutive bleeding days, allowing a one-day gap.
        var n = 0, gap = 0;
        for (var d = s[i]; n + gap < 15; d = cxAdd(d, 1)) {
          if ((byDate[CycleStats.dateKey(d)]?.flow ?? 0) >= 2) {
            n += gap + 1;
            gap = 0;
          } else if (gap == 0 && n > 0) {
            gap = 1;
          } else {
            break;
          }
        }
        final next = i + 1 < s.length ? s[i + 1] : null;
        return CxCycle(
          start: s[i],
          end: next == null ? null : cxAdd(next, -1),
          length: next == null ? null : cxDaysBetween(s[i], next),
          periodDays: math.max(1, n),
        );
      }(),
  ];
}

/// Range choices for insights.
enum CxRange { current, previous, last3, last6, last12, all, custom }

/// Inclusive date range for [r] (null = no data to cover).
(DateTime, DateTime)? cxRangeDates(
  CxRange r,
  List<CxCycle> cycles,
  DateTime today, {
  (DateTime, DateTime)? custom,
}) {
  final t = cxDay(today);
  if (r == CxRange.custom) return custom;
  if (cycles.isEmpty) return r == CxRange.all ? (cxAdd(t, -365), t) : null;
  switch (r) {
    case CxRange.current:
      return (cycles.last.start, t);
    case CxRange.previous:
      if (cycles.length < 2) return null;
      final p = cycles[cycles.length - 2];
      return (p.start, p.end!);
    case CxRange.last3:
    case CxRange.last6:
    case CxRange.last12:
      final n = r == CxRange.last3
          ? 3
          : r == CxRange.last6
          ? 6
          : 12;
      final done = cycles.where((c) => !c.current).toList();
      if (done.isEmpty) return null;
      final pick = done.length > n ? done.sublist(done.length - n) : done;
      return (pick.first.start, pick.last.end!);
    case CxRange.all:
      return (cycles.first.start, t);
    case CxRange.custom:
      return custom;
  }
}

// ─────────────────────────────── Insights ────────────────────────────────

/// A day's combined record for analysis: shared flow plus every log.
@immutable
class CxDayData {
  const CxDayData({required this.day, this.entry, this.logs = const []});
  final DateTime day;
  final CycleEntry? entry;
  final List<CxLog> logs;

  int get flow {
    var f = entry?.flow ?? 0;
    for (final l in logs) {
      if ((l.flow ?? 0) > f) f = l.flow!;
    }
    return f;
  }

  /// Symptom key → strongest severity recorded that day.
  Map<String, int> get symptoms {
    final out = <String, int>{for (final s in entry?.symptoms ?? const <String>[]) s: 1};
    for (final l in logs) {
      for (final e in l.symptoms.entries) {
        if ((out[e.key] ?? 0) < e.value) out[e.key] = e.value;
      }
    }
    return out;
  }

  double? feeling(String key) {
    final v = [for (final l in logs) ?l.feelings[key]];
    return v.isEmpty ? null : v.reduce((a, b) => a + b) / v.length;
  }

  int? get sleepQuality {
    final v = [for (final l in logs) ?l.sleepQuality];
    return v.isEmpty ? null : (v.reduce((a, b) => a + b) / v.length).round();
  }

  bool get hasAnything => (entry != null) || logs.isNotEmpty;
}

Map<String, CxDayData> cxDayIndex(Map<String, CycleEntry> byDate, List<CxLog> logs) {
  final byDay = <String, List<CxLog>>{};
  for (final l in logs) {
    (byDay[l.date] ??= []).add(l);
  }
  final keys = {...byDate.keys, ...byDay.keys};
  return {
    for (final k in keys)
      if (DateTime.tryParse(k) != null)
        k: CxDayData(day: DateTime.parse(k), entry: byDate[k], logs: byDay[k] ?? const []),
  };
}

/// An observation drawn from logged data, with how many observations back
/// it. Never a diagnosis and never a claim of cause.
@immutable
class CxObservation {
  const CxObservation({required this.en, required this.es, required this.count, required this.kind});
  final String en;
  final String es;

  /// Number of logged days/nights/cycles it's based on.
  final int count;

  /// `symptom`, `sleep`, `mood`, `energy`, `regularity`, `length`, `more`.
  final String kind;
}

String _lbl(String key, bool es, Map<String, String> custom) {
  final l = cxSymptomLabels[key] ?? cxFeelings[key];
  if (l != null) return es ? l.$2 : l.$1;
  return custom[key] ?? key;
}

/// Observations from the logged data. [sleep] maps a date key to a 1–5
/// quality score for the night that ended that morning; [mood] maps a date
/// key to the day's average mood (1–5).
List<CxObservation> cxObservations({
  required List<CxCycle> cycles,
  required Map<String, CxDayData> days,
  required List<CyclePhase> phases,
  required DateTime today,
  Map<String, int> sleep = const {},
  Map<String, double> mood = const {},
  Map<String, String> customLabels = const {},
}) {
  final out = <CxObservation>[];
  final done = cycles.where((c) => !c.current).toList();
  if (done.length < 3) {
    out.add(
      CxObservation(
        en: 'More completed cycle records are needed to identify a reliable pattern (${done.length} of 3 so far).',
        es: 'Hacen falta más ciclos completos para ver un patrón fiable (${done.length} de 3 por ahora).',
        count: done.length,
        kind: 'more',
      ),
    );
  }
  final starts = [for (final c in cycles) c.start];
  int? cd(DateTime d) => cycleDayOn(d, starts);

  // Symptoms during the last two periods vs other logged days.
  final lastTwo = cycles.length >= 2 ? cycles.sublist(cycles.length - 2) : cycles;
  if (lastTwo.isNotEmpty) {
    final periodKeys = <String>{
      for (final c in lastTwo)
        for (var i = 0; i < c.periodDays; i++) CycleStats.dateKey(cxAdd(c.start, i)),
    };
    final periodLogged = periodKeys.where((k) => days[k]?.hasAnything ?? false).toList();
    final otherLogged = [
      for (final e in days.entries)
        if (!periodKeys.contains(e.key) && e.value.hasAnything && !e.value.day.isBefore(lastTwo.first.start))
          e.key,
    ];
    if (periodLogged.length >= 3) {
      final counts = <String, (int, int)>{};
      for (final k in periodLogged) {
        for (final s in days[k]!.symptoms.keys) {
          counts[s] = ((counts[s]?.$1 ?? 0) + 1, counts[s]?.$2 ?? 0);
        }
      }
      for (final k in otherLogged) {
        for (final s in days[k]!.symptoms.keys) {
          if (counts.containsKey(s)) counts[s] = (counts[s]!.$1, counts[s]!.$2 + 1);
        }
      }
      final ranked = counts.entries.toList()..sort((a, b) => b.value.$1.compareTo(a.value.$1));
      for (final e in ranked.take(3)) {
        final inP = e.value.$1, inO = e.value.$2;
        final pr = inP / periodLogged.length;
        final or = otherLogged.isEmpty ? 0.0 : inO / otherLogged.length;
        if (inP >= 2 && pr >= 0.3 && pr > or * 1.5) {
          final n = lastTwo.length == 2 ? 'previous two periods' : 'last period';
          final nEs = lastTwo.length == 2 ? 'tus dos últimos periodos' : 'tu último periodo';
          out.add(
            CxObservation(
              en: '${_lbl(e.key, false, customLabels)} was recorded more often during your $n ($inP of ${periodLogged.length} logged period days, vs $inO of ${otherLogged.length} other logged days).',
              es: '${_lbl(e.key, true, customLabels)} se registró más durante $nEs ($inP de ${periodLogged.length} días de periodo registrados, frente a $inO de ${otherLogged.length} otros días).',
              count: periodLogged.length + otherLogged.length,
              kind: 'symptom',
            ),
          );
        }
      }
    }
  }

  // Most-recorded symptoms in the last completed cycle.
  if (done.isNotEmpty) {
    final c = done.last;
    final counts = <String, int>{};
    var logged = 0;
    for (var d = c.start; !d.isAfter(c.end!); d = cxAdd(d, 1)) {
      final x = days[CycleStats.dateKey(d)];
      if (x == null || !x.hasAnything) continue;
      logged++;
      for (final s in x.symptoms.keys) {
        counts[s] = (counts[s] ?? 0) + 1;
      }
    }
    final top = counts.entries.where((e) => e.value >= 3).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    for (final e in top.take(2)) {
      out.add(
        CxObservation(
          en: 'You recorded ${_lbl(e.key, false, customLabels).toLowerCase()} on ${e.value} days of your last cycle.',
          es: 'Registraste ${_lbl(e.key, true, customLabels).toLowerCase()} ${e.value} días en tu último ciclo.',
          count: logged,
          kind: 'symptom',
        ),
      );
    }
  }

  // Sleep quality and mood by phase: only when a phase differs clearly and
  // has at least three observations.
  void byPhase(Map<String, num> values, String kind, String enWhat, String esWhat, {double gap = 0.7}) {
    if (values.length < 6) return;
    final all = values.values.fold<double>(0, (s, v) => s + v) / values.length;
    final per = <String, List<num>>{};
    for (final e in values.entries) {
      final d = DateTime.tryParse(e.key);
      if (d == null) continue;
      final p = cxPhaseFor(cd(d), phases);
      if (p != null) (per[p.key] ??= []).add(e.value);
    }
    CyclePhase? low;
    double? lowAvg;
    var lowN = 0;
    for (final p in phases) {
      final v = per[p.key];
      if (v == null || v.length < 3) continue;
      final a = v.fold<double>(0, (s, x) => s + x) / v.length;
      if (lowAvg == null || a < lowAvg) {
        low = p;
        lowAvg = a;
        lowN = v.length;
      }
    }
    if (low != null && lowAvg != null && all - lowAvg >= gap) {
      out.add(
        CxObservation(
          en: 'Your recorded $enWhat was lower during the ${low.name} phase (average ${lowAvg.toStringAsFixed(1)} over $lowN days, vs ${all.toStringAsFixed(1)} overall).',
          es: 'Tu $esWhat registrado fue más bajo en la fase ${low.name} (media ${lowAvg.toStringAsFixed(1)} en $lowN días, frente a ${all.toStringAsFixed(1)} en total).',
          count: values.length,
          kind: kind,
        ),
      );
    }
  }

  final sleepAll = <String, num>{...sleep};
  for (final e in days.entries) {
    final q = e.value.sleepQuality;
    if (q != null) sleepAll[e.key] = q;
  }
  byPhase(sleepAll, 'sleep', 'sleep quality', 'calidad de sueño');
  byPhase(mood, 'mood', 'mood', 'ánimo', gap: 0.5);
  final energy = <String, num>{
    for (final e in days.entries)
      if (e.value.feeling('energy') != null) e.key: e.value.feeling('energy')!,
  };
  byPhase(energy, 'energy', 'energy', 'energía', gap: 0.7);

  // Regularity and the last cycle against the average.
  final lens = [for (final c in done) ?c.length];
  if (lens.length >= 3) {
    final m = lens.reduce((a, b) => a + b) / lens.length;
    final sd = math.sqrt(lens.fold(0.0, (s, l) => s + (l - m) * (l - m)) / lens.length);
    out.add(
      CxObservation(
        en: sd <= 3
            ? 'Your recorded cycle lengths have been fairly steady (they vary by about ±${sd.toStringAsFixed(1)} days).'
            : 'Your recorded cycle lengths vary by about ±${sd.toStringAsFixed(1)} days, so estimates are shown as wider ranges.',
        es: sd <= 3
            ? 'La duración de tus ciclos ha sido bastante estable (varía unos ±${sd.toStringAsFixed(1)} días).'
            : 'La duración de tus ciclos varía unos ±${sd.toStringAsFixed(1)} días, así que las estimaciones se muestran como rangos más amplios.',
        count: lens.length,
        kind: 'regularity',
      ),
    );
    final diff = lens.last - m;
    if (diff.abs() >= 5) {
      out.add(
        CxObservation(
          en: 'Your last recorded cycle was ${diff.abs().round()} days ${diff > 0 ? 'longer' : 'shorter'} than your average of ${m.round()} days.',
          es: 'Tu último ciclo registrado fue ${diff.abs().round()} días más ${diff > 0 ? 'largo' : 'corto'} que tu media de ${m.round()} días.',
          count: lens.length,
          kind: 'length',
        ),
      );
    }
  }
  return out;
}

/// For one symptom: per cycle, days it was recorded and days logged.
List<(CxCycle, int, int)> cxSymptomByCycle(
  String key,
  List<CxCycle> cycles,
  Map<String, CxDayData> days,
  DateTime today,
) => [
  for (final c in cycles)
    () {
      var withIt = 0, logged = 0;
      final end = c.end ?? cxDay(today);
      for (var d = c.start; !d.isAfter(end); d = cxAdd(d, 1)) {
        final x = days[CycleStats.dateKey(d)];
        if (x == null || !x.hasAnything) continue;
        logged++;
        if (x.symptoms.containsKey(key)) withIt++;
      }
      return (c, withIt, logged);
    }(),
];

/// Symptom → phase key → days recorded, within [from]..[to].
Map<String, Map<String, int>> cxSymptomsByPhase(
  Map<String, CxDayData> days,
  List<CxCycle> cycles,
  List<CyclePhase> phases, {
  DateTime? from,
  DateTime? to,
}) {
  final starts = [for (final c in cycles) c.start];
  final out = <String, Map<String, int>>{};
  for (final x in days.values) {
    if (from != null && x.day.isBefore(from)) continue;
    if (to != null && x.day.isAfter(to)) continue;
    final p = cxPhaseFor(cycleDayOn(x.day, starts), phases);
    if (p == null) continue;
    for (final s in x.symptoms.keys) {
      final m = out[s] ??= {};
      m[p.key] = (m[p.key] ?? 0) + 1;
    }
  }
  return out;
}

/// Symptom frequency (days recorded) within a range, most frequent first.
List<MapEntry<String, int>> cxSymptomFrequency(Map<String, CxDayData> days, {DateTime? from, DateTime? to}) {
  final c = <String, int>{};
  for (final x in days.values) {
    if (from != null && x.day.isBefore(from)) continue;
    if (to != null && x.day.isAfter(to)) continue;
    for (final s in x.symptoms.keys) {
      c[s] = (c[s] ?? 0) + 1;
    }
  }
  return c.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
}
