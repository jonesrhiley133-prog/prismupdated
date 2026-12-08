import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:prism_plurality/domain/models/mood_entry.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/domain/preferences/emotion_preferences.dart';
import 'package:prism_plurality/features/mood/data/emotion_library.dart';
import 'package:prism_plurality/features/mood/providers/emotion_providers.dart';
import 'package:prism_plurality/features/mood/providers/mood_providers.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';

/// Tracker kinds for the Mood & Emotional Wellbeing Center. Check-ins stay
/// [MoodEntry] rows; everything the richer check-in adds lives in a
/// sidecar record linked by entry id, so older app versions keep working.
abstract final class MoodKind {
  static const meta = 'mood.meta';
  static const custom = 'mood.custom';
  static const influence = 'mood.influence';
  static const question = 'mood.question';
  static const settings = 'mood.settings';
  static const comfort = 'mood.comfort';
  static const reflection = 'mood.reflection';
}

// ── Mood groups ──────────────────────────────────────────────────────────────

/// The twelve groups the picker shows. Each lists emotion keys from the
/// shared library; any other library emotion falls into a group through
/// its library category. [valence] (1–5) only feeds the older 1–5 mood
/// score, it never labels an emotion as good or bad in the UI.
@immutable
class MoodGroup {
  const MoodGroup(this.key, this.emoji, this.en, this.es, this.color, this.valence, this.keys);
  final String key;
  final String emoji;
  final String en;
  final String es;
  final Color color;
  final int valence;
  final List<String> keys;
  String label(bool spanish) => spanish ? es : en;
}

const moodGroups = <MoodGroup>[
  MoodGroup('positive', '😊', 'Positive', 'Positivo', Color(0xFFF2B33D), 5, [
    'happy', 'joyful', 'excited', 'cheerful', 'hopeful', 'proud', //
    'grateful', 'playful', 'amused', 'delighted',
  ]),
  MoodGroup('peaceful', '🌿', 'Peaceful', 'En paz', Color(0xFF6CC28F), 4, [
    'calm', 'relaxed', 'comfortable', 'safe', 'content', 'relieved', //
    'grounded', 'peaceful', 'cozy',
  ]),
  MoodGroup('neutral', '😐', 'Neutral', 'Neutral', Color(0xFF9AA3B5), 3, [
    'okay', 'indifferent', 'ordinary', 'undecided', 'distracted', //
    'unbothered', 'neutral',
  ]),
  MoodGroup('sad', '😔', 'Sad', 'Triste', Color(0xFF6B8FD6), 2, [
    'sad', 'lonely', 'disappointed', 'discouraged', 'homesick', //
    'nostalgic', 'hurt', 'gloomy', 'sorrowful',
  ]),
  MoodGroup('angry', '😠', 'Angry', 'Enfado', Color(0xFFE0675A), 2, [
    'angry', 'irritated', 'frustrated', 'annoyed', 'resentful', 'bitter', //
    'impatient', 'aggravated',
  ]),
  MoodGroup('anxious', '😰', 'Anxious', 'Ansiedad', Color(0xFFB98BE0), 2, [
    'worried', 'nervous', 'uneasy', 'restless', 'apprehensive', //
    'overwhelmed', 'tense', 'insecure',
  ]),
  MoodGroup('low', '💤', 'Low energy', 'Poca energía', Color(0xFF7D8CA8), 3, [
    'tired', 'sleepy', 'drained', 'exhausted', 'sluggish', 'unmotivated', //
    'mentally_fatigued',
  ]),
  MoodGroup('high', '⚡', 'High energy', 'Mucha energía', Color(0xFFF08A3C), 4, [
    'energetic', 'enthusiastic', 'restless', 'motivated', 'hyperactive', //
    'inspired', 'alert',
  ]),
  MoodGroup('affection', '💜', 'Affectionate', 'Cariño', Color(0xFFE27FA8), 5, [
    'loved', 'appreciated', 'connected', 'affectionate', 'sentimental', //
    'accepted', 'supported',
  ]),
  MoodGroup('disconnected', '🌫️', 'Disconnected', 'Desconexión', Color(0xFF8E9AAF), 3, [
    'distant', 'numb', 'detached', 'foggy', 'confused', 'disconnected', //
    'disoriented',
  ]),
  MoodGroup('vulnerable', '🫧', 'Vulnerable', 'Vulnerable', Color(0xFF7FC4D9), 2, [
    'embarrassed', 'ashamed', 'sensitive', 'guilty', 'uncertain', //
    'misunderstood', 'exposed',
  ]),
  MoodGroup('mixed', '🌈', 'Mixed', 'Mezcla', Color(0xFFA78BFA), 3, [
    'bittersweet', 'conflicted', 'cautiously_optimistic', //
    'emotionally_mixed', 'unsure', 'indescribable',
  ]),
];

