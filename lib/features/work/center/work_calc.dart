import 'dart:math' as math;

import 'package:prism_plurality/domain/models/work.dart';

/// Pure Work calculations. Everything works from exact timestamps and
/// seconds; money stays in integer hundredths and is rounded once per
/// slice. Nothing here reads providers, so it is easy to test.

DateTime dayOf(DateTime t) => DateTime(t.year, t.month, t.day);
DateTime addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);
String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
DateTime? parseDay(Object? s) {
  if (s is! String || s.length < 10) return null;
  final t = DateTime.tryParse(s);
  return t == null ? null : dayOf(t);
}

/// Start of the week holding [d]; [first] is DateTime.monday..sunday.
DateTime weekStart(DateTime d, int first) {
  final x = dayOf(d);
  return addDays(x, -((x.weekday - first + 7) % 7));
}

// ── Breaks ───────────────────────────────────────────────────────────────────

class WorkBreak {
  const WorkBreak(this.start, this.end, {this.paid = false});
  final DateTime start;
  final DateTime end;
  final bool paid;

  int get seconds => math.max(0, end.difference(start).inSeconds);

  Map<String, Object?> toJson() => {
    's': start.toIso8601String(),
    'e': end.toIso8601String(),
    if (paid) 'paid': true,
  };

  static WorkBreak? fromJson(Object? j) {
    if (j is! Map) return null;
    final s = DateTime.tryParse('${j['s']}');
    final e = DateTime.tryParse('${j['e']}');
    if (s == null || e == null || !e.isAfter(s)) return null;
    return WorkBreak(s, e, paid: j['paid'] == true);
  }
}

// ── Compensation rules ───────────────────────────────────────────────────────

/// Per-job pay rules beyond the hourly rate snapshot on each shift.
class PayRules {
  const PayRules({
    this.weekendPct = 0,
    this.eveningPct = 0,
    this.eveningFromHour = 18,
    this.holidayPct = 0,
    this.holidays = const {},
    this.overtime = false,
    this.overtimeWeeklyHours = 40,
    this.overtimeDailyHours = 0,
    this.overtimeMultiplier = 1.5,
    this.perShiftCents,
  });

  final double weekendPct;
  final double eveningPct;
  final int eveningFromHour;
  final double holidayPct;

  /// Day keys (yyyy-mm-dd) treated as holidays.
  final Set<String> holidays;
  final bool overtime;
  final double overtimeWeeklyHours;

  /// 0 = no daily threshold.
  final double overtimeDailyHours;
  final double overtimeMultiplier;

  /// Fixed pay per shift instead of hourly, when set.
  final int? perShiftCents;

  static const none = PayRules();
}

/// Extra details for one shift (tips, timed breaks, ...).
class ShiftExtras {
  const ShiftExtras({this.breaks = const [], this.tipsCents = 0, this.bonusCents = 0, this.extraCents = 0});
  final List<WorkBreak> breaks;
  final int tipsCents;
  final int bonusCents;
  final int extraCents;

  static const none = ShiftExtras();
}

// ── Day slicing ──────────────────────────────────────────────────────────────

/// Paid seconds of one shift on one local day, plus the evening part.
class ShiftSlice {
  const ShiftSlice(this.day, this.seconds, this.eveningSeconds);
  final DateTime day;
  final int seconds;
  final int eveningSeconds;
}

int _overlap(DateTime a0, DateTime a1, DateTime b0, DateTime b1) {
  final s = a0.isAfter(b0) ? a0 : b0;
  final e = a1.isBefore(b1) ? a1 : b1;
  return e.isAfter(s) ? e.difference(s).inSeconds : 0;
}

