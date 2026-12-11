// Cycle Insights: charts and observations drawn only from logged data, over
// a chosen range of cycles. Every observation says how many records support
// it; nothing here claims a cause or a diagnosis.
import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';

import 'package:prism_plurality/features/cycle/cx/cx_catalog.dart';
import 'package:prism_plurality/features/cycle/cx/cx_data.dart';
import 'package:prism_plurality/features/cycle/cx/cx_overview.dart';
import 'package:prism_plurality/features/cycle/cx/cx_widgets.dart';
import 'package:prism_plurality/features/fitness/fx/fx_data.dart' show fxDaysProvider;
import 'package:prism_plurality/features/cycle/utils/cycle_advanced.dart';
import 'package:prism_plurality/features/cycle/utils/cycle_stats.dart';
import 'package:prism_plurality/features/work/center/work_widgets.dart' show WorkChartFrame, workAxisReserve;
import 'package:prism_plurality/shared/ui_kit.dart';

class CxInsights extends ConsumerStatefulWidget {
  const CxInsights({super.key});

  @override
  ConsumerState<CxInsights> createState() => _CxInsightsState();
}

class _CxInsightsState extends ConsumerState<CxInsights> {
  CxRange _range = CxRange.last6;
  (DateTime, DateTime)? _custom;
  String? _symptom;

  Future<void> _pickCustom() async {
    final now = DateTime.now();
    final from = await showPrismDatePicker(
      context: context,
      initialDate: _custom?.$1 ?? cxAdd(now, -90),
      firstDate: DateTime(2000),
      lastDate: now,
    );
    if (from == null || !mounted) return;
    final to = await showPrismDatePicker(
      context: context,
      initialDate: now.isBefore(from) ? from : now,
      firstDate: from,
      lastDate: now,
    );
    if (to == null || !mounted) return;
    setState(() {
      _custom = (cxDay(from), cxDay(to));
      _range = CxRange.custom;
    });
  }

  String _rangeLabel(CxRange r, String cyc) => switch (r) {
    CxRange.current => tr(context, 'Current', 'Actual'),
    CxRange.previous => tr(context, 'Previous', 'Anterior'),
    CxRange.last3 => tr(context, 'Last 3', 'Últimos 3'),
    CxRange.last6 => tr(context, 'Last 6', 'Últimos 6'),
    CxRange.last12 => tr(context, 'Last 12', 'Últimos 12'),
    CxRange.all => tr(context, 'All', 'Todo'),
    CxRange.custom => tr(context, 'Custom…', 'Personalizado…'),
  };

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final s = ref.watch(cxSettingsProvider);
    final lang = cxLang(context);
    final es = cxEs(context);
    final cycles = ref.watch(cxCyclesProvider);
    final days = ref.watch(cxDayIndexProvider);
    final phases = ref.watch(cxPhasesProvider(lang));
    final cyc = cxCycleWord(context, s);
    final per = cxPeriodWord(context, s);
    final custom = {for (final r in ref.watch(cxCustomSymptomsProvider)) r.title: r.title};
    String symLabel(String k) =>
        cxSymptomLabels[k] == null ? (custom[k] ?? k) : cxL(context, cxSymptomLabels[k]!);

    final range = cxRangeDates(_range, cycles, DateTime.now(), custom: _custom);
    final from = range?.$1, to = range?.$2;
    final inRange = [
      for (final c in cycles)
        if (range != null && !c.start.isAfter(to!) && (c.end == null || !c.end!.isBefore(from!))) c,
    ];
    final done = [
      for (final c in inRange)
        if (c.length != null) c,
    ];
    final observations = range == null
        ? const <CxObservation>[]
        : cxCurrentObservations(ref, lang, from: from, to: to);
    final freq = range == null
        ? const <MapEntry<String, int>>[]
        : cxSymptomFrequency(days, from: from, to: to);
    final loggedDays = days.values
        .where(
          (x) =>
              x.hasAnything && (from == null || !x.day.isBefore(from)) && (to == null || !x.day.isAfter(to)),
        )
        .length;
    final sym = _symptom ?? freq.firstOrNull?.key;

