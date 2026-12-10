import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';

import 'package:prism_plurality/domain/models/work.dart';
import 'package:prism_plurality/features/work/center/work_calc.dart';
import 'package:prism_plurality/features/work/center/work_data.dart';
import 'package:prism_plurality/features/work/center/work_sheets.dart';
import 'package:prism_plurality/features/work/center/work_widgets.dart';
import 'package:prism_plurality/features/work/providers/work_providers.dart';
import 'package:prism_plurality/features/work/utils/money.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/live_ticker.dart';

/// Which Work page to open (shared with the screen).
typedef WorkOpen = void Function(String page);

/// The Overview tab, laid out like the reference.
class WorkOverview extends ConsumerStatefulWidget {
  const WorkOverview({super.key, required this.open});
  final WorkOpen open;

  @override
  ConsumerState<WorkOverview> createState() => _WorkOverviewState();
}

class _WorkOverviewState extends ConsumerState<WorkOverview> {
  late WorkRange _range = ref.read(workSettingsProvider).defaultRange;
  DateTime? _customFrom;
  DateTime? _customTo;

  Future<void> _pickCustom() async {
    final now = DateTime.now();
    final a = await showPrismDatePicker(context: context, initialDate: _customFrom ?? addDays(now, -13));
    if (a == null || !mounted) return;
    final b = await showPrismDatePicker(context: context, initialDate: _customTo ?? now);
    if (b == null || !mounted) return;
    setState(() {
      _customFrom = b.isBefore(a) ? b : a;
      _customTo = b.isBefore(a) ? a : b;
      _range = WorkRange.custom;
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(workSettingsProvider);
    final hidden = settings.hiddenSections;
    final jobs = ref.watch(jobProfilesProvider);
    if (jobs.isEmpty) return _Empty(open: widget.open);
    return LiveTicker(
      builder: (context, now) {
        final inputs = ref.watch(workInputsProvider);
        final jobId = ref.watch(workJobFilterProvider);
        final (from, to) = rangeBounds(
          _range,
          now,
          firstWeekday: settings.firstWeekday,
          customFrom: _customFrom,
          customTo: _customTo,
        );
        final summary = inputs.summary(from, to, now, jobId: jobId);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!hidden.contains('job')) ...[_JobCard(now: now), const SizedBox(height: 14)],
            if (!hidden.contains('range')) ...[
              _RangeRow(
                range: _range,
                now: now,
                firstWeekday: settings.firstWeekday,
                customFrom: _customFrom,
                customTo: _customTo,
                onPick: (r) => r == WorkRange.custom ? _pickCustom() : setState(() => _range = r),
              ),
              const SizedBox(height: 14),
            ],
            if (!hidden.contains('earnings') || !hidden.contains('predictor'))
              WorkPanel(
                padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!hidden.contains('earnings'))
                      _EarningsOverview(
                        summary: summary,
                        range: _range,
                        now: now,
                        inputs: inputs,
                        jobId: jobId,
                      ),
                    if (!hidden.contains('earnings') && !hidden.contains('predictor'))
                      const SizedBox(height: 16),
                    if (!hidden.contains('predictor')) _Predictor(now: now, open: widget.open),
                  ],
                ),
              ),
            if (!hidden.contains('quick')) ...[const SizedBox(height: 16), _QuickCards(open: widget.open)],
            if (!hidden.contains('history')) ...[
              const SizedBox(height: 18),
              WorkShiftHistory(now: now, limitDays: 7, onViewAll: () => widget.open('shifts')),
            ],
          ],
        );
      },
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.open});
  final WorkOpen open;

  @override
  Widget build(BuildContext context) => WorkPanel(
    padding: const EdgeInsets.all(24),
    child: Column(
      children: [
        Icon(Icons.work_outline, size: 48, color: Theme.of(context).colorScheme.primary),
        const SizedBox(height: 12),
        Text(
          tr(context, 'Add your first job', 'Añade tu primer trabajo'),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 6),
        Text(
          tr(
            context,
            'Track shifts, see what you’ve earned this week or month, plan your schedule and record paychecks.',
            'Registra turnos, mira lo que has ganado, planifica tu horario y anota tus nóminas.',
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 16),
        PrismButton(
          label: tr(context, 'Add job', 'Añadir trabajo'),
          icon: Icons.add,
          tone: PrismButtonTone.filled,
          onPressed: () => showWorkJobEditor(context),
        ),
      ],
    ),
  );
}

