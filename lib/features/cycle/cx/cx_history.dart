// Cycle History: every cycle, newest first, expandable to its days and
// logs. Cycles can be compared, their bleeding dates corrected, and the
// records exported. Long histories load a page at a time.
import 'package:prism_plurality/shared/widgets/prism_reveal.dart';
import 'package:prism_plurality/features/cycle/cx/cx_catalog.dart';
import 'package:prism_plurality/features/cycle/cx/cx_data.dart';
import 'package:prism_plurality/features/cycle/cx/cx_log.dart';
import 'package:prism_plurality/features/cycle/cx/cx_widgets.dart';
import 'package:prism_plurality/features/cycle/utils/cycle_stats.dart';
import 'package:prism_plurality/shared/share_file.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

const _page = 12;

class CxHistory extends ConsumerStatefulWidget {
  const CxHistory({super.key});

  @override
  ConsumerState<CxHistory> createState() => _CxHistoryState();
}

class _CxHistoryState extends ConsumerState<CxHistory> {
  int _shown = _page;
  final _open = <DateTime>{};
  final _compare = <DateTime>[];

  /// Headmate filter: null = everyone, '' = unattributed only.
  String? _member;

  bool _matches(CxLog l) => switch (_member) {
    null => true,
    '' => l.members.isEmpty,
    final m => l.members.contains(m),
  };

  void _toggleCompare(CxCycle c) {
    setState(() {
      if (_compare.remove(c.start)) return;
      if (_compare.length == 2) _compare.removeAt(0);
      _compare.add(c.start);
    });
  }

  Future<void> _export({CxCycle? only}) async {
    final days = ref.read(cxDayIndexProvider);
    final cycles = ref.read(cxCyclesProvider);
    final names = cxMemberNames(ref);
    final pick = only == null ? cycles : [only];
    final filtered = only == null
        ? days
        : {
            for (final e in days.entries)
              if (only.contains(e.value.day)) e.key: e.value,
          };
    final format = await PrismSheet.show<String>(
      context: context,
      title: tr(context, 'Export', 'Exportar'),
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PrismListRow(
            leading: const Icon(Icons.table_chart_outlined),
            title: Text(tr(ctx, 'Spreadsheet (CSV)', 'Hoja de cálculo (CSV)')),
            subtitle: Text(tr(ctx, 'One row per logged day', 'Una fila por día registrado')),
            onTap: () => Navigator.of(ctx).pop('csv'),
          ),
          PrismListRow(
            leading: const Icon(Icons.data_object),
            title: const Text('JSON'),
            subtitle: Text(
              tr(ctx, 'Full detail, for backups or other apps', 'Todo el detalle, para copias u otras apps'),
            ),
            onTap: () => Navigator.of(ctx).pop('json'),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              tr(
                ctx,
                'Private entries you can’t see aren’t included. The file goes only where you share it.',
                'No se incluyen las entradas privadas que no puedes ver. El archivo solo va adonde lo compartas.',
              ),
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
    if (format == null || !mounted) return;
    final stamp = CycleStats.dateKey(DateTime.now());
    if (format == 'csv') {
      await shareTextFile(context, 'prism-cycle-$stamp.csv', cxExportCsv(filtered, pick, memberNames: names));
    } else {
      await shareTextFile(context, 'prism-cycle-$stamp.json', cxExportJson(filtered, pick));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final s = ref.watch(cxSettingsProvider);
    final cycles = ref.watch(cxCyclesProvider).reversed.toList();
    final logs = ref.watch(cxLogsProvider);
    final names = cxMemberNames(ref);
    final hidden = ref.watch(cxHiddenCountProvider);
    final cyc = cxCycleWord(context, s);
    final per = cxPeriodWord(context, s);
    final contributors = {for (final l in logs) ...l.members}.where(names.containsKey).toList()
      ..sort((a, b) => names[a]!.toLowerCase().compareTo(names[b]!.toLowerCase()));

    if (cycles.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 24),
        child: EmptyState(
          icon: const Icon(Icons.history),
          title: tr(context, 'No history yet', 'Aún no hay historial'),
          subtitle: tr(
            context,
            'Each $cyc appears here once a $per is logged.',
            'Cada $cyc aparece aquí cuando registras un $per.',
          ),
        ),
      );
    }

    final byStart = {for (final c in cycles) c.start: c};
    final comparing = [for (final d in _compare) ?byStart[d]];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(
                tr(context, '${cycles.length} ${cyc}s recorded', '${cycles.length} ${cyc}s registrados'),
                style: t.textTheme.labelLarge,
              ),
            ),
            TextButtonLike(label: tr(context, 'Export', 'Exportar'), icon: Icons.ios_share, onTap: _export),
          ],
        ),
        if (contributors.isNotEmpty)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              children: [
                PrismChip(
                  label: tr(context, 'Everyone', 'Todos'),
                  selected: _member == null,
                  onTap: () => setState(() => _member = null),
                ),
                const SizedBox(width: 6),
                PrismChip(
                  label: tr(context, 'Unattributed', 'Sin atribuir'),
                  selected: _member == '',
                  onTap: () => setState(() => _member = ''),
                ),
                for (final m in contributors) ...[
                  const SizedBox(width: 6),
                  PrismChip(
                    label: names[m]!,
                    selected: _member == m,
                    onTap: () => setState(() => _member = m),
                  ),
                ],
              ],
            ),
          ),
        if (hidden > 0)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              tr(
                context,
                '$hidden private ${hidden == 1 ? 'entry is' : 'entries are'} hidden from the current fronter.',
                '$hidden ${hidden == 1 ? 'entrada privada está oculta' : 'entradas privadas están ocultas'} para quien está al frente.',
              ),
              style: t.textTheme.labelSmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
            ),
          ),
        if (comparing.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: _CompareCard(cycles: comparing, onClear: () => setState(_compare.clear)),
          ),
        const SizedBox(height: 8),
        for (final c in cycles.take(_shown))
          _CycleTile(
            cycle: c,
            open: _open.contains(c.start),
            comparing: _compare.contains(c.start),
            logs: [
              for (final l in logs)
                if (c.contains(l.day) && _matches(l)) l,
            ]..sort((a, b) => b.day.compareTo(a.day)),
            names: names,
            onToggle: () =>
                setState(() => _open.contains(c.start) ? _open.remove(c.start) : _open.add(c.start)),
            onCompare: () => _toggleCompare(c),
            onExport: () => _export(only: c),
          ),
        if (cycles.length > _shown)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: PrismButton(
              label: tr(context, 'Show older ${cyc}s', 'Ver ${cyc}s anteriores'),
              icon: Icons.expand_more,
              onPressed: () => setState(() => _shown += _page),
            ),
          ),
        const SizedBox(height: 12),
      ],
    );
  }
}