    final chips = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final r in CxRange.values)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: PrismChip(
                label: _rangeLabel(r, cyc),
                selected: _range == r,
                onTap: () => r == CxRange.custom ? _pickCustom() : setState(() => _range = r),
              ),
            ),
        ],
      ),
    );

    if (cycles.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 24),
        child: EmptyState(
          icon: const Icon(Icons.insights_outlined),
          title: tr(context, 'No insights yet', 'Aún no hay patrones'),
          subtitle: tr(
            context,
            'Insights come from what you log. Record a $per to begin.',
            'Los patrones salen de lo que registras. Registra un $per para empezar.',
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        chips,
        Padding(
          padding: const EdgeInsets.only(top: 6, left: 2),
          child: Text(
            range == null
                ? tr(
                    context,
                    'No completed ${cyc}s in this range yet.',
                    'Aún no hay ${cyc}s completos en este rango.',
                  )
                : '${cxRangeText(context, range.$1, range.$2)} · ${tr(context, '$loggedDays logged days', '$loggedDays días registrados')}',
            style: t.textTheme.labelMedium?.copyWith(color: t.colorScheme.onSurfaceVariant),
          ),
        ),
        CxSection(
          title: tr(context, 'Observations', 'Observaciones'),
          icon: Icons.lightbulb_outline,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (observations.isEmpty)
                Text(
                  tr(context, 'Nothing stands out in this range.', 'Nada destaca en este rango.'),
                  style: t.textTheme.bodySmall,
                ),
              for (final o in observations) CxObservationTile(o: o, es: es),
              Text(
                tr(
                  context,
                  'These describe what was logged. They don’t explain why, and they aren’t medical advice.',
                  'Describen lo registrado. No explican el porqué y no son consejo médico.',
                ),
                style: t.textTheme.labelSmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
        CxSection(
          title: tr(context, '${cxCap(cyc)} length', 'Duración del $cyc'),
          icon: Icons.straighten,
          child: done.isEmpty
              ? _Empty(tr(context, 'Needs a completed $cyc.', 'Necesita un $cyc completo.'))
              : _ChartCard(
                  points: [for (final c in done) (_short(context, c.start), c.length!.toDouble())],
                  unit: tr(context, 'days', 'días'),
                  footer: _regularity(context, done, cyc),
                ),
        ),
        CxSection(
          title: tr(context, '${cxCap(per)} duration', 'Duración del $per'),
          icon: Icons.water_drop_outlined,
          child: _ChartCard(
            points: [for (final c in inRange) (_short(context, c.start), c.periodDays.toDouble())],
            unit: tr(context, 'days', 'días'),
          ),
        ),
        CxSection(
          title: tr(context, 'Symptom frequency', 'Frecuencia de síntomas'),
          icon: Icons.healing_outlined,
          child: freq.isEmpty
              ? _Empty(
                  tr(
                    context,
                    'No symptoms logged in this range.',
                    'No hay síntomas registrados en este rango.',
                  ),
                )
              : PrismSurface(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      for (final e in freq.take(8))
                        _BarRow(
                          label: symLabel(e.key),
                          value: loggedDays == 0 ? 0 : e.value / loggedDays,
                          trailing: tr(
                            context,
                            '${e.value} of $loggedDays days',
                            '${e.value} de $loggedDays días',
                          ),
                          selected: e.key == sym,
                          onTap: () => setState(() => _symptom = e.key),
                        ),
                    ],
                  ),
                ),
        ),
        if (sym != null)
          CxSection(
            title: tr(context, 'Compare across ${cyc}s', 'Comparar entre ${cyc}s'),
            icon: Icons.compare_arrows,
            child: _SymptomCompare(
              symptom: sym,
              label: symLabel(sym),
              options: [for (final e in freq.take(12)) (e.key, symLabel(e.key))],
              onPick: (k) => setState(() => _symptom = k),
              cycles: inRange,
            ),
          ),
        CxSection(
          title: tr(context, 'Symptoms by phase', 'Síntomas por fase'),
          icon: Icons.donut_large_outlined,
          child: _ByPhase(
            data: cxSymptomsByPhase(days, cycles, phases, from: from, to: to),
            phases: phases,
            label: symLabel,
          ),
        ),
        CxSection(
          title: tr(context, 'Patterns by phase', 'Patrones por fase'),
          icon: Icons.timeline,
          child: _Patterns(from: from, to: to, phases: phases),
        ),
        if (done.length >= 2)
          CxSection(
            title: tr(context, 'Changes between ${cyc}s', 'Cambios entre ${cyc}s'),
            icon: Icons.swap_vert,
            child: _Changes(a: done[done.length - 2], b: done.last, label: symLabel),
          ),
        const SizedBox(height: 12),
      ],
    );
  }

  String? _regularity(BuildContext context, List<CxCycle> done, String cyc) {
    final v = cycleVariability([for (final c in done) c.length!]);
    if (v == null) {
      return tr(
        context,
        'Regularity needs 3 completed ${cyc}s.',
        'La regularidad necesita 3 ${cyc}s completos.',
      );
    }
    final word = v <= 2.5
        ? tr(context, 'very consistent', 'muy constante')
        : v <= 5
        ? tr(context, 'somewhat variable', 'algo variable')
        : tr(context, 'variable', 'variable');
    return tr(
      context,
      'Lengths vary by ± ${v.toStringAsFixed(1)} days ($word) across ${done.length} ${cyc}s.',
      'Las duraciones varían ± ${v.toStringAsFixed(1)} días ($word) en ${done.length} ${cyc}s.',
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(text, style: Theme.of(context).textTheme.bodySmall);
}

/// A bar chart of labelled values with an average line; scrolls inside its
/// card when there are many bars.
class _ChartCard extends StatelessWidget {
  const _ChartCard({required this.points, required this.unit, this.footer, this.maxY});
  final List<(String, double)> points;
  final String unit;
  final String? footer;
  final double? maxY;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final c = t.colorScheme;
    if (points.isEmpty) {
      return _Empty(tr(context, 'Nothing logged in this range.', 'Nada registrado en este rango.'));
    }
    final avg = points.fold<double>(0, (s, p) => s + p.$2) / points.length;
    final hi = points.fold<double>(0, (m, p) => math.max(m, p.$2));
    final double step, top;
    if (maxY != null) {
      top = maxY!;
      step = top <= 5 ? 1 : top / 4;
    } else {
      step = math.max(1, (hi * 1.15 / 4).ceil()).toDouble();
      top = step * 4;
    }
    String y(double v) => v.round().toString();
    final reserve = workAxisReserve(context, [for (var i = 0; i <= 4; i++) y(step * i)]);
    return PrismSurface(
      padding: const EdgeInsets.fromLTRB(8, 8, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          WorkChartFrame(
            height: 180,
            count: points.length,
            minSlot: 26,
            labelWidth: 46,
            builder: (context, width, every) {
              final slot = (width - reserve) / math.max(1, points.length);
              final barW = (slot * 0.55).clamp(4.0, 22.0);
              return BarChart(
                BarChartData(
                  maxY: top,
                  minY: 0,
                  borderData: FlBorderData(show: false),
                  gridData: FlGridData(
                    drawVerticalLine: false,
                    horizontalInterval: step,
                    getDrawingHorizontalLine: (_) =>
                        FlLine(color: c.onSurface.withValues(alpha: 0.08), strokeWidth: 1),
                  ),
                  extraLinesData: ExtraLinesData(
                    horizontalLines: [
                      HorizontalLine(y: avg, color: c.onSurfaceVariant, strokeWidth: 1, dashArray: [4, 4]),
                    ],
                  ),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(),
                    rightTitles: const AxisTitles(),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: reserve,
                        interval: step,
                        getTitlesWidget: (v, _) => Text(y(v), maxLines: 1, style: t.textTheme.labelSmall),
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
                          return Text(points[i].$1, maxLines: 1, style: t.textTheme.labelSmall);
                        },
                      ),
                    ),
                  ),
                  barTouchData: BarTouchData(
                    touchTooltipData: BarTouchTooltipData(
                      fitInsideHorizontally: true,
                      fitInsideVertically: true,
                      getTooltipItem: (g, _, _, _) => BarTooltipItem(
                        '${points[g.x].$1}\n${_fmt(points[g.x].$2)} $unit',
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
                            borderRadius: BorderRadius.circular(4),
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
            tr(
              context,
              'Dashed line: average ${_fmt(avg)} $unit',
              'Línea discontinua: media ${_fmt(avg)} $unit',
            ),
            style: t.textTheme.labelSmall?.copyWith(color: c.onSurfaceVariant),
          ),
          if (footer != null) Text(footer!, style: t.textTheme.bodySmall),
        ],
      ),
    );
  }
}

String _short(BuildContext c, DateTime d) => DateFormat.MMMd(Localizations.localeOf(c).toString()).format(d);

String _fmt(double v) => v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);

