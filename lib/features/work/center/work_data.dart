import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'package:prism_plurality/core/database/database_providers.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/domain/models/work.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';
import 'package:prism_plurality/features/work/center/work_calc.dart';
import 'package:prism_plurality/features/work/center/work_tax.dart';
import 'package:prism_plurality/features/work/providers/work_providers.dart';

/// Work records beyond the original jobs and sessions. Each lives in a
/// tracker record of one of these kinds; jobs and shifts get a sidecar
/// linked by id, so the old tables (and everything that reads them) keep
/// working unchanged.
abstract final class WorkKind {
  static const job = 'work.job';
  static const shift = 'work.shift';
  static const schedule = 'work.schedule';
  static const paycheck = 'work.paycheck';
  static const goal = 'work.goal';
  static const availability = 'work.availability';
  static const timeOff = 'work.timeoff';
  static const note = 'work.note';
  static const scenario = 'work.scenario';
  static const settings = 'work.settings';
  static const trash = 'work.trash';

  static const all = [
    job,
    shift,
    schedule,
    paycheck,
    goal,
    availability,
    timeOff,
    note,
    scenario,
    settings,
    trash,
  ];
}

Map<String, dynamic> _map(Object? v) => v is Map ? v.map((k, v) => MapEntry('$k', v)) : <String, dynamic>{};
List<Object?> _list(Object? v) => v is List ? v : const [];
int _int(Object? v, [int d = 0]) => v is num ? v.round() : d;
double _dbl(Object? v, [double d = 0]) => v is num ? v.toDouble() : d;
String? _str(Object? v) => v is String && v.isNotEmpty ? v : null;
List<String> _strs(Object? v) => [
  for (final x in _list(v))
    if (x is String && x.isNotEmpty) x,
];

// ── Job profile ──────────────────────────────────────────────────────────────

const employmentStatuses = ['active', 'leave', 'former'];
const employmentTypes = ['part', 'full', 'casual', 'seasonal', 'contract', 'intern', 'volunteer', 'other'];
const payScheduleTypes = ['weekly', 'biweekly', 'semimonthly', 'monthly', 'custom'];

class JobProfile {
  JobProfile(this.job, this.record) : f = record?.fields ?? const {};
  final Job job;
  final TrackerRecord? record;
  final Map<String, dynamic> f;

  String get id => job.id;
  String get name => job.name;
  String? get logo => _str(f['logo']);
  String? get banner => _str(f['banner']);
  String get title => _str(f['title']) ?? '';
  String get status => job.isArchived ? 'former' : (_str(f['status']) ?? 'active');
  String? get department => _str(f['dept']);
  String get type => _str(f['type']) ?? 'part';
  DateTime? get startDate => parseDay(f['start']);
  DateTime? get endDate => parseDay(f['end']);
  String? get address => _str(f['address']);
  String? get phone => _str(f['phone']);
  String? get email => _str(f['email']);
  String? get manager => _str(f['manager']);
  List<String> get members => _strs(f['members']);
  int get defaultShiftMin => _int(f['shiftMin'], 240);
  int get defaultBreakMin => _int(f['breakMin'], 0);
  bool get defaultBreakPaid => f['breakPaid'] == true;

  /// hourly, shift, salary.
  String get compType => _str(f['comp']) ?? 'hourly';
  int get perShiftCents => _int(f['shiftCents']);
  int get salaryCents => _int(f['salaryCents']);

  /// Named positions with their own rate: [{name, cents}].
  List<(String, int)> get positions => [
    for (final p in _list(f['positions']))
      if (_str(_map(p)['name']) case final n?) (n, _int(_map(p)['cents'])),
  ];

  /// Rate changes, oldest first: (from day, cents).
  List<(DateTime, int)> get rateHistory {
    final out = [
      for (final r in _list(f['rates']))
        if (parseDay(_map(r)['from']) case final d?) (d, _int(_map(r)['cents'])),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    return out;
  }

  PaySchedule get paySchedule {
    final p = _map(f['pay']);
    final type = _str(p['type']) ?? 'biweekly';
    final lag = _int(p['lag'], 5);
    final days = _int(p['days'], 14);
    final lastPaid = parseDay(p['lastPaid']);
    final base = PaySchedule(type: type, lagDays: lag, customDays: days);
    final len = base.periodDays;
    return PaySchedule(
      type: type,
      // A known payday wins; then a period start; then the job's start date.
      anchor: lastPaid != null && len != null
          ? anchorForPayday(lastPaid, len, lag)
          : (parseDay(p['anchor']) ?? startDate),
      lagDays: lag,
      customDays: days,
      lastPaid: lastPaid,
      amountCents: _int(p['amount']),
    );
  }

  PayRules get rules {
    final d = _map(f['diff']);
    final o = _map(f['ot']);
    return PayRules(
      weekendPct: _dbl(d['weekend']),
      eveningPct: _dbl(d['evening']),
      eveningFromHour: _int(d['eveningFrom'], 18),
      holidayPct: _dbl(d['holiday']),
      holidays: _strs(d['holidays']).toSet(),
      overtime: o['on'] == true,
      overtimeWeeklyHours: _dbl(o['weekly'], 40),
      overtimeDailyHours: _dbl(o['daily']),
      overtimeMultiplier: _dbl(o['mult'], 1.5),
      perShiftCents: compType == 'shift' ? perShiftCents : null,
    );
  }

  bool get tipsEnabled => f['tips'] == true;
  int? get colorValue {
    final h = job.colorHex;
    if (h == null) return null;
    return int.tryParse(h.replaceFirst('#', ''), radix: 16).let((v) => h.length <= 7 ? 0xFF000000 | v : v);
  }
}

extension<T extends Object> on T? {
  R? let<R>(R Function(T) fn) => this == null ? null : fn(this as T);
}

// ── Shift sidecar ────────────────────────────────────────────────────────────

class ShiftMeta {
  ShiftMeta(this.record) : f = record.fields;
  final TrackerRecord record;
  final Map<String, dynamic> f;