// ── Job card ─────────────────────────────────────────────────────────────────

class _JobCard extends ConsumerWidget {
  const _JobCard({required this.now});
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final jobs = ref.watch(jobProfilesProvider).where((j) => !j.job.isArchived).toList();
    final filter = ref.watch(workJobFilterProvider);
    final active = ref.watch(activeWorkSessionsProvider);
    final p =
        jobs.firstWhereOrNull((j) => j.id == filter) ??
        (filter == null && jobs.length == 1 ? jobs.first : null);
    final openSession = p == null ? active.firstOrNull : active.firstWhereOrNull((s) => s.jobId == p.id);
    final meta = openSession == null ? null : ref.watch(shiftMetaProvider)[openSession.id];
    final onBreak = meta?.openBreak != null;
    final currency = p?.job.currencyCode ?? ref.watch(workSettingsProvider).currency;

    return WorkPanel(
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          p == null
              ? Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    color: theme.colorScheme.primary.withValues(alpha: 0.2),
                  ),
                  child: Icon(Icons.layers_outlined, size: 40, color: theme.colorScheme.primary),
                )
              : WorkJobLogo(profile: p, size: 84, radius: 14),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: InkWell(
                        onTap: () => pickWorkJob(context, ref),
                        borderRadius: BorderRadius.circular(8),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                p?.name ?? tr(context, 'All jobs', 'Todos'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
                              ),
                            ),
                            const Icon(Icons.expand_more, size: 20),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    if (openSession != null)
                      WorkStatusChip(
                        label: onBreak
                            ? tr(context, 'On break', 'Descanso')
                            : tr(context, 'On shift', 'En turno'),
                        color: onBreak ? const Color(0xFFF5B942) : workActiveGreen,
                      )
                    else if (p != null)
                      WorkStatusChip(
                        label: statusLabel(context, p.status),
                        color: p.status == 'active' ? workActiveGreen : theme.colorScheme.onSurfaceVariant,
                      ),
                  ],
                ),
                Text(
                  p == null
                      ? tr(context, '${jobs.length} jobs combined', '${jobs.length} trabajos juntos')
                      : (p.title.isEmpty ? tr(context, 'Add a job title', 'Añade un puesto') : p.title),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.8),
                  ),
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: openSession != null
                      ? WorkBadge(
                          icon: Icons.timer_outlined,
                          label:
                              '${fmtDuration(openSession.workedAt(now).inSeconds, seconds: true)} · ${workMoney(_live(openSession, meta?.extras, now), currency)}',
                        )
                      : WorkBadge(
                          icon: Icons.sell_outlined,
                          label: p == null
                              ? tr(context, 'Combined', 'Combinado')
                              : p.compType == 'shift'
                              ? '${workMoney(p.perShiftCents, currency)} / ${tr(context, 'shift', 'turno')}'
                              : '${workMoney(p.job.hourlyRateCents, currency)} / ${tr(context, 'hour', 'hora')}',
                        ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Flexible(
                      child: _ClockButton(profile: p, session: openSession, jobs: jobs),
                    ),
                    const SizedBox(width: 8),
                    WorkCircleButton(
                      icon: Icons.edit_outlined,
                      tooltip: tr(context, 'Edit job', 'Editar trabajo'),
                      size: 46,
                      onPressed: () =>
                          p == null ? showWorkJobs(context) : showWorkJobEditor(context, editing: p),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  int _live(WorkSession s, extras, DateTime now) {
    final sl = sliceShift(s, now, extras: extras ?? ShiftExtras.none);
    return sl.fold<int>(0, (n, e) => n + estimateEarningsCents(e.seconds, s.hourlyRateCents));
  }
}

class _ClockButton extends ConsumerWidget {
  const _ClockButton({required this.profile, required this.session, required this.jobs});
  final JobProfile? profile;
  final WorkSession? session;
  final List<JobProfile> jobs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final on = session != null;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(26),
        onTap: () async {
          if (on) {
            await workClockOut(context, ref, session!);
          } else {
            final p =
                profile ??
                (jobs.length == 1 ? jobs.first : await pickWorkJob(context, ref, forClockIn: true));
            if (p != null && context.mounted) await workClockIn(context, ref, p.job);
          }
        },
        child: Container(
          height: 50,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            color: on
                ? theme.colorScheme.error.withValues(alpha: 0.16)
                : theme.colorScheme.primary.withValues(alpha: 0.16),
            border: Border.all(
              color: on
                  ? theme.colorScheme.error.withValues(alpha: 0.6)
                  : theme.colorScheme.primary.withValues(alpha: 0.6),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(on ? Icons.logout : Icons.schedule, size: 22),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  on ? tr(context, 'Clock Out', 'Salir') : tr(context, 'Clock In', 'Entrar'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Range row ────────────────────────────────────────────────────────────────

class _RangeRow extends StatelessWidget {
  const _RangeRow({
    required this.range,
    required this.now,
    required this.firstWeekday,
    required this.onPick,
    this.customFrom,
    this.customTo,
  });
  final WorkRange range;
  final DateTime now;
  final int firstWeekday;
  final ValueChanged<WorkRange> onPick;
  final DateTime? customFrom;
  final DateTime? customTo;

  @override
  Widget build(BuildContext context) {
    String sub(WorkRange r) {
      if (r == WorkRange.custom) {
        return customFrom == null
            ? tr(context, 'Choose range', 'Elegir fechas')
            : workRangeLabel(customFrom!, addDays(customTo ?? customFrom!, 1));
      }
      final (f, t) = rangeBounds(r, now, firstWeekday: firstWeekday);
      return workRangeLabel(f, t);
    }

    final items = [
      (WorkRange.today, Icons.calendar_today_outlined, tr(context, 'Today', 'Hoy')),
      (WorkRange.week, Icons.date_range_outlined, tr(context, 'This Week', 'Esta semana')),
      (WorkRange.month, Icons.calendar_month_outlined, tr(context, 'This Month', 'Este mes')),
      (WorkRange.custom, Icons.tune, tr(context, 'Custom', 'Personalizado')),
    ];
    return Row(
      children: [
        for (final (i, (r, icon, label)) in items.indexed)
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: i == items.length - 1 ? 0 : 6),
              child: WorkRangeButton(
                icon: icon,
                label: label,
                subtitle: sub(r),
                selected: range == r,
                onTap: () => onPick(r),
              ),
            ),
          ),
      ],
    );
  }
}

// ── Earnings overview ────────────────────────────────────────────────────────

class _EarningsOverview extends ConsumerWidget {
  const _EarningsOverview({
    required this.summary,
    required this.range,
    required this.now,
    required this.inputs,
    this.jobId,
  });
  final WorkSummary summary;
  final WorkRange range;
  final DateTime now;
  final WorkInputs inputs;
  final String? jobId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final settings = ref.watch(workSettingsProvider);
    final cur = jobId == null
        ? settings.currency
        : (ref.watch(jobByIdProvider)[jobId]?.currencyCode ?? settings.currency);
    final w = summary.worked;
    String m(int c) => workMoney(c, cur);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WorkSectionHeader(
          icon: Icons.bar_chart_rounded,
          title: tr(context, 'Earnings Overview', 'Resumen de ganancias'),
          trailing: Text(
            workRangeLabel(summary.from, summary.to),
            style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: WorkStatTile(
                icon: Icons.schedule,
                label: tr(context, 'Time Worked', 'Tiempo'),
                value: fmtDuration(w.seconds, seconds: settings.showSeconds),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: WorkStatTile(
                icon: Icons.savings_outlined,
                label: tr(context, 'Total Earnings', 'Ganancias'),
                value: m(w.cents),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: WorkStatTile(
                icon: Icons.event_note_outlined,
                label: tr(context, 'Shifts', 'Turnos'),
                value: '${w.shifts}',
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, box) {
            final chart = SizedBox(
              height: 226,
              child: WorkEarningsChart(
                summary: summary,
                now: now,
                inputs: inputs,
                jobId: jobId,
                currency: cur,
              ),
            );
            Widget sideStats({required bool row}) {
              final items = [
                _Side(
                  Icons.trending_up,
                  tr(context, 'Avg. per Shift', 'Media/turno'),
                  m(summary.avgPerShiftCents),
                ),
                _Side(
                  Icons.timer_outlined,
                  tr(context, 'Avg. Hourly', 'Media/hora'),
                  m(summary.avgHourlyCents),
                ),
                _Side(Icons.pie_chart_outline, tr(context, 'Total Hours', 'Horas'), fmtDuration(w.seconds)),
              ];
              return WorkInset(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                child: row
                    ? Row(children: [for (final i in items) Expanded(child: i)])
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          items[0],
                          const Divider(height: 1),
                          items[1],
                          const Divider(height: 1),
                          items[2],
                        ],
                      ),
              );
            }

            // Side stats sit next to the chart on wide screens and drop
            // below it on phones so the chart keeps a usable width.
            if (box.maxWidth < 440) {
              return Column(children: [chart, const SizedBox(height: 10), sideStats(row: true)]);
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: chart),
                const SizedBox(width: 10),
                SizedBox(width: 132, height: 226, child: sideStats(row: false)),
              ],
            );
          },
        ),
        if (summary.scheduled.cents > 0 || summary.active.seconds > 0) ...[
          const SizedBox(height: 10),
          Text(
            [
              if (summary.active.seconds > 0)
                tr(
                  context,
                  'Includes ${m(summary.active.cents)} from the open shift.',
                  'Incluye ${m(summary.active.cents)} del turno abierto.',
                ),
              if (summary.scheduled.cents > 0)
                tr(
                  context,
                  '${fmtDuration(summary.scheduled.seconds)} still scheduled · projected ${m(summary.projected.cents)}.',
                  '${fmtDuration(summary.scheduled.seconds)} aún programado · previsto ${m(summary.projected.cents)}.',
                ),
            ].join(' '),
            style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            tr(
              context,
              'Gross estimates from logged shifts, not payroll.',
              'Estimaciones brutas de turnos, no nómina.',
            ),
            style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ),
      ],
    );
  }
}

