import 'dart:math' as math;

import 'package:collection/collection.dart';

import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/domain/models/mood_entry.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/mood/center/mood_center_data.dart';
import 'package:prism_plurality/features/mood/center/mood_center_parts.dart';
import 'package:prism_plurality/features/mood/center/mood_center_state.dart';
import 'package:prism_plurality/features/mood/center/mood_center_stats.dart';
import 'package:prism_plurality/features/mood/center/mood_center_widgets.dart';
import 'package:prism_plurality/features/mood/data/emotion_library.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Plain-language observations. They say what showed up together or in
/// sequence; they never claim a cause, diagnose, or call a change a switch.
List<Observation> observations(
  List<MoodEntry> entries,
  Map<String, MoodMeta> meta, {
  bool es = false,
  MoodSettings settings = const MoodSettings({}),
  Map<String, String> customGroups = const {},
  List<MoodInfluence> influences = const [],
}) {
  String g(String key) => settings.groupLabel(moodGroupByKey(key)!, es);
  final out = <Observation>[];
  for (final ((a, b), n) in transitions(entries, customGroups: customGroups).take(2)) {
    if (n < 2) continue;
    out.add(
      Observation(
        Icons.east,
        es
            ? 'Después de «${g(a)}», el siguiente registro fue a menudo «${g(b)}» ($n veces).'
            : '${g(a)} moods were often followed by ${g(b)} ones ($n times).',
        color: settings.groupColor(moodGroupByKey(b)!),
      ),
    );
  }
  for (final ((a, b), n) in coOccurring(entries).take(1)) {
    out.add(
      Observation(
        Icons.join_inner,
        es
            ? '${emotionLabel(a)} y ${emotionLabel(b)} se registraron juntos a menudo ($n veces).'
            : '${emotionLabel(a)} and ${emotionLabel(b)} were often logged together ($n times).',
      ),
    );
  }
  final tod = timeOfDay(entries);
  final busiest = tod.entries
      .where((e) => e.value.$1 >= 3 && e.value.$2 != null)
      .sortedBy<num>((e) => -e.value.$1)
      .firstOrNull;
  if (busiest != null) {
    out.add(
      Observation(
        Icons.schedule,
        es
            ? 'Por la ${busiest.key.es.toLowerCase()}, «${emotionLabel(busiest.value.$2!)}» fue lo más registrado.'
            : 'In the ${busiest.key.en.toLowerCase()}, ${emotionLabel(busiest.value.$2!)} came up most.',
      ),
    );
  }
  for (final (inf, n, group) in influencePairs(entries, meta, customGroups: customGroups).take(2)) {
    final label = influenceLabel(inf, influences, es: es);
    out.add(
      Observation(
        Icons.link,
        es
            ? '«$label» apareció a menudo junto a ánimos de «${settings.groupLabel(group, es)}» ($n veces).'
            : '$label was often logged alongside ${settings.groupLabel(group, es)} moods ($n times).',
        color: settings.groupColor(group),
      ),
    );
  }
  final days = intensityByDay(entries);
  if (days.length >= 6) {
    final half = days.length ~/ 2;
    double avg(Iterable<(DateTime, double)> l) => l.map((e) => e.$2).sum / l.length;
    final a = avg(days.take(half));
    final b = avg(days.skip(half));
    if ((b - a).abs() >= 1) {
      out.add(
        Observation(
          b > a ? Icons.trending_up : Icons.trending_down,
          es
              ? 'La intensidad registrada ha sido ${b > a ? 'más alta' : 'más baja'} en la segunda mitad de este periodo.'
              : 'Logged intensity has been ${b > a ? 'higher' : 'lower'} in the second half of this range.',
        ),
      );
    }
  }
  return out;
}

const _ranges = [7, 30, 90, 365, 0];

class MoodInsightsPage extends ConsumerStatefulWidget {
  const MoodInsightsPage({super.key, this.memberId});
  final String? memberId;

  @override
  ConsumerState<MoodInsightsPage> createState() => _MoodInsightsPageState();
}