  String get sessionId => _str(f['session']) ?? '';
  List<WorkBreak> get breaks => [for (final b in _list(f['breaks'])) ?WorkBreak.fromJson(b)];

  /// An open break: (start, paid).
  (DateTime, bool)? get openBreak {
    final o = _map(f['onBreak']);
    final s = DateTime.tryParse('${o['s']}');
    return s == null ? null : (s, o['paid'] == true);
  }

  int get tipsCents => _int(f['tips']);
  int get bonusCents => _int(f['bonus']);
  int get extraCents => _int(f['extra']);
  String? get position => _str(f['position']);
  List<String> get tags => record.tags;
  List<String> get members => _strs(f['members']);

  /// Front changes during the shift: (member id, at).
  List<(String, DateTime)> get segments => [
    for (final s in _list(f['segments']))
      if ((_str(_map(s)['m']), DateTime.tryParse('${_map(s)['at']}')) case (final m?, final at?)) (m, at),
  ];

  /// "ruleId@yyyy-mm-dd" of the scheduled occurrence this shift fulfils.
  String? get scheduleKey => _str(f['schedule']);
  int? get mood => f['mood'] is num ? _int(f['mood']) : null;
  int? get energy => f['energy'] is num ? _int(f['energy']) : null;
  List<String> get attachments => _strs(f['files']);

  /// Edit log: [(at, text)].
  List<(DateTime, String)> get history => [
    for (final h in _list(f['history']))
      if (DateTime.tryParse('${_map(h)['at']}') case final at?) (at, '${_map(h)['t'] ?? ''}'),
  ];

  /// Private per-headmate notes: member id → text.
  Map<String, String> get memberNotes => _map(f['mnotes']).map((k, v) => MapEntry(k, '$v'));

  ShiftExtras get extras =>
      ShiftExtras(breaks: breaks, tipsCents: tipsCents, bonusCents: bonusCents, extraCents: extraCents);
}

// ── Schedule ─────────────────────────────────────────────────────────────────

const shiftStatuses = [
  'scheduled',
  'confirmed',
  'progress',
  'completed',
  'canceled',
  'rescheduled',
  'missed',
  'timeoff',
];

class ScheduledShift {
  ScheduledShift(this.record, {this.jobRateCents = 0}) : f = record.fields;
  final TrackerRecord record;

  /// The job's current wage, used when the shift has no wage of its own.
  final int jobRateCents;
  final Map<String, dynamic> f;

  String get id => record.id;
  String get jobId => _str(f['job']) ?? '';
  DateTime get start => record.occurredAt ?? record.createdAt;
  DateTime get end => record.endedAt ?? start.add(const Duration(hours: 4));
  int get breakMin => _int(f['breakMin']);
  bool get breakPaid => f['breakPaid'] == true;
  int get ownRateCents => _int(f['rate']);
  int get rateCents => ownRateCents > 0 ? ownRateCents : jobRateCents;
  String get status => _str(f['status']) ?? 'scheduled';
  String? get position => _str(f['position']);
  String? get location => _str(f['location']);
  String? get note => record.body;
  List<String> get members => _strs(f['members']);
  int? get reminderMin => f['remind'] is num ? _int(f['remind']) : null;
  String get freq => _str(f['freq']) ?? 'none';
  List<int> get weekdays => [
    for (final d in _list(f['days']))
      if (d is num) d.toInt(),
  ];
  int get intervalWeeks => _int(f['interval'], 1);
  DateTime? get until => parseDay(f['until']);
  Set<String> get skip => _strs(f['skip']).toSet();
  Map<String, Map<String, Object?>> get overrides =>
      _map(f['over']).map((k, v) => MapEntry(k, _map(v).cast<String, Object?>()));