class _Side extends StatelessWidget {
  const _Side(this.icon, this.label, this.value);
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, size: 26),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.labelSmall),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Earnings by day (or by hour for a single day; by week for long ranges).
/// Solid bars are worked, outlined bars are still scheduled. Tap a bar for
/// that day's shifts.
class WorkEarningsChart extends ConsumerWidget {
  const WorkEarningsChart({
    super.key,
    required this.summary,
    required this.now,
    required this.inputs,
    required this.currency,
    this.jobId,
    this.showLegend = true,
  });
  final WorkSummary summary;
  final DateTime now;
  final WorkInputs inputs;
  final String currency;
  final String? jobId;
  final bool showLegend;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final days = summary.days;
    final hourly = days <= 1;
    final weekly = days > 62;
    // (label, x date, worked cents, scheduled cents, seconds)
    final bars = <(String, DateTime, int, int, int)>[];
    if (hourly) {
      final buckets = List.filled(24, 0);
      final secs = List.filled(24, 0);
      for (final s in inputs.sessions) {
        if (jobId != null && s.jobId != jobId) continue;
        final end = s.endedAt ?? now;
        if (!end.isAfter(summary.from) || !s.startedAt.isBefore(summary.to)) continue;
        final elapsed = end.difference(s.startedAt).inSeconds;
        if (elapsed <= 0) continue;
        final ratio = s.workedAt(now).inSeconds / elapsed;
        for (var h = 0; h < 24; h++) {
          final hs = summary.from.add(Duration(hours: h));
          final he = hs.add(const Duration(hours: 1));
          final a = s.startedAt.isAfter(hs) ? s.startedAt : hs;
          final b = end.isBefore(he) ? end : he;
          if (!b.isAfter(a)) continue;
          final sec = (b.difference(a).inSeconds * ratio).round();
          secs[h] += sec;
          buckets[h] += estimateEarningsCents(sec, s.hourlyRateCents);
        }
      }
      for (var h = 0; h < 24; h++) {
        bars.add(('$h', summary.from.add(Duration(hours: h)), buckets[h], 0, secs[h]));
      }
    } else if (weekly) {
      for (var d = weekStart(summary.from, inputs.firstWeekday); d.isBefore(summary.to); d = addDays(d, 7)) {
        var w = 0, s = 0, sec = 0;
        for (var i = 0; i < 7; i++) {
          final x = addDays(d, i);
          w += summary.byDay[x]?.cents ?? 0;
          s += summary.scheduledByDay[x]?.cents ?? 0;
          sec += summary.byDay[x]?.seconds ?? 0;
        }
        bars.add((DateFormat('M/d').format(d), d, w, s, sec));
      }
    } else {
      for (var d = summary.from; d.isBefore(summary.to); d = addDays(d, 1)) {
        bars.add((
          days <= 7 ? DateFormat('E').format(d) : '${d.day}',
          d,
          summary.byDay[d]?.cents ?? 0,
          summary.scheduledByDay[d]?.cents ?? 0,
          summary.byDay[d]?.seconds ?? 0,
        ));
      }
    }
    // Worked and still-scheduled stack, so the axis must fit their sum —
    // sizing it to the larger of the two let projected bars draw past the
    // top of the chart and over the cards above.
    final maxCents = bars.fold<int>(0, (m, b) => math.max(m, b.$3 + b.$4));
    final step = _niceStep(maxCents / 100);
    final maxY = math.max(step * 5, (maxCents / 100 / step).ceil() * step).toDouble();
    String yLabel(double v) => NumberFormat.compactSimpleCurrency(name: currency, decimalDigits: 0).format(v);
    final reserve = workAxisReserve(context, [for (var v = 0.0; v <= maxY; v += step) yLabel(v)]);

