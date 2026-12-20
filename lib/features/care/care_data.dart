import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/fronting_stats/fs_engine.dart';
import 'package:prism_plurality/features/insights/utils/cross_patterns.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Tracker kinds for the care tools.
abstract final class CareKind {
  /// One record: low-capacity mode and heads-up settings.
  static const settings = 'care.settings';

  /// One record per headmate: their quiet signal.
  static const signal = 'care.signal';

  /// A quiet signal that was sent.
  static const signalSent = 'care.signalSent';

  /// A stretch of lost time.
  static const timeLoss = 'care.timeLoss';

  /// A basic needs check-in.
  static const needs = 'care.needs';
}

List<TrackerRecord> _kind(Ref ref, String k) => ref.watch(trackerKindProvider(k)).value ?? const <TrackerRecord>[];

DateTime _day(DateTime t) => DateTime(t.year, t.month, t.day);

// ─────────────────────────────── Settings ───────────────────────────────

/// Signals the heads-up can watch.
abstract final class EwSignal {
  static const sleep = 'sleep';
  static const mood = 'mood';
  static const switches = 'switches';
  static const dissociation = 'dissociation';
  static const symptoms = 'symptoms';
  static const missedMeds = 'missedMeds';
  static const timeLoss = 'timeLoss';
  static const values = [sleep, mood, switches, dissociation, symptoms, missedMeds, timeLoss];
}

class CareSettings {
  const CareSettings(this.record);
  final TrackerRecord? record;

  /// Low-capacity mode switched on by hand.
  bool get lowCapacity => record?.flag('lowCap') ?? false;
  DateTime? get lowCapacitySince => DateTime.tryParse(record?.str('lowCapSince') ?? '')?.toLocal();

  /// Headmates whose fronting turns low-capacity mode on by itself.
  List<String> get lowCapacityMembers => record?.strings('lowCapMembers') ?? const [];

  /// Whether the early-warning heads-up is on.
  bool get headsUp => record?.flag('ewOn') ?? true;

  /// Signals the heads-up watches.
  List<String> get signals {
    final r = record;
    return r == null || r.fields['ewSignals'] == null ? EwSignal.values : r.strings('ewSignals');
  }

  /// How many signals have to move the wrong way at once.
  int get minSignals => (record?.integer('ewMin') ?? 2).clamp(1, EwSignal.values.length);

  /// When the heads-up was last put away ("Not now").
  DateTime? get dismissedAt => DateTime.tryParse(record?.str('ewDismissed') ?? '')?.toLocal();

  /// Basic needs the check-in asks about, in order.
  List<String> get needs {
    final n = record?.strings('needs');
    return n == null || n.isEmpty ? NeedItem.defaults : n;
  }
}

final careSettingsProvider = Provider<CareSettings>((ref) => CareSettings(_kind(ref, CareKind.settings).firstOrNull));

/// Saves care settings, creating the record the first time.
Future<void> saveCareSettings(WidgetRef ref, Map<String, Object?> fields) async {
  final r = ref.read(careSettingsProvider).record;
  final n = ref.read(trackerNotifierProvider.notifier);
  if (r == null) {
    await n.create(kind: CareKind.settings, fields: fields, isPrivate: true);
  } else {
    await n.save(r.withFields(fields));
  }
}

/// Whether low-capacity mode is on, by hand or because of who is fronting.
final lowCapacityProvider = Provider<bool>((ref) {
  final s = ref.watch(careSettingsProvider);
  if (s.lowCapacity) return true;
  if (s.lowCapacityMembers.isEmpty) return false;
  final id = ref.watch(currentFronterProvider).value?.id;
  return id != null && s.lowCapacityMembers.contains(id);
});

/// Whether low-capacity mode is on only because of who is fronting.
final lowCapacityAutoProvider = Provider<bool>(
  (ref) => ref.watch(lowCapacityProvider) && !ref.watch(careSettingsProvider).lowCapacity,
);

// ─────────────────────────────── Quiet signal ───────────────────────────────

class QuietSignal {
  const QuietSignal(this.record);
  final TrackerRecord record;
  String get memberId => record.memberId ?? '';
  String get emoji => record.str('emoji') ?? '🌧️';
  String? get word => record.str('word');
  int? get color => record.integer('color');

  /// What gets sent with it.
  String? get message => record.str('message');

  /// Headmates who get it on their board.
  List<String> get headmates => record.strings('headmates');

  /// Contacts who get a text.
  List<String> get contacts => record.strings('contacts');
}

/// Each headmate's quiet signal, by member id.
final quietSignalsProvider = Provider<Map<String, QuietSignal>>(
  (ref) => {
    for (final r in _kind(ref, CareKind.signal))
      if (r.memberId != null) r.memberId!: QuietSignal(r),
  },
);

