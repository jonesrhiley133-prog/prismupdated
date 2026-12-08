import 'package:prism_plurality/domain/models/mood_entry.dart';
import 'package:prism_plurality/features/mood/center/mood_center_data.dart';
import 'package:prism_plurality/features/mood/data/emotion_library.dart';

/// Pure helpers for the Mood Center. They describe what was logged; none of
/// them infer causes, diagnoses or switches.

List<String> emotionKeys(MoodEntry e) => [for (final raw in e.emotions) parseEmotionEntry(raw).$1];

/// The emotion shown for an entry: a marked primary one, else the most
/// intense, else the first.
String? primaryEmotion(MoodEntry e, [MoodMeta? m]) {
  final p = m?.primary.firstOrNull;
  if (p != null) return p;
  if (e.emotions.isEmpty) return null;
  final sorted = [...e.emotions]
    ..sort((a, b) => (parseEmotionEntry(b).$2 ?? 0).compareTo(parseEmotionEntry(a).$2 ?? 0));
  return parseEmotionEntry(sorted.first).$1;
}

bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// Entries recorded on [day], oldest first.
List<MoodEntry> dayTimeline(List<MoodEntry> entries, DateTime day) => [
  for (final e in entries)
    if (_sameDay(e.recordedAt.toLocal(), day)) e,
]..sort((a, b) => a.recordedAt.compareTo(b.recordedAt));

List<MoodEntry> since(List<MoodEntry> entries, DateTime from) => [
  for (final e in entries)
    if (!e.recordedAt.isBefore(from)) e,
];

/// How often each emotion was logged, most frequent first.
List<(String, int)> emotionFrequency(List<MoodEntry> entries) {
  final c = <String, int>{};
  for (final e in entries) {
    for (final k in emotionKeys(e).toSet()) {
      c[k] = (c[k] ?? 0) + 1;
    }
  }
  return c.entries.map((e) => (e.key, e.value)).toList()..sort((a, b) => b.$2.compareTo(a.$2));
}

/// How often each group came up.
List<(MoodGroup, int)> groupFrequency(
  List<MoodEntry> entries, {
  Map<String, String> customGroups = const {},
}) {
  final c = <String, int>{};
  for (final e in entries) {
    final gs = {for (final k in e.emotions) moodGroupOf(k, customGroups: customGroups).key};
    for (final g in gs) {
      c[g] = (c[g] ?? 0) + 1;
    }
  }
  return [for (final e in c.entries) (moodGroupByKey(e.key)!, e.value)]..sort((a, b) => b.$2.compareTo(a.$2));
}

/// Pairs of emotions logged in the same check-in.
List<((String, String), int)> coOccurring(List<MoodEntry> entries, {int limit = 8}) {
  final c = <(String, String), int>{};
  for (final e in entries) {
    final ks = emotionKeys(e).toSet().toList()..sort();
    for (var i = 0; i < ks.length; i++) {
      for (var j = i + 1; j < ks.length; j++) {
        final p = (ks[i], ks[j]);
        c[p] = (c[p] ?? 0) + 1;
      }
    }
  }
  final out = c.entries.where((e) => e.value > 1).toList()..sort((a, b) => b.value.compareTo(a.value));
  return [for (final e in out.take(limit)) (e.key, e.value)];
}

/// Moves from one group to another between consecutive check-ins by the
/// same person (or the whole system), within [window].
List<((String, String), int)> transitions(
  List<MoodEntry> entries, {
  Map<String, String> customGroups = const {},
  Duration window = const Duration(hours: 12),
  int limit = 6,
}) {
  final byWho = <String?, List<MoodEntry>>{};
  for (final e in entries) {
    if (e.emotions.isEmpty) continue;
    (byWho[e.memberId] ??= []).add(e);
  }
  final c = <(String, String), int>{};
  for (final list in byWho.values) {
    list.sort((a, b) => a.recordedAt.compareTo(b.recordedAt));
    for (var i = 1; i < list.length; i++) {
      if (list[i].recordedAt.difference(list[i - 1].recordedAt) > window) {
        continue;
      }
      final a = moodGroupOf(primaryEmotion(list[i - 1])!, customGroups: customGroups).key;
      final b = moodGroupOf(primaryEmotion(list[i])!, customGroups: customGroups).key;
      if (a == b) continue;
      c[(a, b)] = (c[(a, b)] ?? 0) + 1;
    }
  }
  final out = c.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  return [for (final e in out.take(limit)) (e.key, e.value)];
}

