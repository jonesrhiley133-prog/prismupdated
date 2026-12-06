import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/health/health_model.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';
import 'package:prism_plurality/features/trackers/tracker_kinds.dart';

// ─────────────────────────────────────────────────────────────────────────
// The expanded Health hub: medications, appointments, measurements,
// documents, conditions, logging templates and page settings. Everything is
// a private tracker record beside the existing check-ins, spots, follow-ups
// and episodes, which are never rewritten.
// ─────────────────────────────────────────────────────────────────────────

const healthHubKinds = {
  TrackerKind.healthMed,
  TrackerKind.healthMedEvent,
  TrackerKind.healthAppt,
  TrackerKind.healthMeasure,
  TrackerKind.healthDoc,
  TrackerKind.healthCondition,
};

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

/// Hub records the person fronting may see (same rules as check-ins).
/// Medications and their events default to system-visible: headmates share
/// one body, so a dose logged by one is a dose for all.
final healthHubRecordsProvider = Provider<List<TrackerRecord>>((ref) {
  final viewer = ref.watch(healthViewerProvider);
  final all = ref.watch(trackerRecordsProvider).value ?? const <TrackerRecord>[];
  return [
    for (final r in all)
      if (healthHubKinds.contains(r.kind) && Attribution.of(r).visibleTo(viewer)) r,
  ];
});

List<TrackerRecord> _ofKind(Ref ref, String kind) =>
    [for (final r in ref.watch(healthHubRecordsProvider)) if (r.kind == kind) r];

// ─────────────────────────────── Medications ───────────────────────────────

abstract final class MedForm {
  static const tablet = 'tablet';
  static const capsule = 'capsule';
  static const liquid = 'liquid';
  static const injection = 'injection';
  static const inhaler = 'inhaler';
  static const topical = 'topical';
  static const drops = 'drops';
  static const patch = 'patch';
  static const spray = 'spray';
  static const other = 'other';
  static const values = [tablet, capsule, liquid, injection, inhaler, topical, drops, patch, spray, other];
}

abstract final class MedSlot {
  static const morning = 'morning';
  static const afternoon = 'afternoon';
  static const evening = 'evening';
  static const night = 'night';
  static const custom = 'custom';
  static const asNeeded = 'asNeeded';
  static const values = [morning, afternoon, evening, night, custom, asNeeded];

  /// The part of the day a clock time falls in.
  static String forMinutes(int m) => m < 12 * 60
      ? morning
      : m < 17 * 60
      ? afternoon
      : m < 21 * 60
      ? evening
      : night;
}

/// One scheduled time for a medication, as recorded from the label or the
/// clinician. Prism never suggests times or amounts.
class MedTime {
  const MedTime({required this.minutes, this.days = const [1, 2, 3, 4, 5, 6, 7], this.slot});
  final int minutes;

  /// ISO weekdays (1 = Monday).
  final List<int> days;
  final String? slot;

  String get slotOrAuto => slot ?? MedSlot.forMinutes(minutes);
  bool onDay(DateTime d) => days.contains(d.weekday);

  Map<String, Object?> toJson() => {'m': minutes, 'days': days, 'slot': ?slot};
  static MedTime? fromJson(Object? j) {
    if (j is! Map) return null;
    final m = (j['m'] as num?)?.toInt();
    if (m == null) return null;
    return MedTime(
      minutes: m.clamp(0, 24 * 60 - 1),
      days: [for (final d in (j['days'] as List?) ?? const [1, 2, 3, 4, 5, 6, 7]) if (d is num) d.toInt()],
      slot: j['slot'] as String?,
    );
  }
}

class Medication {
  const Medication(this.record);
  final TrackerRecord record;
  String get id => record.id;
  String get name => record.title;
  String? get generic => record.str('generic');
  String get form => record.str('form') ?? MedForm.tablet;
  String? get strength => record.str('strength');

  /// The recorded prescribed amount, as written ("1 tablet", "5 ml").
  String? get amount => record.str('amount');
  String? get instructions => record.str('instructions');
  String? get prescriber => record.str('prescriber');
  String? get pharmacy => record.str('pharmacy');
  String? get storage => record.str('storage');
  String? get concerns => record.str('concerns');
  String? get notes => record.body;
  String? get icon => record.str('icon');
  int? get color => record.integer('color');
  String? get image => record.str('image');
  DateTime? get start => DateTime.tryParse(record.str('start') ?? '');
  DateTime? get end => DateTime.tryParse(record.str('end') ?? '');
  DateTime? get refillDate => DateTime.tryParse(record.str('refill') ?? '');
  double? get supply => record.number('supply');
  String? get supplyUnit => record.str('supplyUnit');