class _CycleTile extends ConsumerWidget {
  const _CycleTile({
    required this.cycle,
    required this.open,
    required this.comparing,
    required this.logs,
    required this.names,
    required this.onToggle,
    required this.onCompare,
    required this.onExport,
  });
  final CxCycle cycle;
  final bool open;
  final bool comparing;
  final List<CxLog> logs;
  final Map<String, String> names;
  final VoidCallback onToggle;
  final VoidCallback onCompare;
  final VoidCallback onExport;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final s = ref.watch(cxSettingsProvider);
    final days = ref.watch(cxDayIndexProvider);
    final c = cycle;
    final end = c.end ?? cxDay(DateTime.now());
    final per = cxPeriodWord(context, s);
    final symptomCounts = <String, int>{};
    var logged = 0;
    for (var d = c.start; !d.isAfter(end); d = cxAdd(d, 1)) {
      final x = days[CycleStats.dateKey(d)];
      if (x == null || !x.hasAnything) continue;
      logged++;
      for (final k in x.symptoms.keys) {
        symptomCounts[k] = (symptomCounts[k] ?? 0) + 1;
      }
    }
    final top = symptomCounts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final subtitle = [
      if (c.length != null)
        tr(context, '${c.length} days', '${c.length} días')
      else
        tr(context, 'In progress', 'En curso'),
      tr(context, '$per ${c.periodDays} d', '$per ${c.periodDays} d'),
      tr(context, '$logged logged', '$logged registrados'),
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: PrismSurface(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              button: true,
              expanded: open,
              child: InkWell(
                onTap: onToggle,
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      CxFlowDrops(flow: 3, size: 12, color: t.colorScheme.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              c.end == null
                                  ? '${cxDate(context, c.start, year: true)} – ${tr(context, 'now', 'ahora')}'
                                  : cxRangeText(context, c.start, c.end!),
                              style: t.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            Text(subtitle, style: t.textTheme.bodySmall),
                          ],
                        ),
                      ),
                      Icon(
                        open ? Icons.expand_less : Icons.expand_more,
                        color: t.colorScheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            PrismReveal(open: open, child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _PeriodStrip(cycle: c),
                    if (top.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(tr(context, 'Most logged', 'Más registrados'), style: t.textTheme.labelLarge),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          for (final e in top.take(6))
                            PrismChip(
                              label:
                                  '${cxSymptomLabels[e.key] == null ? e.key : cxL(context, cxSymptomLabels[e.key]!)} · ${e.value}',
                              selected: false,
                              onTap: () {},
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        TextButtonLike(
                          label: tr(context, 'Correct dates', 'Corregir fechas'),
                          icon: Icons.edit_calendar_outlined,
                          onTap: () => showCxCorrectDates(context, c),
                        ),
                        TextButtonLike(
                          label: comparing
                              ? tr(context, 'Comparing', 'Comparando')
                              : tr(context, 'Compare', 'Comparar'),
                          icon: comparing ? Icons.check_box : Icons.check_box_outline_blank,
                          onTap: onCompare,
                        ),
                        TextButtonLike(
                          label: tr(context, 'Export', 'Exportar'),
                          icon: Icons.ios_share,
                          onTap: onExport,
                        ),
                      ],
                    ),
                    if (logs.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(tr(context, 'Logs', 'Registros'), style: t.textTheme.labelLarge),
                      for (final l in logs.take(30))
                        CxLogTile(
                          log: l,
                          names: names,
                          showDate: true,
                          onTap: () => showCxLog(context, editing: l),
                        ),
                      if (logs.length > 30)
                        Text(
                          tr(
                            context,
                            '${logs.length - 30} more — open a day in the calendar to see them.',
                            '${logs.length - 30} más — abre un día en el calendario para verlos.',
                          ),
                          style: t.textTheme.labelSmall,
                        ),
                    ],
                  ],
                ),
              )),
          ],
        ),
      ),
    );
  }
}

