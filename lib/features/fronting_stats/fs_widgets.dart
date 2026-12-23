// Shared pieces for the Fronting Statistics center: sections, comparison
// cells, heatmap, overlap matrix, transition diagram, timeline and charts.
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/rendering.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:prism_plurality/core/router/app_routes.dart';
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/fronting_stats/fs_data.dart';
import 'package:prism_plurality/features/fronting_stats/fs_engine.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/member_avatar.dart';

/// Shares the widget under [key] (a RepaintBoundary) as a PNG.
Future<void> fsShareImage(BuildContext context, GlobalKey key, String name) async {
  try {
    final b = key.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (b == null) return;
    final img = await b.toImage(pixelRatio: 3);
    final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
    if (kIsWeb) return;
    final dir = await getTemporaryDirectory();
    final f = File(p.join(dir.path, '${name.replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '_')}.png'));
    await f.writeAsBytes(bytes);
    await SharePlus.instance.share(ShareParams(files: [XFile(f.path)], subject: name));
  } catch (_) {
    if (context.mounted) PrismToast.show(context, message: tr(context, 'Couldn’t export the image', 'No se pudo exportar la imagen'));
  }
}

/// A titled section. Charts get an "export as image" button.
class FsSection extends StatefulWidget {
  const FsSection({
    super.key,
    required this.title,
    required this.child,
    this.caption,
    this.trailing,
    this.exportName,
    this.padding = const EdgeInsets.fromLTRB(16, 12, 16, 16),
    this.plain = false,
  });
  final String title;
  final String? caption;
  final Widget child;
  final Widget? trailing;
  final String? exportName;
  final EdgeInsets padding;

  /// No surface: a heading over content (used to vary the page rhythm).
  final bool plain;

  @override
  State<FsSection> createState() => _FsSectionState();
}

class _FsSectionState extends State<FsSection> {
  final _key = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final head = Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.title, style: t.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              if (widget.caption != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(widget.caption!, style: t.textTheme.labelSmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
                ),
            ],
          ),
        ),
        ?widget.trailing,
        if (widget.exportName != null)
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: tr(context, 'Export as image', 'Exportar como imagen'),
            icon: Icon(Icons.ios_share, size: 18, color: t.colorScheme.onSurfaceVariant),
            onPressed: () => fsShareImage(context, _key, widget.exportName!),
          ),
      ],
    );
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [head, const SizedBox(height: 12), widget.child],
    );
    final boxed = widget.plain
        ? Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: body)
        : PrismSurface(padding: widget.padding, child: body);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: RepaintBoundary(
        key: _key,
        child: widget.exportName == null
            ? boxed
            : ColoredBox(color: widget.plain ? t.scaffoldBackgroundColor : Colors.transparent, child: boxed),
      ),
    );
  }
}

/// "↑ 2h vs 5h 10m" — neutral colours: a change is information, not a grade.
class FsDelta extends StatelessWidget {
  const FsDelta({super.key, required this.now, required this.before, required this.format});
  final num now;
  final num? before;
  final String Function(num) format;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    if (before == null) return const SizedBox.shrink();
    final diff = now - before!;
    final icon = diff == 0
        ? Icons.remove
        : diff > 0
        ? Icons.arrow_upward
        : Icons.arrow_downward;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 11, color: t.colorScheme.onSurfaceVariant),
        const SizedBox(width: 2),
        Flexible(
          child: Text(
            tr(context, 'prev. ${format(before!)}', 'ant. ${format(before!)}'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.textTheme.labelSmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
          ),
        ),
      ],
    );
  }
}

/// A statistic: label, big value, comparison.
class FsStatCell extends StatelessWidget {
  const FsStatCell({super.key, required this.label, required this.value, this.delta, this.hint, this.onTap});
  final String label;
  final String value;
  final Widget? delta;
  final String? hint;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, maxLines: 2, style: t.textTheme.labelSmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
            const SizedBox(height: 2),
            Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            ?delta,
            if (hint != null)
              Text(hint!, maxLines: 2, style: t.textTheme.labelSmall?.copyWith(color: t.colorScheme.onSurfaceVariant, fontSize: 10)),
          ],
        ),
      ),
    );
  }
}