  /// How much of the supply one recorded dose uses (bookkeeping only).
  double? get perDose => record.number('perDose');
  bool get asNeeded => record.flag('asNeeded');
  bool get archived => record.flag('archived');
  List<MedTime> get times => [for (final t in (record.fields['times'] as List?) ?? const []) ?MedTime.fromJson(t)]
    ..sort((a, b) => a.minutes.compareTo(b.minutes));
  bool get remind => record.fields['remind'] != false;
  bool get confirmFirst => record.flag('confirm');
  int get refillRemindDays => record.integer('refillDays') ?? 5;

  bool activeOn(DateTime d) {
    if (archived) return false;
    final day = _day(d);
    if (start != null && day.isBefore(_day(start!))) return false;
    if (end != null && day.isAfter(_day(end!))) return false;
    return true;
  }

  /// Days of supply left at [perDose] per scheduled dose, if known.
  int? daysLeft() {
    final s = supply, p = perDose;
    if (s == null || p == null || p <= 0) return null;
    final perDay = times.isEmpty ? 0 : times.map((t) => t.days.length).reduce((a, b) => a + b) / 7;
    if (perDay <= 0) return null;
    return (s / (p * perDay)).floor();
  }

  bool refillSoon(DateTime now) {
    final d = daysLeft();
    if (d != null && d <= refillRemindDays) return true;
    final r = refillDate;
    return r != null && !_day(r).isAfter(_day(now).add(Duration(days: refillRemindDays)));
  }
}

abstract final class MedStatus {
  static const taken = 'taken';
  static const late = 'late';
  static const missed = 'missed';
  static const skipped = 'skipped';
  static const unsure = 'unsure';
  static const notApplicable = 'na';
  static const corrected = 'corrected';
  static const values = [taken, late, missed, skipped, unsure, notApplicable, corrected];
  static bool counts(String s) => s == taken || s == late;
}

class MedEvent {
  const MedEvent(this.record);
  final TrackerRecord record;
  String get id => record.id;
  String get medId => record.parentId ?? record.str('medId') ?? '';
  String get status => record.str('status') ?? MedStatus.taken;

  /// The scheduled time this event answers, or null for an as-needed dose.
  DateTime? get scheduledFor => DateTime.tryParse(record.str('scheduled') ?? '')?.toLocal();

  /// When it actually happened (separate from the schedule).
  DateTime get at => (record.occurredAt ?? record.createdAt).toLocal();
  String? get author => record.str('author');
  String? get note => record.body;
  String? get corrects => record.str('corrects');
}

/// One planned dose on a day, with its recorded event if any.
class DoseSlot {
  const DoseSlot({required this.med, required this.scheduled, required this.slot, this.event});
  final Medication med;
  final DateTime scheduled;
  final String slot;
  final MedEvent? event;
  bool get logged => event != null;
}

/// The agenda for [day]: every scheduled dose of every active medication,
/// matched to the latest recorded event for that exact time. Corrected
/// events replace the ones they correct.
List<DoseSlot> doseSchedule(List<Medication> meds, List<MedEvent> events, DateTime day) {
  final byKey = <String, MedEvent>{};
  final corrected = {for (final e in events) ?e.corrects};
  for (final e in events) {
    if (corrected.contains(e.id)) continue;
    final s = e.scheduledFor;
    if (s == null) continue;
    final k = '${e.medId}|${s.millisecondsSinceEpoch}';
    final prev = byKey[k];
    if (prev == null || e.record.createdAt.isAfter(prev.record.createdAt)) byKey[k] = e;
  }
  final out = <DoseSlot>[];
  for (final m in meds) {
    if (!m.activeOn(day) || m.asNeeded) continue;
    for (final t in m.times) {
      if (!t.onDay(day)) continue;
      final at = DateTime(day.year, day.month, day.day, t.minutes ~/ 60, t.minutes % 60);
      out.add(DoseSlot(med: m, scheduled: at, slot: t.slotOrAuto, event: byKey['${m.id}|${at.millisecondsSinceEpoch}']));
    }
  }
  out.sort((a, b) => a.scheduled.compareTo(b.scheduled));
  return out;
}