class _MoodInsightsPageState extends ConsumerState<MoodInsightsPage> {
  int _days = 30;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final es = moodEs(context);
    final settings = ref.watch(moodSettingsProvider);
    final groups = ref.watch(customMoodGroupsProvider);
    final meta = ref.watch(moodMetaProvider);
    final influences = ref.watch(moodInfluencesProvider(es));
    var entries = ref.watch(moodVisibleEntriesProvider);
    if (widget.memberId != null) {
      entries = [
        for (final e in entries)
          if (entryMembers(e, meta[e.id]).contains(widget.memberId)) e,
      ];
    }
    if (_days > 0) {
      entries = since(entries, DateTime.now().subtract(Duration(days: _days)));
    }
    final obs = observations(
      entries,
      meta,
      es: es,
      settings: settings,
      customGroups: groups,
      influences: influences,
    );
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MoodPillRow<int>(
          items: [
            for (final d in _ranges) (d, d == 0 ? (es ? 'Todo' : 'All time') : (es ? '$d días' : '$d days')),
          ],
          selected: _days,
          onChanged: (d) => setState(() => _days = d),
        ),
        const SizedBox(height: 14),
        if (entries.length < 3)
          MoodCard(
            child: Text(
              tr(
                context,
                'Insights appear after a few check-ins. There’s no rush.',
                'Los patrones aparecen tras unos registros. Sin prisa.',
              ),
              style: muted,
            ),
          )
        else ...[
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: MoodStatCard(
                    lead: Text(
                      moodLevel(
                        levelForLegacy((entries.map((e) => e.mood).sum / entries.length).round()),
                      ).emoji,
                      style: const TextStyle(fontSize: 22),
                    ),
                    value: (entries.map((e) => e.mood).sum / entries.length).toStringAsFixed(1),
                    label: tr(context, 'Average mood', 'Ánimo medio'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: MoodStatCard(
                    lead: Icon(Icons.bar_chart_rounded, color: theme.colorScheme.primary, size: 24),
                    value: '${entries.length}',
                    label: tr(context, 'Check-ins', 'Registros'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: MoodStatCard(
                    lead: const Text('🔥', style: TextStyle(fontSize: 22)),
                    value: '${currentStreak(entries)}',
                    label: tr(context, 'Day streak', 'Racha'),
                    note: '${tr(context, 'Best', 'Mejor')}: ${bestStreak(entries)}',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          MoodCard(
            title: tr(context, 'Mood over time', 'Ánimo en el tiempo'),
            subtitle: tr(context, 'Average mood per day', 'Ánimo medio por día'),
            child: SizedBox(
              height: 200,
              child: MoodTimeChart(
                entries: entries,
                meta: meta,
                from: _days > 0
                    ? DateUtils.dateOnly(DateTime.now()).subtract(Duration(days: _days - 1))
                    : DateUtils.dateOnly(entries.map((e) => e.recordedAt).min.toLocal()),
                to: DateUtils.dateOnly(DateTime.now()).add(const Duration(days: 1)),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: MoodDistributionCard(entries: entries, meta: meta, wide: true),
          ),
          if (obs.isNotEmpty)
            MoodCard(
              title: tr(context, 'What stands out', 'Lo que destaca'),
              child: Column(children: [for (final o in obs) ObservationRow(o)]),
            ),
          MoodCard(
            title: tr(context, 'Intensity over time', 'Intensidad en el tiempo'),
            subtitle: tr(context, 'Average logged intensity per day', 'Intensidad media registrada por día'),
            child: SizedBox(
              height: 120,
              child: CustomPaint(
                painter: _LinePainter(
                  [for (final (_, v) in intensityByDay(entries)) v],
                  theme.colorScheme.primary,
                  theme.colorScheme.onSurface.withValues(alpha: 0.08),
                ),
                size: Size.infinite,
              ),
            ),
          ),
          MoodCard(
            title: tr(context, 'Moods by day', 'Ánimos por día'),
            subtitle: tr(
              context,
              'Each column is a day; colours are mood groups',
              'Cada columna es un día; los colores son grupos',
            ),
            child: _DayStrips(entries: entries),
          ),
          MoodCard(
            title: tr(context, 'Time of day', 'Momento del día'),
            child: Column(
              children: [
                for (final p in DayPart.values)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        SizedBox(width: 96, child: Text(es ? p.es : p.en, style: theme.textTheme.bodyMedium)),
                        if (timeOfDay(entries)[p] case (final n, final k?)) ...[
                          MoodGlyph(k, size: 22),
                          const SizedBox(width: 8),
                          Expanded(child: Text(emotionLabel(k))),
                          Text('$n', style: muted),
                        ] else
                          Expanded(child: Text('–', style: muted)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          if (transitions(entries, customGroups: groups) case final t when t.isNotEmpty)
            MoodCard(
              title: tr(context, 'Moves between moods', 'Cambios entre ánimos'),
              subtitle: tr(
                context,
                'From one check-in to the next by the same person, within 12 hours. A change in mood is not a switch.',
                'De un registro al siguiente de la misma persona, en 12 horas. Un cambio de ánimo no es un cambio de frente.',
              ),
              child: Column(
                children: [
                  for (final ((a, b), n) in t)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          _GroupPill(moodGroupByKey(a)!),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 6),
                            child: Icon(Icons.east, size: 16),
                          ),
                          _GroupPill(moodGroupByKey(b)!),
                          const Spacer(),
                          Text('$n×', style: muted),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          if (coOccurring(entries) case final c when c.isNotEmpty)
            MoodCard(
              title: tr(context, 'Often logged together', 'Registrados juntos a menudo'),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final ((a, b), n) in c)
                    MoodPill(dense: true, label: '${emotionLabel(a)} + ${emotionLabel(b)} · $n'),
                ],
              ),
            ),
          if (influencePairs(entries, meta, customGroups: groups) case final p when p.isNotEmpty)
            MoodCard(
              title: tr(context, 'Logged alongside', 'Registrado junto a'),
              subtitle: tr(
                context,
                'Influences picked with each mood group. Together doesn’t mean one caused the other.',
                'Influencias elegidas con cada grupo. Juntas no significa que una causara la otra.',
              ),
              child: Column(
                children: [
                  for (final (inf, n, g) in p)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Expanded(child: Text(influenceLabel(inf, influences, es: es))),
                          _GroupPill(g),
                          const SizedBox(width: 8),
                          Text('$n×', style: muted),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          _SleepActivities(entries: entries),
          if (widget.memberId == null) _HeadmateTrends(entries: entries),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
          child: Text(
            tr(
              context,
              'These are patterns in what was logged. They aren’t causes, diagnoses or predictions, and they only know what you chose to record.',
              'Son patrones en lo registrado. No son causas, diagnósticos ni predicciones, y solo saben lo que decidiste registrar.',
            ),
            textAlign: TextAlign.center,
            style: muted,
          ),
        ),
      ],
    );
  }
}

class _GroupPill extends ConsumerWidget {
  const _GroupPill(this.g);
  final MoodGroup g;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(moodSettingsProvider);
    final c = s.groupColor(g);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(12)),
      child: Text(
        '${g.emoji} ${s.groupLabel(g, moodEs(context))}',
        style: Theme.of(context).textTheme.labelMedium,
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.values, this.color, this.grid);
  final List<double> values;
  final Color color;
  final Color grid;

  @override
  void paint(Canvas canvas, Size size) {
    final gp = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var i = 0; i <= 2; i++) {
      final y = size.height * i / 2;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gp);
    }
    if (values.isEmpty) return;
    double y(double v) => size.height - (v - 1) / 9 * size.height;
    final dx = values.length == 1 ? 0.0 : size.width / (values.length - 1);
    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final p = Offset(values.length == 1 ? size.width / 2 : i * dx, y(values[i]));
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round,
    );
    final dot = Paint()..color = color;
    for (var i = 0; i < values.length; i++) {
      canvas.drawCircle(
        Offset(values.length == 1 ? size.width / 2 : i * dx, y(values[i])),
        math.min(3.5, 60 / values.length + 1),
        dot,
      );
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) => old.values != values || old.color != color;
}

class _DayStrips extends ConsumerWidget {
  const _DayStrips({required this.entries});
  final List<MoodEntry> entries;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final settings = ref.watch(moodSettingsProvider);
    final by = groupsByDay(entries, customGroups: ref.watch(customMoodGroupsProvider));
    final now = DateTime.now();
    final days = [for (var i = 13; i >= 0; i--) DateTime(now.year, now.month, now.day - i)];
    return SizedBox(
      height: 96,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final d in days)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    for (final g in (by[d] ?? const <String>[]).take(4))
                      Container(
                        height: 14,
                        margin: const EdgeInsets.only(top: 2),
                        decoration: BoxDecoration(
                          color: settings.groupColor(moodGroupByKey(g)!),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    if (by[d] == null)
                      Container(
                        height: 4,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    const SizedBox(height: 4),
                    Text(
                      '${d.day}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontSize: 9,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Sleep quality and activity influences next to the moods logged with
/// them. Descriptive only.
class _SleepActivities extends ConsumerWidget {
  const _SleepActivities({required this.entries});
  final List<MoodEntry> entries;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final es = moodEs(context);
    final groups = ref.watch(customMoodGroupsProvider);
    final meta = ref.watch(moodMetaProvider);
    final rows = <(String, MoodGroup, int)>[];
    final low = entries.where((e) => (e.sleepQuality ?? 3) <= 2).toList();
    final high = entries.where((e) => (e.sleepQuality ?? 3) >= 4).toList();
    if (groupFrequency(low, customGroups: groups).firstOrNull case (final g, final n) when n >= 2) {
      rows.add((es ? 'Con poco descanso' : 'With poor sleep', g, n));
    }
    if (groupFrequency(high, customGroups: groups).firstOrNull case (final g, final n) when n >= 2) {
      rows.add((es ? 'Con buen descanso' : 'With good sleep', g, n));
    }
    final activityIds = {
      for (final (cat, _, _, items) in influenceCategories)
        if (cat == 'activities' || cat == 'wellbeing')
          for (final (id, _, _) in items) id,
    };
    final influences = ref.watch(moodInfluencesProvider(es));
    final shown = {for (final (i, _, _) in influencePairs(entries, meta, customGroups: groups)) i};
    for (final id in activityIds.difference(shown)) {
      final with_ = entries.where((e) => meta[e.id]?.influences.contains(id) ?? false).toList();
      if (groupFrequency(with_, customGroups: groups).firstOrNull case (final g, final n) when n >= 2) {
        rows.add((influenceLabel(id, influences, es: es), g, n));
      }
    }
    if (rows.isEmpty) return const SizedBox.shrink();
    return MoodCard(
      title: tr(context, 'Sleep, wellbeing and activities', 'Sueño, bienestar y actividades'),
      subtitle: tr(
        context,
        'The mood group logged most often with each',
        'El grupo registrado más a menudo con cada uno',
      ),
      child: Column(
        children: [
          for (final (label, g, n) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
                  _GroupPill(g),
                  const SizedBox(width: 8),
                  Text('$n×', style: theme.textTheme.bodySmall),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _HeadmateTrends extends ConsumerWidget {
  const _HeadmateTrends({required this.entries});
  final List<MoodEntry> entries;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final per = perMember(entries, ref.watch(moodMetaProvider));
    final members = ref.watch(allMembersProvider).value ?? const [];
    final prefer = ref.watch(memberNamePreferDisplayProvider);
    if (per.length < 2) return const SizedBox.shrink();
    final rows = per.entries.toList()..sort((a, b) => b.value.$1.compareTo(a.value.$1));
    return MoodCard(
      title: tr(context, 'Headmate trends', 'Tendencias por headmate'),
      child: Column(
        children: [
          for (final r in rows.take(8))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  MoodHeadmateAvatar(r.key, size: 28),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      members
                              .firstWhereOrNull((m) => m.id == r.key)
                              ?.effectiveName(preferDisplayName: prefer) ??
                          tr(context, 'Collective / unattributed', 'Colectivo / sin atribuir'),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  for (final k in r.value.$2)
                    Padding(padding: const EdgeInsets.only(left: 2), child: MoodGlyph(k, size: 20)),
                  const SizedBox(width: 8),
                  Text('${r.value.$1}', style: theme.textTheme.bodySmall),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