    Widget build(double width, int labelEvery) {
      final slot = (width - reserve) / math.max(1, bars.length);
      final barW = (slot * 0.6).clamp(3.0, 18.0);
      return BarChart(
        BarChartData(
          maxY: maxY,
          minY: 0,
          alignment: BarChartAlignment.spaceAround,
          borderData: FlBorderData(
            show: true,
            border: Border(
              left: BorderSide(color: c.onSurface.withValues(alpha: 0.3)),
              bottom: BorderSide(color: c.onSurface.withValues(alpha: 0.3)),
            ),
          ),
          gridData: FlGridData(
            drawVerticalLine: false,
            horizontalInterval: step.toDouble(),
            getDrawingHorizontalLine: (_) =>
                FlLine(color: c.onSurface.withValues(alpha: 0.10), strokeWidth: 1),
          ),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: reserve,
                interval: step.toDouble(),
                getTitlesWidget: (v, _) => Text(yLabel(v), maxLines: 1, style: theme.textTheme.labelSmall),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 22,
                getTitlesWidget: (v, _) {
                  final i = v.toInt();
                  if (i < 0 || i >= bars.length || i % labelEvery != 0) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(bars[i].$1, maxLines: 1, style: theme.textTheme.labelSmall),
                  );
                },
              ),
            ),
          ),
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              fitInsideHorizontally: true,
              fitInsideVertically: true,
              getTooltipItem: (g, _, _, _) {
                final b = bars[g.x];
                final when = hourly ? DateFormat.j().format(b.$2) : DateFormat('EEE, MMM d').format(b.$2);
                return BarTooltipItem(
                  '$when\n${fmtDuration(b.$5)} · ${workMoney(b.$3, currency)}${b.$4 > 0 ? '\n+${workMoney(b.$4, currency)} ${tr(context, 'scheduled', 'programado')}' : ''}',
                  theme.textTheme.labelMedium!,
                );
              },
            ),
            touchCallback: (e, r) {
              if (e is FlTapUpEvent && r?.spot != null && !hourly && !weekly) {
                showWorkDay(context, bars[r!.spot!.touchedBarGroupIndex].$2);
              }
            },
          ),
          barGroups: [
            for (final (i, b) in bars.indexed)
              BarChartGroupData(
                x: i,
                groupVertically: true,
                barRods: [
                  if (b.$3 > 0 || b.$4 == 0)
                    BarChartRodData(
                      toY: b.$3 / 100,
                      width: barW,
                      borderRadius: BorderRadius.vertical(top: Radius.circular(barW / 3)),
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [c.primary.withValues(alpha: 0.75), c.primary],
                      ),
                    ),
                  if (b.$4 > 0)
                    BarChartRodData(
                      fromY: b.$3 / 100,
                      toY: (b.$3 + b.$4) / 100,
                      width: barW,
                      color: Colors.transparent,
                      borderSide: BorderSide(color: c.primary, width: 1.5),
                      borderRadius: BorderRadius.vertical(top: Radius.circular(barW / 3)),
                    ),
                ],
              ),
          ],
        ),
      );
    }

    Widget frame(double height) => WorkChartFrame(
      height: height,
      count: bars.length,
      minSlot: hourly ? 11 : 7,
      labelWidth: days <= 7 ? 30 : 26,
      builder: (context, width, every) => build(width, every),
    );
    return LayoutBuilder(
      builder: (context, box) {
        final h = box.maxHeight.isFinite ? box.maxHeight : 226.0;
        if (!showLegend) return frame(h);
        return Column(
          children: [
            Expanded(child: LayoutBuilder(builder: (context, b) => frame(b.maxHeight))),
            const SizedBox(height: 6),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 16,
              runSpacing: 4,
              children: [
                _Legend(
                  filled: true,
                  label: hourly
                      ? tr(context, 'Worked', 'Trabajado')
                      : tr(context, 'Worked Day', 'Día trabajado'),
                ),
                _Legend(filled: false, label: tr(context, 'Projected', 'Previsto')),
              ],
            ),
          ],
        );
      },
    );
  }

  static int _niceStep(double max) {
    final raw = max / 5;
    if (raw <= 1) return 1;
    final mag = math.pow(10, (math.log(raw) / math.ln10).floor()).toInt();
    for (final m in [1, 2, 5, 10]) {
      if (raw <= m * mag) return m * mag;
    }
    return 10 * mag;
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.filled, required this.label});
  final bool filled;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.primary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 11,
          height: 11,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: filled ? c : Colors.transparent,
            border: Border.all(color: c, width: 1.5),
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}