/// The cycle's days as a strip of small squares: filled for bleeding,
/// outlined for spotting, so it reads without colour.
class _PeriodStrip extends ConsumerWidget {
  const _PeriodStrip({required this.cycle});
  final CxCycle cycle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Theme.of(context).colorScheme;
    final days = ref.watch(cxDayIndexProvider);
    final end = cycle.end ?? cxDay(DateTime.now());
    final n = cxDaysBetween(cycle.start, end) + 1;
    return Semantics(
      label: tr(context, '$n days', '$n días'),
      child: Wrap(
        spacing: 3,
        runSpacing: 3,
        children: [
          for (var i = 0; i < n; i++)
            () {
              final d = cxAdd(cycle.start, i);
              final x = days[CycleStats.dateKey(d)];
              final f = x?.flow ?? 0;
              return GestureDetector(
                onTap: () => showCxDay(context, d),
                child: Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: f >= 2
                        ? cxFlowColor(context, f)
                        : (x?.hasAnything ?? false
                              ? c.onSurface.withValues(alpha: 0.18)
                              : c.onSurface.withValues(alpha: 0.06)),
                    border: f == 1 ? Border.all(color: c.primary, width: 1.5) : null,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              );
            }(),
        ],
      ),
    );
  }
}

class _CompareCard extends ConsumerWidget {
  const _CompareCard({required this.cycles, required this.onClear});
  final List<CxCycle> cycles;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final days = ref.watch(cxDayIndexProvider);
    if (cycles.length < 2) {
      return PrismSurface(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Expanded(
              child: Text(
                tr(context, 'Pick one more to compare.', 'Elige uno más para comparar.'),
                style: t.textTheme.bodySmall,
              ),
            ),
            TextButtonLike(label: tr(context, 'Clear', 'Quitar'), onTap: onClear),
          ],
        ),
      );
    }
    final sorted = [...cycles]..sort((a, b) => a.start.compareTo(b.start));
    (int, int, Set<String>) info(CxCycle c) {
      final end = c.end ?? cxDay(DateTime.now());
      var logged = 0, sym = 0;
      final all = <String>{};
      for (var d = c.start; !d.isAfter(end); d = cxAdd(d, 1)) {
        final x = days[CycleStats.dateKey(d)];
        if (x == null || !x.hasAnything) continue;
        logged++;
        if (x.symptoms.isNotEmpty) sym++;
        all.addAll(x.symptoms.keys);
      }
      return (logged, sym, all);
    }

    final a = sorted[0], b = sorted[1];
    final ia = info(a), ib = info(b);
    final shared = ia.$3.intersection(ib.$3);
    String lbl(String k) => cxSymptomLabels[k] == null ? k : cxL(context, cxSymptomLabels[k]!);
    return PrismSurface(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${cxDate(context, a.start, year: true)}  ·  ${cxDate(context, b.start, year: true)}',
                  style: t.textTheme.titleSmall,
                ),
              ),
              TextButtonLike(label: tr(context, 'Clear', 'Quitar'), onTap: onClear),
            ],
          ),
          CxMetricRow(
            label: tr(context, 'Length', 'Duración'),
            value: '${a.length ?? '…'}  ·  ${b.length ?? '…'}',
          ),
          CxMetricRow(
            label: tr(context, 'Bleeding days', 'Días de sangrado'),
            value: '${a.periodDays}  ·  ${b.periodDays}',
          ),
          CxMetricRow(label: tr(context, 'Logged days', 'Días registrados'), value: '${ia.$1}  ·  ${ib.$1}'),
          CxMetricRow(
            label: tr(context, 'Days with symptoms', 'Días con síntomas'),
            value: '${ia.$2}  ·  ${ib.$2}',
          ),
          if (shared.isNotEmpty)
            CxMetricRow(label: tr(context, 'In both', 'En ambos'), value: shared.map(lbl).take(3).join(', ')),
        ],
      ),
    );
  }
}

