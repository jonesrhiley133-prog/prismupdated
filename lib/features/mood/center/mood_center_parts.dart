import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';

import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/domain/models/mood_entry.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/mood/center/mood_center_data.dart';
import 'package:prism_plurality/features/mood/center/mood_center_stats.dart';
import 'package:prism_plurality/features/mood/center/mood_center_widgets.dart';
import 'package:prism_plurality/features/mood/center/mood_check_in.dart';
import 'package:prism_plurality/features/mood/data/emotion_library.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Building blocks shared by the Mood Center tabs.

/// A section heading with an optional trailing control.
class MoodSectionTitle extends StatelessWidget {
  const MoodSectionTitle(this.text, {super.key, this.trailing, this.subtitle});
  final String text;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(text, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
              if (subtitle != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    subtitle!,
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ),
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}

/// "View All >" style text link.
class MoodLink extends StatelessWidget {
  const MoodLink(this.label, {super.key, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.primary;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: Theme.of(context).textTheme.labelLarge?.copyWith(color: c)),
            Icon(Icons.chevron_right, size: 18, color: c),
          ],
        ),
      ),
    );
  }
}

/// A horizontally scrolling row of single-choice pills.
class MoodPillRow<T> extends StatelessWidget {
  const MoodPillRow({super.key, required this.items, required this.selected, required this.onChanged});
  final List<(T, String)> items;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final (v, label) in items)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: MoodPill(label: label, selected: v == selected, onTap: () => onChanged(v)),
          ),
      ],
    ),
  );
}

class MoodStatCard extends StatelessWidget {
  const MoodStatCard({
    required this.lead,
    required this.value,
    required this.label,
    this.delta,
    this.decimals = 0,
    this.note,
  });
  final Widget lead;
  final String value;
  final String label;
  final double? delta;
  final int decimals;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final d = delta;
    final up = (d ?? 0) >= 0;
    final c = up ? const Color(0xFF5FD38D) : const Color(0xFFF08A7A);
    return MoodPanel(
      padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: SizedBox(
              width: 132,
              child: Row(
                children: [
                  lead,
                  const SizedBox(width: 8),
                  Text(
                    value,
                    maxLines: 1,
                    softWrap: false,
                    style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const Spacer(),
                  if (d != null && d != 0)
                    Text(
                      '${up ? '↑' : '↓'} ${up ? '+' : '−'}${d.abs().toStringAsFixed(decimals)}',
                      style: theme.textTheme.labelSmall?.copyWith(color: c, fontWeight: FontWeight.w600),
                    )
                  else if (note != null)
                    Flexible(
                      child: Text(
                        note!,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(label, style: theme.textTheme.bodyMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}

/// Mood level (1–7) over a date range, as a curve or bars. For a single
/// day each check-in is a point; otherwise each day's average.
class MoodTimeChart extends StatelessWidget {
  const MoodTimeChart({
    super.key,
    required this.entries,
    required this.meta,
    required this.from,
    required this.to,
    this.bars = false,
  });
  final List<MoodEntry> entries;
  final Map<String, MoodMeta> meta;
  final DateTime from;
  final DateTime to;
  final bool bars;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final oneDay = to.difference(from).inHours <= 24;
    final days = math.max(1, to.difference(from).inDays);
    final points = oneDay
        ? [
            for (final e in [...entries]..sort((a, b) => a.recordedAt.compareTo(b.recordedAt)))
              (
                e.recordedAt.toLocal().hour + e.recordedAt.toLocal().minute / 60,
                entryLevel(e, meta[e.id]).toDouble(),
              ),
          ]
        : [for (final (d, v) in levelByDay(entries, meta)) (d.difference(from).inHours / 24.0, v)];
    final maxX = oneDay ? 24.0 : (days - 1).toDouble();
    String xLabel(double v) => oneDay
        ? '${v.round().toString().padLeft(2, '0')}:00'
        : DateFormat('M/d').format(DateTime(from.year, from.month, from.day + v.round()));
    final grid = FlGridData(
      drawVerticalLine: false,
      horizontalInterval: 1,
      getDrawingHorizontalLine: (_) =>
          FlLine(color: theme.colorScheme.onSurface.withValues(alpha: 0.08), strokeWidth: 1),
    );
    final titles = FlTitlesData(
      topTitles: const AxisTitles(),
      rightTitles: const AxisTitles(),
      leftTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          interval: 1,
          reservedSize: 30,
          getTitlesWidget: (v, _) => v < 1 || v > 7 || v != v.roundToDouble()
              ? const SizedBox.shrink()
              : Text(moodLevel(v.round()).emoji, style: const TextStyle(fontSize: 16)),
        ),
      ),
      bottomTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: 24,
          interval: math.max(1, maxX / 4).toDouble(),
          getTitlesWidget: (v, meta) => Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(xLabel(v), style: theme.textTheme.labelMedium),
          ),
        ),
      ),
    );
    if (bars) {
      return BarChart(
        BarChartData(
          minY: 0,
          maxY: 7,
          gridData: grid,
          borderData: FlBorderData(show: false),
          titlesData: titles.copyWith(
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 24,
                getTitlesWidget: (v, _) {
                  final i = v.round();
                  final step = math.max(1, (points.length / 5).ceil());
                  if (i >= points.length || i % step != 0) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(xLabel(points[i].$1), style: theme.textTheme.labelSmall),
                  );
                },
              ),
            ),
          ),
          barGroups: [
            for (final (i, p) in points.indexed)
              BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: p.$2,
                    width: math.max(3, math.min(14, 220 / math.max(1, points.length))),
                    color: moodLevel(p.$2.round()).color,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ],
              ),
          ],
        ),
      );
    }
    final spots = [for (final (x, y) in points) FlSpot(x, double.parse(y.toStringAsFixed(2)))];
    return LineChart(
      LineChartData(
        minX: 0,
        maxX: maxX,
        minY: 0.6,
        maxY: 7.4,
        gridData: grid,
        borderData: FlBorderData(show: false),
        titlesData: titles,
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipItems: (ss) => [
              for (final s in ss)
                LineTooltipItem(
                  '${xLabel(s.x)}\n${moodLevel(s.y.round()).emoji} ${s.y.toStringAsFixed(1)}',
                  theme.textTheme.labelMedium!,
                ),
            ],
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: spots.length > 2,
            preventCurveOverShooting: true,
            barWidth: 3,
            color: const Color(0xFFB4A6FF),
            dotData: FlDotData(
              show: spots.length <= 60,
              getDotPainter: (spot, _, _, _) =>
                  FlDotCirclePainter(radius: 5, color: moodLevel(spot.y.round()).color, strokeWidth: 0),
            ),
          ),
        ],
      ),
    );
  }
}

