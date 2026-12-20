import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/domain/models/mood_entry.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/dissociation/dx_data.dart';
import 'package:prism_plurality/features/fronting/views/sleep_calendar.dart';
import 'package:prism_plurality/features/fronting_stats/fs_data.dart';
import 'package:prism_plurality/features/health/health_model.dart';
import 'package:prism_plurality/features/insights/utils/cross_patterns.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/mood/providers/mood_providers.dart';
import 'package:prism_plurality/features/trackers/tracker_kinds.dart';
import 'package:prism_plurality/shared/l10n/tr.dart';
import 'package:prism_plurality/shared/widgets/prism_surface.dart';

/// Days looked at for patterns.
const crossPatternDays = 90;

DateTime _d(DateTime t) => DateTime(t.year, t.month, t.day);

/// Day-by-day data for the [crossPatternDays] days ending on [day], built
/// only from what was logged. Locked dissociation and health records the
/// viewer can't see are left out.
final crossPatternDaysProvider = Provider.autoDispose.family<Map<DateTime, PatternDay>?, DateTime>((ref, day) {
  final sleep = ref.watch(allSleepSessionsProvider);
  final front = ref.watch(fsSourceProvider);
  final moods = ref.watch(moodEntriesProvider);
  if (!sleep.hasValue || !front.hasValue || !moods.hasValue) return null;
  final now = DateTime.now();
  final last = _d(day.isAfter(now) ? now : day);
  final first = DateTime(last.year, last.month, last.day - (crossPatternDays - 1));
  final days = <DateTime, PatternDay>{
    for (var i = 0; i < crossPatternDays; i++) DateTime(first.year, first.month, first.day + i): PatternDay(),
  };

  // Sleep: a night counts toward the next day.
  final nights = <DateTime, double>{};
  for (final s in sleep.value!) {
    final n = sleepNightOf(s.startTime);
    nights[n] = (nights[n] ?? 0) + s.duration.inMinutes / 60;
  }
  for (final MapEntry(:key, :value) in nights.entries) {
    days[DateTime(key.year, key.month, key.day + 1)]?.sleepBefore = value;
  }

  // Fronting: changes and who was out longest each day.
  final minutes = <DateTime, Map<String, int>>{};
  final starts = <DateTime, int>{};
  for (final s in front.value!.sessions) {
    final end = s.end ?? now;
    if (!end.isAfter(s.start)) continue;
    starts[_d(s.start)] = (starts[_d(s.start)] ?? 0) + 1;
    var dayStart = _d(s.start);
    while (dayStart.isBefore(end)) {
      final next = DateTime(dayStart.year, dayStart.month, dayStart.day + 1);
      if (days.containsKey(dayStart)) {
        final a = s.start.isAfter(dayStart) ? s.start : dayStart;
        final b = end.isBefore(next) ? end : next;
        final m = minutes.putIfAbsent(dayStart, () => {});
        m[s.memberId] = (m[s.memberId] ?? 0) + b.difference(a).inMinutes;
      }
      dayStart = next;
    }
  }
  for (final MapEntry(:key, :value) in minutes.entries) {
    final d = days[key];
    if (d == null || value.isEmpty) continue;
    d.switches = starts[key] ?? 0;
    d.topFronter = (value.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key;
  }

  // Mood.
  final moodByDay = <DateTime, List<int>>{};
  for (final MoodEntry m in moods.value!) {
    moodByDay.putIfAbsent(_d(m.recordedAt.toLocal()), () => []).add(m.mood);
  }
  for (final MapEntry(:key, :value) in moodByDay.entries) {
    days[key]?.mood = value.reduce((a, b) => a + b) / value.length;
  }

  // Counts from the day someone started using a tracker, so the months
  // before it don't read as "nothing happened".
  void counts(List<DateTime> times, void Function(PatternDay, int) set) {
    if (times.isEmpty) return;
    final since = _d(times.reduce((a, b) => a.isBefore(b) ? a : b));
    final per = <DateTime, int>{};
    for (final t in times) {
      per[_d(t)] = (per[_d(t)] ?? 0) + 1;
    }
    for (final MapEntry(:key, :value) in days.entries) {
      if (!key.isBefore(since)) set(value, per[key] ?? 0);
    }
  }

  if (!ref.watch(dxSettingsProvider).lock) {
    counts(
      [for (final e in ref.watch(dxEntriesProvider)) e.sortTime.toLocal()],
      (d, n) => d.dissociation = n,
    );
  }
  final health = ref.watch(visibleHealthRecordsProvider).value ?? const <TrackerRecord>[];
  counts(
    [
      for (final r in health)
        if (r.kind == TrackerKind.healthCheckin) r.happenedAt,
    ],
    (d, n) => d.symptoms = n,
  );
  return days;
});

/// "Patterns across trackers" on the Insights page.
class CrossPatternsSection extends ConsumerWidget {
  const CrossPatternsSection({super.key, required this.day});
  final DateTime day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final days = ref.watch(crossPatternDaysProvider(day));
    if (days == null) return const SizedBox.shrink();
    final patterns = findCrossPatterns(days);
    final theme = Theme.of(context);
    final members = {
      for (final m in ref.watch(allMembersProvider).value ?? const <Member>[]) m.id: m,
    };
    final hasAnything = days.values.any(
      (d) => d.sleepBefore != null || d.switches != null || d.mood != null || (d.dissociation ?? 0) > 0 || (d.symptoms ?? 0) > 0,
    );
    if (!hasAnything) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(tr(context, 'Patterns across trackers', 'Patrones entre registros'), style: theme.textTheme.titleSmall),
          ),
          PrismSurface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (patterns.isEmpty)
                  Text(
                    tr(
                      context,
                      'Nothing stands out yet. Patterns appear once sleep, fronting, mood, health or dissociation have been logged on enough of the same days.',
                      'Aún no destaca nada. Los patrones aparecen cuando el sueño, el frente, el ánimo, la salud o la disociación se registran en suficientes días en común.',
                    ),
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                for (final (i, p) in patterns.indexed) ...[
                  if (i > 0) Divider(height: 20, color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5)),
                  _PatternRow(pattern: p, name: members[p.subject]?.name),
                ],
                const SizedBox(height: 12),
                Text(
                  tr(
                    context,
                    'From the last $crossPatternDays days. These show what tended to happen together, not what caused what.',
                    'De los últimos $crossPatternDays días. Muestran lo que tendió a ocurrir junto, no qué causó qué.',
                  ),
                  style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String _num(double v) => v.toStringAsFixed(v >= 10 ? 0 : 1);
String _pct(double v) => '${(v * 100).round()}%';

/// The sentence for [p], e.g. "After nights under 6h, there were 4.2
/// switches on average, compared with 2.1 after longer nights."
String crossPatternSentence(BuildContext context, CrossPattern p, String? name) {
  final t = p.threshold == null ? '' : _num(p.threshold!);
  final who = name ?? tr(context, 'this headmate', 'este headmate');
  final (lead, other) = switch (p.split) {
    PatternSplit.shortSleep => (tr(context, 'After nights under ${t}h', 'Tras noches de menos de ${t}h'), tr(context, 'after longer nights', 'tras noches más largas')),
    PatternSplit.dissociation => (tr(context, 'On days with dissociation', 'Los días con disociación'), tr(context, 'on other days', 'los demás días')),
    PatternSplit.symptoms => (tr(context, 'On days you logged symptoms', 'Los días con síntomas registrados'), tr(context, 'on other days', 'los demás días')),
    PatternSplit.busySwitching => (tr(context, 'On days with ${p.threshold?.round()}+ switches', 'Los días con ${p.threshold?.round()}+ cambios'), tr(context, 'on calmer days', 'los días más tranquilos')),
    PatternSplit.fronter => (tr(context, 'On days $who fronted most', 'Los días en que $who estuvo más al frente'), tr(context, 'on other days', 'los demás días')),
  };
  final a = p.withValue, b = p.withoutValue;
  final body = switch (p.measure) {
    PatternMeasure.switches => tr(context, 'there were ${_num(a)} switches on average, compared with ${_num(b)} $other', 'hubo ${_num(a)} cambios de media, frente a ${_num(b)} $other'),
    PatternMeasure.dissociationShare => tr(context, 'dissociation was logged on ${_pct(a)} of days, compared with ${_pct(b)} $other', 'se registró disociación el ${_pct(a)} de los días, frente al ${_pct(b)} $other'),
    PatternMeasure.mood => tr(context, 'average mood was ${a.toStringAsFixed(1)}, compared with ${b.toStringAsFixed(1)} $other', 'el ánimo medio fue ${a.toStringAsFixed(1)}, frente a ${b.toStringAsFixed(1)} $other'),
    PatternMeasure.symptomShare => tr(context, 'symptoms were logged on ${_pct(a)} of days, compared with ${_pct(b)} $other', 'se registraron síntomas el ${_pct(a)} de los días, frente al ${_pct(b)} $other'),
  };
  return '$lead, $body.';
}

class _PatternRow extends StatelessWidget {
  const _PatternRow({required this.pattern, this.name});
  final CrossPattern pattern;
  final String? name;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = pattern;
    final icon = switch (p.split) {
      PatternSplit.shortSleep => Icons.bedtime_outlined,
      PatternSplit.dissociation => Icons.blur_on,
      PatternSplit.symptoms => Icons.healing_outlined,
      PatternSplit.busySwitching => Icons.swap_horiz,
      PatternSplit.fronter => Icons.person_outline,
    };
    final max = p.measure == PatternMeasure.mood ? 5.0 : (p.measure == PatternMeasure.switches ? (p.withValue > p.withoutValue ? p.withValue : p.withoutValue) : 1.0);
    Widget bar(double v, Color c, String label) => Row(
      children: [
        SizedBox(width: 74, child: Text(label, style: theme.textTheme.labelSmall)),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: max <= 0 ? 0 : (v / max).clamp(0.02, 1.0),
              minHeight: 6,
              color: c,
              backgroundColor: theme.colorScheme.surfaceContainerHighest,
            ),
          ),
        ),
      ],
    );
    return Semantics(
      container: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 18, color: theme.colorScheme.primary),
              const SizedBox(width: 10),
              Expanded(child: Text(crossPatternSentence(context, p, name), style: theme.textTheme.bodyMedium)),
            ],
          ),
          const SizedBox(height: 8),
          bar(p.withValue, theme.colorScheme.primary, tr(context, 'These days', 'Estos días')),
          const SizedBox(height: 4),
          bar(p.withoutValue, theme.colorScheme.outline, tr(context, 'Others', 'Otros')),
          const SizedBox(height: 4),
          Text(
            tr(context, 'Based on ${p.withDays} and ${p.withoutDays} days', 'Según ${p.withDays} y ${p.withoutDays} días'),
            style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