  ScheduleRule get rule => ScheduleRule(
    id: id,
    jobId: jobId,
    start: start,
    end: end,
    unpaidBreakSeconds: breakPaid ? 0 : breakMin * 60,
    rateCents: rateCents,
    status: status,
    freq: freq,
    weekdays: weekdays,
    intervalWeeks: intervalWeeks,
    until: until,
    skip: skip,
    overrides: overrides,
    label: position,
  );
}

// ── Paychecks ────────────────────────────────────────────────────────────────

const paycheckStatuses = ['upcoming', 'estimated', 'awaiting', 'received', 'partial', 'review'];

class Paycheck {
  Paycheck(this.record) : f = record.fields;
  final TrackerRecord record;
  final Map<String, dynamic> f;

  String get id => record.id;
  String get jobId => _str(f['job']) ?? '';
  DateTime get periodStart => parseDay(f['ps']) ?? dayOf(record.createdAt);

  /// Inclusive last day.
  DateTime get periodEnd => parseDay(f['pe']) ?? periodStart;
  DateTime? get expected => parseDay(f['expected']);
  DateTime? get actual => parseDay(f['actual']);
  int? get grossCents => f['gross'] is num ? _int(f['gross']) : null;
  int? get netCents => f['net'] is num ? _int(f['net']) : null;
  int get taxCents => _int(f['tax']);
  int get deductionCents => _int(f['ded']);
  int get tipsCents => _int(f['tips']);
  int get hoursSeconds => _int(f['hours']);
  String get status => _str(f['status']) ?? 'upcoming';
  String? get note => record.body;
  String? get stub => _str(f['stub']);
  String? get financeTxId => _str(f['fin']);
}

// ── Goals ────────────────────────────────────────────────────────────────────

const goalTypes = [
  'weekly',
  'monthly',
  'earnings',
  'savings',
  'hours',
  'shifts',
  'paycheck',
  'emergency',
  'purchase',
  'milestone',
];

/// Goals whose progress comes from logged work rather than money set aside.
bool goalIsEarnings(String t) => const {'weekly', 'monthly', 'earnings'}.contains(t);
bool goalIsSavings(String t) => const {'savings', 'emergency', 'purchase'}.contains(t);

class WorkGoal {
  WorkGoal(this.record) : f = record.fields;
  final TrackerRecord record;
  final Map<String, dynamic> f;

  String get id => record.id;
  String get name => record.title;
  String get type => _str(f['type']) ?? 'earnings';

  /// Cents for money goals, seconds for hours, a count for shifts.
  int get target => _int(f['target']);
  DateTime get start => parseDay(f['start']) ?? dayOf(record.createdAt);
  DateTime? get due => parseDay(f['due']);
  String? get jobId => _str(f['job']);
  String get icon => _str(f['icon']) ?? '🎯';
  int? get color => f['color'] is num ? _int(f['color']) : null;
  String? get cover => _str(f['cover']);
  String? get description => record.body;

  /// auto or manual.
  String get method => _str(f['method']) ?? (goalIsSavings(type) || type == 'milestone' ? 'manual' : 'auto');
  String get status => _str(f['status']) ?? 'active';
  List<(DateTime, int, String)> get contributions => [
    for (final c in _list(f['contrib']))
      if (DateTime.tryParse('${_map(c)['at']}') case final at?)
        (at, _int(_map(c)['amt']), '${_map(c)['note'] ?? ''}'),
  ];
  int get manualTotal => contributions.fold(0, (n, c) => n + c.$2);
}

// ── Availability & time off ──────────────────────────────────────────────────

class Availability {
  Availability(this.record) : f = record?.fields ?? const {};
  final TrackerRecord? record;
  final Map<String, dynamic> f;

  /// weekday (1–7) → [(startMin, endMin)].
  Map<int, List<(int, int)>> get slots => {
    for (final e in _map(f['slots']).entries)
      ?int.tryParse(e.key): [
        for (final r in _list(e.value))
          if (r is List && r.length == 2) (_int(r[0]), _int(r[1])),
      ],
  };

  /// Recurring commitments: (weekday, startMin, endMin, label, type).
  List<(int, int, int, String, String)> get commitments => [
    for (final c in _list(f['commit']))
      (
        _int(_map(c)['d'], 1),
        _int(_map(c)['s']),
        _int(_map(c)['e']),
        '${_map(c)['label'] ?? ''}',
        '${_map(c)['type'] ?? 'personal'}',
      ),
  ];

  /// Unavailable days: (day, note).
  List<(DateTime, String)> get unavailable => [
    for (final o in _list(f['off']))
      if (parseDay(_map(o)['d']) case final d?) (d, '${_map(o)['note'] ?? ''}'),
  ];

  /// Temporary changes: (from, to inclusive, note).
  List<(DateTime, DateTime, String)> get temporary => [
    for (final o in _list(f['temp']))
      if ((parseDay(_map(o)['from']), parseDay(_map(o)['to'])) case (final a?, final b?))
        (a, b, '${_map(o)['note'] ?? ''}'),
  ];

  double get preferredWeeklyHours => _dbl(f['pref']);
  String? get notes => record?.body;