/// Library category → group, for emotions not listed in a group.
const _categoryGroup = <String, String>{
  'joy': 'positive',
  'love': 'affection',
  'calm': 'peaceful',
  'interest': 'high',
  'surprise': 'mixed',
  'neutral': 'neutral',
  'sadness': 'sad',
  'fear': 'anxious',
  'anger': 'angry',
  'shame': 'vulnerable',
  'stress': 'anxious',
  'disconnected': 'disconnected',
  'energy': 'low',
  'plural': 'mixed',
  'complex': 'mixed',
};

final Map<String, MoodGroup> _groupByKey = {for (final g in moodGroups) g.key: g};
final Map<String, MoodGroup> _groupByEmotion = {
  for (final g in moodGroups.reversed)
    for (final k in g.keys) k: g,
};

MoodGroup? moodGroupByKey(String? key) => _groupByKey[key];

/// The group an emotion belongs to. Custom moods carry their own group via
/// [customGroups]; anything unknown lands in Mixed.
MoodGroup moodGroupOf(String raw, {Map<String, String> customGroups = const {}}) {
  final key = parseEmotionEntry(raw).$1;
  final direct = _groupByEmotion[key];
  if (direct != null) return direct;
  final custom = customGroups[key];
  if (custom != null && _groupByKey[custom] != null) return _groupByKey[custom]!;
  final cat = emotionCategoryOf(key)?.key;
  return _groupByKey[_categoryGroup[cat] ?? 'mixed']!;
}

/// The older 1–5 mood score, derived from what was picked when no overall
/// mood was chosen. Weighted by per-emotion intensity where given.
int valenceFor(List<String> emotions, {Map<String, String> customGroups = const {}}) {
  if (emotions.isEmpty) return 3;
  var sum = 0.0, weight = 0.0;
  for (final raw in emotions) {
    final w = (parseEmotionEntry(raw).$2 ?? 5).toDouble();
    sum += moodGroupOf(raw, customGroups: customGroups).valence * w;
    weight += w;
  }
  return (sum / weight).round().clamp(1, 5);
}

// ── Overall mood (7 steps) ───────────────────────────────────────────────────

/// The face row: an optional overall mood from Very Bad to Amazing.
@immutable
class MoodLevelDef {
  const MoodLevelDef(this.value, this.en, this.es, this.emoji, this.color);
  final int value;
  final String en;
  final String es;
  final String emoji;
  final Color color;
  String label(bool spanish) => spanish ? es : en;
}

const moodLevels = <MoodLevelDef>[
  MoodLevelDef(1, 'Very Bad', 'Muy mal', '😣', Color(0xFFE5535F)),
  MoodLevelDef(2, 'Bad', 'Mal', '😞', Color(0xFFF08A4B)),
  MoodLevelDef(3, 'Low', 'Bajo', '😕', Color(0xFFF2B33D)),
  MoodLevelDef(4, 'Okay', 'Normal', '😐', Color(0xFFF5D547)),
  MoodLevelDef(5, 'Good', 'Bien', '🙂', Color(0xFF7BCB5F)),
  MoodLevelDef(6, 'Great', 'Genial', '😄', Color(0xFF2EC4B6)),
  MoodLevelDef(7, 'Amazing', 'Increíble', '✨', Color(0xFFA78BFA)),
];

MoodLevelDef moodLevel(int v) => moodLevels[(v.clamp(1, 7)) - 1];

/// The older 1–5 score stored on the entry for a 7-step level.
int legacyMoodFor(int level) => const [1, 2, 2, 3, 4, 5, 5][level.clamp(1, 7) - 1];

/// A 7-step level for entries saved before levels existed.
int levelForLegacy(int mood) => const [1, 2, 4, 5, 6][mood.clamp(1, 5) - 1];

/// The 7-step level of an entry.
int entryLevel(MoodEntry e, MoodMeta? m) => m?.level ?? levelForLegacy(e.mood);

// ── Check-in scales ──────────────────────────────────────────────────────────

/// Optional 1–10 sliders. Each has plain-language ends.
enum MoodScale {
  intensity('Emotional intensity', 'Intensidad', 'Subtle', 'Intense'),
  energy('Energy', 'Energía', 'Empty', 'Buzzing'),
  stress('Stress', 'Estrés', 'At ease', 'Very stressed'),
  clarity('Mental clarity', 'Claridad mental', 'Foggy', 'Clear'),
  focus('Concentration', 'Concentración', 'Scattered', 'Focused'),
  social('Social energy', 'Energía social', 'Want space', 'Want company'),
  sensory('Sensory comfort', 'Comodidad sensorial', 'Overstimulated', 'Comfortable'),
  physical('Physical comfort', 'Comodidad física', 'Uncomfortable', 'Comfortable'),
  motivation('Motivation', 'Motivación', 'None', 'Driven'),
  stability('Emotional stability', 'Estabilidad', 'Shifting', 'Steady');

  const MoodScale(this.en, this.es, this.lowEn, this.highEn);
  final String en;
  final String es;
  final String lowEn;
  final String highEn;
}

