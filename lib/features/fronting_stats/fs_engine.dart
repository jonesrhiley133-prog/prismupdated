// Fronting statistics engine.
//
// Pure Dart (no Flutter, no database) so it can run in a background isolate
// and be unit-tested directly. Everything is derived from recorded fronting
// sessions, sleep sessions and recorded front statuses; nothing is inferred
// about headmates themselves.
//
// Three measurements are kept apart throughout:
//  * elapsed time      – wall-clock time with at least one recorded fronter.
//                        Two headmates fronting together for 2 h = 2 h.
//  * headmate-hours    – each fronter's time added up. The same 2 h = 4 h.
//  * individual time   – one headmate's own recorded time (2 h each above).
// Percentages say which base they use. Individual shares of elapsed time can
// add up to more than 100 % because fronts overlap.
//
// Missing records are "unrecorded", never inactivity. A status change on its
// own is never a switch. Ongoing sessions run up to `now`.

/// One recorded fronting session (one headmate's continuous presence).
class FsSession {
  const FsSession({required this.id, required this.memberId, required this.start, this.end, this.notes});
  final String id;
  final String memberId;
  final DateTime start;
  final DateTime? end;
  final String? notes;
}

/// One recorded status change for a headmate (statusId 'none' clears).
class FsRole {
  const FsRole({required this.memberId, required this.at, required this.statusId});
  final String memberId;
  final DateTime at;
  final String statusId;
}

/// A plain time interval.
class FsSpan {
  const FsSpan(this.start, this.end);
  final DateTime start;
  final DateTime end;
  Duration get length => end.difference(start);
}

/// Everything the engine needs. All lists may span more than the range; the
/// engine clips.
class FsInput {
  const FsInput({
    required this.sessions,
    required this.from,
    required this.to,
    required this.now,
    this.sleeps = const [],
    this.roles = const [],
    this.awarenessStatuses = const {'coconscious'},
    this.includeOngoing = true,
    this.members,
    this.statusFilter,
    this.groups = const {},
    this.rapidWindow = const Duration(minutes: 15),
    this.tolerance = const Duration(minutes: 1),
    this.gapDayThreshold = const Duration(hours: 1),
  });

  final List<FsSession> sessions;
  final List<FsSpan> sleeps;
  final List<FsRole> roles;

  /// Statuses that describe awareness rather than fronting (Co-conscious,
  /// Nearby…). Their time is reported separately and never counts as front.
  final Set<String> awarenessStatuses;
  final DateTime from;
  final DateTime to;
  final DateTime now;
  final bool includeOngoing;

  /// Only these headmates (null: everyone).
  final Set<String>? members;

  /// Only time spent in these fronting statuses (null: any status).
  final Set<String>? statusFilter;

  /// Groups and subsystems: id → member ids.
  final Map<String, Set<String>> groups;

  /// Switches closer together than this count as rapid transitions.
  final Duration rapidWindow;

  /// Records closer than this are treated as touching (a 20 s hand-over is
  /// one switch, not a gap and two switches).
  final Duration tolerance;

  /// A day "has gaps" when at least this much of it is unrecorded.
  final Duration gapDayThreshold;
}

/// A stretch of time with an unchanging set of recorded fronters.
class FsSegment {
  FsSegment(this.start, this.end, this.members, [Map<String, String>? statuses]) : statuses = statuses ?? {};
  final DateTime start;
  final DateTime end;
  final List<String> members; // sorted
  final Map<String, String> statuses; // member → fronting status
  Duration get length => end.difference(start);
  int get size => members.length;
}

/// One headmate's continuous recorded front, built from one or more rows.
class FsRun {
  FsRun(this.memberId, this.start, this.end, this.sessionIds);
  final String memberId;
  final DateTime start;
  DateTime end;
  final Set<String> sessionIds;
  Duration get length => end.difference(start);
}

/// A recorded front change.
class FsSwitch {
  const FsSwitch({
    required this.at,
    required this.before,
    required this.after,
    required this.afterGap,
  });
  final DateTime at;
  final List<String> before;
  final List<String> after;

  /// The front before this change was unrecorded (a gap or the start of the
  /// records), so "before" is empty.
  final bool afterGap;

  List<String> get joined => [for (final m in after) if (!before.contains(m)) m];
  List<String> get left => [for (final m in before) if (!after.contains(m)) m];
}

/// Duration buckets for session-length distributions.
const fsDurationBuckets = <(String, Duration)>[
  ('<15m', Duration(minutes: 15)),
  ('15m–1h', Duration(hours: 1)),
  ('1–4h', Duration(hours: 4)),
  ('4–12h', Duration(hours: 12)),
  ('12–24h', Duration(hours: 24)),
  ('1d+', Duration(days: 36500)),
];