  bool isAvailable(DateTime start, DateTime end) {
    if (unavailable.any((u) => u.$1 == dayOf(start))) return false;
    final s = slots[start.weekday];
    if (s == null || s.isEmpty) return slots.isEmpty;
    final a = start.hour * 60 + start.minute;
    final b = dayOf(end) == dayOf(start) ? end.hour * 60 + end.minute : 1440;
    return s.any((r) => r.$1 <= a && r.$2 >= b);
  }
}

const timeOffCategories = ['vacation', 'sick', 'personal', 'school', 'holiday', 'unpaid', 'pto', 'other'];
const timeOffStatuses = ['planned', 'requested', 'approved', 'denied', 'taken'];

class TimeOff {
  TimeOff(this.record) : f = record.fields;
  final TrackerRecord record;
  final Map<String, dynamic> f;

  String get id => record.id;
  DateTime get start => dayOf(record.occurredAt ?? record.createdAt);

  /// Inclusive last day.
  DateTime get end => dayOf(record.endedAt ?? start);
  String get category => _str(f['cat']) ?? 'vacation';
  String get status => _str(f['status']) ?? 'requested';
  bool get paid => f['paid'] == true;
  double get hoursPerDay => _dbl(f['hours'], 0);
  String? get jobId => _str(f['job']);
  String? get note => record.body;
  int get days => end.difference(start).inDays + 1;
  int get paidSeconds => paid ? (hoursPerDay * 3600 * days).round() : 0;
}

// ── Workplace notes ──────────────────────────────────────────────────────────

const workNoteFolders = [
  'general',
  'training',
  'reminders',
  'procedures',
  'questions',
  'reflections',
  'wins',
  'documents',
  'checklists',
];

class WorkNote {
  WorkNote(this.record) : f = record.fields;
  final TrackerRecord record;
  final Map<String, dynamic> f;

  String get id => record.id;
  String get title => record.title;
  String get body => record.body ?? '';
  String get folder => _str(f['folder']) ?? 'general';
  String? get jobId => _str(f['job']);
  String? get shiftId => _str(f['shift']);
  String? get scheduleId => _str(f['schedule']);
  bool get pinned => record.isPinned;
  List<String> get tags => record.tags;
  List<(String, bool)> get checklist => [
    for (final c in _list(f['check'])) ('${_map(c)['t'] ?? ''}', _map(c)['done'] == true),
  ];
  List<String> get attachments => _strs(f['files']);
}

// ── Settings ─────────────────────────────────────────────────────────────────

const workTabs = ['overview', 'shifts', 'earnings', 'schedule', 'goals'];
const overviewSections = ['job', 'range', 'earnings', 'predictor', 'quick', 'history'];

class WorkSettings {
  WorkSettings(this.record) : f = record?.fields ?? const {};
  final TrackerRecord? record;
  final Map<String, dynamic> f;

  int get firstWeekday => _int(f['firstDay'], DateTime.monday);
  String get currency => _str(f['currency']) ?? 'USD';
  bool get time24 => f['time24'] == true;
  WorkRange get defaultRange =>
      WorkRange.values.firstWhereOrNull((r) => r.name == f['range']) ?? WorkRange.month;

  /// 'all' or a job id.
  String? get selectedJob => _str(f['job']);
  String get defaultTab => _str(f['tab']) ?? 'overview';
  bool get showSeconds => f['secs'] == true;
  bool get exactCents => f['cents'] != false;
  bool get defaultBreakPaid => f['breakPaid'] == true;
  String get predictMode => _str(f['predict']) ?? 'simple';
  bool get autoFronter => f['autoFronter'] != false;
  bool get calendarSync => f['calendar'] != false;
  bool get financeSync => f['finance'] != false;
  bool get ptoInEstimates => f['ptoEst'] == true;
  String get chartType => _str(f['chart']) ?? 'bar';
  List<String> get tabOrder {
    final saved = _strs(f['tabs']).where(workTabs.contains).toList();
    return [...saved, ...workTabs.where((t) => !saved.contains(t))];
  }

  Set<String> get hiddenTabs => _strs(f['hideTabs']).toSet();
  Set<String> get hiddenSections => _strs(f['hideSections']).toSet();

  // Predictor inputs (remembered).
  double get predHours => _dbl(f['pH'], 4);
  int get predDays => _int(f['pD'], 5);
  int? get predRate => f['pR'] is num ? _int(f['pR']) : null;
  PredictPeriod get predPeriod =>
      PredictPeriod.values.firstWhereOrNull((p) => p.name == f['pP']) ?? PredictPeriod.week;
  int get predHistWeeks => _int(f['pW'], 8);
  bool get predOvertime => f['pOT'] == true;
  int get predTips => _int(f['pTip']);
  double get predDiff => _dbl(f['pDiff']);

  /// weekday → [{s, e, breakMin}] in minutes, for the custom-week mode.
  Map<int, List<(int, int, int)>> get predWeek => {
    for (final e in _map(f['pWeek']).entries)
      ?int.tryParse(e.key): [
        for (final r in _list(e.value))
          if (r is List && r.length >= 2) (_int(r[0]), _int(r[1]), r.length > 2 ? _int(r[2]) : 0),
      ],
  };