/// Splits a shift into per-day paid seconds. Timed unpaid breaks are taken
/// off the day they happened on; any untimed unpaid break time (the legacy
/// `breakSeconds`) is spread in proportion. Slices always sum to the
/// shift's exact paid seconds.
List<ShiftSlice> sliceShift(
  WorkSession s,
  DateTime now, {
  ShiftExtras extras = ShiftExtras.none,
  int eveningFromHour = 18,
}) {
  final start = s.startedAt;
  final end = s.endedAt ?? now;
  if (!end.isAfter(start)) return const [];
  final unpaidTimed = [
    for (final b in extras.breaks)
      if (!b.paid) b,
  ];
  final totalPaid = s.workedAt(now).inSeconds;
  if (totalPaid <= 0) return const [];

  final raw = <(DateTime, int, int)>[]; // day, net of timed breaks, evening
  var cursor = start;
  while (cursor.isBefore(end)) {
    final d = dayOf(cursor);
    final next = addDays(d, 1);
    final sliceEnd = next.isBefore(end) ? next : end;
    var sec = sliceEnd.difference(cursor).inSeconds;
    for (final b in unpaidTimed) {
      sec -= _overlap(b.start, b.end, cursor, sliceEnd);
    }
    final eveStart = DateTime(d.year, d.month, d.day, eveningFromHour);
    var eve = _overlap(eveStart, next, cursor, sliceEnd);
    for (final b in unpaidTimed) {
      final bs = b.start.isAfter(cursor) ? b.start : cursor;
      final be = b.end.isBefore(sliceEnd) ? b.end : sliceEnd;
      if (be.isAfter(bs)) eve -= _overlap(eveStart, next, bs, be);
    }
    raw.add((d, math.max(0, sec), math.max(0, eve)));
    cursor = sliceEnd;
  }
  final net = raw.fold<int>(0, (n, r) => n + r.$2);
  if (net <= 0) return const [];
  final out = <ShiftSlice>[];
  var assigned = 0;
  for (var i = 0; i < raw.length; i++) {
    final (d, sec, eve) = raw[i];
    final paid = i == raw.length - 1 ? totalPaid - assigned : (sec * totalPaid) ~/ net;
    assigned += paid;
    final evePaid = sec == 0 ? 0 : math.min(paid, (eve * paid) ~/ math.max(1, sec));
    out.add(ShiftSlice(d, paid, evePaid));
  }
  // Untimed unpaid break time is already out of workedAt, spread in
  // proportion above.
  return [
    for (final o in out)
      if (o.seconds > 0) o,
  ];
}

// ── Totals ───────────────────────────────────────────────────────────────────

class WorkAmount {
  const WorkAmount({
    this.seconds = 0,
    this.regularCents = 0,
    this.diffCents = 0,
    this.overtimeCents = 0,
    this.tipsCents = 0,
    this.bonusCents = 0,
    this.shifts = 0,
  });
  final int seconds;
  final int regularCents;
  final int diffCents;
  final int overtimeCents;
  final int tipsCents;

  /// Bonuses and other extra pay.
  final int bonusCents;
  final int shifts;

  int get cents => regularCents + diffCents + overtimeCents + tipsCents + bonusCents;
  int get extraCents => diffCents + overtimeCents + tipsCents + bonusCents;
  double get hours => seconds / 3600;

  WorkAmount operator +(WorkAmount o) => WorkAmount(
    seconds: seconds + o.seconds,
    regularCents: regularCents + o.regularCents,
    diffCents: diffCents + o.diffCents,
    overtimeCents: overtimeCents + o.overtimeCents,
    tipsCents: tipsCents + o.tipsCents,
    bonusCents: bonusCents + o.bonusCents,
    shifts: shifts + o.shifts,
  );

  static const zero = WorkAmount();
}

/// A planned shift occurrence (from the schedule or a prediction).
class PlannedShift {
  const PlannedShift({
    required this.id,
    required this.jobId,
    required this.start,
    required this.end,
    this.unpaidBreakSeconds = 0,
    this.rateCents = 0,
    this.status = 'scheduled',
    this.label,
  });
  final String id;
  final String jobId;
  final DateTime start;
  final DateTime end;
  final int unpaidBreakSeconds;
  final int rateCents;
  final String status;
  final String? label;