class SentSignal {
  const SentSignal(this.record);
  final TrackerRecord record;
  String get id => record.id;
  String? get from => record.memberId;
  String get emoji => record.str('emoji') ?? '🌧️';
  String? get word => record.str('word');
  String? get message => record.str('message');
  DateTime get at => (record.occurredAt ?? record.createdAt).toLocal();
  List<String> get headmates => record.strings('headmates');
  int get contactCount => record.integer('contactCount') ?? 0;

  /// Who has said "I see you", with when.
  Map<String, DateTime> get seenBy => {
    for (final e in ((record.fields['seenBy'] as Map?) ?? const {}).entries)
      if (DateTime.tryParse('${e.value}') case final t?) '${e.key}': t.toLocal(),
  };
}

final sentSignalsProvider = Provider<List<SentSignal>>(
  (ref) => [for (final r in _kind(ref, CareKind.signalSent)) SentSignal(r)]..sort((a, b) => b.at.compareTo(a.at)),
);

/// Signals from the last day that the current fronter hasn't answered.
final openSignalsProvider = Provider<List<SentSignal>>((ref) {
  final me = ref.watch(currentFronterProvider).value?.id;
  final since = DateTime.now().subtract(const Duration(hours: 24));
  return [
    for (final s in ref.watch(sentSignalsProvider))
      if (s.at.isAfter(since) && s.from != me && (me == null || !s.seenBy.containsKey(me)) && (s.headmates.isEmpty || me == null || s.headmates.contains(me))) s,
  ];
});

// ─────────────────────────────── Time loss ───────────────────────────────

/// Things people often find after lost time.
const timeLossFinds = <(String, String, String)>[
  ('purchases', 'Purchases', 'Compras'),
  ('messages', 'Sent messages', 'Mensajes enviados'),
  ('place', 'Somewhere unfamiliar', 'Un lugar desconocido'),
  ('moved', 'Things moved', 'Cosas movidas'),
  ('writing', 'Writing or notes', 'Notas o escritos'),
  ('food', 'Food eaten or made', 'Comida hecha o comida'),
  ('clothes', 'Different clothes', 'Otra ropa'),
  ('injury', 'An injury', 'Una herida'),
  ('plans', 'Plans made', 'Planes hechos'),
  ('nothing', 'Nothing obvious', 'Nada evidente'),
];

/// Rough lengths offered when logging, in minutes (0 = don't know).
const timeLossLengths = [15, 60, 180, 480, 1440, 0];

class TimeLoss {
  const TimeLoss(this.record);
  final TrackerRecord record;
  String get id => record.id;

  /// When they came to.
  DateTime get cameTo => (record.endedAt ?? record.occurredAt ?? record.createdAt).toLocal();

  /// Roughly how long, in minutes; null when unknown.
  int? get minutes {
    final m = record.integer('minutes');
    return m == null || m <= 0 ? null : m;
  }

  /// When it roughly started.
  DateTime get start => minutes == null ? cameTo : cameTo.subtract(Duration(minutes: minutes!));
  String? get place => record.str('place');
  List<String> get found => record.strings('found');
  String? get note => record.body?.trim().isEmpty ?? true ? null : record.body!.trim();

  /// Who noticed it.
  String? get noticedBy => record.memberId;
}

final timeLossProvider = Provider<List<TimeLoss>>(
  (ref) => [for (final r in _kind(ref, CareKind.timeLoss)) TimeLoss(r)]..sort((a, b) => b.cameTo.compareTo(a.cameTo)),
);

/// Headmates recorded as fronting during [t], longest first.
List<String> frontersDuring(TimeLoss t, List<FsSession> sessions, {DateTime? now}) {
  final at = now ?? DateTime.now();
  final mins = <String, int>{};
  for (final s in sessions) {
    final a = s.start.isAfter(t.start) ? s.start : t.start;
    final e = s.end ?? at;
    final b = e.isBefore(t.cameTo) ? e : t.cameTo;
    if (b.isAfter(a)) mins[s.memberId] = (mins[s.memberId] ?? 0) + b.difference(a).inMinutes;
  }
  return (mins.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).map((e) => e.key).toList();
}

/// Morning, afternoon, evening or night, from an hour.
String partOfDay(int hour) => hour >= 5 && hour < 12
    ? 'morning'
    : hour >= 12 && hour < 17
    ? 'afternoon'
    : hour >= 17 && hour < 22
    ? 'evening'
    : 'night';

// ─────────────────────────────── Basic needs ───────────────────────────────