/// Doses recorded as taken out of those scheduled over [days] days ending
/// [now] (only times already past). Neutral bookkeeping: no streaks.
({int taken, int scheduled}) doseSummary(List<Medication> meds, List<MedEvent> events, DateTime now, {int days = 7}) {
  var taken = 0, scheduled = 0;
  for (var i = 0; i < days; i++) {
    final d = _day(now).subtract(Duration(days: i));
    for (final s in doseSchedule(meds, events, d)) {
      if (s.scheduled.isAfter(now)) continue;
      scheduled++;
      if (s.event != null && MedStatus.counts(s.event!.status)) taken++;
    }
  }
  return (taken: taken, scheduled: scheduled);
}

/// A taken dose of [medId] already recorded close to [at]: likely a
/// duplicate, e.g. another headmate already logged it.
MedEvent? possibleDuplicate(List<MedEvent> events, String medId, DateTime at, {DateTime? scheduled}) {
  for (final e in events) {
    if (e.medId != medId || !MedStatus.counts(e.status)) continue;
    if (scheduled != null && e.scheduledFor == scheduled) return e;
    if (e.at.difference(at).inMinutes.abs() <= 60) return e;
  }
  return null;
}

final medicationsProvider = Provider<List<Medication>>(
  (ref) => [for (final r in _ofKind(ref, TrackerKind.healthMed)) Medication(r)]
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())),
);

final medEventsProvider = Provider<List<MedEvent>>(
  (ref) => [for (final r in _ofKind(ref, TrackerKind.healthMedEvent)) MedEvent(r)]..sort((a, b) => b.at.compareTo(a.at)),
);

// ─────────────────────────────── Appointments ───────────────────────────────

abstract final class ApptType {
  static const primary = 'primary';
  static const dental = 'dental';
  static const vision = 'vision';
  static const therapy = 'therapy';
  static const psychiatry = 'psychiatry';
  static const specialist = 'specialist';
  static const physio = 'physio';
  static const lab = 'lab';
  static const imaging = 'imaging';
  static const vaccination = 'vaccination';
  static const checkup = 'checkup';
  static const followUp = 'followup';
  static const virtual = 'virtual';
  static const custom = 'custom';
  static const values = [primary, dental, vision, therapy, psychiatry, specialist, physio, lab, imaging, vaccination, checkup, followUp, virtual, custom];
}

abstract final class ApptStatus {
  static const scheduled = 'scheduled';
  static const confirmed = 'confirmed';
  static const completed = 'completed';
  static const rescheduled = 'rescheduled';
  static const cancelled = 'cancelled';
  static const awaitingFollowUp = 'awaiting';
  static const values = [scheduled, confirmed, completed, rescheduled, cancelled, awaitingFollowUp];
  static bool upcoming(String s) => s == scheduled || s == confirmed || s == rescheduled;
}

/// A checklist line in a preparation workspace.
typedef CheckItem = ({String text, bool done});

class Appointment {
  const Appointment(this.record);
  final TrackerRecord record;
  String get id => record.id;
  String get title => record.title;
  String get type => record.str('type') ?? ApptType.primary;
  String? get customType => record.str('customType');
  String? get provider => record.str('provider');
  String? get providerContact => record.str('contactId');
  String? get specialty => record.str('specialty');
  String? get facility => record.str('facility');
  DateTime get start => (record.occurredAt ?? record.createdAt).toLocal();
  int get durationMin => record.integer('duration') ?? 30;
  DateTime get end => start.add(Duration(minutes: durationMin));
  String? get timeZone => record.str('tz');
  String? get address => record.str('address');
  String? get link => record.str('link');
  String? get contact => record.str('contact');
  String? get reason => record.str('reason');
  String? get support => record.str('support');
  String? get transport => record.str('transport');
  String? get episodeId => record.str('episodeId');
  List<String> get symptomIds => record.strings('symptoms');
  String get status => record.str('status') ?? ApptStatus.scheduled;
  String? get customStatus => record.str('customStatus');
  List<int> get remindMinutes => [for (final x in (record.fields['remind'] as List?) ?? const [1440, 60]) if (x is num) x.toInt()];