/// Words for a 1–10 value, for the non-numeric scale style.
String scaleWord(int v) => switch (v) {
  <= 2 => 'Very low',
  <= 4 => 'Low',
  <= 6 => 'Medium',
  <= 8 => 'High',
  _ => 'Very high',
};

enum MoodDuration {
  moment('Just now', 'Ahora mismo'),
  hours('A few hours', 'Unas horas'),
  today('All day', 'Todo el día'),
  days('A few days', 'Unos días'),
  weeks('Weeks', 'Semanas'),
  longer('Longer', 'Más tiempo');

  const MoodDuration(this.en, this.es);
  final String en;
  final String es;
}

enum MoodTrend {
  improving('Getting better', 'Mejorando', Icons.trending_up),
  steady('Staying the same', 'Igual', Icons.trending_flat),
  worsening('Getting harder', 'Empeorando', Icons.trending_down),
  changing('Up and down', 'Cambiante', Icons.swap_vert);

  const MoodTrend(this.en, this.es, this.icon);
  final String en;
  final String es;
  final IconData icon;
}

/// What someone might need right now.
const moodNeeds = <(String, String, String, String)>[
  ('rest', '🛌', 'Rest', 'Descanso'),
  ('company', '🫂', 'Company', 'Compañía'),
  ('space', '🚪', 'Space', 'Espacio'),
  ('comfort', '🧸', 'Comfort', 'Consuelo'),
  ('food', '🍲', 'Food', 'Comida'),
  ('water', '💧', 'Water', 'Agua'),
  ('movement', '🚶', 'Movement', 'Moverme'),
  ('quiet', '🤫', 'Quiet', 'Silencio'),
  ('reassurance', '💬', 'Reassurance', 'Ánimo'),
  ('distraction', '🎮', 'Distraction', 'Distraerme'),
  ('routine', '🗓️', 'Routine', 'Rutina'),
  ('grounding', '🌱', 'Grounding', 'Anclarme'),
  ('help', '🙋', 'Help', 'Ayuda'),
  ('unsure', '🤷', 'Not sure', 'No sé'),
];

// ── Influences ───────────────────────────────────────────────────────────────

/// Built-in influence categories and items. Picking one only records that
/// it was going on; nothing claims it caused the mood.
const influenceCategories = <(String, String, String, List<(String, String, String)>)>[
  (
    'daily',
    'Daily life',
    'Día a día',
    [
      ('school', 'School', 'Escuela'),
      ('work', 'Work', 'Trabajo'),
      ('homework', 'Homework', 'Deberes'),
      ('chores', 'Responsibilities', 'Responsabilidades'),
    ],
  ),
  (
    'social',
    'Social',
    'Social',
    [
      ('friends', 'Friends', 'Amistades'),
      ('family', 'Family', 'Familia'),
      ('relationships', 'Relationships', 'Relaciones'),
      ('alone', 'Alone time', 'Tiempo a solas'),
    ],
  ),
  (
    'environment',
    'Environment',
    'Entorno',
    [
      ('weather', 'Weather', 'Tiempo'),
      ('noise', 'Noise', 'Ruido'),
      ('crowds', 'Crowds', 'Multitudes'),
      ('lighting', 'Lighting', 'Luz'),
    ],
  ),
  (
    'wellbeing',
    'Wellbeing',
    'Bienestar',
    [
      ('sleep', 'Sleep', 'Sueño'),
      ('health', 'Health', 'Salud'),
      ('rest', 'Rest', 'Descanso'),
      ('sensory', 'Sensory comfort', 'Comodidad sensorial'),
    ],
  ),
  (
    'activities',
    'Activities',
    'Actividades',
    [
      ('music', 'Music', 'Música'),
      ('gaming', 'Gaming', 'Videojuegos'),
      ('hobbies', 'Hobbies', 'Aficiones'),
      ('creativity', 'Creativity', 'Creatividad'),
    ],
  ),
  (
    'system',
    'System',
    'Sistema',
    [
      ('fronting', 'Fronting', 'Frente'),
      ('communication', 'Communication', 'Comunicación'),
      ('switching', 'Switching', 'Cambios'),
      ('headspace', 'Headspace', 'Headspace'),
    ],
  ),
];

/// The explicit "I don't know" influence.
const unknownInfluence = 'unknown';

@immutable
class MoodInfluence {
  const MoodInfluence(this.id, this.label, this.category, {this.record});
  final String id;
  final String label;
  final String category;
  final TrackerRecord? record;
  bool get custom => record != null;
}

List<MoodInfluence> builtInInfluences({bool es = false}) => [
  for (final (cat, _, _, items) in influenceCategories)
    for (final (id, en, sp) in items) MoodInfluence(id, es ? sp : en, cat),
];

