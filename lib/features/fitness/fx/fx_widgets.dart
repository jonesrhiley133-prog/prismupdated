// Shared pieces for the Fitness tabs: section headers, rows, charts that
// stay inside their card, the workout tile and the rest/interval timer.
import 'dart:async';
import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import 'package:prism_plurality/features/fitness/fx/fx_data.dart';
import 'package:prism_plurality/features/fitness/utils/fitness.dart';
import 'package:prism_plurality/features/fitness/views/fitness_editors.dart';
import 'package:prism_plurality/features/mood/widgets/mood_level.dart';
import 'package:prism_plurality/features/prism_social/social_share.dart';
import 'package:prism_plurality/features/work/center/work_widgets.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

String fxDate(BuildContext c, DateTime d, {bool time = false, bool year = false}) {
  final loc = Localizations.localeOf(c).toLanguageTag();
  final f = year ? DateFormat.yMMMd(loc) : DateFormat.MMMEd(loc);
  return time ? f.add_jm().format(d) : f.format(d);
}

/// Short weekday name; 2024-01-01 was a Monday, so DateTime(2024, 1, d)
/// is weekday d.
String fxWeekdayShort(String loc, DateTime d) => DateFormat.E(loc).format(d);

String fxNum(num v, {int decimals = 1}) =>
    v is int || v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(decimals);

class FxSection extends StatelessWidget {
  const FxSection({super.key, required this.title, required this.child, this.trailing, this.icon});
  final String title;
  final Widget child;
  final Widget? trailing;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8, left: 2),
            child: Row(
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 18, color: t.colorScheme.primary),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text(title, style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                ),
                ?trailing,
              ],
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// Label left, value right, optional hint underneath.
class FxRow extends StatelessWidget {
  const FxRow({super.key, required this.label, required this.value, this.hint, this.icon, this.onTap});
  final String label;
  final String value;
  final String? hint;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final row = LayoutBuilder(
      builder: (context, box) => _row(context, t, box.maxWidth.isFinite ? box.maxWidth * 0.5 : 200),
    );
    return onTap == null ? row : InkWell(onTap: onTap, borderRadius: prismCorners(context, 8), child: row);
  }

  Widget _row(BuildContext context, ThemeData t, double maxValue) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 18, color: t.colorScheme.onSurfaceVariant),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: t.textTheme.bodyMedium),
                if (hint != null)
                  Text(hint!, style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          // Up to half the row for the value, right-aligned.
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxValue),
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: t.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          if (onTap != null) Icon(Icons.chevron_right, size: 18, color: t.colorScheme.onSurfaceVariant),
        ],
      ),
    );
  }
}

class FxEmpty extends StatelessWidget {
  const FxEmpty(this.text, {super.key, this.icon = Icons.info_outline});
  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return PrismSurface(
      child: Row(
        children: [
          Icon(icon, size: 20, color: t.colorScheme.onSurfaceVariant),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text, style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant)),
          ),
        ],
      ),
    );
  }
}

/// Bar chart (totals) or line chart (readings) that always fits its card.
/// Days without a value are left out rather than drawn as zero.
class FxChart extends StatelessWidget {
  const FxChart({
    super.key,
    required this.points,
    required this.unit,
    this.line = false,
    this.format,
    this.height = 170,
  });
  final List<(DateTime, double)> points;
  final String unit;
  final bool line;
  final String Function(double)? format;
  final double height;

