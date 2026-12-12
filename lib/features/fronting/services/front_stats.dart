import 'package:prism_plurality/domain/models/fronting_session.dart';
import 'package:prism_plurality/domain/models/mood_entry.dart';

/// Pure fronting, mood and health statistics for the period and session
/// detail pages. Everything here works on plain lists so it can be tested
/// without a database, and only counts what was actually recorded.

/// One continuous stretch of time.
class Span {
  const Span(this.start, this.end);
  final DateTime start;
  final DateTime end;
  Duration get length => end.difference(start);
  bool contains(DateTime t) => !t.isBefore(start) && t.isBefore(end);
}

/// Time-of-day buckets used everywhere: night 0–6, morning 6–12,
/// afternoon 12–18, evening 18–24.
int dayPart(DateTime t) => t.hour ~/ 6;

/// Minutes of [spans] falling in each day part (0 night … 3 evening).
List<int> dayPartMinutes(Iterable<Span> spans) {
  final out = List.filled(4, 0);
  for (final s in spans) {
    var t = s.start;
    while (t.isBefore(s.end)) {
      final boundary = DateTime(t.year, t.month, t.day, (dayPart(t) + 1) * 6);
      final next = boundary.isBefore(s.end) ? boundary : s.end;
      out[dayPart(t)] += next.difference(t).inMinutes;
      t = next;
    }
  }
  return out;
}

/// Minutes of [spans] by weekday (index 0 = Monday).
List<int> weekdayMinutes(Iterable<Span> spans) {
  final out = List.filled(7, 0);
  for (final s in spans) {
    var t = s.start;
    while (t.isBefore(s.end)) {
      final midnight = DateTime(t.year, t.month, t.day + 1);
      final next = midnight.isBefore(s.end) ? midnight : s.end;
      out[t.weekday - 1] += next.difference(t).inMinutes;
      t = next;
    }
  }
  return out;
}

/// Merges overlapping spans.
List<Span> mergeSpans(Iterable<Span> spans) {
  final sorted = [...spans]..sort((a, b) => a.start.compareTo(b.start));
  final out = <Span>[];
  for (final s in sorted) {
    if (!s.end.isAfter(s.start)) continue;
    if (out.isNotEmpty && !s.start.isAfter(out.last.end)) {
      if (s.end.isAfter(out.last.end)) {
        out[out.length - 1] = Span(out.last.start, s.end);
      }
    } else {
      out.add(s);
    }
  }
  return out;
}

/// Intersection of two sorted, merged span lists.
List<Span> intersectSpans(List<Span> a, List<Span> b) {
  final out = <Span>[];
  var i = 0, j = 0;
  while (i < a.length && j < b.length) {
    final s = a[i].start.isAfter(b[j].start) ? a[i].start : b[j].start;
    final e = a[i].end.isBefore(b[j].end) ? a[i].end : b[j].end;
    if (e.isAfter(s)) out.add(Span(s, e));
    if (a[i].end.isBefore(b[j].end)) {
      i++;
    } else {
      j++;
    }
  }
  return out;
}

int _minutes(Iterable<Span> spans) =>
    spans.fold(0, (a, s) => a + s.length.inMinutes);

/// Each member's merged fronting spans, clipped to [from]..[to].
Map<String, List<Span>> memberSpans(
  Iterable<FrontingSession> sessions, {
  required DateTime from,
  required DateTime to,
}) {
  final raw = <String, List<Span>>{};
  for (final s in sessions) {
    final id = s.memberId;
    if (id == null || s.isDeleted || s.isSleep) continue;
    final a = s.startTime.isBefore(from) ? from : s.startTime;
    final e = s.endTime ?? to;
    final b = e.isAfter(to) ? to : e;
    if (!b.isAfter(a)) continue;
    raw.putIfAbsent(id, () => []).add(Span(a, b));
  }
  return {for (final e in raw.entries) e.key: mergeSpans(e.value)};
}

/// Mood check-in summary.
class MoodSummary {
  const MoodSummary({
    required this.count,
    required this.average,
    this.energy,
    this.stress,
    this.topEmotions = const [],
    this.daily = const [],
  });

  final int count;
  final double average;
  final double? energy;
  final double? stress;
  final List<(String, int)> topEmotions;

  /// Average mood for each of the last days (oldest first), null = none.
  final List<double?> daily;