// ── Predictor ────────────────────────────────────────────────────────────────

class _Predictor extends ConsumerStatefulWidget {
  const _Predictor({required this.now, required this.open});
  final DateTime now;
  final WorkOpen open;

  @override
  ConsumerState<_Predictor> createState() => _PredictorState();
}

class _PredictorState extends ConsumerState<_Predictor> {
  late final WorkSettings _s = ref.read(workSettingsProvider);
  late double _hours = _s.predHours;
  late int _days = _s.predDays;
  late PredictPeriod _period = _s.predPeriod;
  late final _rate = TextEditingController();
  int? _rateCents;

  @override
  void initState() {
    super.initState();
    _rateCents = _s.predRate;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final r = _rateCents ?? _defaultRate();
      _rateCents = r;
      _rate.text = (r / 100).toStringAsFixed(2);
      setState(() {});
    });
  }

  int _defaultRate() {
    final id = ref.read(workJobFilterProvider);
    final jobs = ref.read(jobProfilesProvider);
    return (jobs.firstWhereOrNull((j) => j.id == id) ?? jobs.firstOrNull)?.job.hourlyRateCents ?? 0;
  }

  @override
  void dispose() {
    _rate.dispose();
    super.dispose();
  }

  void _save() => ref.read(workActionsProvider).saveSettings({
    'pH': _hours,
    'pD': _days,
    'pR': _rateCents,
    'pP': _period.name,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final settings = ref.watch(workSettingsProvider);
    final inputs = ref.watch(workInputsProvider);
    final jobId = ref.watch(workJobFilterProvider);
    final cur = jobId == null
        ? settings.currency
        : (ref.watch(jobByIdProvider)[jobId]?.currencyCode ?? settings.currency);
    final p = predictSimple(
      hoursPerDay: _hours,
      daysPerWeek: _days,
      rateCents: _rateCents ?? 0,
      period: _period,
      now: widget.now,
    );
    // Compare with the last finished period of the same kind.
    final today = dayOf(widget.now);
    final (pf, pt) = switch (_period) {
      PredictPeriod.day => (addDays(today, -1), today),
      PredictPeriod.week => (
        addDays(weekStart(today, settings.firstWeekday), -7),
        weekStart(today, settings.firstWeekday),
      ),
      PredictPeriod.month => (DateTime(today.year, today.month - 1), DateTime(today.year, today.month)),
      PredictPeriod.year => (DateTime(today.year - 1), DateTime(today.year)),
    };
    final last = inputs.summary(pf, pt, widget.now, jobId: jobId).worked.cents;
    final diff = p.cents - last;
    final lastName = switch (_period) {
      PredictPeriod.day => tr(context, 'yesterday', 'ayer'),
      PredictPeriod.week => tr(context, 'last week', 'la semana pasada'),
      PredictPeriod.month => tr(context, 'last month', 'el mes pasado'),
      PredictPeriod.year => tr(context, 'last year', 'el año pasado'),
    };

    final header = Row(
      children: [
        Icon(Icons.auto_awesome_outlined, size: 24, color: c.primary),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            tr(context, 'Earnings Predictor', 'Predicción'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        SizedBox(
          width: 118,
          child: PrismSelect<PredictPeriod>.compact(
            value: _period,
            items: [
              PrismSelectItem(value: PredictPeriod.day, label: tr(context, 'Today', 'Hoy')),
              PrismSelectItem(value: PredictPeriod.week, label: tr(context, 'This Week', 'Semana')),
              PrismSelectItem(value: PredictPeriod.month, label: tr(context, 'This Month', 'Mes')),
              PrismSelectItem(value: PredictPeriod.year, label: tr(context, 'This Year', 'Año')),
            ],
            onChanged: (v) {
              if (v == null) return;
              setState(() => _period = v);
              _save();
            },
          ),
        ),
      ],
    );

    final left = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 4),
        Text(
          tr(
            context,
            'Estimate how much you could earn based on your planned hours.',
            'Calcula cuánto podrías ganar según tus horas previstas.',
          ),
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.end,
          children: [
            _Field(
              label: tr(context, 'Hours per Day', 'Horas/día'),
              child: WorkStepper(
                value: _hours.toStringAsFixed(1),
                semanticLabel: tr(context, 'hours per day', 'horas por día'),
                onMinus: _hours <= 0.5
                    ? null
                    : () => setState(() {
                        _hours -= 0.5;
                        _save();
                      }),
                onPlus: _hours >= 24
                    ? null
                    : () => setState(() {
                        _hours += 0.5;
                        _save();
                      }),
              ),
            ),
            _Field(
              label: tr(context, 'Days per Week', 'Días/semana'),
              child: WorkStepper(
                value: '$_days',
                semanticLabel: tr(context, 'days per week', 'días por semana'),
                onMinus: _days <= 1
                    ? null
                    : () => setState(() {
                        _days--;
                        _save();
                      }),
                onPlus: _days >= 7
                    ? null
                    : () => setState(() {
                        _days++;
                        _save();
                      }),
              ),
            ),
            _Field(
              label: tr(context, 'Hourly Wage', 'Salario/hora'),
              child: SizedBox(
                width: 110,
                height: 42,
                child: TextField(
                  controller: _rate,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                  decoration: InputDecoration(
                    isDense: true,
                    prefixText: NumberFormat.simpleCurrency(name: cur).currencySymbol,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: c.onSurface.withValues(alpha: 0.22)),
                    ),
                  ),
                  onChanged: (v) {
                    final cents = parseMoneyToCents(v);
                    if (cents == null) return;
                    setState(() => _rateCents = cents);
                    _save();
                  },
                ),
              ),
            ),
          ],
        ),
      ],
    );

    final right = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          tr(context, 'Estimated Earnings', 'Estimación'),
          textAlign: TextAlign.center,
          style: theme.textTheme.titleSmall?.copyWith(color: c.primary, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            workMoney(p.cents, cur),
            style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        Text(
          '(${(p.seconds / 3600).toStringAsFixed(1)} ${tr(context, 'hours', 'horas')})',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 10),
        if (last > 0 || diff != 0)
          WorkBadge(
            filled: true,
            maxLines: 3,
            leading: Icon(Icons.auto_awesome, size: 14, color: c.primary),
            label:
                '${diff >= 0 ? '+' : '−'}${workMoney(diff.abs(), cur)} ${tr(context, 'from', 'vs')} $lastName',
          ),
        if (p.averageMonth)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              tr(
                context,
                'Uses this month’s ${DateTime(widget.now.year, widget.now.month + 1, 0).day} days.',
                'Usa los ${DateTime(widget.now.year, widget.now.month + 1, 0).day} días de este mes.',
              ),
              textAlign: TextAlign.center,
              style: theme.textTheme.labelSmall,
            ),
          ),
      ],
    );

    return WorkPanel(
      accent: true,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, box) {
              if (box.maxWidth < 330) {
                return Column(children: [left, const Divider(height: 24), right]);
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 62, child: left),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 38,
                    child: Container(
                      padding: const EdgeInsets.only(left: 10),
                      decoration: BoxDecoration(
                        border: Border(left: BorderSide(color: c.onSurface.withValues(alpha: 0.25))),
                      ),
                      child: right,
                    ),
                  ),
                ],
              );
            },
          ),
          Align(
            alignment: Alignment.centerRight,
            child: InkWell(
              onTap: () => widget.open('earnings'),
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.only(top: 6, left: 6),
                child: Text(
                  tr(context, 'More prediction modes ›', 'Más modos ›'),
                  style: theme.textTheme.labelMedium?.copyWith(color: c.primary),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({required this.label, required this.child});
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(label, style: Theme.of(context).textTheme.labelMedium),
      const SizedBox(height: 6),
      child,
    ],
  );
}