  String _f(double v) => format?.call(v) ?? fxNum(v);

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final c = t.colorScheme;
    final loc = Localizations.localeOf(context).toLanguageTag();
    String label(int i) => DateFormat.Md(loc).format(points[i].$1);
    final lo0 = points.fold<double>(double.infinity, (m, p) => math.min(m, p.$2));
    final hi0 = points.fold<double>(0, (m, p) => math.max(m, p.$2));
    double bottom, top, step;
    if (line) {
      final span = math.max(hi0 - lo0, hi0.abs() * 0.05 + 0.5);
      final raw = span * 1.4 / 4;
      final mag = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
      step = [1, 2, 2.5, 5, 10].map((m) => m * mag).firstWhere((s) => s >= raw, orElse: () => 10 * mag);
      bottom = ((lo0 - span * 0.2) / step).floor() * step;
      top = bottom + step * 4;
      while (top < hi0) {
        top += step;
      }
    } else {
      final raw = hi0 * 1.15 / 4;
      if (raw <= 0) {
        step = 1;
      } else {
        final mag = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
        step = [1, 2, 2.5, 5, 10].map((m) => m * mag).firstWhere((s) => s >= raw, orElse: () => 10 * mag);
      }
      if (step < 1 && points.every((p) => p.$2 == p.$2.roundToDouble())) step = 1;
      bottom = 0;
      top = math.max(step, (hi0 * 1.1 / step).ceil() * step);
    }
    String y(double v) => step < 1 ? v.toStringAsFixed(step < 0.1 ? 2 : 1) : fxNum(v);
    final ticks = [for (var v = bottom; v <= top + 1e-9; v += step) y(v)];
    final reserve = workAxisReserve(context, ticks);
    final avg = points.isEmpty ? 0.0 : points.fold<double>(0, (s, p) => s + p.$2) / points.length;
    final titles = FlTitlesData(
      topTitles: const AxisTitles(),
      rightTitles: const AxisTitles(),
      leftTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: reserve,
          interval: step,
          getTitlesWidget: (v, meta) => v > meta.max + 1e-9 || v < meta.min - 1e-9
              ? const SizedBox.shrink()
              : Text(y(v), maxLines: 1, style: t.textTheme.labelSmall),
        ),
      ),
      bottomTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
    );
    final grid = FlGridData(
      drawVerticalLine: false,
      horizontalInterval: step,
      getDrawingHorizontalLine: (_) => FlLine(color: c.onSurface.withValues(alpha: 0.08), strokeWidth: 1),
    );
    final avgLine = ExtraLinesData(
      horizontalLines: [
        HorizontalLine(y: avg, color: c.onSurfaceVariant, strokeWidth: 1, dashArray: [4, 4]),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WorkChartFrame(
          height: height,
          count: points.length,
          minSlot: 4,
          labelWidth: 40,
          builder: (context, width, every) {
            Widget bottomLabel(double v, TitleMeta _) {
              final i = v.round();
              if ((v - i).abs() > 0.01 || i < 0 || i >= points.length || i % every != 0) {
                return const SizedBox.shrink();
              }
              return Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(label(i), maxLines: 1, style: t.textTheme.labelSmall),
              );
            }

            final bt = titles.copyWith(
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 22,
                  interval: 1,
                  getTitlesWidget: bottomLabel,
                ),
              ),
            );
            if (line) {
              return LineChart(
                LineChartData(
                  minY: bottom,
                  maxY: top,
                  minX: -0.3,
                  maxX: points.length - 0.7,
                  borderData: FlBorderData(show: false),
                  gridData: grid,
                  extraLinesData: avgLine,
                  titlesData: bt,
                  lineTouchData: LineTouchData(
                    touchTooltipData: LineTouchTooltipData(
                      fitInsideHorizontally: true,
                      fitInsideVertically: true,
                      getTooltipItems: (spots) => [
                        for (final s in spots)
                          LineTooltipItem(
                            '${label(s.x.round())}\n${_f(s.y)} $unit',
                            t.textTheme.labelMedium!,
                          ),
                      ],
                    ),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      spots: [for (final (i, p) in points.indexed) FlSpot(i.toDouble(), p.$2)],
                      color: c.primary,
                      barWidth: 2.5,
                      isCurved: false,
                      dotData: FlDotData(show: points.length <= 31),
                    ),
                  ],
                ),
              );
            }
            final slot = (width - reserve) / math.max(1, points.length);
            final barW = (slot * 0.6).clamp(3.0, 20.0);
            return BarChart(
              BarChartData(
                minY: 0,
                maxY: top,
                borderData: FlBorderData(show: false),
                gridData: grid,
                extraLinesData: avgLine,
                titlesData: bt,
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    fitInsideHorizontally: true,
                    fitInsideVertically: true,
                    getTooltipItem: (g, _, _, _) => BarTooltipItem(
                      '${label(g.x)}\n${_f(points[g.x].$2)} $unit',
                      t.textTheme.labelMedium!,
                    ),
                  ),
                ),
                barGroups: [
                  for (final (i, p) in points.indexed)
                    BarChartGroupData(
                      x: i,
                      barRods: [
                        BarChartRodData(
                          toY: p.$2.clamp(0, top),
                          width: barW,
                          color: c.primary,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ],
                    ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 6),
        Text(
          tr(context, 'Dashed line: average ${_f(avg)} $unit', 'Línea discontinua: media ${_f(avg)} $unit'),
          style: t.textTheme.labelSmall?.copyWith(color: c.onSurfaceVariant),
        ),
      ],
    );
  }
}