  int get paidSeconds => math.max(0, end.difference(start).inSeconds - unpaidBreakSeconds);
  int get cents => estimateEarningsCents(paidSeconds, rateCents);
}

/// Everything about one date range, from the same records every page uses.
class WorkSummary {
  WorkSummary({
    required this.from,
    required this.to,
    required this.completed,
    required this.active,
    required this.scheduled,
    required this.byDay,
    required this.scheduledByDay,
    required this.byJob,
    required this.shiftIds,
  });

  /// Inclusive start day.
  final DateTime from;

  /// Exclusive end (midnight after the last day).
  final DateTime to;
  final WorkAmount completed;

  /// The open shift's share so far.
  final WorkAmount active;

  /// Remaining planned shifts (start after now), not yet worked.
  final WorkAmount scheduled;
  final Map<DateTime, WorkAmount> byDay;
  final Map<DateTime, WorkAmount> scheduledByDay;
  final Map<String, WorkAmount> byJob;

  /// Ids of shifts with paid time in the range.
  final Set<String> shiftIds;

  WorkAmount get worked => completed + active;
  WorkAmount get projected => worked + scheduled;
  int get days => to.difference(from).inDays;
  int get avgPerShiftCents => worked.shifts == 0 ? 0 : worked.cents ~/ worked.shifts;
  int get avgHourlyCents => worked.seconds == 0 ? 0 : (worked.cents * 3600 / worked.seconds).round();
}

/// Removes exact duplicates (same job, start and end) so they don't count
/// twice. Keeps the first one seen.
List<WorkSession> dedupeSessions(Iterable<WorkSession> sessions) {
  final seen = <String>{};
  return [
    for (final s in sessions)
      if (seen.add(
        '${s.jobId}|${s.startedAt.toUtc().millisecondsSinceEpoch}|${s.endedAt?.toUtc().millisecondsSinceEpoch}',
      ))
        s,
  ];
}