/// Built-in and custom influences. Custom ones use `c:<record id>` ids and
/// may sit in a custom category (any string).
final moodInfluencesProvider = Provider.family<List<MoodInfluence>, bool>((ref, es) {
  final custom = ref.watch(trackerKindProvider(MoodKind.influence)).value ?? const [];
  return [
    ...builtInInfluences(es: es),
    for (final r in custom) MoodInfluence('c:${r.id}', r.title, r.str('cat') ?? 'custom', record: r),
  ];
});

String influenceLabel(String id, List<MoodInfluence> all, {bool es = false}) {
  if (id == unknownInfluence) return es ? 'No lo sé' : 'I don’t know';
  return all.where((i) => i.id == id).firstOrNull?.label ?? id;
}

// ── Custom moods ─────────────────────────────────────────────────────────────

/// A mood someone made. Its key stays `custom:<label>` so every older view
/// that understands custom emotions shows it correctly.
@immutable
class CustomMood {
  const CustomMood({
    required this.key,
    required this.label,
    this.emoji,
    this.color,
    this.description,
    this.group,
    this.memberId,
    this.record,
  });
  final String key;
  final String label;
  final String? emoji;
  final int? color;
  final String? description;
  final String? group;

  /// Whose library it is; null means shared by the whole system.
  final String? memberId;
  final TrackerRecord? record;

  static CustomMood fromRecord(TrackerRecord r) => CustomMood(
    key: '${CustomEmotion.prefix}${r.title.trim()}',
    label: r.title.trim(),
    emoji: r.str('emoji'),
    color: r.integer('color'),
    description: r.body,
    group: r.str('group'),
    memberId: r.memberId,
    record: r,
  );
}

/// Custom moods from the Mood Library plus the older custom emotions saved
/// in preferences (shown read-only until edited).
final customMoodsProvider = Provider<List<CustomMood>>((ref) {
  final recs = ref.watch(trackerKindProvider(MoodKind.custom)).value ?? const [];
  final out = <String, CustomMood>{};
  for (final c in ref.watch(customEmotionsProvider).value ?? const []) {
    out[c.key] = CustomMood(key: c.key, label: c.label, group: _categoryGroup[c.categoryKey]);
  }
  for (final r in recs) {
    final m = CustomMood.fromRecord(r);
    if (m.label.isNotEmpty) out[m.key] = m;
  }
  return out.values.toList()..sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));
});

final customMoodGroupsProvider = Provider<Map<String, String>>(
  (ref) => {
    for (final m in ref.watch(customMoodsProvider))
      if (m.group != null) m.key: m.group!,
  },
);

/// Emoji for individual moods, so a group's moods don't all look alike.
const moodEmojiByKey = <String, String>{
  'happy': '😊',
  'joyful': '😄',
  'excited': '🤩',
  'cheerful': '😁',
  'hopeful': '🌤️',
  'proud': '🥹',
  'grateful': '🙏',
  'playful': '😜',
  'amused': '😆',
  'delighted': '😃',
  'calm': '🌿',
  'relaxed': '😌',
  'comfortable': '🛋️',
  'safe': '🏡',
  'content': '🙂',
  'relieved': '😮‍💨',
  'grounded': '🌱',
  'peaceful': '🕊️',
  'cozy': '☕',
  'okay': '👌',
  'indifferent': '😶',
  'ordinary': '😐',
  'undecided': '🤔',
  'distracted': '🫥',
  'unbothered': '🤷',
  'neutral': '😐',
  'sad': '😔',
  'lonely': '🥀',
  'disappointed': '😞',
  'discouraged': '😓',
  'homesick': '🏠',
  'nostalgic': '📼',
  'hurt': '💔',
  'gloomy': '🌧️',
  'sorrowful': '😢',
  'angry': '😠',
  'irritated': '😒',
  'frustrated': '😤',
  'annoyed': '🙄',
  'resentful': '😾',
  'bitter': '🍋',
  'impatient': '⏳',
  'aggravated': '💢',
  'worried': '😟',
  'nervous': '😬',
  'uneasy': '😕',
  'restless': '🌀',
  'apprehensive': '😰',
  'overwhelmed': '🫨',
  'tense': '😣',
  'insecure': '🫣',
  'anxious': '😰',
  'tired': '🥱',
  'sleepy': '😴',
  'drained': '🪫',
  'exhausted': '😩',
  'sluggish': '🐌',
  'unmotivated': '🛌',
  'mentally_fatigued': '🧠',
  'energetic': '⚡',
  'enthusiastic': '🙌',
  'motivated': '🚀',
  'hyperactive': '🐇',
  'inspired': '💡',
  'alert': '👀',
  'loved': '🥰',
  'appreciated': '💐',
  'connected': '🤝',
  'affectionate': '💜',
  'sentimental': '💌',
  'accepted': '🫂',
  'supported': '🤲',
  'distant': '🌫️',
  'numb': '🧊',
  'detached': '🎈',
  'foggy': '🌁',
  'confused': '😵‍💫',
  'disconnected': '🔌',
  'disoriented': '🧭',
  'embarrassed': '😳',
  'ashamed': '🙈',
  'sensitive': '🫧',
  'guilty': '😖',
  'uncertain': '❔',
  'misunderstood': '🗯️',
  'exposed': '🫥',
  'bittersweet': '🍫',
  'conflicted': '⚖️',
  'cautiously_optimistic': '🤞',
  'emotionally_mixed': '🌈',
  'unsure': '🤷',
  'indescribable': '✨',
  'scared': '😨',
  'lost': '🗺️',
  'jealous': '😒',
  'bored': '🥱',
  'curious': '🧐',
  'surprised': '😮',
  'stressed': '😫',
};

