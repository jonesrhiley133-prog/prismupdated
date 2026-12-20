import 'package:prism_plurality/shared/ui_kit.dart';

/// Tracker kinds for headmate tools. All records are private.
abstract final class HmKind {
  /// A rule the system agreed on.
  static const agreement = 'hm.agreement';

  /// What one headmate is OK doing while fronting (one per headmate).
  static const permission = 'hm.permission';

  /// A trigger or a glimmer.
  static const cue = 'hm.cue';

  /// Planned time out front.
  static const plan = 'hm.plan';

  /// When each headmate last caught up (one record).
  static const catchUp = 'hm.catchup';
}

List<TrackerRecord> _kind(Ref ref, String k) => ref.watch(trackerKindProvider(k)).value ?? const <TrackerRecord>[];

// ─────────────────────────────── Agreements ───────────────────────────────

abstract final class AgreementStatus {
  static const active = 'active';
  static const trial = 'trial';
  static const paused = 'paused';
  static const retired = 'retired';
  static const values = [active, trial, paused, retired];
}

class Agreement {
  const Agreement(this.record);
  final TrackerRecord record;
  String get id => record.id;
  String get title => record.title;
  String? get details => record.body?.trim().isEmpty ?? true ? null : record.body!.trim();
  String get status => record.str('status') ?? AgreementStatus.active;
  String? get category => record.str('category');

  /// Headmates who agreed.
  List<String> get agreed => record.strings('agreed');

  /// Headmates who have concerns, kept visible rather than overruled.
  List<String> get concerns => record.strings('concerns');
  DateTime? get reviewOn => DateTime.tryParse(record.str('review') ?? '');
  bool get reviewDue => reviewOn != null && !reviewOn!.isAfter(DateTime.now());

  /// Earlier wordings, newest last: {at, title, details, by}.
  List<Map<String, Object?>> get history => [
    for (final h in (record.fields['history'] as List?) ?? const [])
      if (h is Map) h.cast<String, Object?>(),
  ];
}

final agreementsProvider = Provider<List<Agreement>>((ref) {
  final all = [for (final r in _kind(ref, HmKind.agreement)) Agreement(r)];
  int rank(Agreement a) => a.reviewDue ? 0 : AgreementStatus.values.indexOf(a.status) + 1;
  return all..sort((a, b) => rank(a) != rank(b) ? rank(a).compareTo(rank(b)) : a.title.toLowerCase().compareTo(b.title.toLowerCase()));
});

// ─────────────────────────────── Permissions ───────────────────────────────

/// Whether a headmate does something on their own, checks first, or not.
abstract final class Allow {
  static const yes = 'yes';
  static const ask = 'ask';
  static const no = 'no';
  static const values = [yes, ask, no];
}

/// Everyday things a body-sharing system may want rules for.
const permissionActivities = <(String, String, String, String)>[
  // key, English, Spanish, icon name
  ('drive', 'Driving', 'Conducir', 'car'),
  ('spend', 'Spending money', 'Gastar dinero', 'money'),
  ('meds', 'Taking medication', 'Tomar medicación', 'pill'),
  ('work', 'Work or school', 'Trabajo o estudios', 'briefcase'),
  ('plans', 'Making plans with people', 'Hacer planes con gente', 'calendar'),
  ('cook', 'Cooking', 'Cocinar', 'cooking'),
  ('online', 'Posting online', 'Publicar en internet', 'chat'),
  ('appearance', 'Changing our appearance', 'Cambiar nuestro aspecto', 'scissors'),
  ('alcohol', 'Alcohol', 'Alcohol', 'wine'),
  ('intimacy', 'Intimacy', 'Intimidad', 'heart'),
  ('sign', 'Signing or agreeing to things', 'Firmar o aceptar cosas', 'signature'),
  ('outside', 'Going out alone', 'Salir solo/a', 'walk'),
];

IconData permissionIcon(String name) => switch (name) {
  'car' => PhosphorIcons.car(),
  'money' => PhosphorIcons.money(),
  'pill' => PhosphorIcons.pill(),
  'briefcase' => PhosphorIcons.briefcase(),
  'calendar' => PhosphorIcons.calendarBlank(),
  'cooking' => PhosphorIcons.cookingPot(),
  'chat' => PhosphorIcons.chatCircleText(),
  'scissors' => PhosphorIcons.scissors(),
  'wine' => PhosphorIcons.wine(),
  'heart' => PhosphorIcons.heart(),
  'signature' => PhosphorIcons.signature(),
  _ => PhosphorIcons.personSimpleWalk(),
};

class HeadmatePermissions {
  const HeadmatePermissions(this.record);
  final TrackerRecord record;
  String get memberId => record.memberId ?? '';
  Map<String, String> get rules => {
    for (final e in ((record.fields['rules'] as Map?) ?? const {}).entries)
      if (Allow.values.contains(e.value)) '${e.key}': '${e.value}',
  };