/// Totals for [from] (inclusive day) to [to] (exclusive). Shifts crossing
/// midnight or the range edges are split by day. Overtime is worked out per
/// week (starting on [firstWeekday]) across the whole week, then credited
/// to the days in range.
WorkSummary summarize({
  required Iterable<WorkSession> sessions,
  required DateTime from,
  required DateTime to,
  required DateTime now,
  Map<String, ShiftExtras> extras = const {},
  Map<String, PayRules> rules = const {},
  Iterable<PlannedShift> planned = const [],
  int firstWeekday = DateTime.monday,
  String? jobId,
}) {
  final f = dayOf(from);
  final t = dayOf(to);
  final list = dedupeSessions(sessions.where((s) => jobId == null || s.jobId == jobId));

  // Overtime needs whole weeks, so look at the weeks around the range.
  final wFrom = weekStart(f, firstWeekday);
  final wTo = addDays(weekStart(addDays(t, -1), firstWeekday), 7);

  final byDay = <DateTime, WorkAmount>{};
  final byJob = <String, WorkAmount>{};
  final ids = <String>{};
  var completed = WorkAmount.zero;
  var active = WorkAmount.zero;

  // job → week → day → paid seconds (for overtime).
  final weekSecs = <String, Map<DateTime, Map<DateTime, (int, int)>>>{};

  for (final s in list) {
    final r = rules[s.jobId] ?? PayRules.none;
    final x = extras[s.id] ?? ShiftExtras.none;
    final slices = sliceShift(s, now, extras: x, eveningFromHour: r.eveningFromHour);
    if (slices.isEmpty) continue;
    final startDay = dayOf(s.startedAt);
    final totalPaid = slices.fold<int>(0, (n, e) => n + e.seconds);
    for (final sl in slices) {
      if (r.overtime && !sl.day.isBefore(wFrom) && sl.day.isBefore(wTo)) {
        final wk = weekStart(sl.day, firstWeekday);
        final days = weekSecs.putIfAbsent(s.jobId, () => {}).putIfAbsent(wk, () => {});
        final prev = days[sl.day];
        days[sl.day] = ((prev?.$1 ?? 0) + sl.seconds, s.hourlyRateCents);
      }
      if (sl.day.isBefore(f) || !sl.day.isBefore(t)) continue;
      final int regular;
      if (r.perShiftCents != null) {
        regular = totalPaid == 0 ? 0 : (r.perShiftCents! * sl.seconds / totalPaid).round();
      } else {
        regular = estimateEarningsCents(sl.seconds, s.hourlyRateCents);
      }
      var diff = 0;
      final rate = s.hourlyRateCents;
      if (r.weekendPct > 0 && sl.day.weekday >= DateTime.saturday) {
        diff += (estimateEarningsCents(sl.seconds, rate) * r.weekendPct / 100).round();
      }
      if (r.holidayPct > 0 && r.holidays.contains(dayKey(sl.day))) {
        diff += (estimateEarningsCents(sl.seconds, rate) * r.holidayPct / 100).round();
      }
      if (r.eveningPct > 0 && sl.eveningSeconds > 0) {
        diff += (estimateEarningsCents(sl.eveningSeconds, rate) * r.eveningPct / 100).round();
      }
      final a = WorkAmount(
        seconds: sl.seconds,
        regularCents: regular,
        diffCents: diff,
        tipsCents: sl.day == startDay ? x.tipsCents : 0,
        bonusCents: sl.day == startDay ? x.bonusCents + x.extraCents : 0,
        shifts: sl.day == startDay ? 1 : 0,
      );
      ids.add(s.id);
      byDay[sl.day] = (byDay[sl.day] ?? WorkAmount.zero) + a;
      byJob[s.jobId] = (byJob[s.jobId] ?? WorkAmount.zero) + a;
      if (s.isActive) {
        active = active + a;
      } else {
        completed = completed + a;
      }
    }
  }

  // Overtime premiums: (multiplier − 1) × rate for hours over the
  // threshold, credited to the day the threshold was crossed and after.
  for (final je in weekSecs.entries) {
    final r = rules[je.key] ?? PayRules.none;
    final weekly = (r.overtimeWeeklyHours * 3600).round();
    final daily = (r.overtimeDailyHours * 3600).round();
    for (final we in je.value.entries) {
      var running = 0;
      final days = we.value.keys.toList()..sort();
      for (final d in days) {
        final (sec, rate) = we.value[d]!;
        var ot = 0;
        if (weekly > 0) {
          final before = running;
          running += sec;
          ot = math.max(0, running - math.max(weekly, before));
        }
        if (daily > 0) ot = math.max(ot, sec - daily);
        if (ot <= 0 || d.isBefore(f) || !d.isBefore(t)) continue;
        final premium = (estimateEarningsCents(ot, rate) * (r.overtimeMultiplier - 1)).round();
        final a = WorkAmount(overtimeCents: premium);
        byDay[d] = (byDay[d] ?? WorkAmount.zero) + a;
        byJob[je.key] = (byJob[je.key] ?? WorkAmount.zero) + a;
        completed = completed + a;
      }
    }
  }

  // Remaining planned shifts.
  final schedByDay = <DateTime, WorkAmount>{};
  var scheduled = WorkAmount.zero;
  for (final p in planned) {
    if (jobId != null && p.jobId != jobId) continue;
    if (!p.start.isAfter(now)) continue;
    final d = dayOf(p.start);
    if (d.isBefore(f) || !d.isBefore(t)) continue;
    final a = WorkAmount(seconds: p.paidSeconds, regularCents: p.cents, shifts: 1);
    schedByDay[d] = (schedByDay[d] ?? WorkAmount.zero) + a;
    scheduled = scheduled + a;
  }

  return WorkSummary(
    from: f,
    to: t,
    completed: completed,
    active: active,
    scheduled: scheduled,
    byDay: byDay,
    scheduledByDay: schedByDay,
    byJob: byJob,
    shiftIds: ids,
  );
}

// ── Ranges ───────────────────────────────────────────────────────────────────

enum WorkRange { today, week, month, custom }