class MoodDistributionCard extends StatelessWidget {
  const MoodDistributionCard({super.key, required this.entries, required this.meta, this.wide = false});
  final bool wide;
  final List<MoodEntry> entries;
  final Map<String, MoodMeta> meta;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final es = moodEs(context);
    final dist = levelDistribution(entries, meta);
    final top = dist.take(5).toList();
    final other = dist.skip(5).fold<int>(0, (n, e) => n + e.$2);
    final total = entries.length;
    final rows = <(String, Color, int)>[
      for (final (l, n) in top) (moodLevel(l).label(es), moodLevel(l).color, n),
      if (other > 0) (tr(context, 'Other', 'Otros'), const Color(0xFF5B9BF0), other),
    ];
    return MoodPanel(
      padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            tr(context, 'Mood distribution', 'Distribución'),
            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          Builder(
            builder: (context) {
              final donut = SizedBox(
                width: 104,
                height: 104,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    PieChart(
                      PieChartData(
                        sectionsSpace: 0,
                        centerSpaceRadius: 28,
                        startDegreeOffset: -90,
                        sections: total == 0
                            ? [
                                PieChartSectionData(
                                  value: 1,
                                  radius: 16,
                                  showTitle: false,
                                  color: theme.colorScheme.onSurface.withValues(alpha: 0.08),
                                ),
                              ]
                            : [
                                for (final (_, c, n) in rows)
                                  PieChartSectionData(
                                    value: n.toDouble(),
                                    radius: 16,
                                    showTitle: false,
                                    color: c,
                                  ),
                              ],
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$total',
                          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(tr(context, 'Entries', 'Registros'), style: theme.textTheme.labelSmall),
                      ],
                    ),
                  ],
                ),
              );
              final legend = Column(
                children: [
                  for (final (label, c, n) in rows)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(color: c, shape: BoxShape.circle),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              label,
                              style: theme.textTheme.labelMedium,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            '${(n * 100 / math.max(1, total)).round()}% ($n)',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              );
              return wide
                  ? Row(
                      children: [
                        donut,
                        const SizedBox(width: 24),
                        Expanded(child: legend),
                      ],
                    )
                  : Column(children: [donut, const SizedBox(height: 10), legend]);
            },
          ),
        ],
      ),
    );
  }
}