// ── Quick cards ──────────────────────────────────────────────────────────────

class _QuickCards extends StatelessWidget {
  const _QuickCards({required this.open});
  final WorkOpen open;

  @override
  Widget build(BuildContext context) {
    final cards = [
      WorkQuickCard(
        icon: Icons.edit_calendar_outlined,
        title: tr(context, 'Add Shift', 'Añadir turno'),
        subtitle: tr(context, 'Log a past or future shift', 'Registra un turno pasado o futuro'),
        onTap: () => showWorkShiftEditor(context),
      ),
      WorkQuickCard(
        icon: Icons.calendar_month_outlined,
        title: tr(context, 'Schedule', 'Horario'),
        subtitle: tr(context, 'View or plan your upcoming shifts', 'Mira o planifica tus turnos'),
        onTap: () => open('schedule'),
      ),
      WorkQuickCard(
        icon: Icons.payments_outlined,
        title: tr(context, 'Paycheck', 'Nómina'),
        subtitle: tr(context, 'Track pay periods & deposits', 'Periodos de pago y depósitos'),
        onTap: () => open('paychecks'),
      ),
      WorkQuickCard(
        icon: Icons.track_changes_outlined,
        title: tr(context, 'Goals', 'Metas'),
        subtitle: tr(context, 'Set earnings or savings goals', 'Metas de ganancias o ahorro'),
        onTap: () => open('goals'),
      ),
    ];
    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth >= 360) {
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, card) in cards.indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(child: card),
                ],
              ],
            ),
          );
        }
        // Two per row, each row as tall as its tallest card (a fixed grid
        // aspect ratio clipped the text on small phones).
        return Column(
          children: [
            for (var i = 0; i < cards.length; i += 2) ...[
              if (i > 0) const SizedBox(height: 8),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: cards[i]),
                    const SizedBox(width: 8),
                    Expanded(child: i + 1 < cards.length ? cards[i + 1] : const SizedBox()),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