abstract final class NeedItem {
  static const ate = 'ate';
  static const water = 'water';
  static const meds = 'meds';
  static const moved = 'moved';
  static const outside = 'outside';
  static const talked = 'talked';
  static const rested = 'rested';
  static const washed = 'washed';
  static const toilet = 'toilet';
  static const values = [ate, water, meds, moved, outside, talked, rested, washed, toilet];
  static const defaults = [ate, water, meds, rested, washed, moved];
}

class NeedsCheck {
  const NeedsCheck(this.record);
  final TrackerRecord record;
  String get id => record.id;
  DateTime get at => (record.occurredAt ?? record.createdAt).toLocal();
  List<String> get done => record.strings('done');
  List<String> get notYet => record.strings('notYet');
  String? get memberId => record.memberId;
}

final needsChecksProvider = Provider<List<NeedsCheck>>(
  (ref) => [for (final r in _kind(ref, CareKind.needs)) NeedsCheck(r)]..sort((a, b) => b.at.compareTo(a.at)),
);

// ─────────────────────────────── Early warning ───────────────────────────────

/// One signal compared with its usual level.
class EwReading {
  const EwReading({required this.signal, required this.recent, required this.usual, required this.worse});
  final String signal;

  /// Average over the last week (per day, or per week for counts of events).
  final double recent;

  /// Average over the weeks before it.
  final double usual;
  final bool worse;
}

/// Days in the "this week" window, and in the baseline before it.
const ewRecentDays = 7;
const ewBaselineDays = 42;

/// Compares the last week with the six weeks before it. Only signals with
/// enough data on both sides are returned. [missed] and [lost] are times of
/// missed doses and lost time.
List<EwReading> earlyWarning({
  required Map<DateTime, PatternDay> days,
  required DateTime today,
  List<DateTime> missed = const [],
  List<DateTime> lost = const [],
  Set<String>? only,
}) {
  final t = _day(today);
  final recentStart = DateTime(t.year, t.month, t.day - (ewRecentDays - 1));
  final baseStart = DateTime(recentStart.year, recentStart.month, recentStart.day - ewBaselineDays);
  bool inRecent(DateTime d) => !d.isBefore(recentStart) && !d.isAfter(t);
  bool inBase(DateTime d) => !d.isBefore(baseStart) && d.isBefore(recentStart);

  final out = <EwReading>[];
  bool wants(String s) => only == null || only.contains(s);

  void daily(String s, num? Function(PatternDay) pick, bool Function(double recent, double usual) worse) {
    if (!wants(s)) return;
    final r = <double>[], b = <double>[];
    for (final MapEntry(:key, :value) in days.entries) {
      final v = pick(value);
      if (v == null) continue;
      if (inRecent(key)) r.add(v.toDouble());
      if (inBase(key)) b.add(v.toDouble());
    }
    if (r.length < 3 || b.length < 7) return;
    final rm = r.reduce((a, c) => a + c) / r.length;
    final bm = b.reduce((a, c) => a + c) / b.length;
    out.add(EwReading(signal: s, recent: rm, usual: bm, worse: worse(rm, bm)));
  }

  daily(EwSignal.sleep, (d) => d.sleepBefore, (r, u) => u - r >= 1);
  daily(EwSignal.mood, (d) => d.mood, (r, u) => u - r >= 0.5);
  daily(EwSignal.switches, (d) => d.switches, (r, u) => r >= u * 1.5 && r - u >= 1);
  daily(EwSignal.dissociation, (d) => d.dissociation, (r, u) => r >= u * 1.5 && r - u >= 0.3);
  daily(EwSignal.symptoms, (d) => d.symptoms, (r, u) => r >= u * 1.5 && r - u >= 0.3);

  // Events counted per week.
  void weekly(String s, List<DateTime> times) {
    if (!wants(s) || times.isEmpty) return;
    final first = times.reduce((a, b) => a.isBefore(b) ? a : b);
    final r = times.where((x) => inRecent(_day(x))).length.toDouble();
    final baseFrom = first.isAfter(baseStart) ? _day(first) : baseStart;
    final baseWeeks = recentStart.difference(baseFrom).inDays / 7;
    if (baseWeeks < 2) {
      // Too new to compare; still flag a clearly hard week.
      out.add(EwReading(signal: s, recent: r, usual: 0, worse: r >= 3));
      return;
    }
    final u = times.where((x) => inBase(_day(x))).length / baseWeeks;
    out.add(EwReading(signal: s, recent: r, usual: u, worse: r >= 2 && r >= u * 1.5 + 1));
  }

  weekly(EwSignal.missedMeds, missed);
  weekly(EwSignal.timeLoss, lost);
  return out;
}