/// Lays out stat cells in a responsive grid separated by hairlines.
class FsStatGrid extends StatelessWidget {
  const FsStatGrid({super.key, required this.children, this.minCell = 150});
  final List<Widget> children;
  final double minCell;

  @override
  Widget build(BuildContext context) {
    final line = Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.5);
    return LayoutBuilder(
      builder: (context, c) {
        final cols = (c.maxWidth / minCell).floor().clamp(2, 4);
        final rows = <Widget>[];
        for (var i = 0; i < children.length; i += cols) {
          rows.add(
            Container(
              decoration: BoxDecoration(border: i == 0 ? null : Border(top: BorderSide(color: line))),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var j = 0; j < cols; j++)
                      Expanded(
                        child: Container(
                          padding: EdgeInsets.only(left: j == 0 ? 0 : 10),
                          decoration: BoxDecoration(border: j == 0 ? null : Border(left: BorderSide(color: line))),
                          child: i + j < children.length ? children[i + j] : const SizedBox.shrink(),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
      },
    );
  }
}

/// Small avatar for a headmate id.
class FsAvatar extends StatelessWidget {
  const FsAvatar({super.key, required this.member, this.size = 22});
  final Member? member;
  final double size;

  @override
  Widget build(BuildContext context) => MemberAvatar(
    avatarImageData: member?.avatarImageData,
    memberName: member?.name,
    emoji: member?.emoji ?? '',
    customColorEnabled: member?.customColorEnabled ?? false,
    customColorHex: member?.customColorHex,
    size: size,
  );
}

/// A thin labelled bar.
class FsBarRow extends StatelessWidget {
  const FsBarRow({super.key, required this.label, required this.value, required this.fraction, this.color, this.leading, this.onTap});
  final String label;
  final String value;
  final double fraction;
  final Color? color;
  final Widget? leading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 8)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.textTheme.bodySmall)),
                      Text(value, style: t.textTheme.labelMedium),
                    ],
                  ),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                      value: fraction.clamp(0, 1).toDouble(),
                      minHeight: 4,
                      color: color ?? t.colorScheme.primary,
                      backgroundColor: t.colorScheme.surfaceContainerHighest,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A weekday × hour heatmap. [values] has 168 entries (Mon 0h … Sun 23h).