  /// Per-activity notes, e.g. "only with Rook co-fronting".
  Map<String, String> get notes => {
    for (final e in ((record.fields['notes'] as Map?) ?? const {}).entries)
      if ('${e.value}'.trim().isNotEmpty) '${e.key}': '${e.value}'.trim(),
  };
  String? rule(String activity) => rules[activity];
}

final headmatePermissionsProvider = Provider<Map<String, HeadmatePermissions>>(
  (ref) => {
    for (final r in _kind(ref, HmKind.permission))
      if (r.memberId != null) r.memberId!: HeadmatePermissions(r),
  },
);

// ─────────────────────────────── Triggers & glimmers ───────────────────────────────

abstract final class CueType {
  static const trigger = 'trigger';
  static const glimmer = 'glimmer';
}

abstract final class CueSense {
  static const sound = 'sound';
  static const sight = 'sight';
  static const smell = 'smell';
  static const touch = 'touch';
  static const place = 'place';
  static const person = 'person';
  static const date = 'date';
  static const words = 'words';
  static const feeling = 'feeling';
  static const other = 'other';
  static const values = [sound, sight, smell, touch, place, person, date, words, feeling, other];
}

class Cue {
  const Cue(this.record);
  final TrackerRecord record;
  String get id => record.id;
  String get title => record.title;
  bool get glimmer => record.str('type') == CueType.glimmer;
  String get sense => record.str('sense') ?? CueSense.other;

  /// 1 (mild) to 3 (strong).
  int get strength => (record.integer('strength') ?? 2).clamp(1, 3);

  /// Headmates who react to it (or are drawn out by it).
  List<String> get members => record.strings('members');

  /// What helps (triggers) or how to bring it in more (glimmers).
  String? get helps => record.str('helps');
  String? get note => record.body?.trim().isEmpty ?? true ? null : record.body!.trim();
  List<DateTime> get seen => [
    for (final s in record.strings('seen')) ?DateTime.tryParse(s)?.toLocal(),
  ]..sort((a, b) => b.compareTo(a));
}

final cuesProvider = Provider<List<Cue>>((ref) {
  final all = [for (final r in _kind(ref, HmKind.cue)) Cue(r)];
  return all..sort((a, b) {
    final s = b.seen.length.compareTo(a.seen.length);
    return s != 0 ? s : a.title.toLowerCase().compareTo(b.title.toLowerCase());
  });
});

// ─────────────────────────────── Front plans ───────────────────────────────

class FrontPlan {
  const FrontPlan(this.record);
  final TrackerRecord record;
  String get id => record.id;
  String get title => record.title;
  String? get memberId => record.memberId;

  /// Backup headmates if the planned one can't.
  List<String> get backups => record.strings('backups');
  DateTime get start => (record.occurredAt ?? record.createdAt).toLocal();
  DateTime get end => (record.endedAt ?? start.add(const Duration(hours: 1))).toLocal();
  String? get note => record.body?.trim().isEmpty ?? true ? null : record.body!.trim();
  bool get past => end.isBefore(DateTime.now());
}

final frontPlansProvider = Provider<List<FrontPlan>>(
  (ref) => [for (final r in _kind(ref, HmKind.plan)) FrontPlan(r)]..sort((a, b) => a.start.compareTo(b.start)),
);

/// How much of [p] its headmate actually fronted for, from 0 to 1.
double planCoverage(FrontPlan p, List<({String memberId, DateTime start, DateTime? end})> sessions) {
  final total = p.end.difference(p.start).inMinutes;
  if (total <= 0 || p.memberId == null) return 0;
  final now = DateTime.now();
  var covered = 0;
  for (final s in sessions) {
    if (s.memberId != p.memberId) continue;
    final a = s.start.isAfter(p.start) ? s.start : p.start;
    final e = s.end ?? now;
    final b = e.isBefore(p.end) ? e : p.end;
    if (b.isAfter(a)) covered += b.difference(a).inMinutes;
  }
  return (covered / total).clamp(0, 1).toDouble();
}

// ─────────────────────────────── Catch-up ───────────────────────────────

/// When each headmate last marked the catch-up as read.
final catchUpSeenProvider = Provider<({TrackerRecord? record, Map<String, DateTime> seen})>((ref) {
  final r = _kind(ref, HmKind.catchUp).firstOrNull;
  final m = (r?.fields['seen'] as Map?) ?? const {};
  return (
    record: r,
    seen: {
      for (final e in m.entries)
        if (DateTime.tryParse('${e.value}') != null) '${e.key}': DateTime.parse('${e.value}').toLocal(),
    },
  );
});
