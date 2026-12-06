import 'dart:math' as math;

import 'package:prism_plurality/shared/ui_kit.dart';

/// One x-axis group of a paired bar chart.
class BarGroup {
  const BarGroup(this.label, this.values);
  final String label;
  final List<int> values;
}

/// Grouped vertical bars (e.g. income vs spending per month) with a y axis.
/// Every value comes from records; an empty series draws nothing.
class FinBarChart extends StatelessWidget {
  const FinBarChart({
    super.key,
    required this.groups,
    required this.colors,
    required this.legend,
    required this.format,
    required this.semanticSummary,
    this.height = 190,
  });

  final List<BarGroup> groups;
  final List<Color> colors;
  final List<String> legend;
  final String Function(int cents) format;
  final String semanticSummary;
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label: semanticSummary,
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: height,
            child: CustomPaint(
              painter: _BarPainter(
                groups: groups,
                colors: colors,
                format: format,
                text: theme.textTheme.labelSmall!.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                grid: theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 16,
            children: [
              for (var i = 0; i < legend.length; i++)
                _LegendDot(color: colors[i], label: legend[i]),
            ],
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
      const SizedBox(width: 6),
      Text(label, style: Theme.of(context).textTheme.labelMedium),
    ],
  );
}

class _BarPainter extends CustomPainter {
  _BarPainter({
    required this.groups,
    required this.colors,
    required this.format,
    required this.text,
    required this.grid,
  });

  final List<BarGroup> groups;
  final List<Color> colors;
  final String Function(int) format;
  final TextStyle text;
  final Color grid;

  TextPainter _tp(String s) => TextPainter(
    text: TextSpan(text: s, style: text),
    textDirection: TextDirection.ltr,
  )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    if (groups.isEmpty) return;
    var maxV = 0;
    for (final g in groups) {
      for (final v in g.values) {
        maxV = math.max(maxV, v);
      }
    }
    final step = _niceStep(maxV <= 0 ? 100 : maxV / 4);
    final top = step * 4;
    final labels = [
      for (var i = 0; i <= 4; i++) _tp(format((step * i).round())),
    ];
    final leftW = labels.map((l) => l.width).reduce(math.max) + 6;
    final bottomH = _tp('M').height + 6;
    final chartH = size.height - bottomH;
    final chartW = size.width - leftW;
    final gp = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      final y = chartH - chartH * i / 4;
      canvas.drawLine(Offset(leftW, y), Offset(size.width, y), gp);
      labels[i].paint(canvas, Offset(0, y - labels[i].height / 2));
    }
    final gw = chartW / groups.length;
    final series = groups.first.values.length;
    final bw = math.min(14.0, gw * 0.7 / series);
    for (var g = 0; g < groups.length; g++) {
      final cx = leftW + gw * g + gw / 2;
      final startX = cx - bw * series / 2 - (series - 1);
      for (var s = 0; s < series; s++) {
        final v = groups[g].values[s];
        if (v <= 0) continue;
        final h = chartH * (v / top);
        final x = startX + s * (bw + 2);
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTWH(x, chartH - h, bw, h),
            topLeft: const Radius.circular(5),
            topRight: const Radius.circular(5),
          ),
          Paint()..color = colors[s % colors.length],
        );
      }
      final l = _tp(groups[g].label);
      l.paint(canvas, Offset(cx - l.width / 2, chartH + 4));
    }
  }

  static double _niceStep(double raw) {
    final mag = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
    final n = raw / mag;
    final f = n <= 1
        ? 1
        : n <= 2
        ? 2
        : n <= 2.5
        ? 2.5
        : n <= 5
        ? 5
        : 10;
    return f * mag;
  }

  @override
  bool shouldRepaint(_BarPainter old) =>
      old.groups != groups || old.text != text || old.colors != colors;
}