/// (from inclusive, to exclusive) for a preset range.
(DateTime, DateTime) rangeBounds(
  WorkRange r,
  DateTime now, {
  int firstWeekday = DateTime.monday,
  DateTime? customFrom,
  DateTime? customTo,
}) {
  final d = dayOf(now);
  return switch (r) {
    WorkRange.today => (d, addDays(d, 1)),
    WorkRange.week => (weekStart(d, firstWeekday), addDays(weekStart(d, firstWeekday), 7)),
    WorkRange.month => (DateTime(d.year, d.month), DateTime(d.year, d.month + 1)),
    WorkRange.custom => (dayOf(customFrom ?? d), addDays(dayOf(customTo ?? customFrom ?? d), 1)),
  };
}

/// The equivalent previous range (same length; previous month for months).
(DateTime, DateTime) previousBounds(WorkRange r, DateTime from, DateTime to) {
  if (r == WorkRange.month) return (DateTime(from.year, from.month - 1), from);
  final len = to.difference(from).inDays;
  return (addDays(from, -len), from);
}

// ── Recurrence ───────────────────────────────────────────────────────────────

/// A scheduled shift template, possibly repeating.
class ScheduleRule {
  const ScheduleRule({
    required this.id,
    required this.jobId,
    required this.start,
    required this.end,
    this.unpaidBreakSeconds = 0,
    this.rateCents = 0,
    this.status = 'scheduled',
    this.freq = 'none',
    this.weekdays = const [],
    this.intervalWeeks = 1,
    this.until,
    this.skip = const {},
    this.overrides = const {},
    this.label,
  });
  final String id;
  final String jobId;

  /// First occurrence start / end.
  final DateTime start;
  final DateTime end;
  final int unpaidBreakSeconds;
  final int rateCents;
  final String status;

  /// none, weekly, biweekly, custom (every [intervalWeeks] weeks).
  final String freq;

  /// Weekdays for weekly-style repeats; empty = the start's weekday.
  final List<int> weekdays;
  final int intervalWeeks;
  final DateTime? until;

  /// Occurrence day keys that were removed.
  final Set<String> skip;

  /// Per-occurrence changes: day key → {status, start, end}.
  final Map<String, Map<String, Object?>> overrides;
  final String? label;
}

/// Occurrences of [rules] that start in [from, to).
List<PlannedShift> expandSchedule(Iterable<ScheduleRule> rules, DateTime from, DateTime to) {
  final out = <PlannedShift>[];
  for (final r in rules) {
    final len = r.end.difference(r.start);
    final first = dayOf(r.start);
    final days = r.weekdays.isEmpty ? [r.start.weekday] : r.weekdays;
    final step = switch (r.freq) {
      'weekly' => 1,
      'biweekly' => 2,
      'custom' => math.max(1, r.intervalWeeks),
      _ => 0,
    };
    Iterable<DateTime> candidates() sync* {
      if (step == 0) {
        yield first;
        return;
      }
      final firstWeek = weekStart(first, DateTime.monday);
      var d = dayOf(from).isAfter(first) ? dayOf(from) : first;
      final last = r.until == null ? addDays(dayOf(to), 0) : _min(addDays(dayOf(r.until!), 1), dayOf(to));
      // Never loop more than ~3 years of days.
      var guard = 0;
      while (d.isBefore(last) && guard++ < 1200) {
        final weeks = weekStart(d, DateTime.monday).difference(firstWeek).inDays ~/ 7;
        if (weeks % step == 0 && days.contains(d.weekday)) yield d;
        d = addDays(d, 1);
      }
    }

    for (final d in candidates()) {
      final key = dayKey(d);
      if (r.skip.contains(key)) continue;
      final o = r.overrides[key];
      var s = DateTime(d.year, d.month, d.day, r.start.hour, r.start.minute);
      var e = s.add(len);
      final os = DateTime.tryParse('${o?['start']}');
      final oe = DateTime.tryParse('${o?['end']}');
      if (os != null) s = os;
      if (oe != null) e = oe;
      if (s.isBefore(from) || !s.isBefore(to)) continue;
      out.add(
        PlannedShift(
          id: '${r.id}@$key',
          jobId: r.jobId,
          start: s,
          end: e,
          unpaidBreakSeconds: r.unpaidBreakSeconds,
          rateCents: r.rateCents,
          status: '${o?['status'] ?? r.status}',
          label: r.label,
        ),
      );
    }
  }
  out.sort((a, b) => a.start.compareTo(b.start));
  return out;
}