/// Emoji for any emotion key: a custom mood's own, else the mood's own,
/// else its group's.
String moodEmoji(String raw, {List<CustomMood> custom = const []}) {
  final key = parseEmotionEntry(raw).$1;
  for (final c in custom) {
    if (c.key == key && c.emoji != null) return c.emoji!;
  }
  final own = moodEmojiByKey[key];
  if (own != null) return own;
  return moodGroupOf(
    key,
    customGroups: {
      for (final c in custom)
        if (c.group != null) c.key: c.group!,
    },
  ).emoji;
}

// ── Entry details (sidecar) ──────────────────────────────────────────────────

/// Who an entry is about.
enum MoodAttribution { individual, collective, unattributed }

@immutable
class MoodMeta {
  const MoodMeta(this.record, this.f);
  factory MoodMeta.of(TrackerRecord r) => MoodMeta(r, r.fields);
  final TrackerRecord record;
  final Map<String, dynamic> f;

  String get entryId => '${f['entry'] ?? ''}';

  Map<MoodScale, int> get scales {
    final raw = f['scales'];
    if (raw is! Map) return const {};
    return {
      for (final s in MoodScale.values)
        if (raw[s.name] is num) s: (raw[s.name] as num).toInt().clamp(1, 10),
    };
  }

  MoodDuration? get duration => MoodDuration.values.where((d) => d.name == f['duration']).firstOrNull;
  MoodTrend? get trend => MoodTrend.values.where((d) => d.name == f['trend']).firstOrNull;
  List<String> _l(String k) => [
    if (f[k] is List)
      for (final x in f[k] as List)
        if (x != null) '$x',
  ];
  List<String> get needs => _l('needs');
  List<String> get influences => _l('influences');

  /// Every headmate the entry is about (the entry's own member first).
  List<String> get members => _l('members');
  MoodAttribution get attribution =>
      MoodAttribution.values.where((a) => a.name == f['attr']).firstOrNull ?? MoodAttribution.individual;
  bool get isPrivate => record.isPrivate;

  /// Answers to custom questions: question record id → text or number.
  Map<String, Object?> get answers {
    final a = f['answers'];
    return a is Map ? a.map((k, v) => MapEntry('$k', v)) : const {};
  }

  /// Emotions marked primary (the rest are secondary).
  List<String> get primary => _l('primary');

  /// The face-row level (1–7), if one was picked.
  int? get level => f['level'] is num ? (f['level'] as num).toInt().clamp(1, 7) : null;
}

/// Sidecar details by entry id.
final moodMetaProvider = Provider<Map<String, MoodMeta>>((ref) {
  final rows = ref.watch(trackerKindProvider(MoodKind.meta)).value ?? const [];
  return {
    for (final r in rows)
      if (r.str('entry') case final id?) id: MoodMeta.of(r),
  };
});

/// Everything a check-in screen collects. Each part is optional.
@immutable
class MoodDraft {
  const MoodDraft({
    this.emotions = const [],
    this.primary = const [],
    this.overall,
    this.level,
    this.scales = const {},
    this.duration,
    this.trend,
    this.needs = const [],
    this.influences = const [],
    this.members = const [],
    this.attribution = MoodAttribution.individual,
    this.isPrivate = false,
    this.note,
    this.answers = const {},
    this.bodySensations = const [],
    this.at,
  });

  /// Stored emotion entries (`key` or `key@intensity`).
  final List<String> emotions;
  final List<String> primary;

  /// An overall 1–5 mood, if someone chose one.
  final int? overall;

  /// The face-row level (1–7), if picked.
  final int? level;
  final Map<MoodScale, int> scales;
  final MoodDuration? duration;
  final MoodTrend? trend;
  final List<String> needs;
  final List<String> influences;
  final List<String> members;
  final MoodAttribution attribution;
  final bool isPrivate;
  final String? note;
  final Map<String, Object?> answers;
  final List<String> bodySensations;
  final DateTime? at;

  bool get hasDetails =>
      level != null ||
      primary.isNotEmpty ||
      scales.keys.any((s) => s != MoodScale.intensity) ||
      duration != null ||
      trend != null ||
      needs.isNotEmpty ||
      influences.isNotEmpty ||
      members.length > 1 ||
      attribution != MoodAttribution.individual ||
      isPrivate ||
      answers.isNotEmpty;