  static MoodSummary? of(
    Iterable<MoodEntry> entries, {
    DateTime? now,
    int days = 14,
  }) {
    final list = entries.toList();
    if (list.isEmpty) return null;
    double? avg(Iterable<int?> xs) {
      final v = xs.whereType<int>().toList();
      return v.isEmpty ? null : v.reduce((a, b) => a + b) / v.length;
    }

    final emo = <String, int>{};
    for (final m in list) {
      for (final e in m.emotions) {
        emo[e] = (emo[e] ?? 0) + 1;
      }
    }
    final top = emo.entries.toList()
      ..sort(
        (a, b) => b.value != a.value
            ? b.value.compareTo(a.value)
            : a.key.compareTo(b.key),
      );
    final n = now ?? DateTime.now();
    final today = DateTime(n.year, n.month, n.day);
    final daily = <double?>[
      for (var i = days - 1; i >= 0; i--)
        avg([
          for (final m in list)
            if (_sameDay(m.recordedAt, today.subtract(Duration(days: i))))
              m.mood,
        ]),
    ];
    return MoodSummary(
      count: list.length,
      average: avg(list.map((m) => m.mood))!,
      energy: avg(list.map((m) => m.energy)),
      stress: avg(list.map((m) => m.stress)),
      topEmotions: [for (final e in top.take(4)) (e.key, e.value)],
      daily: daily,
    );
  }
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// A simple health check-in: when, who and which symptoms.
class HealthNote {
  const HealthNote(this.at, this.memberId, this.labels);
  final DateTime at;
  final String? memberId;
  final List<String> labels;
}

/// How often the given headmates front together, and how it goes.
class GroupFrontStats {
  const GroupFrontStats({
    required this.togetherMinutes,
    required this.stretches,
    required this.longest,
    required this.lastTogether,
    required this.dayParts,
    required this.pairs,
    required this.memberMinutes,
    required this.moodTogether,
    required this.moodApart,
    required this.healthTogether,
    required this.healthAll,
    required this.topSymptoms,
    required this.days,
  });

  /// Minutes when every one of them was fronting.
  final int togetherMinutes;

  /// Separate stretches together (5+ minutes).
  final int stretches;
  final Duration longest;
  final DateTime? lastTogether;
  final List<int> dayParts;

  /// (a, b, minutes) for every pair, most time first.
  final List<(String, String, int)> pairs;

  /// Each member's own fronting minutes in the window.
  final Map<String, int> memberMinutes;

  /// Their check-ins logged while all of them were out, and at other times.
  final MoodSummary? moodTogether;
  final MoodSummary? moodApart;
  final int healthTogether;
  final int healthAll;
  final List<(String, int)> topSymptoms;
  final int days;

  double get averageMinutes => stretches == 0 ? 0 : togetherMinutes / stretches;

  static GroupFrontStats compute({
    required List<String> memberIds,
    required Iterable<FrontingSession> sessions,
    required Iterable<MoodEntry> moods,
    Iterable<HealthNote> health = const [],
    required DateTime now,
    int days = 90,
  }) {
    final from = now.subtract(Duration(days: days));
    final spans = memberSpans(sessions, from: from, to: now);
    final ids = memberIds.toSet().toList();
    var together = ids.isEmpty ? <Span>[] : (spans[ids.first] ?? const []);
    for (final id in ids.skip(1)) {
      together = intersectSpans(together, spans[id] ?? const []);
    }
    final real = [
      for (final s in together)
        if (s.length.inMinutes >= 5) s,
    ];
    final pairs = <(String, String, int)>[
      for (var i = 0; i < ids.length; i++)
        for (var j = i + 1; j < ids.length; j++)
          (
            ids[i],
            ids[j],
            _minutes(
              intersectSpans(
                spans[ids[i]] ?? const [],
                spans[ids[j]] ?? const [],
              ),
            ),
          ),
    ]..sort((a, b) => b.$3.compareTo(a.$3));
    bool during(DateTime t) => together.any((s) => s.contains(t));
    final theirs = [
      for (final m in moods)
        if (m.memberId != null &&
            ids.contains(m.memberId) &&
            m.recordedAt.isAfter(from))
          m,
    ];
    final theirHealth = [
      for (final h in health)
        if (h.memberId != null &&
            ids.contains(h.memberId) &&
            h.at.isAfter(from))
          h,
    ];
    final sym = <String, int>{};
    for (final h in theirHealth) {
      for (final l in h.labels) {
        sym[l] = (sym[l] ?? 0) + 1;
      }
    }
    final symTop = sym.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return GroupFrontStats(
      togetherMinutes: _minutes(together),
      stretches: real.length,
      longest: real.fold(Duration.zero, (a, s) => s.length > a ? s.length : a),
      lastTogether: together.isEmpty ? null : together.last.end,
      dayParts: dayPartMinutes(together),
      pairs: pairs,
      memberMinutes: {
        for (final id in ids) id: _minutes(spans[id] ?? const []),
      },
      moodTogether: MoodSummary.of([
        for (final m in theirs)
          if (during(m.recordedAt)) m,
      ], now: now),
      moodApart: MoodSummary.of([
        for (final m in theirs)
          if (!during(m.recordedAt)) m,
      ], now: now),
      healthTogether: theirHealth.where((h) => during(h.at)).length,
      healthAll: theirHealth.length,
      topSymptoms: [for (final e in symTop.take(3)) (e.key, e.value)],
      days: days,
    );
  }
}

/// One headmate's fronting and mood over a window.
class MemberFrontStats {
  const MemberFrontStats({
    required this.minutes,
    required this.minutesWeek,
    required this.sessions,
    required this.longest,
    required this.share,
    required this.daysFronted,
    required this.streak,
    required this.dayParts,
    required this.weekdays,
    required this.coFronters,
    required this.soloMinutes,
    required this.mood,
    required this.moodWhileFronting,
    required this.days,
  });

