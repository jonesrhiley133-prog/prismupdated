import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';

import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/work/center/work_calc.dart';
import 'package:prism_plurality/features/work/center/work_data.dart';
import 'package:prism_plurality/features/work/center/work_export.dart';
import 'package:prism_plurality/features/work/center/work_paydays.dart';
import 'package:prism_plurality/features/work/center/work_sheets.dart';
import 'package:prism_plurality/features/work/center/work_widgets.dart';
import 'package:prism_plurality/features/work/providers/work_providers.dart';
import 'package:prism_plurality/features/work/utils/money.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

enum _Span { week, month, year, custom }

enum _Dim { time, employer, wage, projected }

/// Summaries, comparisons, charts, breakdown, prediction and export.
class WorkEarningsPage extends ConsumerStatefulWidget {
  const WorkEarningsPage({super.key});

  @override
  ConsumerState<WorkEarningsPage> createState() => _WorkEarningsPageState();
}

class _WorkEarningsPageState extends ConsumerState<WorkEarningsPage> {
  _Span _span = _Span.month;
  _Dim _dim = _Dim.time;
  late DateTime _anchor = DateTime.now();
  DateTime? _cFrom;
  DateTime? _cTo;

  (DateTime, DateTime) _bounds(int first) {
    final d = dayOf(_anchor);
    return switch (_span) {
      _Span.week => (weekStart(d, first), addDays(weekStart(d, first), 7)),
      _Span.month => (DateTime(d.year, d.month), DateTime(d.year, d.month + 1)),
      _Span.year => (DateTime(d.year), DateTime(d.year + 1)),
      _Span.custom => (_cFrom ?? addDays(d, -29), addDays(_cTo ?? d, 1)),
    };
  }

  void _step(int dir) => setState(() {
    final d = _anchor;
    _anchor = switch (_span) {
      _Span.week => addDays(d, 7 * dir),
      _Span.month => DateTime(d.year, d.month + dir, 1),
      _Span.year => DateTime(d.year + dir, 1, 1),
      _Span.custom => d,
    };
  });