/// Time-of-day buckets: night 0–6, morning 6–12, afternoon 12–18, evening 18–24.
int fsDayPart(int hour) => hour < 6
    ? 3
    : hour < 12
    ? 0
    : hour < 18
    ? 1
    : 2;
const fsDayParts = ['morning', 'afternoon', 'evening', 'night'];

String fsMonthKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}';
String fsDayKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
String fsPairKey(String a, String b) => a.compareTo(b) <= 0 ? '$a|$b' : '$b|$a';

Duration _sum(Iterable<Duration> d) => d.fold(Duration.zero, (a, b) => a + b);

Duration fsMedian(List<Duration> l) {
  if (l.isEmpty) return Duration.zero;
  final s = [...l]..sort();
  final m = s.length ~/ 2;
  return s.length.isOdd ? s[m] : Duration(microseconds: (s[m - 1].inMicroseconds + s[m].inMicroseconds) ~/ 2);
}

Duration fsMean(List<Duration> l) =>
    l.isEmpty ? Duration.zero : Duration(microseconds: _sum(l).inMicroseconds ~/ l.length);

/// Calls [f] for each clock-hour slice of [start, end).
void fsForEachHour(DateTime start, DateTime end, void Function(DateTime at, Duration len) f) {
  var t = start;
  while (t.isBefore(end)) {
    final next = DateTime(t.year, t.month, t.day, t.hour + 1);
    final e = next.isBefore(end) ? next : end;
    if (e.isAfter(t)) f(t, e.difference(t));
    t = e;
  }
}

/// Per-headmate results.
class FsMemberStats {
  FsMemberStats(this.memberId);
  final String memberId;
  Duration total = Duration.zero;
  Duration solo = Duration.zero;
  Duration shared = Duration.zero;
  Duration awareness = Duration.zero; // co-conscious and similar
  final runs = <FsRun>[];
  final statusTime = <String, Duration>{};
  final weekdayTime = List<Duration>.filled(7, Duration.zero); // Mon..Sun
  final weekdayStarts = List<int>.filled(7, 0);
  final dayPartTime = List<Duration>.filled(4, Duration.zero);
  final monthTime = <String, Duration>{};
  final days = <String>{};
  final coTime = <String, Duration>{};
  final preceding = <String, int>{};
  final following = <String, int>{};
  final buckets = List<int>.filled(fsDurationBuckets.length, 0);
  final awarenessStatusTime = <String, Duration>{};
  DateTime? firstEver;
  DateTime? lastEver;

  int get sessions => runs.length;
  List<Duration> get lengths => [for (final r in runs) r.length];
  Duration get average => fsMean(lengths);
  Duration get median => fsMedian(lengths);
  Duration get longest => runs.isEmpty ? Duration.zero : lengths.reduce((a, b) => a > b ? a : b);
  Duration get shortest => runs.isEmpty ? Duration.zero : lengths.reduce((a, b) => a < b ? a : b);
  DateTime? get first => runs.isEmpty ? null : runs.first.start;
  DateTime? get last => runs.isEmpty ? null : runs.last.end;

  /// Average unrecorded-or-other-fronter time between this headmate's runs.
  Duration get averageBetween {
    if (runs.length < 2) return Duration.zero;
    return fsMean([for (var i = 1; i < runs.length; i++) runs[i].start.difference(runs[i - 1].end)]);
  }

  String? get topCoFronter => _top(coTime);
  String? get topPreceding => _topInt(preceding);
  String? get topFollowing => _topInt(following);
  int? get topWeekday {
    var best = -1;
    for (var i = 0; i < 7; i++) {
      if (weekdayTime[i] > Duration.zero && (best < 0 || weekdayTime[i] > weekdayTime[best])) best = i;
    }
    return best < 0 ? null : best + 1;
  }

  int? get topDayPart {
    var best = -1;
    for (var i = 0; i < 4; i++) {
      if (dayPartTime[i] > Duration.zero && (best < 0 || dayPartTime[i] > dayPartTime[best])) best = i;
    }
    return best < 0 ? null : best;
  }
}