class FsHeatmap extends StatelessWidget {
  const FsHeatmap({super.key, required this.values, required this.color, this.onCell, this.format});
  final List<double> values;
  final Color color;
  final ValueChanged<int>? onCell;
  final String Function(double)? format;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final max = values.fold<double>(0, math.max);
    return LayoutBuilder(
      builder: (context, c) {
        const labelW = 30.0;
        final cell = ((c.maxWidth - labelW) / 24).clamp(6.0, 28.0);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var d = 0; d < 7; d++)
              Row(
                children: [
                  SizedBox(width: labelW, child: Text(fsWeekdayName(context, d + 1, short: true), style: t.textTheme.labelSmall)),
                  for (var h = 0; h < 24; h++)
                    Builder(
                      builder: (context) {
                        final v = values[d * 24 + h];
                        final f = max <= 0 ? 0.0 : v / max;
                        return GestureDetector(
                          onTap: onCell == null ? null : () => onCell!(d * 24 + h),
                          child: Tooltip(
                            message: '${fsWeekdayName(context, d + 1)} ${h.toString().padLeft(2, '0')}:00 · ${format?.call(v) ?? v.round()}',
                            child: Container(
                              width: cell - 2,
                              height: cell - 2,
                              margin: const EdgeInsets.all(1),
                              decoration: BoxDecoration(
                                color: v <= 0
                                    ? t.colorScheme.surfaceContainerHighest.withValues(alpha: 0.6)
                                    : Color.lerp(color.withValues(alpha: 0.18), color, f),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
            const SizedBox(height: 4),
            Row(
              children: [
                const SizedBox(width: labelW),
                for (final h in const [0, 6, 12, 18])
                  SizedBox(width: cell * 6, child: Text('${h.toString().padLeft(2, '0')}:00', style: t.textTheme.labelSmall)),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Text(tr(context, 'Less', 'Menos'), style: t.textTheme.labelSmall),
                const SizedBox(width: 6),
                for (final f in const [0.0, 0.25, 0.5, 0.75, 1.0])
                  Container(
                    width: 14,
                    height: 10,
                    margin: const EdgeInsets.only(right: 3),
                    decoration: BoxDecoration(
                      color: f == 0 ? lookFillOf(context, t.colorScheme.surfaceContainerHighest) : Color.lerp(color.withValues(alpha: 0.18), color, f),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                const SizedBox(width: 3),
                Text(tr(context, 'More', 'Más'), style: t.textTheme.labelSmall),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// Pairwise overlap matrix with avatars on both axes.
class FsMatrix extends StatelessWidget {
  const FsMatrix({super.key, required this.ids, required this.members, required this.time, required this.unit, this.onPair});
  final List<String> ids;
  final Map<String, Member> members;
  final Duration Function(String a, String b) time;
  final String unit;
  final void Function(String a, String b)? onPair;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    var max = Duration.zero;
    for (final a in ids) {
      for (final b in ids) {
        if (a != b && time(a, b) > max) max = time(a, b);
      }
    }
    const cell = 56.0;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const SizedBox(width: cell),
              for (final b in ids) SizedBox(width: cell, child: Center(child: FsAvatar(member: members[b], size: 24))),
            ],
          ),
          const SizedBox(height: 4),
          for (final a in ids)
            Row(
              children: [
                SizedBox(width: cell, child: Center(child: FsAvatar(member: members[a], size: 24))),
                for (final b in ids)
                  Builder(
                    builder: (context) {
                      final d = a == b ? Duration.zero : time(a, b);
                      final f = max.inSeconds == 0 ? 0.0 : d.inSeconds / max.inSeconds;
                      return GestureDetector(
                        onTap: a == b || d == Duration.zero || onPair == null ? null : () => onPair!(a, b),
                        child: Container(
                          width: cell - 4,
                          height: 36,
                          margin: const EdgeInsets.all(2),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: a == b
                                ? Colors.transparent
                                : d == Duration.zero
                                ? t.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5)
                                : Color.lerp(t.colorScheme.primary.withValues(alpha: 0.15), t.colorScheme.primary.withValues(alpha: 0.75), f),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            a == b ? '—' : (d == Duration.zero ? '·' : fsDur(d, unit)),
                            style: t.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Recorded transitions between headmates: nodes on a circle, thicker
/// arrows for more frequently recorded transitions.
class FsTransitionDiagram extends StatelessWidget {
  const FsTransitionDiagram({
    super.key,
    required this.nodes,
    required this.edges,
    required this.colors,
    required this.labels,
    this.selected,
    this.onNode,
  });
  final List<String> nodes;
  final Map<(String, String), int> edges;
  final Map<String, Color> colors;
  final Map<String, String> labels;
  final String? selected;
  final ValueChanged<String>? onNode;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return LayoutBuilder(
      builder: (context, c) {
        final size = math.min(c.maxWidth, 360.0);
        final center = Offset(c.maxWidth / 2, size / 2);
        final r = size / 2 - 34;
        final pos = <String, Offset>{
          for (final (i, n) in nodes.indexed)
            n: center + Offset(math.cos(-math.pi / 2 + i * 2 * math.pi / nodes.length), math.sin(-math.pi / 2 + i * 2 * math.pi / nodes.length)) * (nodes.length == 1 ? 0 : r),
        };
        return SizedBox(
          height: size,
          child: Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _EdgePainter(
                    pos: pos,
                    edges: edges,
                    colors: colors,
                    selected: selected,
                    muted: t.colorScheme.outlineVariant,
                  ),
                ),
              ),
              for (final n in nodes)
                Positioned(
                  left: pos[n]!.dx - 30,
                  top: pos[n]!.dy - 20,
                  width: 60,
                  child: GestureDetector(
                    onTap: onNode == null ? null : () => onNode!(n),
                    child: Column(
                      children: [
                        Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            color: colors[n] ?? t.colorScheme.outline,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: selected == n ? t.colorScheme.onSurface : t.colorScheme.surface,
                              width: selected == n ? 2.5 : 2,
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          labels[n] ?? n,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: t.textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _EdgePainter extends CustomPainter {
  _EdgePainter({required this.pos, required this.edges, required this.colors, required this.selected, required this.muted});
  final Map<String, Offset> pos;
  final Map<(String, String), int> edges;
  final Map<String, Color> colors;
  final String? selected;
  final Color muted;

  @override
  void paint(Canvas canvas, Size size) {
    final max = edges.values.fold<int>(1, math.max);
    for (final e in edges.entries) {
      final (a, b) = e.key;
      final pa = pos[a], pb = pos[b];
      if (pa == null || pb == null || pa == pb) continue;
      final focus = selected == null || selected == a || selected == b;
      final w = 1.0 + 7.0 * e.value / max;
      final col = (colors[a] ?? muted).withValues(alpha: focus ? 0.75 : 0.12);
      // Curve to one side so a→b and b→a don't overlap.
      final mid = (pa + pb) / 2;
      final dir = pb - pa;
      final normal = Offset(-dir.dy, dir.dx) / dir.distance;
      final ctrl = mid + normal * 22;
      final path = Path()
        ..moveTo(pa.dx, pa.dy)
        ..quadraticBezierTo(ctrl.dx, ctrl.dy, pb.dx, pb.dy);
      canvas.drawPath(path, Paint()
        ..color = col
        ..style = PaintingStyle.stroke
        ..strokeWidth = w
        ..strokeCap = StrokeCap.round);
      // Arrow head near b.
      final m = path.computeMetrics().first;
      final tip = m.getTangentForOffset(math.max(0, m.length - 16));
      if (tip != null) {
        final ang = tip.angle;
        final at = tip.position;
        final head = Path()
          ..moveTo(at.dx + math.cos(-ang) * 8, at.dy + math.sin(-ang) * 8)
          ..lineTo(at.dx + math.cos(-ang + 2.5) * 7, at.dy + math.sin(-ang + 2.5) * 7)
          ..lineTo(at.dx + math.cos(-ang - 2.5) * 7, at.dy + math.sin(-ang - 2.5) * 7)
          ..close();
        canvas.drawPath(head, Paint()..color = col);
      }
    }
  }

  @override
  bool shouldRepaint(_EdgePainter o) => o.edges != edges || o.selected != selected || o.pos != pos;
}

/// Simple trend chart (bars or lines) over labelled buckets.
class FsTrendChart extends StatelessWidget {
  const FsTrendChart({
    super.key,
    required this.labels,
    required this.series,
    this.lines = false,
    this.format,
    this.height = 170,
  });
  final List<String> labels;

  /// Each series: colour and one value per label.
  final List<(Color, List<double>)> series;
  final bool lines;
  final String Function(double)? format;
  final double height;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final maxY = series.fold<double>(1, (a, s) => s.$2.fold(a, math.max)) * 1.15;
    final step = (labels.length / 6).ceil().clamp(1, 1000);
    final titles = FlTitlesData(
      topTitles: const AxisTitles(),
      rightTitles: const AxisTitles(),
      leftTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: 40,
          getTitlesWidget: (v, m) => v == m.max || v == 0
              ? const SizedBox.shrink()
              : Text(format?.call(v) ?? v.toStringAsFixed(0), style: t.textTheme.labelSmall),
        ),
      ),
      bottomTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: 20,
          getTitlesWidget: (v, m) {
            final i = v.round();
            if (i < 0 || i >= labels.length || i % step != 0) return const SizedBox.shrink();
            return Text(labels[i], style: t.textTheme.labelSmall);
          },
        ),
      ),
    );
    final grid = FlGridData(
      drawVerticalLine: false,
      getDrawingHorizontalLine: (_) => FlLine(color: t.colorScheme.outlineVariant.withValues(alpha: 0.4), strokeWidth: 1),
    );
    return SizedBox(
      height: height,
      child: lines
          ? LineChart(
              LineChartData(
                minY: 0,
                maxY: maxY,
                gridData: grid,
                titlesData: titles,
                borderData: FlBorderData(show: false),
                lineTouchData: const LineTouchData(enabled: false),
                lineBarsData: [
                  for (final (c, v) in series)
                    LineChartBarData(
                      spots: [for (final (i, y) in v.indexed) FlSpot(i.toDouble(), y)],
                      color: c,
                      barWidth: 2.5,
                      isCurved: true,
                      preventCurveOverShooting: true,
                      dotData: FlDotData(show: v.length < 20),
                    ),
                ],
              ),
            )
          : BarChart(
              BarChartData(
                maxY: maxY,
                gridData: grid,
                titlesData: titles,
                borderData: FlBorderData(show: false),
                barTouchData: const BarTouchData(enabled: false),
                barGroups: [
                  for (var i = 0; i < labels.length; i++)
                    BarChartGroupData(
                      x: i,
                      barsSpace: 2,
                      barRods: [
                        for (final (c, v) in series)
                          BarChartRodData(
                            toY: v[i],
                            color: c,
                            width: (220 / (labels.length * series.length)).clamp(3, 18).toDouble(),
                            borderRadius: BorderRadius.circular(2),
                          ),
                      ],
                    ),
                ],
              ),
            ),
    );
  }
}

/// Opens the recorded session (where it can be edited).
void fsOpenSession(BuildContext context, String id) => context.push(AppRoutePaths.session(id));

/// Sheet listing runs (e.g. from a heatmap cell), each opening its session.
Future<void> fsShowRuns(
  BuildContext context, {
  required String title,
  required List<FsRun> runs,
  required Map<String, Member> members,
  String unit = 'auto',
  List<FsSwitch> switches = const [],
}) => PrismSheet.show(
  context: context,
  title: title,
  builder: (ctx) {
    final t = Theme.of(ctx);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (switches.isNotEmpty) ...[
          TrackerLabel(tr(ctx, 'Switches (${switches.length})', 'Cambios (${switches.length})')),
          for (final s in switches.take(30))
            PrismListRow(
              dense: true,
              leading: const Icon(Icons.swap_horiz, size: 18),
              title: Text(
                '${s.before.isEmpty ? tr(ctx, 'Unrecorded', 'Sin registrar') : s.before.map((m) => fsMemberName(members[m])).join(', ')} → ${s.after.map((m) => fsMemberName(members[m])).join(', ')}',
                maxLines: 2,
              ),
              subtitle: Text(fsDate(ctx, s.at, time: true)),
            ),
        ],
        TrackerLabel(tr(ctx, 'Fronting logs (${runs.length})', 'Registros (${runs.length})')),
        if (runs.isEmpty) Text(tr(ctx, 'Nothing recorded here.', 'Nada registrado aquí.'), style: t.textTheme.bodySmall),
        for (final r in runs.take(60))
          PrismListRow(
            dense: true,
            leading: FsAvatar(member: members[r.memberId]),
            title: Text(fsMemberName(members[r.memberId])),
            subtitle: Text('${fsDate(ctx, r.start, time: true)} – ${fsDate(ctx, r.end, time: true)} · ${fsDur(r.length, unit)}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.of(ctx).pop();
              fsOpenSession(context, r.sessionIds.first);
            },
          ),
        if (runs.length > 60)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(tr(ctx, '${runs.length - 60} more not shown', '${runs.length - 60} más sin mostrar'), style: t.textTheme.labelSmall),
          ),
      ],
    );
  },
);