enum DayPart {
  morning('Morning', 'Mañana', 5, 12),
  afternoon('Afternoon', 'Tarde', 12, 17),
  evening('Evening', 'Noche', 17, 22),
  night('Night', 'Madrugada', 22, 5);

  const DayPart(this.en, this.es, this.from, this.to);
  final String en;
  final String es;
  final int from;
  final int to;

  static DayPart of(DateTime t) {
    final h = t.toLocal().hour;
    if (h >= 5 && h < 12) return morning;
    if (h >= 12 && h < 17) return afternoon;
    if (h >= 17 && h < 22) return evening;
    return night;
  }
}

/// For each part of the day: how many check-ins and the most common emotion.
Map<DayPart, (int, String?)> timeOfDay(List<MoodEntry> entries) {
  final by = <DayPart, List<MoodEntry>>{};
  for (final e in entries) {
    (by[DayPart.of(e.recordedAt)] ??= []).add(e);
  }
  return {
    for (final p in DayPart.values)
      if (by[p] case final l?) p: (l.length, emotionFrequency(l).firstOrNull?.$1),
  };
}

/// Average intensity per day, oldest first.
List<(DateTime, double)> intensityByDay(List<MoodEntry> entries) {
  final by = <DateTime, List<int>>{};
  for (final e in entries) {
    final t = e.recordedAt.toLocal();
    (by[DateTime(t.year, t.month, t.day)] ??= []).add(e.intensity);
  }
  final out = [for (final e in by.entries) (e.key, e.value.reduce((a, b) => a + b) / e.value.length)]
    ..sort((a, b) => a.$1.compareTo(b.$1));
  return out;
}

/// Day → group keys logged that day (for the calendar heatmap).
Map<DateTime, List<String>> groupsByDay(
  List<MoodEntry> entries, {
  Map<String, String> customGroups = const {},
}) {
  final out = <DateTime, List<String>>{};
  for (final e in entries) {
    final t = e.recordedAt.toLocal();
    final d = DateTime(t.year, t.month, t.day);
    final list = out[d] ??= [];
    for (final k in e.emotions) {
      final g = moodGroupOf(k, customGroups: customGroups).key;
      if (!list.contains(g)) list.add(g);
    }
  }
  return out;
}

/// Everyone an entry is about.
List<String?> entryMembers(MoodEntry e, MoodMeta? m) {
  final ms = m?.members ?? const [];
  if (ms.isNotEmpty) return ms;
  return [e.memberId];
}

/// Per headmate: count and most frequent emotions. Unattributed and
/// collective entries are counted under null.
Map<String?, (int, List<String>)> perMember(List<MoodEntry> entries, Map<String, MoodMeta> meta) {
  final by = <String?, List<MoodEntry>>{};
  for (final e in entries) {
    final m = meta[e.id];
    final who = m?.attribution == MoodAttribution.individual || m == null
        ? entryMembers(e, m)
        : const <String?>[null];
    for (final w in who) {
      (by[w] ??= []).add(e);
    }
  }
  return {
    for (final e in by.entries)
      e.key: (e.value.length, [for (final f in emotionFrequency(e.value).take(3)) f.$1]),
  };
}