  // Preparation workspace.
  List<String> get questions => record.strings('questions');
  List<String> get toDiscuss => record.strings('discuss');
  List<String> get bring => record.strings('bring');
  List<CheckItem> get checklist => [
    for (final x in (record.fields['checklist'] as List?) ?? const [])
      if (x is Map && x['t'] is String) (text: x['t'] as String, done: x['d'] == true),
  ];
  String? get concerns => record.str('concerns');
  String? get accessibility => record.str('access');
  String? get communication => record.str('comms');
  String? get sensory => record.str('sensory');
  String? get pluralNotes => record.str('plural');

  /// Which parts go into the shareable summary.
  Set<String> get summaryParts => {...record.strings('summary')};

  // After the visit.
  String? get visitNotes => record.str('visitNotes');
  String? get clinicianInfo => record.str('clinician');
  String? get discussed => record.str('discussed');
  String? get instructions => record.str('instructions');
  String? get medChanges => record.str('medChanges');
  String? get tests => record.str('tests');
  String? get referrals => record.str('referrals');
  String? get followUp => record.str('followUp');
  String? get reflections => record.str('reflections');
  List<String> get documents => record.strings('docs');

  bool get isUpcoming => ApptStatus.upcoming(status) && end.isAfter(DateTime.now());
}

final appointmentsProvider = Provider<List<Appointment>>(
  (ref) => [for (final r in _ofKind(ref, TrackerKind.healthAppt)) Appointment(r)]..sort((a, b) => a.start.compareTo(b.start)),
);

final upcomingAppointmentsProvider = Provider<List<Appointment>>(
  (ref) => [for (final a in ref.watch(appointmentsProvider)) if (a.isUpcoming) a],
);

List<Appointment> appointmentsOn(List<Appointment> all, DateTime day) =>
    [for (final a in all) if (_day(a.start) == _day(day) && a.status != ApptStatus.cancelled) a];

// ─────────────────────────────── Measurements ───────────────────────────────

abstract final class MeasureType {
  static const temperature = 'temp';
  static const heartRate = 'hr';
  static const bloodPressure = 'bp';
  static const oxygen = 'spo2';
  static const respiratory = 'resp';
  static const weight = 'weight';
  static const glucose = 'glucose';
  static const custom = 'custom';
  static const values = [temperature, heartRate, bloodPressure, oxygen, respiratory, weight, glucose, custom];

  static String defaultUnit(String t) => switch (t) {
    temperature => '°C',
    heartRate => 'bpm',
    bloodPressure => 'mmHg',
    oxygen => '%',
    respiratory => '/min',
    weight => 'kg',
    glucose => 'mmol/L',
    _ => '',
  };
}

class Measurement {
  const Measurement(this.record);
  final TrackerRecord record;
  String get id => record.id;
  String get type => record.str('type') ?? MeasureType.custom;
  String get label => record.title;
  double? get value => record.number('value');

  /// Second value (diastolic for blood pressure).
  double? get value2 => record.number('value2');
  String get unit => record.str('unit') ?? MeasureType.defaultUnit(type);
  String? get context => record.str('context');
  String? get device => record.str('device');
  String? get note => record.body;
  DateTime get at => (record.occurredAt ?? record.createdAt).toLocal();

  String get display {
    String n(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);
    if (value == null) return '—';
    final main = value2 == null ? n(value!) : '${n(value!)}/${n(value2!)}';
    return unit.isEmpty ? main : '$main $unit';
  }
}

final measurementsProvider = Provider<List<Measurement>>(
  (ref) => [for (final r in _ofKind(ref, TrackerKind.healthMeasure)) Measurement(r)]..sort((a, b) => b.at.compareTo(a.at)),
);

/// The latest measurement of each type.
Map<String, Measurement> latestMeasurements(List<Measurement> all) {
  final out = <String, Measurement>{};
  for (final m in all) {
    final k = m.type == MeasureType.custom ? 'custom:${m.label}' : m.type;
    out.putIfAbsent(k, () => m);
  }
  return out;
}

// ─────────────────────────────── Documents ───────────────────────────────

abstract final class DocKind {
  static const image = 'image';
  static const pdf = 'pdf';
  static const summary = 'summary';
  static const lab = 'lab';
  static const letter = 'letter';
  static const instructions = 'instructions';
  static const referral = 'referral';
  static const note = 'note';
  static const audio = 'audio';
  static const values = [image, pdf, summary, lab, letter, instructions, referral, note, audio];
}