  // Reminders.
  int? get remindBeforeMin => f['rB'] is num ? _int(f['rB']) : 60;
  bool get remindForgotIn => f['rIn'] != false;
  bool get remindForgotOut => f['rOut'] != false;
  int get forgotOutHours => _int(f['rOutH'], 10);
  int? get breakReminderMin => f['rBrk'] is num ? _int(f['rBrk']) : null;
  bool get remindPayday => f['rPay'] != false;
  bool get remindGoals => f['rGoal'] != false;
  bool get remindTimeOff => f['rOff'] != false;
  bool get ongoingNotification => f['ongoing'] == true;

  // Taxes.
  TaxProfile get taxProfile => TaxProfile(
    state: _str(f['taxState']),
    filing: FilingStatus.values.firstWhereOrNull((s) => s.name == f['filing']) ?? FilingStatus.single,
    dependents: _int(f['deps']),
    pretaxCents: _int(f['pretax']),
    localPct: _dbl(f['localPct']),
    extraCents: _int(f['extraWh']),
  );
}

// ── Providers ────────────────────────────────────────────────────────────────

List<TrackerRecord> _kind(Ref ref, String kind) => ref.watch(trackerKindProvider(kind)).value ?? const [];

final workSettingsProvider = Provider<WorkSettings>((ref) {
  final rows = _kind(ref, WorkKind.settings);
  return WorkSettings(rows.firstOrNull);
});

final jobProfilesProvider = Provider<List<JobProfile>>((ref) {
  final jobs = ref.watch(jobsProvider).value ?? const <Job>[];
  final meta = {for (final r in _kind(ref, WorkKind.job)) ?_str(r.fields['job']): r};
  return [for (final j in jobs) JobProfile(j, meta[j.id])];
});

final jobProfileByIdProvider = Provider<Map<String, JobProfile>>(
  (ref) => {for (final p in ref.watch(jobProfilesProvider)) p.id: p},
);

final shiftMetaProvider = Provider<Map<String, ShiftMeta>>((ref) {
  return {for (final r in _kind(ref, WorkKind.shift)) ?_str(r.fields['session']): ShiftMeta(r)};
});

final scheduledShiftsProvider = Provider<List<ScheduledShift>>((ref) {
  final rates = {for (final j in ref.watch(jobsProvider).value ?? const <Job>[]) j.id: j.hourlyRateCents};
  return [
    for (final r in _kind(ref, WorkKind.schedule))
      ScheduledShift(r, jobRateCents: rates[_str(r.fields['job']) ?? ''] ?? 0),
  ]..sort((a, b) => a.start.compareTo(b.start));
});

final paychecksProvider = Provider<List<Paycheck>>(
  (ref) =>
      [for (final r in _kind(ref, WorkKind.paycheck)) Paycheck(r)]
        ..sort((a, b) => b.periodEnd.compareTo(a.periodEnd)),
);

final workGoalsProvider = Provider<List<WorkGoal>>(
  (ref) => [for (final r in _kind(ref, WorkKind.goal)) WorkGoal(r)],
);

final availabilityProvider = Provider<Availability>(
  (ref) => Availability(_kind(ref, WorkKind.availability).firstOrNull),
);

final timeOffProvider = Provider<List<TimeOff>>(
  (ref) =>
      [for (final r in _kind(ref, WorkKind.timeOff)) TimeOff(r)]..sort((a, b) => b.start.compareTo(a.start)),
);

final workNotesProvider = Provider<List<WorkNote>>(
  (ref) => [for (final r in _kind(ref, WorkKind.note)) WorkNote(r)]
    ..sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      return b.record.modifiedAt.compareTo(a.record.modifiedAt);
    }),
);

final workScenariosProvider = Provider<List<TrackerRecord>>((ref) => _kind(ref, WorkKind.scenario));

final workTrashProvider = Provider<List<TrackerRecord>>(
  (ref) => [..._kind(ref, WorkKind.trash)]..sort((a, b) => b.createdAt.compareTo(a.createdAt)),
);

/// Shift extras by session id, for the calculator.
final workExtrasProvider = Provider<Map<String, ShiftExtras>>(
  (ref) => ref.watch(shiftMetaProvider).map((k, v) => MapEntry(k, v.extras)),
);

final workRulesProvider = Provider<Map<String, PayRules>>(
  (ref) => {for (final p in ref.watch(jobProfilesProvider)) p.id: p.rules},
);

/// Planned occurrences for [from, to) that still count (not canceled,
/// not already worked).
List<PlannedShift> plannedBetween(
  List<ScheduledShift> rules,
  Map<String, ShiftMeta> metas,
  DateTime from,
  DateTime to,
) {
  final done = {for (final m in metas.values) ?m.scheduleKey};
  return [
    for (final p in expandSchedule(rules.map((r) => r.rule), from, to))
      if (countsAsPlanned(p.status) && !done.contains(p.id)) p,
  ];
}