class _BarRow extends StatelessWidget {
  const _BarRow({
    required this.label,
    required this.value,
    required this.trailing,
    this.selected = false,
    this.onTap,
  });
  final String label;
  final double value;
  final String trailing;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Semantics(
      button: onTap != null,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: t.textTheme.bodyMedium?.copyWith(fontWeight: selected ? FontWeight.w700 : null),
                    ),
                  ),
                  if (selected) Icon(Icons.check, size: 14, color: t.colorScheme.primary),
                  const SizedBox(width: 6),
                  Text(
                    trailing,
                    style: t.textTheme.labelSmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              CxBar(value: value),
            ],
          ),
        ),
      ),
    );
  }
}

class _SymptomCompare extends ConsumerWidget {
  const _SymptomCompare({
    required this.symptom,
    required this.label,
    required this.options,
    required this.onPick,
    required this.cycles,
  });
  final String symptom;
  final String label;
  final List<(String, String)> options;
  final ValueChanged<String> onPick;
  final List<CxCycle> cycles;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final days = ref.watch(cxDayIndexProvider);
    final rows = cxSymptomByCycle(symptom, cycles, days, DateTime.now());
    // Average severity on days the symptom was logged, per cycle.
    final severity = <(String, double)>[];
    for (final c in cycles) {
      final end = c.end ?? cxDay(DateTime.now());
      final v = <int>[];
      for (var d = c.start; !d.isAfter(end); d = cxAdd(d, 1)) {
        final s = days[CycleStats.dateKey(d)]?.symptoms[symptom];
        if (s != null) v.add(s);
      }
      if (v.isNotEmpty) severity.add((_short(context, c.start), v.reduce((a, b) => a + b) / v.length));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final o in options)
              PrismChip(label: o.$2, selected: o.$1 == symptom, onTap: () => onPick(o.$1)),
          ],
        ),
        const SizedBox(height: 10),
        PrismSurface(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              for (final (c, withIt, logged) in rows.reversed)
                _BarRow(
                  label:
                      '${cxDate(context, c.start, year: true)}${c.current ? tr(context, ' (current)', ' (actual)') : ''}',
                  value: logged == 0 ? 0 : withIt / logged,
                  trailing: logged == 0
                      ? tr(context, 'no logs', 'sin registros')
                      : tr(context, '$withIt of $logged logged days', '$withIt de $logged días registrados'),
                ),
            ],
          ),
        ),
        if (severity.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            tr(
              context,
              '$label: average severity per cycle (1–3)',
              '$label: intensidad media por ciclo (1–3)',
            ),
            style: t.textTheme.labelLarge,
          ),
          const SizedBox(height: 6),
          _ChartCard(points: severity, unit: '', maxY: 3),
        ],
      ],
    );
  }
}