/// Influences logged alongside each group, as counts. This is an
/// observation ("often logged together"), never a cause.
List<(String, int, MoodGroup)> influencePairs(
  List<MoodEntry> entries,
  Map<String, MoodMeta> meta, {
  Map<String, String> customGroups = const {},
  int limit = 6,
}) {
  final c = <(String, String), int>{};
  for (final e in entries) {
    final inf = meta[e.id]?.influences ?? const [];
    final p = primaryEmotion(e, meta[e.id]);
    if (p == null) continue;
    final g = moodGroupOf(p, customGroups: customGroups).key;
    for (final i in inf) {
      if (i == unknownInfluence) continue;
      c[(i, g)] = (c[(i, g)] ?? 0) + 1;
    }
  }
  final out = c.entries.where((e) => e.value > 1).toList()..sort((a, b) => b.value.compareTo(a.value));
  return [for (final e in out.take(limit)) (e.key.$1, e.value, moodGroupByKey(e.key.$2)!)];
}

/// Consecutive days with at least one check-in, ending today or yesterday.
int currentStreak(List<MoodEntry> entries, {DateTime? now}) {
  final days = {
    for (final e in entries)
      DateTime(e.recordedAt.toLocal().year, e.recordedAt.toLocal().month, e.recordedAt.toLocal().day),
  };
  final t = (now ?? DateTime.now()).toLocal();
  var d = DateTime(t.year, t.month, t.day);
  if (!days.contains(d)) d = d.subtract(const Duration(days: 1));
  var n = 0;
  while (days.contains(d)) {
    n++;
    d = DateTime(d.year, d.month, d.day - 1);
  }
  return n;
}

/// Filters for History.
List<MoodEntry> filterEntries(
  List<MoodEntry> entries,
  Map<String, MoodMeta> meta, {
  String query = '',
  String? group,
  String? member,
  String? influence,
  bool includePrivate = true,
  Map<String, String> customGroups = const {},
}) {
  final q = query.trim().toLowerCase();
  return [
    for (final e in entries)
      if ((includePrivate || !(meta[e.id]?.isPrivate ?? false)) &&
          (group == null || e.emotions.any((k) => moodGroupOf(k, customGroups: customGroups).key == group)) &&
          (member == null || entryMembers(e, meta[e.id]).contains(member)) &&
          (influence == null || (meta[e.id]?.influences.contains(influence) ?? false)) &&
          (q.isEmpty ||
              (e.note ?? '').toLowerCase().contains(q) ||
              e.emotions.any((k) => emotionLabel(k).toLowerCase().contains(q))))
        e,
  ];
}

/// The longest run of consecutive days with a check-in.
int bestStreak(List<MoodEntry> entries) {
  final days = {
    for (final e in entries)
      DateTime(e.recordedAt.toLocal().year, e.recordedAt.toLocal().month, e.recordedAt.toLocal().day),
  }.toList()..sort();
  var best = 0, run = 0;
  DateTime? prev;
  for (final d in days) {
    run = prev != null && DateTime(prev.year, prev.month, prev.day + 1) == d ? run + 1 : 1;
    if (run > best) best = run;
    prev = d;
  }
  return best;
}

/// Average 7-step level per day, oldest first.
List<(DateTime, double)> levelByDay(List<MoodEntry> entries, Map<String, MoodMeta> meta) {
  final by = <DateTime, List<int>>{};
  for (final e in entries) {
    final t = e.recordedAt.toLocal();
    (by[DateTime(t.year, t.month, t.day)] ??= []).add(entryLevel(e, meta[e.id]));
  }
  return [for (final e in by.entries) (e.key, e.value.reduce((a, b) => a + b) / e.value.length)]
    ..sort((a, b) => a.$1.compareTo(b.$1));
}

/// How many check-ins landed on each 7-step level, most first.
List<(int, int)> levelDistribution(List<MoodEntry> entries, Map<String, MoodMeta> meta) {
  final c = <int, int>{};
  for (final e in entries) {
    final l = entryLevel(e, meta[e.id]);
    c[l] = (c[l] ?? 0) + 1;
  }
  return [for (final e in c.entries) (e.key, e.value)]..sort((a, b) => b.$2.compareTo(a.$2));
}