/// A donut with a centre caption.
class FinDonut extends StatelessWidget {
  const FinDonut({
    super.key,
    required this.values,
    required this.colors,
    required this.center,
    required this.caption,
    required this.semanticSummary,
    this.size = 140,
  });

  final List<int> values;
  final List<Color> colors;
  final String center;
  final String caption;
  final String semanticSummary;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label: semanticSummary,
      excludeSemantics: true,
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _DonutPainter(
            values,
            colors,
            theme.colorScheme.surfaceContainerHighest,
          ),
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(size * 0.2),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FittedBox(
                    child: Text(
                      center,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    caption,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: theme.textTheme.labelSmall,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.values, this.colors, this.track);
  final List<int> values;
  final List<Color> colors;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.16;
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      size.width - stroke,
      size.height - stroke,
    );
    final total = values.fold<int>(0, (a, b) => a + math.max(0, b));
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = track
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    if (total <= 0) return;
    var start = -math.pi / 2;
    for (var i = 0; i < values.length; i++) {
      final v = math.max(0, values[i]);
      if (v == 0) continue;
      final sweep = math.pi * 2 * v / total;
      canvas.drawArc(
        rect,
        start,
        math.max(0.0, sweep - 0.02),
        false,
        Paint()
          ..color = colors[i % colors.length]
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) =>
      old.values != values || old.colors != colors;
}

/// A single-series line (balances over time).
class FinLineChart extends StatelessWidget {
  const FinLineChart({
    super.key,
    required this.points,
    required this.color,
    required this.semanticSummary,
    this.height = 120,
  });

  final List<int> points;
  final Color color;
  final String semanticSummary;
  final double height;

  @override
  Widget build(BuildContext context) => Semantics(
    label: semanticSummary,
    excludeSemantics: true,
    child: SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _LinePainter(
          points,
          color,
          Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.4),
        ),
      ),
    ),
  );
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.points, this.color, this.grid);
  final List<int> points;
  final Color color;
  final Color grid;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final lo = points.reduce(math.min), hi = points.reduce(math.max);
    final span = (hi - lo) == 0 ? 1 : hi - lo;
    final gp = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var i = 0; i <= 2; i++) {
      final y = size.height * i / 2;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gp);
    }
    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final x = size.width * i / (points.length - 1);
      final y = size.height - 4 - (size.height - 8) * (points[i] - lo) / span;
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.points != points || old.color != color;
}

/// A rounded progress bar with an optional percent label.
class FinProgress extends StatelessWidget {
  const FinProgress({
    super.key,
    required this.fraction,
    this.color,
    this.showPercent = true,
  });

  final double fraction;
  final Color? color;
  final bool showPercent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = color ?? theme.colorScheme.primary;
    final f = fraction.clamp(0.0, 1.0);
    return Row(
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: f,
              minHeight: 8,
              color: c,
              backgroundColor: theme.colorScheme.surfaceContainerHighest,
            ),
          ),
        ),
        if (showPercent) ...[
          const SizedBox(width: 8),
          Text(
            '${(fraction * 100).round()}%',
            style: theme.textTheme.labelMedium,
          ),
        ],
      ],
    );
  }
}

/// A progress ring (savings goal "ring" style).
class FinRing extends StatelessWidget {
  const FinRing({
    super.key,
    required this.fraction,
    this.color,
    this.size = 56,
    this.showLabel = true,
  });

  final double fraction;
  final bool showLabel;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _DonutPainter(
          [
            (fraction.clamp(0, 1) * 1000).round(),
            ((1 - fraction.clamp(0, 1)) * 1000).round(),
          ],
          [color ?? theme.colorScheme.primary, Colors.transparent],
          theme.colorScheme.surfaceContainerHighest,
        ),
        child: showLabel
            ? Center(
                child: Text(
                  '${(fraction * 100).round()}%',
                  style: theme.textTheme.labelMedium,
                ),
              )
            : null,
      ),
    );
  }
}