class HealthDoc {
  const HealthDoc(this.record);
  final TrackerRecord record;
  String get id => record.id;
  String get title => record.title;
  String get kind => record.str('kind') ?? DocKind.note;
  String? get folder => record.str('folder');
  List<String> get tags => record.strings('tags');
  bool get favorite => record.flag('favorite');

  /// Media id for an image (via the shared cropper) or a stored file path.
  String? get media => record.str('media');
  String? get filePath => record.str('file');
  String? get text => record.body;
  String? get apptId => record.str('apptId');
  String? get episodeId => record.str('episodeId');
  DateTime get at => (record.occurredAt ?? record.createdAt).toLocal();
}

final healthDocsProvider = Provider<List<HealthDoc>>(
  (ref) => [for (final r in _ofKind(ref, TrackerKind.healthDoc)) HealthDoc(r)]..sort((a, b) => b.at.compareTo(a.at)),
);

// ─────────────────────────────── Conditions ───────────────────────────────

/// Whether a condition was diagnosed by a professional or is the person's
/// own observation. Kept clearly apart.
abstract final class ConditionSource {
  static const diagnosed = 'diagnosed';
  static const observed = 'observed';
}

class HealthCondition {
  const HealthCondition(this.record);
  final TrackerRecord record;
  String get id => record.id;
  String get name => record.title;
  String get source => record.str('source') ?? ConditionSource.observed;
  bool get diagnosed => source == ConditionSource.diagnosed;
  String? get diagnosedBy => record.str('by');
  DateTime? get since => DateTime.tryParse(record.str('since') ?? '');
  String? get notes => record.body;
  bool get active => record.fields['active'] != false;
}

final healthConditionsProvider = Provider<List<HealthCondition>>(
  (ref) => [for (final r in _ofKind(ref, TrackerKind.healthCondition)) HealthCondition(r)],
);

// ─────────────────────────────── Follow-up and episode statuses ───────────────────────────────

/// The richer set of updates an ongoing concern can get. The first three
/// match the original statuses so older follow-ups keep their meaning.
abstract final class OngoingUpdate {
  static const still = 'still';
  static const changed = 'changed';
  static const resolved = 'resolved';
  static const better = 'better';
  static const worse = 'worse';
  static const noChange = 'noChange';
  static const paused = 'paused';
  static const returned = 'returned';
  static const values = [still, better, worse, noChange, changed, paused, returned, resolved];
}

String ongoingUpdateLabel(String s, bool es) => switch (s) {
  OngoingUpdate.still => es ? 'Sigue pasando' : 'Still happening',
  OngoingUpdate.better => es ? 'Mejorando' : 'Getting better',
  OngoingUpdate.worse => es ? 'Empeorando' : 'Getting worse',
  OngoingUpdate.noChange => es ? 'Sin cambios' : 'No noticeable change',
  OngoingUpdate.changed => es ? 'Los síntomas cambiaron' : 'Symptoms changed',
  OngoingUpdate.paused => es ? 'Parado por ahora' : 'Temporarily stopped',
  OngoingUpdate.returned => es ? 'Ha vuelto' : 'Returned',
  OngoingUpdate.resolved => es ? 'Resuelto' : 'Resolved',
  _ => s,
};

/// The latest update of a check-in, reading the raw stored status (so the
/// richer statuses are kept even where older code only knows three).
String? latestUpdate(TrackerRecord checkin, List<TrackerRecord> followups) {
  final mine = [for (final f in followups) if (f.parentId == checkin.id) f]..sort((a, b) => a.happenedAt.compareTo(b.happenedAt));
  return mine.isEmpty ? null : mine.last.str('status');
}

abstract final class EpisodeStatus {
  static const ongoing = 'open';
  static const improving = 'improving';
  static const recurring = 'recurring';
  static const stable = 'stable';
  static const resolved = 'resolved';
  static const archived = 'archived';
  static const reopened = 'reopened';
  static const values = [ongoing, improving, recurring, stable, resolved, archived];
}

String episodeStatusLabel(String s, bool es, {String? custom}) => switch (s) {
  EpisodeStatus.ongoing => es ? 'En curso' : 'Ongoing',
  EpisodeStatus.improving => es ? 'Mejorando' : 'Improving',
  EpisodeStatus.recurring => es ? 'Recurrente' : 'Recurring',
  EpisodeStatus.stable => es ? 'Estable' : 'Stable',
  EpisodeStatus.resolved => es ? 'Resuelto' : 'Resolved',
  EpisodeStatus.archived => es ? 'Archivado' : 'Archived',
  EpisodeStatus.reopened => es ? 'Reabierto' : 'Reopened',
  _ => custom ?? s,
};