class MoodCheckInRow extends ConsumerWidget {
  const MoodCheckInRow({
    super.key,
    required this.entry,
    this.onTap,
    this.onLongPress,
    this.selected = false,
    this.timeOnly = false,
    this.showEmotion = false,
  });
  final MoodEntry entry;

  /// Defaults to opening the check-in for editing.
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool selected;

  /// Show only the time (for lists already grouped by day).
  final bool timeOnly;

  /// Name the main emotion and headmate under the level.
  final bool showEmotion;

  static IconData _catIcon(String cat) => switch (cat) {
    'daily' => Icons.school_outlined,
    'social' => Icons.groups_outlined,
    'environment' => Icons.place_outlined,
    'wellbeing' => Icons.favorite_outline,
    'activities' => Icons.directions_run,
    'system' => Icons.diversity_3_outlined,
    _ => Icons.label_outline,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final es = moodEs(context);
    final meta = ref.watch(moodMetaProvider)[entry.id];
    final influences = ref.watch(moodInfluencesProvider(es));
    final level = moodLevel(entryLevel(entry, meta));
    final t = entry.recordedAt.toLocal();
    final now = DateTime.now();
    final sameDay = t.year == now.year && t.month == now.month && t.day == now.day;
    final p = primaryEmotion(entry, meta);
    String? who;
    if (showEmotion && entry.memberId != null) {
      final prefer = ref.watch(memberNamePreferDisplayProvider);
      final m = (ref.watch(allMembersProvider).value ?? const <Member>[]).firstWhereOrNull(
        (m) => m.id == entry.memberId,
      );
      who = m?.effectiveName(preferDisplayName: prefer);
    }
    final when = [
      if (!timeOnly) sameDay ? tr(context, 'Today', 'Hoy') : DateFormat('EEE d MMM').format(t),
      DateFormat.jm().format(t),
      ?who,
    ].join(' · ');
    final tags = <(IconData, String)>[
      for (final id in (meta?.influences ?? const <String>[]).take(3))
        (
          _catIcon(influences.firstWhereOrNull((i) => i.id == id)?.category ?? ''),
          influenceLabel(id, influences, es: es),
        ),
    ];
    if (p != null && (showEmotion || tags.isEmpty)) {
      tags.insert(0, (Icons.favorite_outline, emotionLabel(p)));
    }
    final emo = p == null ? null : (quickEmotionIcons[p] ?? moodEmoji(p));
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap ?? () => showMoodCheckIn(context, editing: entry),
          onLongPress: onLongPress,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              color: selected
                  ? theme.colorScheme.primary.withValues(alpha: 0.14)
                  : theme.colorScheme.onSurface.withValues(alpha: 0.04),
              border: Border.all(
                color: selected
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurface.withValues(alpha: 0.10),
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                MoodFace7(level.value, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  flex: 4,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              level.label(es),
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                            ),
                          ),
                          if (meta?.isPrivate ?? false) ...[
                            const SizedBox(width: 4),
                            Icon(Icons.lock_outline, size: 13, color: theme.colorScheme.onSurfaceVariant),
                          ],
                        ],
                      ),
                      Text(
                        when,
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  flex: 6,
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final (i, (icon, label)) in tags.take(3).indexed)
                        MoodPill(
                          dense: true,
                          leading: i == 0 && emo != null && showEmotion
                              ? Text(emo, style: const TextStyle(fontSize: 13))
                              : Icon(icon, size: 14),
                          label: label,
                        ),
                    ],
                  ),
                ),
                Icon(
                  selected ? Icons.check_circle : Icons.chevron_right,
                  color: selected ? theme.colorScheme.primary : theme.colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