/// Correct a cycle's recorded bleeding: add days, or remove days that were
/// logged by mistake. Symptoms and notes are kept.
Future<void> showCxCorrectDates(BuildContext context, CxCycle cycle) => PrismSheet.show<void>(
  context: context,
  title: tr(context, 'Correct dates', 'Corregir fechas'),
  builder: (ctx) => _CorrectDates(cycle: cycle),
);

class _CorrectDates extends ConsumerStatefulWidget {
  const _CorrectDates({required this.cycle});
  final CxCycle cycle;

  @override
  ConsumerState<_CorrectDates> createState() => _CorrectDatesState();
}

class _CorrectDatesState extends ConsumerState<_CorrectDates> {
  late DateTime _from = widget.cycle.start;
  late DateTime _to = cxAdd(widget.cycle.start, widget.cycle.periodDays - 1);
  bool _busy = false;

  Future<void> _pick(bool start) async {
    final d = await showPrismDatePicker(
      context: context,
      initialDate: start ? _from : _to,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (d == null) return;
    setState(() {
      if (start) {
        _from = cxDay(d);
        if (_to.isBefore(_from)) _to = _from;
      } else {
        _to = cxDay(d);
        if (_to.isBefore(_from)) _from = _to;
      }
    });
  }

  Future<void> _run(bool add) async {
    setState(() => _busy = true);
    final a = ref.read(cxActionsProvider);
    if (add) {
      await a.markPeriod(_from, _to);
    } else {
      await a.clearPeriod(_from, _to);
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final per = cxPeriodWord(context, ref.watch(cxSettingsProvider));
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr(
            context,
            'Choose the days, then record them as $per days or remove recorded bleeding. Symptoms and notes stay.',
            'Elige los días y regístralos como días de $per o quita el sangrado registrado. Síntomas y notas se mantienen.',
          ),
          style: t.textTheme.bodySmall,
        ),
        const SizedBox(height: 10),
        PrismListRow(
          leading: const Icon(Icons.first_page),
          title: Text(tr(context, 'From', 'Desde')),
          trailing: Text(cxDate(context, _from, year: true)),
          onTap: () => _pick(true),
        ),
        PrismListRow(
          leading: const Icon(Icons.last_page),
          title: Text(tr(context, 'To', 'Hasta')),
          trailing: Text(cxDate(context, _to, year: true)),
          onTap: () => _pick(false),
        ),
        const SizedBox(height: 10),
        PrismButton(
          label: tr(context, 'Record as $per', 'Registrar como $per'),
          icon: Icons.water_drop_outlined,
          tone: PrismButtonTone.filled,
          enabled: !_busy,
          onPressed: () => _run(true),
        ),
        const SizedBox(height: 8),
        PrismButton(
          label: tr(context, 'Remove recorded bleeding', 'Quitar sangrado registrado'),
          icon: Icons.remove_circle_outline,
          enabled: !_busy,
          onPressed: () => _run(false),
        ),
      ],
    );
  }
}