// ─────────────────────────────── Settings ───────────────────────────────

abstract final class HealthModule {
  static const today = 'today';
  static const snapshot = 'snapshot';
  static const ongoing = 'ongoing';
  static const medications = 'meds';
  static const appointments = 'appts';
  static const trends = 'trends';
  static const insights = 'insights';
  static const timeline = 'timeline';
  static const breakdown = 'breakdown';
  static const bodyMap = 'bodymap';
  static const episodes = 'episodes';
  static const metrics = 'metrics';
  static const focus = 'focus';
  static const documents = 'docs';
  static const changes = 'changes';
  static const tools = 'tools';
  static const all = [today, snapshot, ongoing, medications, appointments, trends, insights, timeline, breakdown, bodyMap, episodes, metrics, focus, documents, changes, tools];
  static const defaults = [today, snapshot, ongoing, medications, appointments, trends, insights, timeline, breakdown, bodyMap, metrics, focus, tools];
}

abstract final class SeverityStyle {
  static const words = 'words';
  static const numbers = 'numbers';
  static const descriptive = 'descriptive';
  static const colours = 'colours';
  static const custom = 'custom';
  static const none = 'none';
  static const values = [words, numbers, descriptive, colours, custom, none];
}

class HealthSettings {
  const HealthSettings(this.record);
  final TrackerRecord? record;
  Map<String, dynamic> get _f => record?.fields ?? const {};

  List<String> get order {
    final saved = [for (final x in (_f['order'] as List?) ?? const []) if (x is String && HealthModule.all.contains(x)) x];
    return [...saved, for (final m in HealthModule.all) if (!saved.contains(m)) m];
  }

  Set<String> get hidden {
    final h = _f['hidden'];
    if (h is List) return {for (final x in h) if (x is String) x};
    return {for (final m in HealthModule.all) if (!HealthModule.defaults.contains(m)) m};
  }

  List<String> get visible => [for (final m in order) if (!hidden.contains(m)) m];

  /// 'half' or 'full' width on wide screens.
  String sizeOf(String module) => (_f['sizes'] is Map ? (_f['sizes'] as Map)[module] : null) as String? ?? 'half';

  bool get greeting => _f['greeting'] != false;
  String? get greetingText => _f['greetingText'] as String?;
  String get severityStyle => (_f['severity'] as String?) ?? SeverityStyle.words;
  List<String> get severityLabels => [for (final x in (_f['severityLabels'] as List?) ?? const []) if (x is String) x];
  bool get lock => _f['lock'] == true;
  bool get privateNotifications => _f['privateNotify'] != false;
  bool get medReminders => _f['medReminders'] != false;
  bool get apptReminders => _f['apptReminders'] != false;
  bool get refillReminders => _f['refillReminders'] != false;
  bool get calendar => _f['calendar'] != false;
  bool get homeCard => _f['homeCard'] == true;
  int get snoozeMinutes => (_f['snooze'] as num?)?.toInt() ?? 10;
  List<String> get pinnedTemplates => [for (final x in (_f['pinned'] as List?) ?? const []) if (x is String) x];
  String get logMode => (_f['logMode'] as String?) ?? 'quick';
}

final healthSettingsProvider = Provider<HealthSettings>((ref) {
  final list = ref.watch(trackerKindProvider(TrackerKind.healthSettings)).value ?? const <TrackerRecord>[];
  return HealthSettings(list.isEmpty ? null : list.first);
});

// ─────────────────────────────── Writing ───────────────────────────────

class HealthHubActions {
  HealthHubActions(this.ref);
  final Ref ref;
  TrackerNotifier get _t => ref.read(trackerNotifierProvider.notifier);
  String? get _viewer => ref.read(healthViewerProvider);

  Map<String, Object?> _shared({String? author}) =>
      const Attribution(scope: HealthScope.system, visibility: HealthVisibility.system).copyWith(author: author ?? _viewer).toFields();