  /// A copy with some parts changed.
  MoodDraft copyWith({
    List<String>? emotions,
    List<String>? primary,
    int? level,
    bool clearLevel = false,
    Map<MoodScale, int>? scales,
    MoodDuration? duration,
    bool clearDuration = false,
    MoodTrend? trend,
    bool clearTrend = false,
    List<String>? needs,
    List<String>? influences,
    List<String>? members,
    MoodAttribution? attribution,
    bool? isPrivate,
    String? note,
    Map<String, Object?>? answers,
    DateTime? at,
  }) => MoodDraft(
    emotions: emotions ?? this.emotions,
    primary: primary ?? this.primary,
    overall: overall,
    level: clearLevel ? null : (level ?? this.level),
    scales: scales ?? this.scales,
    duration: clearDuration ? null : (duration ?? this.duration),
    trend: clearTrend ? null : (trend ?? this.trend),
    needs: needs ?? this.needs,
    influences: influences ?? this.influences,
    members: members ?? this.members,
    attribution: attribution ?? this.attribution,
    isPrivate: isPrivate ?? this.isPrivate,
    note: note ?? this.note,
    answers: answers ?? this.answers,
    bodySensations: bodySensations,
    at: at ?? this.at,
  );

  bool get isEmpty =>
      emotions.isEmpty && overall == null && scales.isEmpty && (note?.trim().isEmpty ?? true) && !hasDetails;

  /// The [MoodEntry.memberId]: the first headmate for individual entries.
  String? get entryMember => attribution == MoodAttribution.individual ? members.firstOrNull : null;

  Map<String, Object?> metaFields(String entryId) => {
    'entry': entryId,
    'level': ?level,
    if (scales.isNotEmpty) 'scales': {for (final e in scales.entries) e.key.name: e.value},
    'duration': ?duration?.name,
    'trend': ?trend?.name,
    if (needs.isNotEmpty) 'needs': needs,
    if (influences.isNotEmpty) 'influences': influences,
    if (members.isNotEmpty) 'members': members,
    if (attribution != MoodAttribution.individual) 'attr': attribution.name,
    if (answers.isNotEmpty) 'answers': answers,
    if (primary.isNotEmpty) 'primary': primary,
  };

  static MoodDraft fromEntry(MoodEntry e, MoodMeta? m) => MoodDraft(
    emotions: e.emotions,
    primary: m?.primary ?? const [],
    overall: e.mood,
    level: m?.level,
    scales: {
      ...?m?.scales,
      if (m?.scales[MoodScale.intensity] == null) MoodScale.intensity: e.intensity,
      if (m?.scales[MoodScale.energy] == null && e.energy != null) MoodScale.energy: e.energy! * 2,
      if (m?.scales[MoodScale.stress] == null && e.stress != null) MoodScale.stress: e.stress! * 2,
    },
    duration: m?.duration,
    trend: m?.trend,
    needs: m?.needs ?? const [],
    influences: m?.influences ?? const [],
    members: m?.members.isNotEmpty == true ? m!.members : [?e.memberId],
    attribution:
        m?.attribution ?? (e.memberId == null ? MoodAttribution.unattributed : MoodAttribution.individual),
    isPrivate: m?.isPrivate ?? false,
    note: e.note,
    answers: m?.answers ?? const {},
    bodySensations: e.bodySensations,
    at: e.recordedAt,
  );
}

int? _half(int? v) => v == null ? null : ((v + 1) ~/ 2).clamp(1, 5);

class MoodCenterActions {
  MoodCenterActions(this.ref);
  final Ref ref;
  TrackerNotifier get _t => ref.read(trackerNotifierProvider.notifier);

  /// Saves a check-in: the [MoodEntry] plus its details. With [existing]
  /// the entry is updated in place. Returns the entry id, or null on error.
  Future<String?> save(MoodDraft d, {MoodEntry? existing}) async {
    final groups = ref.read(customMoodGroupsProvider);
    final mood = d.level != null
        ? legacyMoodFor(d.level!)
        : d.overall ?? valenceFor(d.emotions, customGroups: groups);
    final intensity = d.scales[MoodScale.intensity] ?? 5;
    final n = ref.read(moodNotifierProvider.notifier);
    String? id;
    if (existing == null) {
      final e = await n.create(
        mood: mood,
        intensity: intensity,
        memberId: d.entryMember,
        emotions: d.emotions,
        energy: _half(d.scales[MoodScale.energy]),
        stress: _half(d.scales[MoodScale.stress]),
        bodySensations: d.bodySensations,
        note: (d.note?.trim().isEmpty ?? true) ? null : d.note!.trim(),
        recordedAt: d.at,
      );
      id = e?.id;
    } else {
      await n.save(
        existing.copyWith(
          mood: mood,
          intensity: intensity,
          memberId: d.entryMember,
          emotions: d.emotions,
          energy: _half(d.scales[MoodScale.energy]),
          stress: _half(d.scales[MoodScale.stress]),
          bodySensations: d.bodySensations,
          note: (d.note?.trim().isEmpty ?? true) ? null : d.note!.trim(),
          recordedAt: d.at ?? existing.recordedAt,
        ),
      );
      id = ref.read(moodNotifierProvider).hasError ? null : existing.id;
    }
    if (id == null) return null;
    final meta = ref.read(moodMetaProvider)[id];
    final fields = d.metaFields(id);
    if (meta == null) {
      if (d.hasDetails || d.scales.isNotEmpty) {
        await _t.create(kind: MoodKind.meta, fields: fields, isPrivate: d.isPrivate, memberId: d.entryMember);
      }
    } else {
      await _t.save(
        meta.record.replacingFields(fields).copyWith(isPrivate: d.isPrivate, memberId: d.entryMember),
      );
    }
    return id;
  }