DateTime _min(DateTime a, DateTime b) => a.isBefore(b) ? a : b;

/// Statuses that still count towards predictions.
bool countsAsPlanned(String status) =>
    status == 'scheduled' || status == 'confirmed' || status == 'rescheduled';

// ── Pay periods ──────────────────────────────────────────────────────────────

class PaySchedule {
  const PaySchedule({
    this.type = 'biweekly',
    this.anchor,
    this.lagDays = 5,
    this.customDays = 14,
    this.lastPaid,
    this.amountCents = 0,
  });

  /// weekly, biweekly, semimonthly, monthly, custom.
  final String type;

  /// A known period start.
  final DateTime? anchor;

  /// Days from period end to payday.
  final int lagDays;
  final int customDays;

  /// The last payday the user told us about; paydays repeat from it.
  final DateTime? lastPaid;

  /// A usual paycheck (gross), if the user set one.
  final int amountCents;

  /// Days in one period for weekly, every-2-weeks and custom schedules.
  int? get periodDays => switch (type) {
    'weekly' => 7,
    'biweekly' => 14,
    'custom' => math.max(1, customDays),
    _ => null,
  };

  static const fallback = PaySchedule();
}

class PayPeriod {
  const PayPeriod(this.start, this.end, this.payday);

  /// Inclusive start day.
  final DateTime start;

  /// Exclusive end.
  final DateTime end;
  final DateTime payday;

  DateTime get lastDay => addDays(end, -1);
}

PayPeriod payPeriodFor(PaySchedule p, DateTime date) {
  final d = dayOf(date);
  late DateTime s;
  late DateTime e;
  switch (p.type) {
    case 'semimonthly':
      if (d.day <= 15) {
        s = DateTime(d.year, d.month);
        e = DateTime(d.year, d.month, 16);
      } else {
        s = DateTime(d.year, d.month, 16);
        e = DateTime(d.year, d.month + 1);
      }
    case 'monthly':
      s = DateTime(d.year, d.month);
      e = DateTime(d.year, d.month + 1);
    default:
      final len = switch (p.type) {
        'weekly' => 7,
        'custom' => math.max(1, p.customDays),
        _ => 14,
      };
      final anchor = dayOf(p.anchor ?? DateTime(2024, 1, 1));
      final diff = d.difference(anchor).inDays;
      final n = (diff / len).floor();
      s = addDays(anchor, n * len);
      e = addDays(s, len);
  }
  return PayPeriod(s, e, addDays(e, p.lagDays - 1));
}

/// The period start that makes [lastPaid] a payday.
DateTime anchorForPayday(DateTime lastPaid, int periodDays, int lagDays) =>
    addDays(dayOf(lastPaid), -(lagDays - 1) - periodDays);

/// The pay periods whose payday is on or after [from], in order.
List<PayPeriod> upcomingPayPeriods(PaySchedule p, DateTime from, int count) {
  final d = dayOf(from);
  var pp = payPeriodFor(p, addDays(d, -(p.lagDays + 40)));
  final out = <PayPeriod>[];
  for (var guard = 0; out.length < count && guard < count + 80; guard++) {
    if (!pp.payday.isBefore(d)) out.add(pp);
    pp = payPeriodFor(p, pp.end);
  }
  return out;
}

// ── Prediction ───────────────────────────────────────────────────────────────

enum PredictPeriod { day, week, month, year }