  Future<void> _custom() async {
    final a = await showPrismDatePicker(
      context: context,
      initialDate: _cFrom ?? addDays(DateTime.now(), -29),
    );
    if (a == null || !mounted) return;
    final b = await showPrismDatePicker(context: context, initialDate: _cTo ?? DateTime.now());
    if (b == null) return;
    setState(() {
      _span = _Span.custom;
      _cFrom = b.isBefore(a) ? b : a;
      _cTo = b.isBefore(a) ? a : b;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final settings = ref.watch(workSettingsProvider);
    final inputs = ref.watch(workInputsProvider);
    final jobId = ref.watch(workJobFilterProvider);
    final jobs = ref.watch(jobProfileByIdProvider);
    final cur = jobId == null ? settings.currency : (jobs[jobId]?.job.currencyCode ?? settings.currency);
    final (from, to) = _bounds(inputs.firstWeekday);
    final sum = inputs.summary(from, to, now, jobId: jobId);
    final len = to.difference(from).inDays;
    final complete = !to.isAfter(dayOf(now).add(const Duration(days: 1))) && !now.isBefore(to);
    final elapsed = now.isBefore(from) ? 0 : math.min(len, dayOf(now).difference(from).inDays + 1);
    final pFrom = switch (_span) {
      _Span.month => DateTime(from.year, from.month - 1),
      _Span.year => DateTime(from.year - 1),
      _ => addDays(from, -len),
    };
    final pTo = complete ? from : addDays(pFrom, elapsed);
    final prev = inputs.summary(pFrom, pTo, now, jobId: jobId);
    final diff = sum.worked.cents - prev.worked.cents;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const WorkPaydaysCard(),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in _Span.values)
              PrismChip(
                label: switch (s) {
                  _Span.week => tr(context, 'Week', 'Semana'),
                  _Span.month => tr(context, 'Month', 'Mes'),
                  _Span.year => tr(context, 'Year', 'Año'),
                  _Span.custom =>
                    _span == _Span.custom ? workRangeLabel(from, to) : tr(context, 'Custom', 'Personalizado'),
                },
                selected: _span == s,
                onTap: () => s == _Span.custom ? _custom() : setState(() => _span = s),
              ),
          ],
        ),
        const SizedBox(height: 12),
        WorkPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (_span != _Span.custom)
                    PrismIconButton(
                      icon: Icons.chevron_left,
                      tooltip: tr(context, 'Previous', 'Anterior'),
                      onPressed: () => _step(-1),
                    ),
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          workRangeLabel(from, to),
                          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          complete
                              ? tr(context, 'Complete period', 'Periodo completo')
                              : now.isBefore(from)
                              ? tr(context, 'Upcoming', 'Próximo')
                              : tr(
                                  context,
                                  'In progress · day $elapsed of $len',
                                  'En curso · día $elapsed de $len',
                                ),
                          style: theme.textTheme.labelMedium,
                        ),
                      ],
                    ),
                  ),
                  if (_span != _Span.custom)
                    PrismIconButton(
                      icon: Icons.chevron_right,
                      tooltip: tr(context, 'Next', 'Siguiente'),
                      onPressed: () => _step(1),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: WorkStatTile(
                        stacked: true,
                        icon: Icons.check_circle_outline,
                        label: tr(context, 'Completed', 'Completado'),
                        value: workMoney(sum.completed.cents, cur),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: WorkStatTile(
                        stacked: true,
                        icon: Icons.timelapse,
                        label: tr(context, 'In progress', 'En curso'),
                        value: workMoney(sum.active.cents, cur),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: WorkStatTile(
                        stacked: true,
                        icon: Icons.event_outlined,
                        label: tr(context, 'Scheduled', 'Programado'),
                        value: workMoney(sum.scheduled.cents, cur),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      tr(
                        context,
                        '${fmtDuration(sum.worked.seconds)} worked · ${sum.worked.shifts} shifts · ${workMoney(sum.avgHourlyCents, cur)}/h avg',
                        '${fmtDuration(sum.worked.seconds)} trabajadas · ${sum.worked.shifts} turnos · ${workMoney(sum.avgHourlyCents, cur)}/h',
                      ),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                tr(
                  context,
                  'Projected ${workMoney(sum.projected.cents, cur)} if scheduled shifts happen. All amounts are estimated gross pay.',
                  'Proyectado ${workMoney(sum.projected.cents, cur)} si se cumplen los turnos. Importes brutos estimados.',
                ),
                style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 10),
              WorkInset(
                child: Row(
                  children: [
                    Icon(
                      diff >= 0 ? Icons.trending_up : Icons.trending_down,
                      size: 20,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        complete
                            ? tr(
                                context,
                                '${diff >= 0 ? '+' : '−'}${workMoney(diff.abs(), cur)} vs the previous period (${workMoney(prev.worked.cents, cur)}).',
                                '${diff >= 0 ? '+' : '−'}${workMoney(diff.abs(), cur)} frente al periodo anterior (${workMoney(prev.worked.cents, cur)}).',
                              )
                            : tr(
                                context,
                                'Partial: ${diff >= 0 ? '+' : '−'}${workMoney(diff.abs(), cur)} vs the first $elapsed days of the previous period (${workMoney(prev.worked.cents, cur)}).',
                                'Parcial: ${diff >= 0 ? '+' : '−'}${workMoney(diff.abs(), cur)} frente a los primeros $elapsed días del periodo anterior.',
                              ),
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        WorkPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: PrismSelect<_Dim>.compact(
                      value: _dim,
                      items: [
                        PrismSelectItem(value: _Dim.time, label: tr(context, 'Over time', 'En el tiempo')),
                        PrismSelectItem(
                          value: _Dim.employer,
                          label: tr(context, 'By employer', 'Por empresa'),
                        ),
                        PrismSelectItem(
                          value: _Dim.wage,
                          label: tr(context, 'Wage history', 'Historial salarial'),
                        ),
                        PrismSelectItem(
                          value: _Dim.projected,
                          label: tr(context, 'Completed vs projected', 'Completado vs proyectado'),
                        ),
                      ],
                      onChanged: (v) => setState(() => _dim = v ?? _dim),
                    ),
                  ),
                  if (_dim == _Dim.time) ...[
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 120,
                      child: PrismSelect<String>.compact(
                        value: settings.chartType,
                        items: [
                          PrismSelectItem(value: 'bar', label: tr(context, 'Bars', 'Barras')),
                          PrismSelectItem(value: 'line', label: tr(context, 'Line', 'Línea')),
                          PrismSelectItem(value: 'area', label: tr(context, 'Area', 'Área')),
                          PrismSelectItem(value: 'heat', label: tr(context, 'Heatmap', 'Mapa de calor')),
                        ],
                        onChanged: (v) => ref.read(workActionsProvider).saveSettings({'chart': v}),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 14),
              SectionSwitcher(
                id: '$_dim${settings.chartType}',
                child: switch (_dim) {
                  _Dim.time => _TimeChart(summary: sum, type: settings.chartType, currency: cur, span: _span),
                  _Dim.employer => _EmployerBars(summary: sum, jobs: jobs, currency: cur),
                  _Dim.wage => _WageHistory(jobs: jobId == null ? jobs.values.toList() : [?jobs[jobId]]),
                  _Dim.projected => _ProjectedChart(
                    from: from,
                    to: to,
                    now: now,
                    jobId: jobId,
                    currency: cur,
                  ),
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _Breakdown(amount: sum.worked, currency: cur),
        const SizedBox(height: 14),
        const WorkPredictorPanel(),
        const SizedBox(height: 14),
        WorkPanel(
          child: Row(
            children: [
              const Icon(Icons.ios_share),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  tr(
                    context,
                    'Export this period as a spreadsheet (CSV)',
                    'Exportar este periodo como hoja de cálculo (CSV)',
                  ),
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              PrismButton(
                label: tr(context, 'Export', 'Exportar'),
                density: PrismControlDensity.compact,
                onPressed: () => _export(from, to, jobId),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _export(DateTime from, DateTime to, String? jobId) async {
    final headmates = await PrismDialog.confirm(
      context: context,
      title: tr(context, 'Include headmates?', '¿Incluir headmates?'),
      message: tr(
        context,
        'Headmate names are left out of exports unless you include them.',
        'Los nombres de headmates no se exportan salvo que los incluyas.',
      ),
      confirmLabel: tr(context, 'Include', 'Incluir'),
      cancelLabel: tr(context, 'Leave out', 'Omitir'),
    );
    if (!mounted) return;
    final members = ref.read(allMembersProvider).value ?? const <Member>[];
    final prefer = ref.read(memberNamePreferDisplayProvider);
    final rows = workExportRows(
      sessions: ref.read(workSessionsProvider).value ?? const [],
      jobs: ref.read(jobProfileByIdProvider),
      metas: ref.read(shiftMetaProvider),
      from: from,
      to: to,
      now: DateTime.now(),
      jobId: jobId,
      memberName: headmates
          ? (id) =>
                members.firstWhereOrNull((m) => m.id == id)?.effectiveName(preferDisplayName: prefer) ?? ''
          : null,
    );
    await shareWorkFile(
      context,
      'prism-work-${dayKey(from)}.csv',
      text: workRowsCsv(rows, includeHeadmates: headmates),
    );
  }
}

// ── Charts ───────────────────────────────────────────────────────────────────

class _TimeChart extends StatelessWidget {
  const _TimeChart({required this.summary, required this.type, required this.currency, required this.span});
  final WorkSummary summary;
  final String type;
  final String currency;
  final _Span span;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final weekly = summary.days > 62;
    final points = <(DateTime, int, int)>[]; // start, worked cents, scheduled cents
    if (weekly) {
      for (
        var m = DateTime(summary.from.year, summary.from.month);
        m.isBefore(summary.to);
        m = DateTime(m.year, m.month + 1)
      ) {
        final next = DateTime(m.year, m.month + 1);
        var w = 0;
        var s = 0;
        summary.byDay.forEach((d, a) => !d.isBefore(m) && d.isBefore(next) ? w += a.cents : null);
        summary.scheduledByDay.forEach((d, a) => !d.isBefore(m) && d.isBefore(next) ? s += a.cents : null);
        points.add((m, w, s));
      }
    } else {
      for (var d = summary.from; d.isBefore(summary.to); d = addDays(d, 1)) {
        points.add((d, summary.byDay[d]?.cents ?? 0, summary.scheduledByDay[d]?.cents ?? 0));
      }
    }
    if (type == 'heat') return _Heatmap(summary: summary, currency: currency);
    final maxV = points.fold<int>(100, (m, p) => math.max(m, p.$2 + p.$3)) / 100;
    final top = _nice(maxV);
    String label(DateTime d) =>
        weekly ? DateFormat.MMM().format(d) : (points.length <= 7 ? DateFormat.E().format(d) : '${d.day}');
    String yLabel(double v) =>
        formatMoneyCents((v * 100).round(), currency).replaceAll(RegExp(r'[.,]00$'), '');
    final reserve = workAxisReserve(context, [for (var i = 0; i <= 4; i++) yLabel(top / 4 * i)]);
    Widget chartFor(double width, int every) {
      final titles = FlTitlesData(
        topTitles: const AxisTitles(),
        rightTitles: const AxisTitles(),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: reserve,
            interval: top / 4,
            getTitlesWidget: (v, _) => Text(yLabel(v), maxLines: 1, style: theme.textTheme.labelSmall),
          ),
        ),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 22,
            interval: 1,
            getTitlesWidget: (v, _) {
              final i = v.round();
              if (i < 0 || i >= points.length || i % every != 0) return const SizedBox.shrink();
              return Text(label(points[i].$1), maxLines: 1, style: theme.textTheme.labelSmall);
            },
          ),
        ),
      );
      final grid = FlGridData(
        drawVerticalLine: false,
        horizontalInterval: top / 4,
        getDrawingHorizontalLine: (_) => FlLine(color: c.onSurface.withValues(alpha: 0.08), strokeWidth: 1),
      );
      final slot = (width - reserve) / math.max(1, points.length);
      final barW = (slot * 0.6).clamp(3.0, 14.0);
      return type == 'bar'
          ? BarChart(
              BarChartData(
                maxY: top,
                titlesData: titles,
                gridData: grid,
                borderData: FlBorderData(show: false),
                barTouchData: BarTouchData(
                  touchCallback: (e, r) {
                    if (e is FlTapUpEvent && r?.spot != null && !weekly) {
                      showWorkDay(context, points[r!.spot!.touchedBarGroupIndex].$1);
                    }
                  },
                  touchTooltipData: BarTouchTooltipData(
                    fitInsideHorizontally: true,
                    fitInsideVertically: true,
                    getTooltipItem: (g, _, _, _) => BarTooltipItem(
                      '${label(points[g.x].$1)}\n${formatMoneyCents(points[g.x].$2 + points[g.x].$3, currency)}',
                      theme.textTheme.labelMedium!,
                    ),
                  ),
                ),
                barGroups: [
                  for (final (i, p) in points.indexed)
                    BarChartGroupData(
                      x: i,
                      groupVertically: true,
                      barRods: [
                        BarChartRodData(
                          fromY: 0,
                          toY: p.$2 / 100,
                          width: barW,
                          color: c.primary,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        if (p.$3 > 0)
                          BarChartRodData(
                            fromY: p.$2 / 100,
                            toY: (p.$2 + p.$3) / 100,
                            width: barW,
                            color: c.primary.withValues(alpha: 0.12),
                            borderSide: BorderSide(color: c.primary, width: 1),
                            borderRadius: BorderRadius.circular(4),
                          ),
                      ],
                    ),
                ],
              ),
            )
          : LineChart(
              LineChartData(
                maxY: top,
                minY: 0,
                titlesData: titles,
                gridData: grid,
                borderData: FlBorderData(show: false),
                lineBarsData: [
                  LineChartBarData(
                    spots: [for (final (i, p) in points.indexed) FlSpot(i.toDouble(), p.$2 / 100)],
                    color: c.primary,
                    barWidth: 2.5,
                    isCurved: true,
                    preventCurveOverShooting: true,
                    dotData: FlDotData(show: points.length <= 31),
                    belowBarData: BarAreaData(show: type == 'area', color: c.primary.withValues(alpha: 0.18)),
                  ),
                  if (points.any((p) => p.$3 > 0))
                    LineChartBarData(
                      spots: [for (final (i, p) in points.indexed) FlSpot(i.toDouble(), (p.$2 + p.$3) / 100)],
                      color: c.primary.withValues(alpha: 0.5),
                      barWidth: 1.5,
                      dashArray: const [4, 4],
                      dotData: const FlDotData(show: false),
                    ),
                ],
                clipData: const FlClipData.all(),
                lineTouchData: const LineTouchData(
                  touchTooltipData: LineTouchTooltipData(
                    fitInsideHorizontally: true,
                    fitInsideVertically: true,
                  ),
                ),
              ),
            );
    }

    return WorkChartFrame(
      height: 200,
      count: points.length,
      minSlot: type == 'bar' ? 7 : 6,
      labelWidth: weekly ? 30 : (points.length <= 7 ? 30 : 22),
      builder: (context, width, every) => chartFor(width, every),
    );
  }
}

double _nice(double v) {
  if (v <= 0) return 10;
  final mag = math.pow(10, (math.log(v) / math.ln10).floor()).toDouble();
  for (final m in const [1, 2, 2.5, 5, 10]) {
    if (m * mag >= v) return m * mag;
  }
  return 10 * mag;
}

class _Heatmap extends StatelessWidget {
  const _Heatmap({required this.summary, required this.currency});
  final WorkSummary summary;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final maxC = summary.byDay.values.fold<int>(1, (m, a) => math.max(m, a.cents));
    final days = [for (var d = summary.from; d.isBefore(summary.to); d = addDays(d, 1)) d];
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      children: [
        for (final d in days)
          Tooltip(
            message:
                '${DateFormat.MMMd().format(d)} · ${formatMoneyCents(summary.byDay[d]?.cents ?? 0, currency)}',
            child: GestureDetector(
              onTap: () => showWorkDay(context, d),
              child: Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(5),
                  color: (summary.byDay[d]?.cents ?? 0) == 0
                      ? c.onSurface.withValues(alpha: 0.06)
                      : c.primary.withValues(alpha: 0.2 + 0.8 * (summary.byDay[d]!.cents / maxC)),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _EmployerBars extends StatelessWidget {
  const _EmployerBars({required this.summary, required this.jobs, required this.currency});
  final WorkSummary summary;
  final Map<String, JobProfile> jobs;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entries = summary.byJob.entries.where((e) => e.value.cents > 0).toList()
      ..sort((a, b) => b.value.cents.compareTo(a.value.cents));
    if (entries.isEmpty) {
      return Text(tr(context, 'No earnings in this period.', 'Sin ganancias en este periodo.'));
    }
    final maxC = entries.first.value.cents;
    return Column(
      children: [
        for (final e in entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                WorkJobLogo(profile: jobs[e.key], size: 32, radius: 8),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text(jobs[e.key]?.name ?? '—', style: theme.textTheme.titleSmall)),
                          Text(
                            workMoney(e.value.cents, jobs[e.key]?.job.currencyCode ?? currency),
                            style: theme.textTheme.titleSmall,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: e.value.cents / maxC,
                          minHeight: 8,
                          color: workJobColor(context, jobs[e.key]),
                          backgroundColor: theme.colorScheme.onSurface.withValues(alpha: 0.08),
                        ),
                      ),
                      Text(
                        '${fmtDuration(e.value.seconds)} · ${e.value.shifts} ${tr(context, 'shifts', 'turnos')}',
                        style: theme.textTheme.labelSmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _WageHistory extends StatelessWidget {
  const _WageHistory({required this.jobs});
  final List<JobProfile> jobs;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final withHistory = jobs.where((j) => j.rateHistory.isNotEmpty).toList();
    if (withHistory.isEmpty) {
      return Text(tr(context, 'No wage changes recorded yet.', 'Aún no hay cambios de salario.'));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final j in withHistory) ...[
          Text(j.name, style: theme.textTheme.titleSmall),
          const SizedBox(height: 6),
          for (final (i, (at, cents)) in j.rateHistory.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  Icon(
                    i == j.rateHistory.length - 1 ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                    size: 16,
                    color: workJobColor(context, j),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      tr(
                        context,
                        'From ${DateFormat.yMMMd().format(at)}',
                        'Desde ${DateFormat.yMMMd().format(at)}',
                      ),
                    ),
                  ),
                  Text('${workMoney(cents, j.job.currencyCode)}/h', style: theme.textTheme.titleSmall),
                  if (i > 0) ...[
                    const SizedBox(width: 8),
                    Text(
                      '${cents >= j.rateHistory[i - 1].$2 ? '+' : '−'}${workMoney((cents - j.rateHistory[i - 1].$2).abs(), j.job.currencyCode)}',
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ],
              ),
            ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _ProjectedChart extends ConsumerWidget {
  const _ProjectedChart({
    required this.from,
    required this.to,
    required this.now,
    required this.jobId,
    required this.currency,
  });
  final DateTime from;
  final DateTime to;
  final DateTime now;
  final String? jobId;
  final String currency;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final inputs = ref.watch(workInputsProvider);
    final weeks = <(DateTime, WorkSummary)>[];
    for (var w = weekStart(from, inputs.firstWeekday); w.isBefore(to); w = addDays(w, 7)) {
      weeks.add((w, inputs.summary(w, addDays(w, 7), now, jobId: jobId)));
    }
    final maxC = weeks.fold<int>(1, (m, w) => math.max(m, w.$2.projected.cents));
    return Column(
      children: [
        for (final (w, s) in weeks)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                SizedBox(
                  width: 64,
                  child: Text(DateFormat.MMMd().format(w), style: theme.textTheme.labelSmall),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, box) => Stack(
                      children: [
                        Container(
                          height: 18,
                          width: box.maxWidth * (s.projected.cents / maxC).clamp(0.0, 1.0),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(color: theme.colorScheme.primary),
                          ),
                        ),
                        Container(
                          height: 18,
                          width: box.maxWidth * (s.worked.cents / maxC).clamp(0.0, 1.0),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(5),
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(
                  width: 92,
                  child: Text(
                    '${workMoney(s.worked.cents, currency)} / ${workMoney(s.projected.cents, currency)}',
                    textAlign: TextAlign.end,
                    style: theme.textTheme.labelSmall,
                  ),
                ),
              ],
            ),
          ),
        Text(
          tr(
            context,
            'Filled: worked. Outline: worked plus scheduled.',
            'Lleno: trabajado. Borde: trabajado más programado.',
          ),
          style: theme.textTheme.labelSmall,
        ),
      ],
    );
  }
}

class _Breakdown extends StatelessWidget {
  const _Breakdown({required this.amount, required this.currency});
  final WorkAmount amount;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget line(String l, int c, {bool bold = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(l, style: bold ? theme.textTheme.titleSmall : theme.textTheme.bodyMedium)),
          Text(
            workMoney(c, currency),
            style: bold
                ? theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)
                : theme.textTheme.bodyMedium,
          ),
        ],
      ),
    );
    return WorkPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          WorkSectionHeader(icon: Icons.receipt_outlined, title: tr(context, 'Breakdown', 'Desglose')),
          const SizedBox(height: 8),
          line(tr(context, 'Regular pay', 'Pago normal'), amount.regularCents),
          if (amount.diffCents > 0) line(tr(context, 'Differentials', 'Pluses'), amount.diffCents),
          if (amount.overtimeCents > 0)
            line(tr(context, 'Overtime premium', 'Prima de horas extra'), amount.overtimeCents),
          if (amount.tipsCents > 0) line(tr(context, 'Tips', 'Propinas'), amount.tipsCents),
          if (amount.bonusCents > 0) line(tr(context, 'Bonus & other', 'Bonus y otros'), amount.bonusCents),
          const Divider(),
          line(tr(context, 'Estimated gross', 'Bruto estimado'), amount.cents, bold: true),
          Text(
            tr(
              context,
              'Before tax and deductions. Your payslip is the final word.',
              'Antes de impuestos y deducciones. Tu nómina es la referencia.',
            ),
            style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

// ── Predictor ────────────────────────────────────────────────────────────────

const predictModes = ['simple', 'custom', 'schedule', 'history', 'payperiod'];

String predictModeLabel(BuildContext context, String m) => switch (m) {
  'simple' => tr(context, 'Simple', 'Simple'),
  'custom' => tr(context, 'Custom week', 'Semana a medida'),
  'schedule' => tr(context, 'From schedule', 'Según horario'),
  'history' => tr(context, 'From history', 'Según historial'),
  _ => tr(context, 'Pay period', 'Periodo de pago'),
};

/// Every prediction mode with overtime, tips, differentials and scenarios.
class WorkPredictorPanel extends ConsumerStatefulWidget {
  const WorkPredictorPanel({super.key});

  @override
  ConsumerState<WorkPredictorPanel> createState() => _WorkPredictorPanelState();
}

class _WorkPredictorPanelState extends ConsumerState<WorkPredictorPanel> {
  late final WorkSettings _s0 = ref.read(workSettingsProvider);
  late final _rate = TextEditingController(text: _rateText());
  late final _tips = TextEditingController(
    text: _s0.predTips == 0 ? '' : (_s0.predTips / 100).toStringAsFixed(2),
  );
  late final _diff = TextEditingController(text: _s0.predDiff == 0 ? '' : _s0.predDiff.toString());

  String _rateText() {
    final jobId = ref.read(workJobFilterProvider);
    final p = ref.read(jobProfileByIdProvider)[jobId] ?? ref.read(jobProfilesProvider).firstOrNull;
    final r = _s0.predRate ?? p?.job.hourlyRateCents ?? 0;
    return (r / 100).toStringAsFixed(2);
  }

  @override
  void dispose() {
    _rate.dispose();
    _tips.dispose();
    _diff.dispose();
    super.dispose();
  }

  void _set(Map<String, Object?> c) => ref.read(workActionsProvider).saveSettings(c);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final s = ref.watch(workSettingsProvider);
    final inputs = ref.watch(workInputsProvider);
    final jobId = ref.watch(workJobFilterProvider);
    final jobs = ref.watch(jobProfileByIdProvider);
    final job = jobs[jobId] ?? ref.watch(jobProfilesProvider).firstOrNull;
    final cur = job?.job.currencyCode ?? s.currency;
    final rate = parseMoneyToCents(_rate.text) ?? 0;
    final rules = job?.rules ?? PayRules.none;
    final extras = PredictExtras(
      overtime: s.predOvertime,
      overtimeWeeklyHours: rules.overtime ? rules.overtimeWeeklyHours : 40,
      overtimeMultiplier: rules.overtime ? rules.overtimeMultiplier : 1.5,
      tipsPerShiftCents: parseMoneyToCents(_tips.text) ?? 0,
      differentialPct: double.tryParse(_diff.text.replaceAll(',', '.')) ?? 0,
    );
    final mode = s.predictMode;
    final period = s.predPeriod;
    Prediction pred;
    String? extra;
    switch (mode) {
      case 'custom':
        pred = predictWeekPlan(
          week: {
            for (final e in s.predWeek.entries)
              e.key: [
                for (final (a, b, br) in e.value)
                  PlannedShift(
                    id: '${e.key}-$a',
                    jobId: job?.id ?? '',
                    start: DateTime(2000, 1, 1).add(Duration(minutes: a)),
                    end: DateTime(2000, 1, 1).add(Duration(minutes: b <= a ? b + 1440 : b)),
                    unpaidBreakSeconds: br * 60,
                    rateCents: rate,
                    status: 'scheduled',
                  ),
              ],
          },
          period: period,
          now: now,
          extras: extras,
        );
      case 'schedule':
        final (f, t) = switch (period) {
          PredictPeriod.day => (dayOf(now), addDays(dayOf(now), 1)),
          PredictPeriod.week => (
            weekStart(now, inputs.firstWeekday),
            addDays(weekStart(now, inputs.firstWeekday), 7),
          ),
          PredictPeriod.month => (DateTime(now.year, now.month), DateTime(now.year, now.month + 1)),
          PredictPeriod.year => (DateTime(now.year), DateTime(now.year + 1)),
        };
        final sum = inputs.summary(f, t, now, jobId: jobId);
        pred = Prediction(seconds: sum.projected.seconds, cents: sum.projected.cents);
        extra = tr(
          context,
          '${workMoney(sum.worked.cents, cur)} already worked + ${workMoney(sum.scheduled.cents, cur)} scheduled.',
          '${workMoney(sum.worked.cents, cur)} trabajado + ${workMoney(sum.scheduled.cents, cur)} programado.',
        );
      case 'history':
        pred = predictHistorical(
          byWeek: weeklyHistory(
            sessions: inputs.sessions.where((x) => jobId == null || x.jobId == jobId),
            now: now,
            n: s.predHistWeeks,
            extras: inputs.extras,
            rules: inputs.rules,
            firstWeekday: inputs.firstWeekday,
          ),
          period: period,
          now: now,
        );
      case 'payperiod':
        final pp = payPeriodFor(job?.paySchedule ?? const PaySchedule(), now);
        final sum = inputs.summary(pp.start, pp.end, now, jobId: job?.id);
        pred = Prediction(seconds: sum.projected.seconds, cents: sum.projected.cents);
        extra = tr(
          context,
          '${workRangeLabel(pp.start, pp.end)} · payday ${DateFormat.MMMd().format(pp.payday)} (estimated).',
          '${workRangeLabel(pp.start, pp.end)} · cobro ${DateFormat.MMMd().format(pp.payday)} (estimado).',
        );
      default:
        pred = predictSimple(
          hoursPerDay: s.predHours,
          daysPerWeek: s.predDays,
          rateCents: rate,
          period: period,
          now: now,
          extras: extras,
        );
    }
    final periodPicker = mode != 'payperiod';
    return WorkPanel(
      accent: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          WorkSectionHeader(
            icon: Icons.auto_graph,
            title: tr(context, 'Earnings Predictor', 'Predictor de ganancias'),
            trailing: periodPicker
                ? SizedBox(
                    width: 124,
                    child: PrismSelect<PredictPeriod>.compact(
                      value: period,
                      items: [
                        PrismSelectItem(value: PredictPeriod.day, label: tr(context, 'Today', 'Hoy')),
                        PrismSelectItem(
                          value: PredictPeriod.week,
                          label: tr(context, 'This Week', 'Esta semana'),
                        ),
                        PrismSelectItem(
                          value: PredictPeriod.month,
                          label: tr(context, 'This Month', 'Este mes'),
                        ),
                        PrismSelectItem(
                          value: PredictPeriod.year,
                          label: tr(context, 'This Year', 'Este año'),
                        ),
                      ],
                      onChanged: (v) => _set({'pP': v?.name}),
                    ),
                  )
                : null,
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final m in predictModes) ...[
                  PrismChip(
                    label: predictModeLabel(context, m),
                    selected: mode == m,
                    onTap: () => _set({'predict': m}),
                  ),
                  const SizedBox(width: 6),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (mode == 'simple') ...[
            Row(
              children: [
                Expanded(child: Text(tr(context, 'Hours per day', 'Horas por día'))),
                WorkStepper(
                  value: s.predHours.toStringAsFixed(1),
                  onMinus: () => _set({'pH': math.max(0.5, s.predHours - 0.5)}),
                  onPlus: () => _set({'pH': math.min(24.0, s.predHours + 0.5)}),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(child: Text(tr(context, 'Days per week', 'Días por semana'))),
                WorkStepper(
                  value: '${s.predDays}',
                  onMinus: () => _set({'pD': math.max(1, s.predDays - 1)}),
                  onPlus: () => _set({'pD': math.min(7, s.predDays + 1)}),
                ),
              ],
            ),
          ],
          if (mode == 'custom')
            _WeekPlanEditor(
              plan: s.predWeek,
              onChanged: (w) => _set({
                'pWeek': {
                  for (final e in w.entries)
                    '${e.key}': [
                      for (final r in e.value) [r.$1, r.$2, r.$3],
                    ],
                },
              }),
            ),
          if (mode == 'history')
            Row(
              children: [
                Expanded(child: Text(tr(context, 'Weeks to average', 'Semanas a promediar'))),
                WorkStepper(
                  value: '${s.predHistWeeks}',
                  onMinus: () => _set({'pW': math.max(2, s.predHistWeeks - 1)}),
                  onPlus: () => _set({'pW': math.min(52, s.predHistWeeks + 1)}),
                ),
              ],
            ),
          if (mode == 'simple' || mode == 'custom') ...[
            const SizedBox(height: 10),
            PrismTextField(
              controller: _rate,
              labelText: tr(context, 'Hourly wage', 'Salario por hora'),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (v) {
                setState(() {});
                final c = parseMoneyToCents(v);
                if (c != null) _set({'pR': c});
              },
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: PrismTextField(
                    controller: _tips,
                    labelText: tr(context, 'Tips per shift', 'Propinas por turno'),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (v) {
                      setState(() {});
                      _set({'pTip': parseMoneyToCents(v) ?? 0});
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: PrismTextField(
                    controller: _diff,
                    labelText: tr(context, 'Differential %', 'Plus %'),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (v) {
                      setState(() {});
                      _set({'pDiff': double.tryParse(v.replaceAll(',', '.')) ?? 0});
                    },
                  ),
                ),
              ],
            ),
            PrismSwitchRow(
              title: tr(context, 'Include overtime', 'Incluir horas extra'),
              subtitle: tr(
                context,
                'Over ${extras.overtimeWeeklyHours.toStringAsFixed(0)} h/week at ×${extras.overtimeMultiplier}',
                'Más de ${extras.overtimeWeeklyHours.toStringAsFixed(0)} h/semana a ×${extras.overtimeMultiplier}',
              ),
              value: s.predOvertime,
              onChanged: (v) => _set({'pOT': v}),
            ),
          ],
          const SizedBox(height: 12),
          WorkInset(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr(context, 'Estimated Earnings', 'Ganancias estimadas'),
                  style: theme.textTheme.labelLarge,
                ),
                if (pred.insufficient)
                  Text(
                    tr(
                      context,
                      'Not enough history yet: log at least two weeks of shifts.',
                      'Aún falta historial: registra al menos dos semanas.',
                    ),
                    style: theme.textTheme.bodyMedium,
                  )
                else ...[
                  Text(
                    workMoney(pred.cents, cur),
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  Text(
                    '(${(pred.seconds / 3600).toStringAsFixed(1)} ${tr(context, 'hours', 'horas')})',
                    style: theme.textTheme.bodySmall,
                  ),
                  if (pred.lowCents != null && pred.highCents != null)
                    Text(
                      tr(
                        context,
                        'Likely range ${workMoney(pred.lowCents!, cur)} – ${workMoney(pred.highCents!, cur)}',
                        'Rango probable ${workMoney(pred.lowCents!, cur)} – ${workMoney(pred.highCents!, cur)}',
                      ),
                      style: theme.textTheme.bodySmall,
                    ),
                  if (pred.averageMonth)
                    Text(
                      tr(
                        context,
                        'Uses the real number of days in this month.',
                        'Usa los días reales de este mes.',
                      ),
                      style: theme.textTheme.labelSmall,
                    ),
                  if (extra != null) Text(extra, style: theme.textTheme.labelSmall),
                ],
                const SizedBox(height: 4),
                Text(
                  tr(
                    context,
                    'A planning estimate, not a promise of pay.',
                    'Una estimación para planificar, no una promesa de pago.',
                  ),
                  style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          if (!pred.insufficient) ...[
            const SizedBox(height: 10),
            _Scenarios(current: pred, mode: mode, period: period, currency: cur),
          ],
        ],
      ),
    );
  }
}

class _WeekPlanEditor extends StatelessWidget {
  const _WeekPlanEditor({required this.plan, required this.onChanged});
  final Map<int, List<(int, int, int)>> plan;
  final ValueChanged<Map<int, List<(int, int, int)>>> onChanged;

  String _t(BuildContext context, int min) =>
      DateFormat.jm().format(DateTime(2000, 1, 1).add(Duration(minutes: min)));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final monday = weekStart(DateTime(2024, 1, 3), DateTime.monday);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var wd = 1; wd <= 7; wd++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                SizedBox(
                  width: 44,
                  child: Text(
                    DateFormat.E().format(addDays(monday, wd - 1)),
                    style: theme.textTheme.labelLarge,
                  ),
                ),
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final (i, r) in (plan[wd] ?? const <(int, int, int)>[]).indexed)
                        PrismChip(
                          label:
                              '${_t(context, r.$1)}–${_t(context, r.$2)}${r.$3 > 0 ? ' (−${r.$3}m)' : ''} ✕',
                          selected: true,
                          onTap: () => onChanged({
                            ...plan,
                            wd: [...plan[wd]!]..removeAt(i),
                          }),
                        ),
                      PrismChip(
                        avatar: const Icon(Icons.add, size: 16),
                        label: tr(context, 'Shift', 'Turno'),
                        selected: false,
                        onTap: () async {
                          final a = await showPrismTimePicker(
                            context: context,
                            initialTime: const TimeOfDay(hour: 17, minute: 0),
                          );
                          if (a == null || !context.mounted) return;
                          final b = await showPrismTimePicker(
                            context: context,
                            initialTime: TimeOfDay(hour: (a.hour + 4) % 24, minute: a.minute),
                          );
                          if (b == null) return;
                          onChanged({
                            ...plan,
                            wd: [...?plan[wd], (a.hour * 60 + a.minute, b.hour * 60 + b.minute, 0)],
                          });
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Scenarios extends ConsumerWidget {
  const _Scenarios({required this.current, required this.mode, required this.period, required this.currency});
  final Prediction current;
  final String mode;
  final PredictPeriod period;
  final String currency;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final saved = ref.watch(workScenariosProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(tr(context, 'Scenarios', 'Escenarios'), style: theme.textTheme.titleSmall)),
            PrismButton(
              label: tr(context, 'Save', 'Guardar'),
              icon: Icons.bookmark_add_outlined,
              density: PrismControlDensity.compact,
              onPressed: () async {
                final c = TextEditingController(
                  text: '${predictModeLabel(context, mode)} · ${workMoney(current.cents, currency)}',
                );
                final ok = await PrismDialog.show<bool>(
                  context: context,
                  title: tr(context, 'Name this scenario', 'Nombra este escenario'),
                  builder: (_) => PrismTextField(controller: c, autofocus: true),
                  actions: [
                    PrismButton(
                      label: tr(context, 'Cancel', 'Cancelar'),
                      onPressed: () => Navigator.of(context, rootNavigator: true).pop(false),
                    ),
                    PrismButton(
                      label: tr(context, 'Save', 'Guardar'),
                      tone: PrismButtonTone.filled,
                      onPressed: () => Navigator.of(context, rootNavigator: true).pop(true),
                    ),
                  ],
                );
                if (ok == true) {
                  final s = ref.read(workSettingsProvider).record?.fields ?? const {};
                  await ref
                      .read(workActionsProvider)
                      .create(
                        WorkKind.scenario,
                        title: c.text.trim(),
                        fields: {
                          'mode': mode,
                          'period': period.name,
                          'cents': current.cents,
                          'seconds': current.seconds,
                          'cur': currency,
                          'inputs': {
                            for (final k in const ['pH', 'pD', 'pR', 'pOT', 'pTip', 'pDiff', 'pWeek', 'pW'])
                              k: s[k],
                          },
                        },
                      );
                }
                c.dispose();
              },
            ),
          ],
        ),
        if (saved.isEmpty)
          Text(
            tr(
              context,
              'Save a prediction to compare what-ifs side by side.',
              'Guarda una predicción para comparar alternativas.',
            ),
            style: theme.textTheme.bodySmall,
          ),
        for (final r in saved)
          PrismListRow(
            title: Text(r.title),
            subtitle: Text(
              '${workMoney((r.fields['cents'] as num?)?.toInt() ?? 0, '${r.fields['cur'] ?? currency}')} · '
              '${(((r.fields['seconds'] as num?) ?? 0) / 3600).toStringAsFixed(1)} h · '
              '${tr(context, 'vs now', 'vs actual')} ${_delta((r.fields['cents'] as num?)?.toInt() ?? 0)}',
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                PrismIconButton(
                  icon: Icons.restore,
                  tooltip: tr(context, 'Use these inputs', 'Usar estos datos'),
                  onPressed: () {
                    final inputs = (r.fields['inputs'] as Map?)?.cast<String, Object?>() ?? const {};
                    ref.read(workActionsProvider).saveSettings({
                      ...inputs,
                      'predict': r.fields['mode'],
                      'pP': r.fields['period'],
                    });
                  },
                ),
                PrismIconButton(
                  icon: Icons.delete_outline,
                  tooltip: tr(context, 'Delete', 'Borrar'),
                  onPressed: () => ref.read(workActionsProvider).delete(r),
                ),
              ],
            ),
          ),
      ],
    );
  }

  String _delta(int cents) {
    final d = current.cents - cents;
    return '${d >= 0 ? '+' : '−'}${formatMoneyCents(d.abs(), currency)}';
  }
}