  Future<TrackerRecord> _save(String kind, TrackerRecord? editing, {required String title, String? body, DateTime? at, String? parentId, required Map<String, Object?> fields, Map<String, Object?>? who}) async {
    final all = {...(who ?? _shared()), ...fields};
    if (editing != null) {
      final next = editing.copyWith(title: title, body: body, occurredAt: at ?? editing.occurredAt, parentId: parentId ?? editing.parentId, isPrivate: true).withFields(all);
      await _t.save(next);
      return next;
    }
    return _t.create(kind: kind, title: title, body: body, occurredAt: at, parentId: parentId, isPrivate: true, fields: all);
  }

  Future<TrackerRecord> saveMedication({TrackerRecord? editing, required String name, String? notes, required Map<String, Object?> fields}) =>
      _save(TrackerKind.healthMed, editing, title: name.trim(), body: notes, fields: fields);

  /// Records a dose event. Never changes the schedule and never adds doses.
  Future<TrackerRecord> logDose({
    required Medication med,
    required String status,
    DateTime? scheduled,
    DateTime? at,
    String? note,
    String? corrects,
  }) async {
    final r = await _save(
      TrackerKind.healthMedEvent,
      null,
      title: med.name,
      body: note,
      at: at ?? DateTime.now(),
      parentId: med.id,
      fields: {
        'medId': med.id,
        'status': status,
        'scheduled': scheduled?.toUtc().toIso8601String(),
        'corrects': corrects,
      },
    );
    // Supply is bookkeeping only, and only for doses taken.
    final per = med.perDose, s = med.supply;
    if (MedStatus.counts(status) && per != null && s != null) {
      await _t.save(med.record.withFields({'supply': (s - per).clamp(0, double.infinity)}));
    }
    return r;
  }

  Future<void> deleteRecord(TrackerRecord r) => _t.delete(r.id);

  Future<TrackerRecord> saveAppointment({TrackerRecord? editing, required String title, required DateTime start, required Map<String, Object?> fields}) =>
      _save(TrackerKind.healthAppt, editing, title: title.trim(), at: start, fields: fields);

  Future<void> patch(TrackerRecord r, Map<String, Object?> fields) => _t.save(r.withFields(fields));

  Future<TrackerRecord> saveMeasurement({TrackerRecord? editing, required String type, required String label, required double value, double? value2, required String unit, DateTime? at, String? context, String? device, String? note}) =>
      _save(TrackerKind.healthMeasure, editing,
          title: label, body: note, at: at ?? DateTime.now(),
          who: Attribution(author: _viewer, subjects: [?_viewer], scope: _viewer == null ? HealthScope.system : HealthScope.members).toFields(),
          fields: {'type': type, 'value': value, 'value2': value2, 'unit': unit, 'context': context, 'device': device});

  Future<TrackerRecord> saveDoc({TrackerRecord? editing, required String title, required Map<String, Object?> fields, String? text}) =>
      _save(TrackerKind.healthDoc, editing, title: title.trim(), body: text, at: editing?.occurredAt ?? DateTime.now(),
          who: Attribution(author: _viewer, subjects: [?_viewer], scope: _viewer == null ? HealthScope.system : HealthScope.members).toFields(),
          fields: fields);

  Future<TrackerRecord> saveCondition({TrackerRecord? editing, required String name, required Map<String, Object?> fields, String? notes}) =>
      _save(TrackerKind.healthCondition, editing, title: name.trim(), body: notes,
          who: Attribution(author: _viewer, subjects: [?_viewer], scope: _viewer == null ? HealthScope.system : HealthScope.members).toFields(),
          fields: fields);

  Future<void> updateSettings(Map<String, Object?> changes) async {
    final s = ref.read(healthSettingsProvider).record;
    if (s == null) {
      await _t.create(kind: TrackerKind.healthSettings, title: 'Health', isPrivate: true, fields: changes);
    } else {
      await _t.save(s.withFields(changes));
    }
  }

  /// Appends an update to an ongoing concern (history is never rewritten).
  Future<void> addUpdate(TrackerRecord checkin, String status, {String? note, Severity? severity}) =>
      _t.create(
        kind: TrackerKind.healthFollowup,
        title: '',
        body: note,
        parentId: checkin.id,
        occurredAt: DateTime.now(),
        memberId: checkin.memberId,
        isPrivate: true,
        fields: {
          ...Attribution.of(checkin).copyWith(author: _viewer).toFields(),
          'status': status,
          'severity': severity?.name,
        },
      );
}

final healthHubActionsProvider = Provider<HealthHubActions>(HealthHubActions.new);