class Prediction {
  const Prediction({
    required this.seconds,
    required this.cents,
    this.lowCents,
    this.highCents,
    this.note,
    this.averageMonth = false,
    this.insufficient = false,
  });
  final int seconds;
  final int cents;
  final int? lowCents;
  final int? highCents;
  final String? note;

  /// True when a month figure is an average rather than a real month.
  final bool averageMonth;
  final bool insufficient;

  static const empty = Prediction(seconds: 0, cents: 0, insufficient: true);
}

/// Optional extras applied to any prediction.
class PredictExtras {
  const PredictExtras({
    this.overtime = false,
    this.overtimeWeeklyHours = 40,
    this.overtimeMultiplier = 1.5,
    this.tipsPerShiftCents = 0,
    this.differentialPct = 0,
  });
  final bool overtime;
  final double overtimeWeeklyHours;
  final double overtimeMultiplier;
  final int tipsPerShiftCents;
  final double differentialPct;
}

int _withExtras(int seconds, int rate, int shifts, PredictExtras x, {int weeks = 1}) {
  var cents = estimateEarningsCents(seconds, rate);
  if (x.differentialPct > 0) cents += (cents * x.differentialPct / 100).round();
  if (x.overtime && weeks > 0) {
    final perWeek = seconds / weeks;
    final over = perWeek - x.overtimeWeeklyHours * 3600;
    if (over > 0) {
      cents += (estimateEarningsCents((over * weeks).round(), rate) * (x.overtimeMultiplier - 1)).round();
    }
  }
  cents += shifts * x.tipsPerShiftCents;
  return cents;
}

/// Simple: hours per day × days per week × rate. Months use the actual
/// month holding [now] (its real length), never "four weeks".
Prediction predictSimple({
  required double hoursPerDay,
  required int daysPerWeek,
  required int rateCents,
  required PredictPeriod period,
  required DateTime now,
  PredictExtras extras = const PredictExtras(),
}) {
  final daySec = (hoursPerDay * 3600).round();
  final weekSec = daySec * daysPerWeek;
  switch (period) {
    case PredictPeriod.day:
      return Prediction(seconds: daySec, cents: _withExtras(daySec, rateCents, 1, extras, weeks: 0));
    case PredictPeriod.week:
      return Prediction(seconds: weekSec, cents: _withExtras(weekSec, rateCents, daysPerWeek, extras));
    case PredictPeriod.month:
      final dim = DateTime(now.year, now.month + 1, 0).day;
      final sec = (weekSec * dim / 7).round();
      final shifts = (daysPerWeek * dim / 7).round();
      return Prediction(
        seconds: sec,
        cents: _withExtras(sec, rateCents, shifts, extras, weeks: (dim / 7).round()),
        averageMonth: true,
        note: 'Based on $dim days in this month.',
      );
    case PredictPeriod.year:
      final sec = (weekSec * 365 / 7).round();
      return Prediction(
        seconds: sec,
        cents: _withExtras(sec, rateCents, (daysPerWeek * 365 / 7).round(), extras, weeks: 52),
        note: 'A year of identical weeks.',
      );
  }
}