  final int minutes;
  final int minutesWeek;
  final int sessions;
  final Duration longest;

  /// Their part of all recorded fronting time (0–1).
  final double share;
  final int daysFronted;

  /// Days in a row up to today with some fronting.
  final int streak;
  final List<int> dayParts;
  final List<int> weekdays;

  /// (memberId, minutes together), most first.
  final List<(String, int)> coFronters;
  final int soloMinutes;
  final MoodSummary? mood;
  final MoodSummary? moodWhileFronting;
  final int days;

  double get averageMinutes => sessions == 0 ? 0 : minutes / sessions;

  static MemberFrontStats compute({
    required String memberId,
    required Iterable<FrontingSession> sessions,
    required Iterable<MoodEntry> moods,
    required DateTime now,
    int days = 30,
  }) {
    final from = now.subtract(Duration(days: days));
    final all = sessions.toList();
    final spans = memberSpans(all, from: from, to: now);
    final mine = spans[memberId] ?? const <Span>[];
    final own = [
      for (final s in all)
        if (s.memberId == memberId &&
            !s.isDeleted &&
            !s.isSleep &&
            (s.endTime ?? now).isAfter(from))
          s,
    ];
    var longest = Duration.zero;
    for (final s in own) {
      final d = (s.endTime ?? now).difference(s.startTime);
      if (d > longest) longest = d;
    }
    final total = mergeSpans([for (final v in spans.values) ...v]);
    final weekFrom = now.subtract(const Duration(days: 7));
    final week = intersectSpans(mine, [Span(weekFrom, now)]);
    final dayKeys = <int>{};
    for (final s in mine) {
      var t = DateTime(s.start.year, s.start.month, s.start.day);
      while (t.isBefore(s.end)) {
        dayKeys.add(t.millisecondsSinceEpoch);
        t = DateTime(t.year, t.month, t.day + 1);
      }
    }
    var streak = 0;
    var d = DateTime(now.year, now.month, now.day);
    while (dayKeys.contains(d.millisecondsSinceEpoch)) {
      streak++;
      d = DateTime(d.year, d.month, d.day - 1);
    }
    final co = <(String, int)>[
      for (final e in spans.entries)
        if (e.key != memberId) (e.key, _minutes(intersectSpans(mine, e.value))),
    ]..removeWhere((x) => x.$2 <= 0);
    co.sort((a, b) => b.$2.compareTo(a.$2));
    final others = mergeSpans([
      for (final e in spans.entries)
        if (e.key != memberId) ...e.value,
    ]);
    final minutes = _minutes(mine);
    final theirs = [
      for (final m in moods)
        if (m.memberId == memberId && m.recordedAt.isAfter(from)) m,
    ];
    return MemberFrontStats(
      minutes: minutes,
      minutesWeek: _minutes(week),
      sessions: own.length,
      longest: longest,
      share: _minutes(total) == 0 ? 0 : minutes / _minutes(total),
      daysFronted: dayKeys.length,
      streak: streak,
      dayParts: dayPartMinutes(mine),
      weekdays: weekdayMinutes(mine),
      coFronters: co,
      soloMinutes: minutes - _minutes(intersectSpans(mine, others)),
      mood: MoodSummary.of(theirs, now: now),
      moodWhileFronting: MoodSummary.of([
        for (final m in theirs)
          if (mine.any((s) => s.contains(m.recordedAt))) m,
      ], now: now),
      days: days,
    );
  }
}