  Future<void> delete(MoodEntry e) async {
    await ref.read(moodNotifierProvider.notifier).delete(e.id);
    final meta = ref.read(moodMetaProvider)[e.id];
    if (meta != null) await _t.delete(meta.record.id, children: false);
  }

  // Custom moods.
  Future<TrackerRecord> saveCustomMood({
    TrackerRecord? existing,
    required String label,
    String? emoji,
    int? color,
    String? description,
    String? group,
    String? memberId,
  }) {
    final fields = {'emoji': emoji, 'color': color, 'group': group};
    if (existing != null) {
      final next = existing
          .copyWith(title: label.trim(), body: description, memberId: memberId)
          .withFields(fields);
      return _t.save(next).then((_) => next);
    }
    return _t.create(
      kind: MoodKind.custom,
      title: label.trim(),
      body: description,
      memberId: memberId,
      fields: fields,
    );
  }

  Future<void> deleteRecord(TrackerRecord r) => _t.delete(r.id, children: false);

  Future<TrackerRecord> addInfluence(String label, String category) =>
      _t.create(kind: MoodKind.influence, title: label.trim(), fields: {'cat': category});

  Future<TrackerRecord> addQuestion(String text, {String type = 'text'}) =>
      _t.create(kind: MoodKind.question, title: text.trim(), fields: {'type': type});

  Future<void> saveSettings(Map<String, Object?> changes) async {
    final rows = ref.read(trackerKindProvider(MoodKind.settings)).value ?? const [];
    if (rows.isEmpty) {
      await _t.create(kind: MoodKind.settings, fields: changes);
    } else {
      await _t.save(rows.first.withFields(changes));
    }
  }

  Future<TrackerRecord> addComfort({
    required String kind,
    required String title,
    String? body,
    String? memberId,
  }) => _t.create(
    kind: MoodKind.comfort,
    title: title.trim(),
    body: body,
    memberId: memberId,
    fields: {'type': kind},
  );

  Future<TrackerRecord> addReflection({
    required String prompt,
    required String body,
    String? entryId,
    String? memberId,
    bool isPrivate = false,
  }) => _t.create(
    kind: MoodKind.reflection,
    title: prompt,
    body: body,
    memberId: memberId,
    isPrivate: isPrivate,
    occurredAt: DateTime.now(),
    fields: {'entry': ?entryId},
  );

  Future<void> saveRecord(TrackerRecord r) => _t.save(r);
}

final moodCenterActionsProvider = Provider<MoodCenterActions>(MoodCenterActions.new);

// ── Settings ─────────────────────────────────────────────────────────────────

enum LogMode {
  quick('Quick', 'Rápido', 'Pick a feeling and save'),
  standard('Standard', 'Estándar', 'Feelings, intensity, energy, stress and a note'),
  detailed('Detailed', 'Detallado', 'Every section'),
  custom('Custom', 'Personalizado', 'Only the sections you choose');

  const LogMode(this.en, this.es, this.descEn);
  final String en;
  final String es;
  final String descEn;
}

/// Check-in sections, in their default order.
enum LogSection {
  feelings('What are you feeling?', '¿Qué sientes?'),
  scales('Intensity, energy and stress', 'Intensidad, energía y estrés'),
  more('Clarity, social and sensory', 'Claridad, social y sensorial'),
  duration('How long and which way', 'Cuánto dura y hacia dónde va'),
  influences('What’s going on', 'Qué está pasando'),
  needs('What you need', 'Qué necesitas'),
  who('Who is this about?', '¿De quién es?'),
  body('Body sensations', 'Sensaciones corporales'),
  questions('Your questions', 'Tus preguntas'),
  note('Anything else on your mind?', '¿Algo más en mente?');

  const LogSection(this.en, this.es);
  final String en;
  final String es;
}