/// One finished workout.
class FxWorkoutTile extends ConsumerWidget {
  const FxWorkoutTile({super.key, required this.workout, this.showDate = true});
  final TrackerRecord workout;
  final bool showDate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final w = workout;
    final who = memberNameFor(ref, w.memberId);
    final d = fxWhen(w);
    final mood = w.integer(FitField.moodAfter);
    final sets = workoutSets(w);
    final title = fxWorkoutTitle(context, ref, w);
    final meta = [
      if (showDate) fxDate(context, d, time: true) else DateFormat.jm().format(d),
      if (workoutMinutes(w) > 0) '${workoutMinutes(w)} min',
      if (workoutKm(w) > 0) '${workoutKm(w).toStringAsFixed(1)} km',
      if (w.integer(FitField.effort) != null)
        tr(context, 'effort ${w.integer(FitField.effort)}/10', 'esfuerzo ${w.integer(FitField.effort)}/10'),
      if (sets.isNotEmpty) tr(context, '${sets.length} exercises', '${sets.length} ejercicios'),
    ].join(' · ');
    final origin = w.flag('imported')
        ? tr(
            context,
            'Imported from ${w.str('source') ?? 'a health app'}',
            'Importado de ${w.str('source') ?? 'una app de salud'}',
          )
        : tr(context, 'Logged in Prism', 'Registrado en Prism');
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: PrismSurface(
        onTap: () => showWorkoutEditor(context, editing: w),
        child: Row(
          children: [
            Icon(
              w.flag('imported') ? Icons.sync_alt : Icons.edit_note,
              size: 20,
              color: t.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: t.textTheme.titleSmall),
                  Text(meta, style: t.textTheme.bodySmall),
                  Text(
                    [origin, who ?? tr(context, 'Shared body', 'Cuerpo compartido')].join(' · '),
                    style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            if (mood != null) MoodFace(level: mood, size: 26),
            ShareToSocialButton(
              title: title,
              source: tr(context, 'Workout', 'Entrenamiento'),
              details: [
                (tr(context, 'Date', 'Fecha'), fxDate(context, d, year: true)),
                if (workoutMinutes(w) > 0) (tr(context, 'Duration', 'Duración'), '${workoutMinutes(w)} min'),
                if (workoutKm(w) > 0)
                  (tr(context, 'Distance', 'Distancia'), '${workoutKm(w).toStringAsFixed(1)} km'),
                if (sets.isNotEmpty) (tr(context, 'Exercises', 'Ejercicios'), '${sets.length}'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- timers

Future<void> showFxTimer(BuildContext context, {int? restSeconds}) => PrismSheet.show<void>(
  context: context,
  title: tr(context, 'Timer', 'Temporizador'),
  builder: (_) => _FxTimer(restSeconds: restSeconds),
);

class _FxTimer extends ConsumerStatefulWidget {
  const _FxTimer({this.restSeconds});
  final int? restSeconds;
  @override
  ConsumerState<_FxTimer> createState() => _FxTimerState();
}

class _FxTimerState extends ConsumerState<_FxTimer> {
  String _mode = 'rest';
  late int _rest = widget.restSeconds ?? ref.read(fxSettingsProvider).restSeconds;
  late int _work = ref.read(fxSettingsProvider).intervalWork;
  late int _off = ref.read(fxSettingsProvider).intervalRest;
  late int _rounds = ref.read(fxSettingsProvider).intervalRounds;
  Timer? _timer;
  DateTime? _endsAt;
  Duration? _pausedLeft;
  int _round = 1;
  bool _working = true;
  bool _done = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  int get _phaseSeconds => _mode == 'rest' ? _rest : (_working ? _work : _off);

  void _start() {
    _timer?.cancel();
    _done = false;
    _endsAt = DateTime.now().add(_pausedLeft ?? Duration(seconds: _phaseSeconds));
    _pausedLeft = null;
    _timer = Timer.periodic(const Duration(milliseconds: 250), (_) => _tick());
    setState(() {});
  }

  void _tick() {
    if (!mounted || _endsAt == null) return;
    if (DateTime.now().isBefore(_endsAt!)) return setState(() {});
    HapticFeedback.heavyImpact();
    SystemSound.play(SystemSoundType.alert);
    if (_mode == 'intervals') {
      if (_working && _off > 0) {
        _working = false;
      } else if (_round < _rounds) {
        _round++;
        _working = true;
      } else {
        return _finish();
      }
      _endsAt = DateTime.now().add(Duration(seconds: _phaseSeconds));
      return setState(() {});
    }
    _finish();
  }

  void _finish() {
    _timer?.cancel();
    setState(() {
      _endsAt = null;
      _done = true;
      _round = 1;
      _working = true;
    });
  }

  void _pause() {
    _timer?.cancel();
    setState(() {
      _pausedLeft = _endsAt!.difference(DateTime.now());
      _endsAt = null;
    });
  }

  void _reset() {
    _timer?.cancel();
    setState(() {
      _endsAt = null;
      _pausedLeft = null;
      _round = 1;
      _working = true;
      _done = false;
    });
  }

  Widget _stepper(
    String label,
    int value,
    int step,
    int min,
    int max,
    ValueChanged<int> on, {
    String unit = 's',
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          PrismIconButton(
            icon: Icons.remove,
            tooltip: '-',
            onPressed: () => on((value - step).clamp(min, max)),
          ),
          SizedBox(
            width: 64,
            child: Text(
              unit == 's' ? fxClock(Duration(seconds: value)) : '$value',
              textAlign: TextAlign.center,
            ),
          ),
          PrismIconButton(icon: Icons.add, tooltip: '+', onPressed: () => on((value + step).clamp(min, max))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final running = _endsAt != null;
    final idle = !running && _pausedLeft == null;
    final left = running
        ? _endsAt!.difference(DateTime.now())
        : (_pausedLeft ?? Duration(seconds: _phaseSeconds));
    final shown = Duration(seconds: (left.inMilliseconds / 1000).ceil().clamp(0, 86400));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        PrismSegmentedControl<String>(
          segments: [
            PrismSegment(value: 'rest', label: tr(context, 'Rest', 'Descanso')),
            PrismSegment(value: 'intervals', label: tr(context, 'Intervals', 'Intervalos')),
          ],
          selected: _mode,
          onChanged: idle ? (v) => setState(() => _mode = v) : (_) {},
        ),
        const SizedBox(height: 16),
        Semantics(
          liveRegion: true,
          label: tr(context, 'Time left', 'Tiempo restante'),
          child: Text(
            fxClock(shown),
            textAlign: TextAlign.center,
            style: t.textTheme.displayMedium?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
          ),
        ),
        if (_mode == 'intervals')
          Text(
            '${_working ? tr(context, 'Work', 'Trabajo') : tr(context, 'Rest', 'Descanso')} · ${tr(context, 'round', 'ronda')} $_round/$_rounds',
            textAlign: TextAlign.center,
            style: t.textTheme.titleSmall,
          ),
        if (_done)
          Text(tr(context, 'Done', 'Listo'), textAlign: TextAlign.center, style: t.textTheme.titleSmall),
        const SizedBox(height: 12),
        if (idle) ...[
          if (_mode == 'rest')
            _stepper(
              tr(context, 'Rest length', 'Duración'),
              _rest,
              15,
              15,
              900,
              (v) => setState(() => _rest = v),
            )
          else ...[
            _stepper(tr(context, 'Work', 'Trabajo'), _work, 5, 5, 900, (v) => setState(() => _work = v)),
            _stepper(tr(context, 'Rest', 'Descanso'), _off, 5, 0, 900, (v) => setState(() => _off = v)),
            _stepper(
              tr(context, 'Rounds', 'Rondas'),
              _rounds,
              1,
              1,
              50,
              (v) => setState(() => _rounds = v),
              unit: '',
            ),
          ],
          const SizedBox(height: 4),
          TextButtonLikeFx(
            label: tr(context, 'Save as default', 'Guardar como predeterminado'),
            onTap: () => fxSaveSettings(ref, {
              'restSeconds': _rest,
              'intervalWork': _work,
              'intervalRest': _off,
              'intervalRounds': _rounds,
            }),
          ),
        ],
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: PrismButton(
                label: running
                    ? tr(context, 'Pause', 'Pausar')
                    : _pausedLeft != null
                    ? tr(context, 'Resume', 'Reanudar')
                    : tr(context, 'Start', 'Empezar'),
                icon: running ? Icons.pause : Icons.play_arrow,
                tone: PrismButtonTone.filled,
                onPressed: running ? _pause : _start,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: PrismButton(
                label: tr(context, 'Reset', 'Reiniciar'),
                icon: Icons.replay,
                onPressed: _reset,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          tr(
            context,
            'The timer runs while this sheet is open and vibrates when time is up.',
            'El temporizador funciona con esta hoja abierta y vibra al terminar.',
          ),
          style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

class TextButtonLikeFx extends StatelessWidget {
  const TextButtonLikeFx({super.key, required this.label, required this.onTap, this.icon});
  final String label;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Align(
      alignment: Alignment.centerLeft,
      child: InkWell(
        onTap: onTap,
        borderRadius: prismCorners(context, 8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, size: 16, color: c.primary), const SizedBox(width: 6)],
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(color: c.primary, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
