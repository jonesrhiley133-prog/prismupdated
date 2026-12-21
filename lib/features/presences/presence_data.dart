import 'package:prism_plurality/shared/ui_kit.dart';

/// Tracker kinds for presences.
abstract final class PresenceKind {
  /// A presence: someone or something sensed that isn't (yet) a known headmate.
  static const presence = 'presence.entry';

  /// One time a presence was noticed, and how they felt.
  static const log = 'presence.log';
}

List<TrackerRecord> _kind(Ref ref, String k) => ref.watch(trackerKindProvider(k)).value ?? const <TrackerRecord>[];

/// How a presence has developed.
abstract final class PresenceStatus {
  static const newOne = 'new';
  static const recurring = 'recurring';
  static const emerging = 'emerging';
  static const identified = 'identified';
  static const faded = 'faded';
  static const values = [newOne, recurring, emerging, identified, faded];
}

/// Feelings a presence can seem to have: (key, English, Spanish, emoji).
const presenceFeelings = <(String, String, String, String)>[
  ('calm', 'Calm', 'Tranquilo', '😌'),
  ('curious', 'Curious', 'Curioso', '🤔'),
  ('playful', 'Playful', 'Juguetón', '😄'),
  ('shy', 'Shy', 'Tímido', '🙈'),
  ('watchful', 'Watchful', 'Atento', '👀'),
  ('protective', 'Protective', 'Protector', '🛡️'),
  ('scared', 'Scared', 'Asustado', '😨'),
  ('sad', 'Sad', 'Triste', '😢'),
  ('angry', 'Angry', 'Enfadado', '😠'),
  ('confused', 'Confused', 'Confundido', '😕'),
  ('tired', 'Tired', 'Cansado', '😴'),
  ('overwhelmed', 'Overwhelmed', 'Abrumado', '😵'),
  ('numb', 'Numb', 'Entumecido', '😶'),
  ('unknown', 'Can’t tell', 'No sé', '❔'),
];

/// How the presence seemed toward the system.
abstract final class PresenceToward {
  static const friendly = 'friendly';
  static const neutral = 'neutral';
  static const wary = 'wary';
  static const hostile = 'hostile';
  static const unknown = 'unknown';
  static const values = [friendly, neutral, wary, hostile, unknown];
}

/// Where the presence was sensed.
const presenceSenses = <(String, String, String)>[
  ('inner', 'Inner world', 'Mundo interior'),
  ('body', 'In the body', 'En el cuerpo'),
  ('voice', 'A voice or thoughts', 'Una voz o pensamientos'),
  ('emotion', 'A feeling that isn’t mine', 'Un sentimiento ajeno'),
  ('image', 'An image', 'Una imagen'),
  ('other', 'Other', 'Otro'),
];

class Presence {
  const Presence(this.record);
  final TrackerRecord record;
  String get id => record.id;
  String get name => record.title.trim().isEmpty ? '?' : record.title.trim();
  String? get note => record.body?.trim().isEmpty ?? true ? null : record.body!.trim();
  String get status => record.str('status') ?? PresenceStatus.newOne;

  /// The headmate they turned out to be, once identified.
  String? get memberId => record.memberId;
  String? get emoji => record.str('emoji');
  DateTime get firstNoticed => (record.occurredAt ?? record.createdAt).toLocal();
}

class PresenceLog {
  const PresenceLog(this.record);
  final TrackerRecord record;
  String get id => record.id;
  String get presenceId => record.parentId ?? '';
  DateTime get at => (record.occurredAt ?? record.createdAt).toLocal();
  List<String> get feelings => record.strings('feelings');

  /// How clearly they were sensed, 1 (faint) to 4 (strong).
  int get clarity => (record.integer('clarity') ?? 2).clamp(1, 4);
  String get toward => record.str('toward') ?? PresenceToward.unknown;
  List<String> get sensed => record.strings('sensed');
  String? get note => record.body?.trim().isEmpty ?? true ? null : record.body!.trim();

  /// Who noticed them.
  String? get noticedBy => record.memberId;
}

final presencesProvider = Provider<List<Presence>>((ref) {
  final logs = ref.watch(presenceLogsProvider);
  final last = <String, DateTime>{};
  for (final l in logs) {
    final p = last[l.presenceId];
    if (p == null || l.at.isAfter(p)) last[l.presenceId] = l.at;
  }
  final all = [for (final r in _kind(ref, PresenceKind.presence)) Presence(r)];
  DateTime seen(Presence p) => last[p.id] ?? p.firstNoticed;
  return all..sort((a, b) => seen(b).compareTo(seen(a)));
});

final presenceLogsProvider = Provider<List<PresenceLog>>(
  (ref) => [for (final r in _kind(ref, PresenceKind.log)) PresenceLog(r)]..sort((a, b) => b.at.compareTo(a.at)),
);

/// Summary of presence logs between [from] and [to].
class PresenceStats {
  const PresenceStats({
    required this.logs,
    required this.presences,
    required this.newPresences,
    required this.feelings,
    required this.toward,
    required this.partOfDay,
    required this.averageClarity,
    required this.perWeek,
  });

  /// Logs in range.
  final int logs;

  /// Different presences noticed in range.
  final int presences;

  /// Presences first noticed in range.
  final int newPresences;

  /// Feeling → how many logs had it, most first.
  final List<MapEntry<String, int>> feelings;
  final Map<String, int> toward;

  /// 'morning' | 'afternoon' | 'evening' | 'night' → count.
  final Map<String, int> partOfDay;
  final double? averageClarity;

  /// Logs per week, oldest first (at most 12 weeks).
  final List<int> perWeek;
}

String presencePartOfDay(int hour) => hour >= 5 && hour < 12
    ? 'morning'
    : hour >= 12 && hour < 17
    ? 'afternoon'
    : hour >= 17 && hour < 22
    ? 'evening'
    : 'night';

PresenceStats presenceStats(List<Presence> presences, List<PresenceLog> logs, DateTime from, DateTime to) {
  final inRange = [for (final l in logs) if (!l.at.isBefore(from) && l.at.isBefore(to)) l];
  final feel = <String, int>{};
  final toward = <String, int>{};
  final parts = <String, int>{};
  var clarity = 0;
  for (final l in inRange) {
    for (final f in l.feelings) {
      feel[f] = (feel[f] ?? 0) + 1;
    }
    toward[l.toward] = (toward[l.toward] ?? 0) + 1;
    final p = presencePartOfDay(l.at.hour);
    parts[p] = (parts[p] ?? 0) + 1;
    clarity += l.clarity;
  }
  final weeks = (to.difference(from).inDays / 7).ceil().clamp(1, 12);
  final perWeek = List<int>.filled(weeks, 0);
  for (final l in inRange) {
    final w = weeks - 1 - to.difference(l.at).inDays ~/ 7;
    if (w >= 0 && w < weeks) perWeek[w]++;
  }
  return PresenceStats(
    logs: inRange.length,
    presences: {for (final l in inRange) l.presenceId}.length,
    newPresences: presences.where((p) => !p.firstNoticed.isBefore(from) && p.firstNoticed.isBefore(to)).length,
    feelings: feel.entries.toList()..sort((a, b) => b.value.compareTo(a.value)),
    toward: toward,
    partOfDay: parts,
    averageClarity: inRange.isEmpty ? null : clarity / inRange.length,
    perWeek: perWeek,
  );
}