/// Everything a summary needs, gathered once.
class WorkInputs {
  const WorkInputs({
    required this.sessions,
    required this.extras,
    required this.rules,
    required this.schedule,
    required this.metas,
    required this.firstWeekday,
    required this.timeOff,
    required this.ptoInEstimates,
  });
  final List<WorkSession> sessions;
  final Map<String, ShiftExtras> extras;
  final Map<String, PayRules> rules;
  final List<ScheduledShift> schedule;
  final Map<String, ShiftMeta> metas;
  final int firstWeekday;
  final List<TimeOff> timeOff;
  final bool ptoInEstimates;

  WorkSummary summary(DateTime from, DateTime to, DateTime now, {String? jobId}) {
    final planned = plannedBetween(schedule, metas, from, to);
    if (ptoInEstimates) {
      for (final t in timeOff) {
        if (!t.paid || t.status != 'approved' || t.hoursPerDay <= 0) continue;
        for (var d = t.start; !d.isAfter(t.end); d = addDays(d, 1)) {
          final s = DateTime(d.year, d.month, d.day, 9);
          planned.add(
            PlannedShift(
              id: '${t.id}@${dayKey(d)}',
              jobId: t.jobId ?? '',
              start: s,
              end: s.add(Duration(seconds: (t.hoursPerDay * 3600).round())),
              status: 'timeoff',
            ),
          );
        }
      }
    }
    return summarize(
      sessions: sessions,
      from: from,
      to: to,
      now: now,
      extras: extras,
      rules: rules,
      planned: planned,
      firstWeekday: firstWeekday,
      jobId: jobId,
    );
  }
}

final workInputsProvider = Provider<WorkInputs>((ref) {
  final s = ref.watch(workSettingsProvider);
  return WorkInputs(
    sessions: ref.watch(workSessionsProvider).value ?? const [],
    extras: ref.watch(workExtrasProvider),
    rules: ref.watch(workRulesProvider),
    schedule: ref.watch(scheduledShiftsProvider),
    metas: ref.watch(shiftMetaProvider),
    firstWeekday: s.firstWeekday,
    timeOff: ref.watch(timeOffProvider),
    ptoInEstimates: s.ptoInEstimates,
  );
});

/// The job the Work pages are focused on: null means all jobs.
class WorkJobFilter extends Notifier<String?> {
  @override
  String? build() {
    final saved = ref.read(workSettingsProvider).selectedJob;
    return saved == 'all' ? null : saved;
  }

  void set(String? id) {
    state = id;
    ref.read(workActionsProvider).saveSettings({'job': id ?? 'all'});
  }
}

final workJobFilterProvider = NotifierProvider<WorkJobFilter, String?>(WorkJobFilter.new);

// ── Actions ──────────────────────────────────────────────────────────────────

class WorkActions {
  WorkActions(this.ref);
  final Ref ref;
  static const _uuid = Uuid();

  TrackerNotifier get _t => ref.read(trackerNotifierProvider.notifier);
  WorkNotifier get _w => ref.read(workNotifierProvider.notifier);

  Future<void> saveSettings(Map<String, Object?> changes) async {
    final rows = ref.read(trackerKindProvider(WorkKind.settings)).value ?? const [];
    if (rows.isEmpty) {
      await _t.create(kind: WorkKind.settings, fields: changes);
    } else {
      await _t.save(rows.first.withFields(changes));
    }
  }

  // Jobs ----------------------------------------------------------------------

  Future<void> saveJobProfile(String jobId, Map<String, Object?> changes) async {
    final existing = ref.read(jobProfileByIdProvider)[jobId]?.record;
    if (existing == null) {
      await _t.create(kind: WorkKind.job, fields: {'job': jobId, ...changes});
    } else {
      await _t.save(existing.withFields(changes));
    }
  }

  /// Saves a job and its profile. A changed rate is logged in the rate
  /// history; existing shifts keep the rate they were worked at.
  Future<Job?> saveJob({
    Job? existing,
    required String name,
    required int rateCents,
    required String currency,
    String? colorHex,
    String? notes,
    bool archived = false,
    Map<String, Object?> profile = const {},
  }) async {
    Job? job;
    if (existing == null) {
      job = await _w.createJob(
        name: name,
        hourlyRateCents: rateCents,
        currencyCode: currency,
        colorHex: colorHex,
        notes: notes,
      );
      if (job == null) return null;
      if (archived) await _w.saveJob(job.copyWith(isArchived: true));
    } else {
      job = existing.copyWith(
        name: name.trim(),
        hourlyRateCents: rateCents,
        currencyCode: currency,
        colorHex: colorHex,
        notes: notes?.trim().isEmpty ?? true ? null : notes!.trim(),
        isArchived: archived,
      );
      await _w.saveJob(job);
    }
    final p = ref.read(jobProfileByIdProvider)[job.id];
    final history = [
      for (final (d, c) in p?.rateHistory ?? const <(DateTime, int)>[]) {'from': dayKey(d), 'cents': c},
    ];
    if (history.isEmpty || history.last['cents'] != rateCents) {
      history.add({'from': dayKey(DateTime.now()), 'cents': rateCents});
    }
    await saveJobProfile(job.id, {...profile, 'rates': history});
    return job;
  }