class _ByPhase extends ConsumerWidget {
  const _ByPhase({required this.data, required this.phases, required this.label});
  final Map<String, Map<String, int>> data;
  final List<CyclePhase> phases;
  final String Function(String) label;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final s = ref.watch(cxSettingsProvider);
    if (data.isEmpty) {
      return _Empty(
        tr(context, 'No symptoms logged in this range.', 'No hay síntomas registrados en este rango.'),
      );
    }
    final ranked = data.entries.toList()
      ..sort(
        (a, b) => b.value.values.fold(0, (x, y) => x + y).compareTo(a.value.values.fold(0, (x, y) => x + y)),
      );
    return PrismSurface(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final e in ranked.take(6)) ...[
            Text(label(e.key), style: t.textTheme.titleSmall),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final p in phases)
                  if ((e.value[p.key] ?? 0) > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        border: Border.all(color: cxPhaseColor(context, p, s)),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text('${p.name}: ${e.value[p.key]}', style: t.textTheme.labelSmall),
                    ),
              ],
            ),
            const SizedBox(height: 10),
          ],
          Text(
            tr(
              context,
              'Numbers are logged days in each phase.',
              'Los números son días registrados en cada fase.',
            ),
            style: t.textTheme.labelSmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

/// Average sleep, mood, energy and stress per phase, each with how many
/// days it rests on.
class _Patterns extends ConsumerWidget {
  const _Patterns({required this.from, required this.to, required this.phases});
  final DateTime? from;
  final DateTime? to;
  final List<CyclePhase> phases;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final s = ref.watch(cxSettingsProvider);
    final days = ref.watch(cxDayIndexProvider);
    final starts = [for (final c in ref.watch(cxCyclesProvider)) c.start];
    bool inR(String k) {
      final d = DateTime.tryParse(k);
      return d != null && (from == null || !d.isBefore(from!)) && (to == null || !d.isAfter(to!));
    }

    final sleep = <String, num>{...ref.watch(cxSleepByDayProvider)};
    for (final e in days.entries) {
      if (e.value.sleepQuality != null) sleep[e.key] = e.value.sleepQuality!;
    }
    final metrics = <(String, IconData, Map<String, num>)>[
      (tr(context, 'Sleep quality', 'Calidad del sueño'), Icons.bedtime_outlined, sleep),
      (tr(context, 'Mood', 'Ánimo'), Icons.mood, ref.watch(cxMoodByDayProvider)),
      (
        tr(context, 'Energy', 'Energía'),
        Icons.bolt_outlined,
        {
          for (final e in days.entries)
            if (e.value.feeling('energy') != null) e.key: e.value.feeling('energy')!,
        },
      ),
      (
        tr(context, 'Stress', 'Estrés'),
        Icons.speed,
        {
          for (final e in days.entries)
            if (e.value.feeling('stress') != null) e.key: e.value.feeling('stress')!,
        },
      ),
      // Shared with Fitness: imported or file-imported daily active minutes.
      (
        tr(context, 'Active minutes', 'Minutos activos'),
        Icons.directions_walk,
        {
          for (final e in ref.watch(fxDaysProvider).entries)
            if (e.value['activeMinutes'] != null) e.key: e.value['activeMinutes']!,
        },
      ),
    ];
    final cards = <Widget>[];
    for (final (name, icon, values) in metrics) {
      // 1–5 scales use 5 as the bar's full width; minutes use the highest
      // phase average.
      final minutes = icon == Icons.directions_walk;
      final per = <String, List<num>>{};
      for (final e in values.entries) {
        if (!inR(e.key)) continue;
        final p = cxPhaseFor(cycleDayOn(DateTime.parse(e.key), starts), phases);
        if (p != null) (per[p.key] ??= []).add(e.value);
      }
      final n = per.values.fold<int>(0, (a, l) => a + l.length);
      if (n == 0) continue;
      double avg(String k) => per[k]!.fold<num>(0, (a, b) => a + b) / per[k]!.length;
      final full = minutes ? per.keys.map(avg).fold<double>(1, (a, b) => b > a ? b : a) : 5.0;
      cards.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 16, color: t.colorScheme.primary),
                  const SizedBox(width: 6),
                  Expanded(child: Text(name, style: t.textTheme.titleSmall)),
                  Text(
                    minutes
                        ? tr(context, '$n days · minutes per day', '$n días · minutos al día')
                        : tr(context, '$n days · scale 1–5', '$n días · escala 1–5'),
                    style: t.textTheme.labelSmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
              for (final p in phases)
                if (per[p.key] != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 104,
                          child: Text(p.name, style: t.textTheme.bodySmall, overflow: TextOverflow.ellipsis),
                        ),
                        Expanded(
                          child: CxBar(
                            value: avg(p.key) / full,
                            color: cxPhaseColor(context, p, s),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 64,
                          child: Text(
                            '${avg(p.key).toStringAsFixed(minutes ? 0 : 1)} · ${per[p.key]!.length}',
                            textAlign: TextAlign.end,
                            style: t.textTheme.labelSmall,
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
    if (cards.isEmpty) {
      return _Empty(
        tr(
          context,
          'Log sleep, mood, energy or stress, or import active minutes, to see how they line up with phases.',
          'Registra sueño, ánimo, energía o estrés, o importa minutos activos, para ver cómo se relacionan con las fases.',
        ),
      );
    }
    return PrismSurface(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...cards,
          Text(
            tr(
              context,
              'Each row shows the average, then the number of days.',
              'Cada fila muestra la media y luego el número de días.',
            ),
            style: t.textTheme.labelSmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _Changes extends ConsumerWidget {
  const _Changes({required this.a, required this.b, required this.label});
  final CxCycle a;
  final CxCycle b;
  final String Function(String) label;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final days = ref.watch(cxDayIndexProvider);
    (int, Set<String>) symptoms(CxCycle c) {
      var n = 0;
      final all = <String>{};
      for (var d = c.start; !d.isAfter(c.end!); d = cxAdd(d, 1)) {
        final x = days[CycleStats.dateKey(d)];
        if (x == null || x.symptoms.isEmpty) continue;
        n++;
        all.addAll(x.symptoms.keys);
      }
      return (n, all);
    }

    final sa = symptoms(a), sb = symptoms(b);
    final added = sb.$2.difference(sa.$2), gone = sa.$2.difference(sb.$2);
    String diff(int x, int y) => y == x ? '=' : (y > x ? '+${y - x}' : '${y - x}');
    return PrismSurface(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              '${cxDate(context, a.start)} → ${cxDate(context, b.start)}',
              style: t.textTheme.labelMedium?.copyWith(color: t.colorScheme.onSurfaceVariant),
            ),
          ),
          CxMetricRow(
            label: tr(context, 'Length', 'Duración'),
            value: '${a.length} → ${b.length} (${diff(a.length!, b.length!)})',
          ),
          CxMetricRow(
            label: tr(context, 'Bleeding days', 'Días de sangrado'),
            value: '${a.periodDays} → ${b.periodDays} (${diff(a.periodDays, b.periodDays)})',
          ),
          CxMetricRow(
            label: tr(context, 'Days with symptoms', 'Días con síntomas'),
            value: '${sa.$1} → ${sb.$1} (${diff(sa.$1, sb.$1)})',
          ),
          if (added.isNotEmpty)
            CxMetricRow(
              label: tr(context, 'Newly logged', 'Nuevos registros'),
              value: added.map(label).take(3).join(', '),
            ),
          if (gone.isNotEmpty)
            CxMetricRow(
              label: tr(context, 'Not logged this time', 'No registrados esta vez'),
              value: gone.map(label).take(3).join(', '),
            ),
        ],
      ),
    );
  }
}