/// Custom: a planned week, weekday (1–7) → shifts. Months count each real
/// weekday in the month holding [now].
Prediction predictWeekPlan({
  required Map<int, List<PlannedShift>> week,
  required PredictPeriod period,
  required DateTime now,
  PredictExtras extras = const PredictExtras(),
}) {
  (int, int, int) forDay(int wd) {
    var sec = 0;
    var cents = 0;
    var n = 0;
    for (final p in week[wd] ?? const <PlannedShift>[]) {
      sec += p.paidSeconds;
      cents += p.cents;
      n++;
    }
    return (sec, cents, n);
  }

  Iterable<DateTime> days;
  final d = dayOf(now);
  switch (period) {
    case PredictPeriod.day:
      days = [d];
    case PredictPeriod.week:
      days = [for (var i = 0; i < 7; i++) addDays(weekStart(d, DateTime.monday), i)];
    case PredictPeriod.month:
      final dim = DateTime(d.year, d.month + 1, 0).day;
      days = [for (var i = 1; i <= dim; i++) DateTime(d.year, d.month, i)];
    case PredictPeriod.year:
      days = [for (var i = 0; i < 365; i++) addDays(DateTime(d.year), i)];
  }
  var sec = 0;
  var cents = 0;
  var n = 0;
  for (final day in days) {
    final (s, c, k) = forDay(day.weekday);
    sec += s;
    cents += c;
    n += k;
  }
  final weeks = (days.length / 7).round();
  if (extras.overtime && weeks > 0) {
    final avgRate = sec == 0 ? 0 : (cents * 3600 / sec).round();
    final over = sec / weeks - extras.overtimeWeeklyHours * 3600;
    if (over > 0) {
      cents += (estimateEarningsCents((over * weeks).round(), avgRate) * (extras.overtimeMultiplier - 1))
          .round();
    }
  }
  if (extras.differentialPct > 0) cents += (cents * extras.differentialPct / 100).round();
  cents += n * extras.tipsPerShiftCents;
  return Prediction(seconds: sec, cents: cents);
}

/// Historical: average of completed weeks in [weeks]. Needs at least two
/// weeks with work, otherwise says so.
Prediction predictHistorical({
  required Map<DateTime, WorkAmount> byWeek,
  required PredictPeriod period,
  required DateTime now,
}) {
  final worked = byWeek.values.where((w) => w.seconds > 0).toList();
  if (worked.length < 2) {
    return const Prediction(
      seconds: 0,
      cents: 0,
      insufficient: true,
      note: 'Needs at least two weeks with logged shifts.',
    );
  }
  final avgSec = worked.fold<int>(0, (n, w) => n + w.seconds) / byWeek.length;
  final avgCents = worked.fold<int>(0, (n, w) => n + w.cents) / byWeek.length;
  final lo = worked.map((w) => w.cents).reduce(math.min);
  final hi = worked.map((w) => w.cents).reduce(math.max);
  final factor = switch (period) {
    PredictPeriod.day => 1 / 7,
    PredictPeriod.week => 1.0,
    PredictPeriod.month => DateTime(now.year, now.month + 1, 0).day / 7,
    PredictPeriod.year => 365 / 7,
  };
  return Prediction(
    seconds: (avgSec * factor).round(),
    cents: (avgCents * factor).round(),
    lowCents: (lo * factor).round(),
    highCents: (hi * factor).round(),
    averageMonth: period == PredictPeriod.month,
    note: 'Average of ${byWeek.length} weeks.',
  );
}

/// Weekly totals for the [n] whole weeks before the week holding [now].
Map<DateTime, WorkAmount> weeklyHistory({
  required Iterable<WorkSession> sessions,
  required DateTime now,
  required int n,
  Map<String, ShiftExtras> extras = const {},
  Map<String, PayRules> rules = const {},
  int firstWeekday = DateTime.monday,
}) {
  final thisWeek = weekStart(now, firstWeekday);
  final out = <DateTime, WorkAmount>{};
  for (var i = n; i >= 1; i--) {
    final s = addDays(thisWeek, -7 * i);
    final sum = summarize(
      sessions: sessions,
      from: s,
      to: addDays(s, 7),
      now: now,
      extras: extras,
      rules: rules,
      firstWeekday: firstWeekday,
    );
    out[s] = sum.worked;
  }
  return out;
}

// ── Formatting helpers ───────────────────────────────────────────────────────

/// "7h 57m" (or "7h 57m 58s" with [seconds]).
String fmtDuration(int sec, {bool seconds = false}) {
  final h = sec ~/ 3600;
  final m = (sec % 3600) ~/ 60;
  final s = sec % 60;
  if (h == 0 && m == 0 && !seconds) return '${s > 0 ? '<1' : '0'}m';
  final b = StringBuffer();
  if (h > 0) b.write('${h}h ');
  b.write('${m}m');
  if (seconds) b.write(' ${s}s');
  return b.toString();
}