  // Shifts --------------------------------------------------------------------

  Future<void> saveShiftMeta(String sessionId, Map<String, Object?> changes, {String? log}) async {
    final m = ref.read(shiftMetaProvider)[sessionId];
    final hist = [
      for (final (at, t) in m?.history ?? const <(DateTime, String)>[]) {'at': at.toIso8601String(), 't': t},
      if (log != null) {'at': DateTime.now().toIso8601String(), 't': log},
    ];
    final all = {...changes, if (log != null) 'history': hist};
    if (m == null) {
      await _t.create(kind: WorkKind.shift, fields: {'session': sessionId, ...all});
    } else {
      await _t.save(m.record.withFields(all));
    }
  }

  /// Clocks in, linking to a scheduled occurrence and the current fronter.
  Future<WorkSession?> clockIn(Job job, {String? memberId, String? scheduleKey, DateTime? at}) async {
    await _w.clockIn(job, memberId: memberId, at: at);
    final s = ref.read(workSessionsProvider).value ?? const [];
    final repo = ref.read(workSessionRepositoryProvider);
    final open =
        (await repo.getAll()).firstWhereOrNull((x) => x.isActive && x.jobId == job.id) ??
        s.firstWhereOrNull((x) => x.isActive && x.jobId == job.id);
    if (open == null) return null;
    await saveShiftMeta(open.id, {
      'schedule': ?scheduleKey,
      if (memberId != null) 'members': [memberId],
      if (memberId != null)
        'segments': [
          {'m': memberId, 'at': open.startedAt.toIso8601String()},
        ],
    }, log: 'Clocked in');
    return open;
  }

  Future<void> clockOut(WorkSession s, {DateTime? at}) async {
    final m = ref.read(shiftMetaProvider)[s.id];
    if (m?.openBreak != null) await endBreak(s, at: at);
    await _w.clockOut(jobId: s.jobId, at: at);
    await saveShiftMeta(s.id, {}, log: 'Clocked out');
  }

  Future<void> startBreak(WorkSession s, {bool paid = false}) => saveShiftMeta(s.id, {
    'onBreak': {'s': DateTime.now().toIso8601String(), 'paid': paid},
  }, log: paid ? 'Paid break started' : 'Break started');

  Future<void> endBreak(WorkSession s, {DateTime? at}) async {
    final m = ref.read(shiftMetaProvider)[s.id];
    final open = m?.openBreak;
    if (open == null) return;
    final end = at ?? DateTime.now();
    final breaks = [...?m?.breaks, WorkBreak(open.$1, end, paid: open.$2)];
    await saveShiftMeta(s.id, {
      'breaks': [for (final b in breaks) b.toJson()],
      'onBreak': null,
    }, log: 'Break ended');
    await _syncBreakSeconds(s, breaks);
  }

  /// Keeps the session's unpaid break seconds equal to its unpaid breaks,
  /// so older pages that only read the session stay correct.
  Future<void> _syncBreakSeconds(WorkSession s, List<WorkBreak> breaks) async {
    final unpaid = breaks.where((b) => !b.paid).fold<int>(0, (n, b) => n + b.seconds);
    if (unpaid != s.breakSeconds) await _w.saveSession(s.copyWith(breakSeconds: unpaid));
  }

  /// Creates or updates a full shift record.
  Future<String?> saveShift({
    WorkSession? existing,
    required Job job,
    required DateTime start,
    DateTime? end,
    required int rateCents,
    List<WorkBreak> breaks = const [],
    int untimedUnpaidBreakSec = 0,
    String? note,
    String? memberId,
    Map<String, Object?> meta = const {},
  }) async {
    final unpaid = breaks.where((b) => !b.paid).fold<int>(0, (n, b) => n + b.seconds) + untimedUnpaidBreakSec;
    final now = DateTime.now();
    final WorkSession s;
    if (existing == null) {
      s = WorkSession(
        id: _uuid.v4(),
        jobId: job.id,
        startedAt: start,
        endedAt: end,
        hourlyRateCents: rateCents,
        currencyCode: job.currencyCode,
        breakSeconds: unpaid,
        memberId: memberId,
        note: note?.trim().isEmpty ?? true ? null : note!.trim(),
        createdAt: now,
        modifiedAt: now,
      );
      await ref.read(workSessionRepositoryProvider).create(s);
    } else {
      s = existing.copyWith(
        jobId: job.id,
        startedAt: start,
        endedAt: end,
        hourlyRateCents: rateCents,
        currencyCode: job.currencyCode,
        breakSeconds: unpaid,
        memberId: memberId,
        note: note?.trim().isEmpty ?? true ? null : note!.trim(),
      );
      await _w.saveSession(s);
    }
    await saveShiftMeta(s.id, {
      ...meta,
      'breaks': [for (final b in breaks) b.toJson()],
    }, log: existing == null ? 'Shift added' : 'Shift edited');
    return s.id;
  }