const _modeSections = <LogMode, Set<LogSection>>{
  LogMode.quick: {LogSection.feelings},
  LogMode.standard: {LogSection.feelings, LogSection.scales, LogSection.who, LogSection.note},
  LogMode.detailed: {...LogSection.values},
};

enum MoodDisplay { emoji, face, icon, text }

enum ScaleStyle { numbers, words, dots }

/// Overview sections that can be shown, hidden and reordered.
enum DashSection {
  now('Current mood', 'Ánimo actual'),
  timeline('Today’s timeline', 'Línea de hoy'),
  frequency('Mood frequency', 'Frecuencia'),
  patterns('Recent patterns', 'Patrones recientes'),
  headmates('Headmates', 'Headmates'),
  recent('Recent check-ins', 'Registros recientes');

  const DashSection(this.en, this.es);
  final String en;
  final String es;
}

@immutable
class MoodSettings {
  const MoodSettings(this.f);
  final Map<String, dynamic> f;

  T _enum<T extends Enum>(List<T> values, String k, T d) =>
      values.where((v) => v.name == f[k]).firstOrNull ?? d;
  bool _b(String k, bool d) => f[k] is bool ? f[k] as bool : d;
  List<T> _order<T extends Enum>(List<T> values, String k) {
    final raw = f[k];
    if (raw is! List) return values;
    final picked = [
      for (final x in raw)
        if (values.where((v) => v.name == x).firstOrNull case final v?) v,
    ];
    return [...picked, ...values.where((v) => !picked.contains(v))];
  }

  Set<T> _set<T extends Enum>(List<T> values, String k, Set<T> d) {
    final raw = f[k];
    if (raw is! List) return d;
    return {
      for (final x in raw)
        if (values.where((v) => v.name == x).firstOrNull case final v?) v,
    };
  }

  LogMode get mode => _enum(LogMode.values, 'mode', LogMode.standard);
  MoodDisplay get display => _enum(MoodDisplay.values, 'display', MoodDisplay.emoji);
  ScaleStyle get scaleStyle => _enum(ScaleStyle.values, 'scaleStyle', ScaleStyle.numbers);
  List<LogSection> get sectionOrder => _order(LogSection.values, 'order');
  Set<LogSection> get customSections => _set(LogSection.values, 'sections', _modeSections[LogMode.standard]!);

  /// The sections shown, in order, for the current mode.
  List<LogSection> get sections {
    final on = mode == LogMode.custom ? customSections : _modeSections[mode]!;
    return [
      for (final s in sectionOrder)
        if (on.contains(s)) s,
    ];
  }

  List<DashSection> get dashOrder => _order(DashSection.values, 'dash');
  Set<DashSection> get dashHidden => _set(DashSection.values, 'dashHidden', {});
  List<DashSection> get dashboard => [
    for (final s in dashOrder)
      if (!dashHidden.contains(s)) s,
  ];

  /// Streaks are off unless someone turns them on, and never scold.
  bool get streaks => _b('streaks', false);
  bool get privatePreviews => _b('privatePreviews', true);
  bool get autoFronter => _b('autoFronter', true);
  bool get remindersOn => _b('reminders', false);
  List<String> get reminderTimes => [
    if (f['times'] is List)
      for (final t in f['times'] as List) '$t',
  ];
  String? get quietStart => f['quietStart'] as String?;
  String? get quietEnd => f['quietEnd'] as String?;

  /// Per-headmate overrides (mode and display), keyed by member id.
  Map<String, dynamic> memberPrefs(String? id) {
    final m = f['members'];
    if (id == null || m is! Map || m[id] is! Map) return const {};
    return (m[id] as Map).map((k, v) => MapEntry('$k', v));
  }

  /// Renamed group labels and recoloured groups.
  String groupLabel(MoodGroup g, bool es) {
    final m = f['groupNames'];
    final v = m is Map ? m[g.key] : null;
    return v is String && v.trim().isNotEmpty ? v : g.label(es);
  }

  Color groupColor(MoodGroup g) {
    final m = f['groupColors'];
    final v = m is Map ? m[g.key] : null;
    return v is int ? Color(v) : g.color;
  }

  Map<String, int> get groupColors {
    final m = f['groupColors'];
    return m is Map
        ? {
            for (final e in m.entries)
              if (e.value is int) '${e.key}': e.value as int,
          }
        : const {};
  }

  /// Settings as seen by one headmate: their overrides on top.
  MoodSettings forMember(String? id) {
    final o = memberPrefs(id);
    return o.isEmpty ? this : MoodSettings({...f, ...o});
  }
}

final moodSettingsProvider = Provider<MoodSettings>((ref) {
  final rows = ref.watch(trackerKindProvider(MoodKind.settings)).value ?? const [];
  return MoodSettings(rows.isEmpty ? const {} : rows.first.fields);
});

/// Custom check-in questions.
final moodQuestionsProvider = Provider<List<TrackerRecord>>(
  (ref) => ref.watch(trackerKindProvider(MoodKind.question)).value ?? const [],
);