String? _top(Map<String, Duration> m) =>
    m.isEmpty ? null : (m.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key;
String? _topInt(Map<String, int> m) =>
    m.isEmpty ? null : (m.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key;

/// Combined results for a group or subsystem (time when any member fronted).
class FsGroupStats {
  FsGroupStats(this.id);
  final String id;
  Duration elapsed = Duration.zero;
  Duration headmateHours = Duration.zero;
  int runs = 0;
  int switchesIn = 0;
  final monthTime = <String, Duration>{};
}

class FsCombo {
  FsCombo(this.members);
  final List<String> members;
  Duration time = Duration.zero;
  int runs = 0;
}

class FsSwitchNote {
  const FsSwitchNote(this.at, this.memberId, this.sessionId, this.note);
  final DateTime at;
  final String memberId;
  final String sessionId;
  final String note;
}

/// The full report for one range.
class FsReport {
  FsReport(this.from, this.to);
  final DateTime from;
  final DateTime to; // clipped to now

  Duration get rangeLength => to.difference(from);
  Duration elapsed = Duration.zero;
  Duration headmateHours = Duration.zero;
  Duration solo = Duration.zero;
  Duration shared = Duration.zero;
  Duration sleep = Duration.zero; // sleep with no recorded fronter
  Duration gap = Duration.zero;
  Duration longestUnchanged = Duration.zero;
  DateTime? longestUnchangedAt;
  int largestGroup = 0;
  final segments = <FsSegment>[];
  final members = <String, FsMemberStats>{};
  final switches = <FsSwitch>[];
  final groups = <String, FsGroupStats>{};
  final pairTime = <String, Duration>{};
  final combos = <String, FsCombo>{};
  final statusCombos = <String, Duration>{};
  final transitions = <String, int>{}; // 'a>b'
  final groupTransitions = <String, int>{};
  final statusTransitions = <String, int>{}; // 'primary>cofront'
  int statusChanges = 0;
  final notes = <FsSwitchNote>[];
  final switchesByDay = <String, int>{};
  final gapByDay = <String, Duration>{};
  final monthElapsed = <String, Duration>{};
  final monthShared = <String, Duration>{};
  final monthSolo = <String, Duration>{};
  final monthRuns = <String, int>{};
  final monthRunTime = <String, Duration>{};
  final monthStatus = <String, Map<String, Duration>>{};
  final sharedDayPart = List<Duration>.filled(4, Duration.zero);

  // Heatmaps: 7 weekdays × 24 hours (index = (weekday-1)*24 + hour).
  final heatSwitches = List<double>.filled(168, 0);
  final heatElapsed = List<double>.filled(168, 0); // minutes
  final heatShared = List<double>.filled(168, 0);
  final heatMember = <String, List<double>>{};
  final heatStatus = <String, List<double>>{};

  int sharedRuns = 0;
  Duration sharedRunTime = Duration.zero;

  int get sessions => members.values.fold(0, (a, m) => a + m.sessions);
  List<Duration> get runLengths => [for (final m in members.values) ...m.lengths];
  Duration get averageSession => fsMean(runLengths);
  Duration get medianSession => fsMedian(runLengths);
  Duration get longestSession => runLengths.isEmpty ? Duration.zero : runLengths.reduce((a, b) => a > b ? a : b);
  Duration get shortestSession => runLengths.isEmpty ? Duration.zero : runLengths.reduce((a, b) => a < b ? a : b);
  int get uniqueFronters => members.values.where((m) => m.total > Duration.zero).length;
  double get days => rangeLength.inMinutes <= 0 ? 0 : rangeLength.inMinutes / 1440;
  double get switchesPerDay => days <= 0 ? 0 : switches.length / days;

  /// Share of the range covered by fronting or sleep records.
  double get coverage =>
      rangeLength.inSeconds <= 0 ? 0 : ((elapsed + sleep).inSeconds / rangeLength.inSeconds).clamp(0, 1).toDouble();
  double get averageSimultaneous => elapsed.inSeconds <= 0 ? 0 : headmateHours.inSeconds / elapsed.inSeconds;
  Duration get averageSharedRun => sharedRuns == 0 ? Duration.zero : Duration(microseconds: sharedRunTime.inMicroseconds ~/ sharedRuns);
  Duration get averageSwitchInterval => switches.length < 2
      ? Duration.zero
      : fsMean([for (var i = 1; i < switches.length; i++) switches[i].at.difference(switches[i - 1].at)]);
  String? get mostActiveDay => _topInt(switchesByDay);
  int get daysWithGaps => gapByDay.length;
  int get morningSwitches => switches.where((s) => fsDayPart(s.at.hour) == 0).length;
  int get afternoonSwitches => switches.where((s) => fsDayPart(s.at.hour) == 1).length;
  int get eveningSwitches => switches.where((s) => fsDayPart(s.at.hour) == 2).length;
  int get nightSwitches => switches.where((s) => fsDayPart(s.at.hour) == 3).length;

  /// Rapid transitions: switches within [window] of the previous one.
  ({int switches, int clusters}) rapid(Duration window) {
    var count = 0, clusters = 0;
    var inCluster = false;
    for (var i = 1; i < switches.length; i++) {
      if (switches[i].at.difference(switches[i - 1].at) <= window) {
        count += inCluster ? 1 : 2;
        if (!inCluster) clusters++;
        inCluster = true;
      } else {
        inCluster = false;
      }
    }
    return (switches: count, clusters: clusters);
  }

  /// Individual share of elapsed time (shares can add up to more than 100 %).
  double shareOfElapsed(String id) =>
      elapsed.inSeconds <= 0 ? 0 : (members[id]?.total.inSeconds ?? 0) / elapsed.inSeconds;

  /// Share of headmate-hours (shares add up to 100 %).
  double shareOfHeadmateHours(String id) =>
      headmateHours.inSeconds <= 0 ? 0 : (members[id]?.total.inSeconds ?? 0) / headmateHours.inSeconds;

  /// Share of the whole selected range.
  double shareOfRange(String id) =>
      rangeLength.inSeconds <= 0 ? 0 : (members[id]?.total.inSeconds ?? 0) / rangeLength.inSeconds;

  /// Segments touching [start, end).
  Iterable<FsSegment> segmentsIn(DateTime start, DateTime end) =>
      segments.where((s) => s.start.isBefore(end) && s.end.isAfter(start));

  /// Runs touching weekday/hour cell [cell] (0..167).
  List<FsRun> runsInCell(int cell, {String? member}) {
    final wd = cell ~/ 24 + 1, h = cell % 24;
    final out = <FsRun>[];
    for (final m in members.values) {
      if (member != null && m.memberId != member) continue;
      for (final r in m.runs) {
        var hit = false;
        fsForEachHour(r.start, r.end, (at, _) {
          if (!hit && at.weekday == wd && at.hour == h) hit = true;
        });
        if (hit) out.add(r);
      }
    }
    out.sort((a, b) => b.start.compareTo(a.start));
    return out;
  }

  List<FsSwitch> switchesInCell(int cell) {
    final wd = cell ~/ 24 + 1, h = cell % 24;
    return [for (final s in switches.reversed) if (s.at.weekday == wd && s.at.hour == h) s];
  }
}

/// Builds sorted, merged intervals per member from [input], clipped to range.
Map<String, List<FsRun>> _memberIntervals(FsInput input, DateTime from, DateTime to) {
  final by = <String, List<FsRun>>{};
  for (final s in input.sessions) {
    if (input.members != null && !input.members!.contains(s.memberId)) continue;
    if (s.end == null && !input.includeOngoing) continue;
    final e = s.end ?? input.now;
    final a = s.start.isBefore(from) ? from : s.start;
    final b = e.isAfter(to) ? to : e;
    if (!b.isAfter(a)) continue;
    by.putIfAbsent(s.memberId, () => []).add(FsRun(s.memberId, a, b, {s.id}));
  }
  for (final e in by.entries) {
    e.value.sort((x, y) => x.start.compareTo(y.start));
    final merged = <FsRun>[];
    for (final r in e.value) {
      if (merged.isNotEmpty && !r.start.isAfter(merged.last.end.add(input.tolerance))) {
        if (r.end.isAfter(merged.last.end)) merged.last.end = r.end;
        merged.last.sessionIds.addAll(r.sessionIds);
      } else {
        merged.add(r);
      }
    }
    by[e.key] = merged;
  }
  return by;
}

/// Sweep: per-member intervals → segments with unchanging fronter sets.
List<FsSegment> _sweep(Map<String, List<FsRun>> by) {
  final ev = <(DateTime, int, String)>[]; // 0 = end, 1 = start (ends first)
  for (final e in by.entries) {
    for (final r in e.value) {
      ev.add((r.start, 1, e.key));
      ev.add((r.end, 0, e.key));
    }
  }
  ev.sort((a, b) {
    final c = a.$1.compareTo(b.$1);
    return c != 0 ? c : a.$2.compareTo(b.$2);
  });
  final active = <String, int>{};
  final out = <FsSegment>[];
  DateTime? prev;
  for (final (t, kind, m) in ev) {
    if (prev != null && t.isAfter(prev) && active.isNotEmpty) {
      final members = active.keys.toList()..sort();
      if (out.isNotEmpty && out.last.end == prev && _same(out.last.members, members)) {
        out[out.length - 1] = FsSegment(out.last.start, t, members);
      } else {
        out.add(FsSegment(prev, t, members));
      }
    }
    if (kind == 1) {
      active[m] = (active[m] ?? 0) + 1;
    } else {
      final n = (active[m] ?? 1) - 1;
      n <= 0 ? active.remove(m) : active[m] = n;
    }
    prev = t;
  }
  return out;
}

bool _same(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Splits segments where a fronter's recorded status changes, so each piece
/// has one status per fronter. The fronter set is unchanged by the split.
List<FsSegment> _splitAtRoles(List<FsSegment> segs, FsInput input) {
  final times = <String, List<DateTime>>{};
  for (final r in input.roles) {
    if (input.awarenessStatuses.contains(r.statusId) || r.statusId == 'none') continue;
    times.putIfAbsent(r.memberId, () => []).add(r.at);
  }
  if (times.isEmpty) return segs;
  final out = <FsSegment>[];
  for (final s in segs) {
    final cuts = <DateTime>{
      for (final m in s.members)
        for (final t in times[m] ?? const <DateTime>[])
          if (t.isAfter(s.start) && t.isBefore(s.end)) t,
    }.toList()
      ..sort();
    var a = s.start;
    for (final c in cuts) {
      out.add(FsSegment(a, c, s.members));
      a = c;
    }
    out.add(FsSegment(a, s.end, s.members));
  }
  return out;
}

/// Assigns a fronting status to every member of every segment: the latest
/// explicit fronting status recorded during that run, otherwise Primary for
/// the earliest-starting fronter and Co-front for the rest.
void _assignStatuses(List<FsSegment> segs, Map<String, List<FsRun>> by, FsInput input) {
  final roles = <String, List<FsRole>>{};
  for (final r in input.roles) {
    if (input.awarenessStatuses.contains(r.statusId) || r.statusId == 'none') continue;
    roles.putIfAbsent(r.memberId, () => []).add(r);
  }
  for (final l in roles.values) {
    l.sort((a, b) => a.at.compareTo(b.at));
  }
  FsRun? runAt(String m, DateTime t) {
    for (final r in by[m] ?? const <FsRun>[]) {
      if (!t.isBefore(r.start) && t.isBefore(r.end)) return r;
    }
    return null;
  }

  for (final s in segs) {
    final explicit = <String, String>{};
    final starts = <String, DateTime>{};
    for (final m in s.members) {
      final run = runAt(m, s.start);
      starts[m] = run?.start ?? s.start;
      final list = roles[m];
      if (list == null) continue;
      String? id;
      for (final r in list) {
        if (r.at.isAfter(s.start)) break;
        if (!r.at.isBefore(starts[m]!.subtract(const Duration(seconds: 5)))) id = r.statusId;
      }
      if (id != null) explicit[m] = id;
    }
    final primaryTaken = explicit.values.contains('primary');
    final order = [...s.members]..sort((a, b) => starts[a]!.compareTo(starts[b]!));
    var gave = primaryTaken;
    for (final m in order) {
      if (explicit[m] != null) {
        s.statuses[m] = explicit[m]!;
      } else if (!gave) {
        s.statuses[m] = 'primary';
        gave = true;
      } else {
        s.statuses[m] = 'cofront';
      }
    }
  }
}

/// Runs the whole analysis for one range.
FsReport computeFrontingStats(FsInput input) {
  final from = input.from;
  final to = input.to.isAfter(input.now) ? input.now : input.to;
  final rep = FsReport(from, to.isBefore(from) ? from : to);
  if (!to.isAfter(from)) return rep;

  var by = _memberIntervals(input, from, to);
  var segs = _splitAtRoles(_sweep(by), input);
  _assignStatuses(segs, by, input);

  // Status filter: keep only the time each member spent in those statuses.
  if (input.statusFilter != null) {
    final kept = <String, List<FsRun>>{};
    for (final s in segs) {
      for (final m in s.members) {
        if (!input.statusFilter!.contains(s.statuses[m])) continue;
        final l = kept.putIfAbsent(m, () => []);
        final ids = {for (final r in by[m] ?? const <FsRun>[]) if (r.start.isBefore(s.end) && r.end.isAfter(s.start)) ...r.sessionIds};
        if (l.isNotEmpty && l.last.end == s.start) {
          l.last.end = s.end;
          l.last.sessionIds.addAll(ids);
        } else {
          l.add(FsRun(m, s.start, s.end, ids));
        }
      }
    }
    final statuses = [for (final s in segs) s];
    by = kept;
    segs = _splitAtRoles(_sweep(by), input);
    // Carry statuses across from the unfiltered pass.
    for (final s in segs) {
      for (final m in s.members) {
        final src = statuses.firstWhere(
          (x) => !s.start.isBefore(x.start) && s.start.isBefore(x.end) && x.statuses.containsKey(m),
          orElse: () => s,
        );
        s.statuses[m] = src.statuses[m] ?? 'cofront';
      }
    }
  }
  rep.segments.addAll(segs);

  // Member runs, first/last ever (from all input sessions for that member).
  for (final e in by.entries) {
    final ms = rep.members.putIfAbsent(e.key, () => FsMemberStats(e.key));
    ms.runs.addAll(e.value);
  }
  for (final s in input.sessions) {
    final ms = rep.members[s.memberId];
    if (ms == null) continue;
    if (ms.firstEver == null || s.start.isBefore(ms.firstEver!)) ms.firstEver = s.start;
    final e = s.end ?? input.now;
    if (ms.lastEver == null || e.isAfter(ms.lastEver!)) ms.lastEver = e;
  }

  // Segment pass: elapsed, headmate-hours, solo/shared, pairs, combos,
  // statuses, heatmaps, months, groups.
  final groupActive = <String, bool>{};
  DateTime? lastEnd;
  List<String>? lastMembers;
  var sharedRun = Duration.zero;
  var unchanged = Duration.zero;
  DateTime? unchangedAt;
  for (final s in segs) {
    final len = s.length;
    rep.elapsed += len;
    rep.headmateHours += len * s.size;
    if (s.size > rep.largestGroup) rep.largestGroup = s.size;
    final same = lastEnd != null && s.start == lastEnd && lastMembers != null && _same(lastMembers, s.members);
    if (same) {
      unchanged += len;
    } else {
      unchanged = len;
      unchangedAt = s.start;
    }
    if (unchanged > rep.longestUnchanged) {
      rep.longestUnchanged = unchanged;
      rep.longestUnchangedAt = unchangedAt;
    }
    final mk = fsMonthKey(s.start);
    rep.monthElapsed[mk] = (rep.monthElapsed[mk] ?? Duration.zero) + len;
    final contiguous = lastEnd != null && !s.start.isAfter(lastEnd.add(input.tolerance));
    if (s.size == 1) {
      rep.solo += len;
      rep.monthSolo[mk] = (rep.monthSolo[mk] ?? Duration.zero) + len;
      rep.members[s.members.first]!.solo += len;
      if (sharedRun > Duration.zero) {
        rep.sharedRuns++;
        rep.sharedRunTime += sharedRun;
        sharedRun = Duration.zero;
      }
    } else {
      rep.shared += len;
      rep.monthShared[mk] = (rep.monthShared[mk] ?? Duration.zero) + len;
      if (!contiguous && sharedRun > Duration.zero) {
        rep.sharedRuns++;
        rep.sharedRunTime += sharedRun;
        sharedRun = Duration.zero;
      }
      sharedRun += len;
      final key = s.members.join(',');
      final combo = rep.combos.putIfAbsent(key, () => FsCombo(s.members));
      combo.time += len;
      if (!(contiguous && lastMembers != null && _same(lastMembers, s.members))) combo.runs++;
      final st = ([for (final m in s.members) s.statuses[m] ?? 'cofront']..sort()).join('+');
      rep.statusCombos[st] = (rep.statusCombos[st] ?? Duration.zero) + len;
      for (var i = 0; i < s.members.length; i++) {
        final a = rep.members[s.members[i]]!;
        a.shared += len;
        for (var j = i + 1; j < s.members.length; j++) {
          final k = fsPairKey(s.members[i], s.members[j]);
          rep.pairTime[k] = (rep.pairTime[k] ?? Duration.zero) + len;
          final b = rep.members[s.members[j]]!;
          a.coTime[b.memberId] = (a.coTime[b.memberId] ?? Duration.zero) + len;
          b.coTime[a.memberId] = (b.coTime[a.memberId] ?? Duration.zero) + len;
        }
      }
    }
    for (final m in s.members) {
      final ms = rep.members[m]!;
      ms.total += len;
      final st = s.statuses[m] ?? 'cofront';
      ms.statusTime[st] = (ms.statusTime[st] ?? Duration.zero) + len;
      ms.monthTime[mk] = (ms.monthTime[mk] ?? Duration.zero) + len;
      final ms2 = rep.monthStatus.putIfAbsent(mk, () => {});
      ms2[st] = (ms2[st] ?? Duration.zero) + len;
    }
    fsForEachHour(s.start, s.end, (at, l) {
      final cell = (at.weekday - 1) * 24 + at.hour;
      final min = l.inSeconds / 60;
      rep.heatElapsed[cell] += min;
      if (s.size > 1) {
        rep.heatShared[cell] += min;
        rep.sharedDayPart[fsDayPart(at.hour)] += l;
      }
      for (final m in s.members) {
        final ms = rep.members[m]!;
        (rep.heatMember[m] ??= List<double>.filled(168, 0))[cell] += min;
        final st = s.statuses[m] ?? 'cofront';
        (rep.heatStatus[st] ??= List<double>.filled(168, 0))[cell] += min;
        ms.weekdayTime[at.weekday - 1] += l;
        ms.dayPartTime[fsDayPart(at.hour)] += l;
        ms.days.add(fsDayKey(at));
      }
    });
    for (final g in input.groups.entries) {
      final inside = s.members.where(g.value.contains).length;
      final gs = rep.groups.putIfAbsent(g.key, () => FsGroupStats(g.key));
      if (inside > 0) {
        gs.elapsed += len;
        gs.headmateHours += len * inside;
        gs.monthTime[mk] = (gs.monthTime[mk] ?? Duration.zero) + len;
        if (!(groupActive[g.key] ?? false) || !contiguous) gs.runs++;
      }
      groupActive[g.key] = inside > 0;
    }
    lastEnd = s.end;
    lastMembers = s.members;
  }
  if (sharedRun > Duration.zero) {
    rep.sharedRuns++;
    rep.sharedRunTime += sharedRun;
  }

  // Runs: length buckets, starts per weekday, months.
  for (final ms in rep.members.values) {
    for (final r in ms.runs) {
      final l = r.length;
      for (var i = 0; i < fsDurationBuckets.length; i++) {
        if (l < fsDurationBuckets[i].$2) {
          ms.buckets[i]++;
          break;
        }
      }
      ms.weekdayStarts[r.start.weekday - 1]++;
      final mk = fsMonthKey(r.start);
      rep.monthRuns[mk] = (rep.monthRuns[mk] ?? 0) + 1;
      rep.monthRunTime[mk] = (rep.monthRunTime[mk] ?? Duration.zero) + l;
    }
  }

  // Switches: every change in the set of recorded fronters that leaves at
  // least one fronter. Changes within the tolerance are one switch.
  List<String> before = const [];
  DateTime? prevEnd;
  for (final s in segs) {
    final contiguous = prevEnd != null && !s.start.isAfter(prevEnd.add(input.tolerance));
    final b = contiguous ? before : const <String>[];
    final atStart = !s.start.isAfter(from);
    if (!atStart && !_same(b, s.members)) {
      // Merge with the previous switch if it was within the tolerance.
      if (rep.switches.isNotEmpty && s.start.difference(rep.switches.last.at) <= input.tolerance && contiguous) {
        final p = rep.switches.removeLast();
        if (!_same(p.before, s.members)) {
          rep.switches.add(FsSwitch(at: p.at, before: p.before, after: s.members, afterGap: p.afterGap));
        }
      } else {
        rep.switches.add(FsSwitch(at: s.start, before: b, after: s.members, afterGap: !contiguous));
      }
    }
    before = s.members;
    prevEnd = s.end;
  }
  final byStart = <String, List<FsSession>>{};
  for (final x in input.sessions) {
    if ((x.notes ?? '').trim().isEmpty) continue;
    byStart.putIfAbsent(x.memberId, () => []).add(x);
  }
  for (final sw in rep.switches) {
    rep.switchesByDay[fsDayKey(sw.at)] = (rep.switchesByDay[fsDayKey(sw.at)] ?? 0) + 1;
    rep.heatSwitches[(sw.at.weekday - 1) * 24 + sw.at.hour] += 1;
    final joined = sw.joined, left = sw.left;
    for (final m in joined) {
      final ms = rep.members[m];
      if (ms == null) continue;
      for (final p in left.isNotEmpty ? left : sw.before) {
        ms.preceding[p] = (ms.preceding[p] ?? 0) + 1;
        rep.transitions['$p>$m'] = (rep.transitions['$p>$m'] ?? 0) + 1;
      }
      for (final x in byStart[m] ?? const <FsSession>[]) {
        if ((x.start.difference(sw.at)).abs() <= input.tolerance) {
          rep.notes.add(FsSwitchNote(sw.at, m, x.id, x.notes!.trim()));
        }
      }
    }
    for (final m in left) {
      final ms = rep.members[m];
      if (ms == null) continue;
      for (final q in joined.isNotEmpty ? joined : sw.after) {
        ms.following[q] = (ms.following[q] ?? 0) + 1;
      }
    }
    if (input.groups.isNotEmpty) {
      Set<String> gs(List<String> ms) => {
        for (final g in input.groups.entries)
          if (ms.any(g.value.contains)) g.key,
      };
      final a = gs(sw.before), b = gs(sw.after);
      for (final g in b.difference(a)) {
        rep.groups[g]?.switchesIn++;
        for (final p in a.difference(b)) {
          rep.groupTransitions['$p>$g'] = (rep.groupTransitions['$p>$g'] ?? 0) + 1;
        }
      }
    }
  }

  // Sleep (with no recorded fronter) and unrecorded gap time.
  final sleeps = [
    for (final sp in input.sleeps)
      if (sp.end.isAfter(from) && sp.start.isBefore(to))
        FsSpan(sp.start.isBefore(from) ? from : sp.start, sp.end.isAfter(to) ? to : sp.end),
  ]..sort((a, b) => a.start.compareTo(b.start));
  final sleepMerged = <FsSpan>[];
  for (final sp in sleeps) {
    if (sleepMerged.isNotEmpty && !sp.start.isAfter(sleepMerged.last.end)) {
      if (sp.end.isAfter(sleepMerged.last.end)) sleepMerged[sleepMerged.length - 1] = FsSpan(sleepMerged.last.start, sp.end);
    } else {
      sleepMerged.add(sp);
    }
  }
  // Walk the range: covered (segments) / sleep / unrecorded.
  final covered = [for (final s in segs) FsSpan(s.start, s.end)];
  Duration overlapWithCovered(FsSpan sp) {
    var d = Duration.zero;
    for (final c in covered) {
      if (c.end.isBefore(sp.start) || !c.start.isBefore(sp.end)) continue;
      final a = c.start.isAfter(sp.start) ? c.start : sp.start;
      final b = c.end.isBefore(sp.end) ? c.end : sp.end;
      if (b.isAfter(a)) d += b.difference(a);
    }
    return d;
  }

  for (final sp in sleepMerged) {
    rep.sleep += sp.length - overlapWithCovered(sp);
  }
  rep.gap = rep.rangeLength - rep.elapsed - rep.sleep;
  if (rep.gap.isNegative) rep.gap = Duration.zero;

  // Unrecorded time per day (for "days with gaps").
  final known = [...covered, ...sleepMerged]..sort((a, b) => a.start.compareTo(b.start));
  var cursor = from;
  void addGap(DateTime a, DateTime b) {
    var t = a;
    while (t.isBefore(b)) {
      final next = DateTime(t.year, t.month, t.day + 1);
      final e = next.isBefore(b) ? next : b;
      final k = fsDayKey(t);
      rep.gapByDay[k] = (rep.gapByDay[k] ?? Duration.zero) + e.difference(t);
      t = e;
    }
  }

  for (final k in known) {
    if (k.start.isAfter(cursor)) addGap(cursor, k.start);
    if (k.end.isAfter(cursor)) cursor = k.end;
  }
  if (to.isAfter(cursor)) addGap(cursor, to);
  rep.gapByDay.removeWhere((_, d) => d < input.gapDayThreshold);

  // Awareness statuses (co-conscious and similar) and status transitions.
  final rolesBy = <String, List<FsRole>>{};
  for (final r in input.roles) {
    if (input.members != null && !input.members!.contains(r.memberId)) continue;
    rolesBy.putIfAbsent(r.memberId, () => []).add(r);
  }
  for (final e in rolesBy.entries) {
    final l = e.value..sort((a, b) => a.at.compareTo(b.at));
    String? prevStatus;
    for (var i = 0; i < l.length; i++) {
      final r = l[i];
      final inRange = !r.at.isBefore(from) && r.at.isBefore(to);
      if (inRange && prevStatus != null && prevStatus != r.statusId) {
        rep.statusChanges++;
        final k = '$prevStatus>${r.statusId}';
        rep.statusTransitions[k] = (rep.statusTransitions[k] ?? 0) + 1;
      }
      prevStatus = r.statusId;
      if (!input.awarenessStatuses.contains(r.statusId)) continue;
      final end = i + 1 < l.length ? l[i + 1].at : input.now;
      final a = r.at.isBefore(from) ? from : r.at;
      final b = end.isAfter(to) ? to : end;
      if (!b.isAfter(a)) continue;
      final ms = rep.members.putIfAbsent(e.key, () => FsMemberStats(e.key));
      ms.awareness += b.difference(a);
      ms.awarenessStatusTime[r.statusId] = (ms.awarenessStatusTime[r.statusId] ?? Duration.zero) + b.difference(a);
    }
  }
  return rep;
}

/// The previous range of the same length, ending where [from] starts.
(DateTime, DateTime) fsPreviousRange(DateTime from, DateTime to) {
  final len = to.difference(from);
  return (from.subtract(len), from);
}