  Future<void> duplicateShift(WorkSession s, {Duration offset = const Duration(days: 1)}) async {
    final job = ref.read(jobByIdProvider)[s.jobId];
    if (job == null || s.endedAt == null) return;
    final m = ref.read(shiftMetaProvider)[s.id];
    await saveShift(
      job: job,
      start: s.startedAt.add(offset),
      end: s.endedAt!.add(offset),
      rateCents: s.hourlyRateCents,
      breaks: [
        for (final b in m?.breaks ?? const <WorkBreak>[])
          WorkBreak(b.start.add(offset), b.end.add(offset), paid: b.paid),
      ],
      untimedUnpaidBreakSec: m == null ? s.breakSeconds : 0,
      note: s.note,
      memberId: s.memberId,
      meta: {
        if (m != null) ...{
          'tips': m.tipsCents,
          'bonus': m.bonusCents,
          'position': m.position,
          'members': m.members,
        },
      },
    );
  }

  /// Deletes a shift, keeping a copy so it can be restored.
  Future<void> deleteShift(WorkSession s) async {
    final m = ref.read(shiftMetaProvider)[s.id];
    await _t.create(
      kind: WorkKind.trash,
      title: 'shift',
      body: jsonEncode({'session': s.toJson(), 'meta': m?.record.data}),
    );
    await _w.deleteSession(s.id);
    if (m != null) await _t.delete(m.record.id, children: false);
  }

  Future<void> restore(TrackerRecord trash) async {
    final j = jsonDecode(trash.body ?? '{}');
    if (j is! Map) return;
    final s = WorkSession.fromJson(Map<String, dynamic>.from(j['session'] as Map));
    await ref.read(workSessionRepositoryProvider).create(s.copyWith(modifiedAt: DateTime.now()));
    final data = j['meta'];
    if (data is String) {
      final fields = jsonDecode(data);
      if (fields is Map) await _t.create(kind: WorkKind.shift, fields: Map<String, Object?>.from(fields));
    }
    await _t.delete(trash.id, children: false);
  }

  Future<void> purge(TrackerRecord trash) => _t.delete(trash.id, children: false);

  /// Records a front change during a shift. The shift itself carries on.
  Future<void> addFrontChange(WorkSession s, String memberId, {DateTime? at}) async {
    final m = ref.read(shiftMetaProvider)[s.id];
    final segs = [
      for (final (mm, t) in m?.segments ?? const <(String, DateTime)>[]) {'m': mm, 'at': t.toIso8601String()},
      {'m': memberId, 'at': (at ?? DateTime.now()).toIso8601String()},
    ];
    final members = {...?m?.members, memberId}.toList();
    await saveShiftMeta(s.id, {'segments': segs, 'members': members}, log: 'Front change');
  }

  // Generic records -----------------------------------------------------------

  Future<TrackerRecord> create(
    String kind, {
    String title = '',
    String? body,
    Map<String, Object?> fields = const {},
    DateTime? at,
    DateTime? end,
    List<String> tags = const [],
    bool pinned = false,
  }) => _t.create(
    kind: kind,
    title: title,
    body: body,
    fields: fields,
    occurredAt: at,
    endedAt: end,
    tags: tags,
    isPinned: pinned,
  );

  Future<void> save(TrackerRecord r) => _t.save(r);
  Future<void> delete(TrackerRecord r) => _t.delete(r.id, children: false);

  Future<void> saveAvailability(Map<String, Object?> changes, {String? notes}) async {
    final r = ref.read(availabilityProvider).record;
    if (r == null) {
      await _t.create(kind: WorkKind.availability, fields: changes, body: notes);
    } else {
      await _t.save((notes == null ? r : r.copyWith(body: notes)).withFields(changes));
    }
  }

  /// Marks one scheduled occurrence with a status (or skips it).
  Future<void> setOccurrence(ScheduledShift s, DateTime day, {String? status, bool remove = false}) async {
    final key = dayKey(day);
    if (remove) {
      await _t.save(
        s.record.withFields({
          'skip': [...s.skip, key],
        }),
      );
      return;
    }
    final over = {
      ...s.overrides,
      key: {...?s.overrides[key], 'status': status},
    };
    await _t.save(s.record.withFields({'over': over}));
  }

  /// Copies the scheduled shifts of the week starting [from] into the next.
  Future<int> copyWeek(DateTime from) async {
    final rules = ref.read(scheduledShiftsProvider);
    final occ = expandSchedule(rules.map((r) => r.rule), from, addDays(from, 7));
    var n = 0;
    for (final o in occ) {
      if (!countsAsPlanned(o.status)) continue;
      final src = rules.firstWhereOrNull((r) => o.id.startsWith('${r.id}@'));
      if (src == null || src.freq != 'none') continue; // repeats already continue
      await _t.create(
        kind: WorkKind.schedule,
        body: src.note,
        occurredAt: o.start.add(const Duration(days: 7)),
        endedAt: o.end.add(const Duration(days: 7)),
        fields: {...src.record.fields, 'status': 'scheduled', 'skip': null, 'over': null},
      );
      n++;
    }
    return n;
  }
}

final workActionsProvider = Provider<WorkActions>(WorkActions.new);
