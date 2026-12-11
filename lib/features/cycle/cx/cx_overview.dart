// Cycle Overview: current cycle status with a progress ring, an interactive
// phase timeline, today's logs, insights, a unified summary and upcoming
// estimates. Sections can be hidden and reordered in Settings.
import 'package:prism_plurality/features/cycle/cx/cx_catalog.dart';
import 'package:prism_plurality/features/cycle/cx/cx_data.dart';
import 'package:prism_plurality/features/cycle/cx/cx_log.dart';
import 'package:prism_plurality/features/cycle/cx/cx_widgets.dart';
import 'package:prism_plurality/features/cycle/providers/cycle_providers.dart';
import 'package:prism_plurality/features/cycle/utils/cycle_advanced.dart';
import 'package:prism_plurality/features/cycle/utils/cycle_stats.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Overview sections in display order (settings order first).
List<String> cxSectionOrder(CxSettings s) {
  final all = cxDashboardSections.keys.toList();
  final saved = [
    for (final k in s.sectionOrder)
      if (all.contains(k)) k,
  ];
  return [
    ...saved,
    for (final k in all)
      if (!saved.contains(k)) k,
  ];
}

/// Builds the Overview as a list of section widgets (lazily placed by the
/// screen's list).
List<Widget> cxOverviewSections(BuildContext context, WidgetRef ref, {required ValueChanged<String> goTab}) {
  final s = ref.watch(cxSettingsProvider);
  final out = <Widget>[];
  for (final k in cxSectionOrder(s)) {
    if (s.hiddenSections.contains(k)) continue;
    out.add(switch (k) {
      'status' => const CxStatusCard(),
      'timeline' => const CxPhaseTimeline(),
      'today' => const _TodaySection(),
      'insights' => _InsightsPreview(goTab: goTab),
      'summary' => const CxSummary(),
      'upcoming' => const _Upcoming(),
      _ => const SizedBox.shrink(),
    });
  }
  out.add(
    Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Text(
        tr(
          context,
          'Prism shows estimates from what you log. They are not medical advice, not a diagnosis and not contraception.',
          'Prism muestra estimaciones a partir de lo que registras. No son consejo médico, ni diagnóstico, ni anticoncepción.',
        ),
        style: Theme.of(
          context,
        ).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    ),
  );
  return out;
}

class CxStatusCard extends ConsumerWidget {
  const CxStatusCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final s = ref.watch(cxSettingsProvider);
    final f = ref.watch(cxForecastProvider);
    final phases = ref.watch(cxPhasesProvider(cxLang(context)));
    final colors = [for (final p in phases) cxPhaseColor(context, p, s)];
    final today = cxDay(DateTime.now());
    final per = cxPeriodWord(context, s);
    final cyc = cxCycleWord(context, s);

    if (f.lastStart == null) {
      return PrismSurface(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tr(context, 'No ${cyc}s logged yet', 'Aún no hay ${cyc}s registrados'),
              style: t.textTheme.titleLarge,
            ),
            const SizedBox(height: 6),
            Text(
              tr(
                context,
                'Log the first day of your last $per to start. You can also import history from another app.',
                'Registra el primer día de tu último $per para empezar. También puedes importar historial de otra app.',
              ),
              style: t.textTheme.bodyMedium,
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                PrismButton(
                  label: tr(context, 'Log $per today', 'Registrar $per hoy'),
                  icon: Icons.water_drop_outlined,
                  tone: PrismButtonTone.filled,
                  onPressed: () => showCxLog(context, day: today, focus: 'flow'),
                ),
                PrismButton(
                  label: tr(context, 'A past date', 'Una fecha pasada'),
                  icon: Icons.edit_calendar_outlined,
                  onPressed: () async {
                    final d = await showPrismDatePicker(
                      context: context,
                      initialDate: today,
                      firstDate: DateTime(2000),
                      lastDate: today,
                    );
                    if (d != null && context.mounted) await showCxDay(context, d);
                  },
                ),
              ],
            ),
          ],
        ),
      );
    }

    final day = f.cycleDay;
    final phase = cxPhaseFor(day, phases);
    final phaseColor = phase == null ? t.colorScheme.primary : colors[phases.indexOf(phase)];
    final remaining = phase == null || day == null ? null : phase.endDay - day + 1;
    final next = f.next;

    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (phase != null)
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: phaseColor, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  tr(context, '${phase.name} phase · estimated', 'Fase ${phase.name} · estimada'),
                  style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        if (remaining != null && remaining > 0)
          Text(
            tr(
              context,
              'About $remaining day${remaining == 1 ? '' : 's'} left in this phase',
              'Quedan unos $remaining días en esta fase',
            ),
            style: t.textTheme.bodySmall,
          )
        else if (phase != null && day != null && day > phase.endDay)
          Text(
            tr(context, 'Longer than your usual $cyc so far', 'Más largo que tu $cyc habitual'),
            style: t.textTheme.bodySmall,
          ),
        const SizedBox(height: 10),
        _Line(
          icon: Icons.water_drop_outlined,
          text: f.bleedingToday > 0
              ? tr(
                  context,
                  'Bleeding today: ${cxFlowLabel(context, f.bleedingToday)}',
                  'Sangrado hoy: ${cxFlowLabel(context, f.bleedingToday)}',
                )
              : tr(context, 'No bleeding logged today', 'Sin sangrado registrado hoy'),
        ),
        _Line(
          icon: Icons.history,
          text: tr(
            context,
            'Last $per started ${cxDate(context, f.lastStart!)}',
            'Último $per: ${cxDate(context, f.lastStart!)}',
          ),
        ),
        if (!s.predictions)
          _Line(
            icon: Icons.visibility_off_outlined,
            text: tr(context, 'Predictions are off', 'Predicciones desactivadas'),
          )
        else if (next != null) ...[
          _Line(
            icon: Icons.event_outlined,
            text: tr(
              context,
              'Next $per estimated ${cxRangeText(context, next.earliest, next.latest)}',
              'Próximo $per estimado ${cxRangeText(context, next.earliest, next.latest)}',
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 26, top: 2),
            child: InkWell(
              onTap: () => _explain(context, ref),
              child: Text(
                '${cxConfidenceLabel(context, f.confidence)} · ${tr(context, 'why?', '¿por qué?')}',
                style: t.textTheme.labelMedium?.copyWith(
                  color: t.colorScheme.primary,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ),
        ] else
          _Line(
            icon: Icons.event_outlined,
            text: tr(
              context,
              'Log one more $per to see an estimate',
              'Registra un $per más para ver una estimación',
            ),
          ),
        if (s.phaseInfo && phase != null && cxPhaseInfo[phase.key] != null) ...[
          const SizedBox(height: 10),
          Text(
            cxL(context, cxPhaseInfo[phase.key]!),
            style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
          ),
        ],
      ],
    );

    final ring = CxCycleRing(
      phases: phases,
      colors: colors,
      cycleDay: day,
      length: f.layoutLength,
      size: 168,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(tr(context, 'Day', 'Día'), style: t.textTheme.labelMedium),
          Text(
            day == null ? '–' : '$day',
            style: t.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          if (f.meanLength != null)
            Text(
              tr(context, 'of ~${f.layoutLength}', 'de ~${f.layoutLength}'),
              style: t.textTheme.labelSmall,
            ),
        ],
      ),
    );

    return PrismSurface(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, box) => box.maxWidth < 460
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(child: ring),
                      const SizedBox(height: 14),
                      details,
                    ],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      ring,
                      const SizedBox(width: 20),
                      Expanded(child: details),
                    ],
                  ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              PrismButton(
                label: tr(context, 'Log', 'Registrar'),
                icon: Icons.add,
                tone: PrismButtonTone.filled,
                onPressed: () => showCxLog(context, day: today),
              ),
              PrismButton(
                label: tr(context, 'Today', 'Hoy'),
                icon: Icons.today_outlined,
                onPressed: () => showCxDay(context, today),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static Future<void> _explain(BuildContext context, WidgetRef ref) {
    final f = ref.read(cxForecastProvider);
    final s = ref.read(cxSettingsProvider);
    return PrismSheet.show<void>(
      context: context,
      title: tr(context, 'About this estimate', 'Sobre esta estimación'),
      builder: (ctx) {
        final t = Theme.of(ctx);
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                tr(
                  ctx,
                  'Based on ${f.sample} completed ${cxCycleWord(ctx, s)}${f.sample == 1 ? '' : 's'}${f.meanLength == null ? '' : ', averaging ${f.meanLength!.toStringAsFixed(1)} days'}${f.sd == null ? '' : ' (± ${f.sd!.toStringAsFixed(1)})'}. Recent ones count more.',
                  'Basado en ${f.sample} ${cxCycleWord(ctx, s)}s completos${f.meanLength == null ? '' : ', con media de ${f.meanLength!.toStringAsFixed(1)} días'}${f.sd == null ? '' : ' (± ${f.sd!.toStringAsFixed(1)})'}. Los recientes cuentan más.',
                ),
                style: t.textTheme.bodyMedium,
              ),
              const SizedBox(height: 10),
              for (final r in f.reasons)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline, size: 16, color: t.colorScheme.onSurfaceVariant),
                      const SizedBox(width: 8),
                      Expanded(child: Text(cxReasonText(ctx, r, s), style: t.textTheme.bodySmall)),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: t.colorScheme.onSurfaceVariant),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: t.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}

/// Horizontal phase bar. Tap a phase for its estimated days, the logs in
/// it and a short general description.
class CxPhaseTimeline extends ConsumerStatefulWidget {
  const CxPhaseTimeline({super.key});
  @override
  ConsumerState<CxPhaseTimeline> createState() => _CxPhaseTimelineState();
}

class _CxPhaseTimelineState extends ConsumerState<CxPhaseTimeline> {
  String? _open;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final s = ref.watch(cxSettingsProvider);
    final f = ref.watch(cxForecastProvider);
    final phases = ref.watch(cxPhasesProvider(cxLang(context)));
    if (phases.isEmpty) return const SizedBox.shrink();
    final total = phases.last.endDay;
    final day = f.cycleDay;
    final current = cxPhaseFor(day, phases);
    final selected = phases.where((p) => p.key == _open).firstOrNull ?? current;
    final days = ref.watch(cxDayIndexProvider);
    final cycles = ref.watch(cxCyclesProvider);
    final starts = [for (final c in cycles) c.start];

    // Logged days & top symptoms in the selected phase, across history.
    var logged = 0;
    final sym = <String, int>{};
    var inCurrent = 0;
    if (selected != null) {
      for (final x in days.values) {
        final p = cxPhaseFor(cycleDayOn(x.day, starts), phases);
        if (p?.key != selected.key || !x.hasAnything) continue;
        logged++;
        if (f.lastStart != null && !x.day.isBefore(f.lastStart!)) inCurrent++;
        for (final k in x.symptoms.keys) {
          sym[k] = (sym[k] ?? 0) + 1;
        }
      }
    }
    final top = sym.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final custom = {for (final c in ref.watch(cxCustomSymptomsProvider)) c.title: c.title};

    return CxSection(
      title: tr(context, 'Phases', 'Fases'),
      icon: Icons.timeline,
      child: PrismSurface(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayoutBuilder(
              builder: (context, box) {
                final w = box.maxWidth;
                return SizedBox(
                  height: 52,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        top: 16,
                        bottom: 12,
                        child: Row(
                          children: [
                            for (final p in phases)
                              Expanded(
                                flex: (p.endDay - p.startDay + 1).clamp(1, 60),
                                child: Semantics(
                                  button: true,
                                  selected: selected?.key == p.key,
                                  label: p.name,
                                  child: GestureDetector(
                                    onTap: () => setState(() => _open = p.key),
                                    child: Container(
                                      margin: const EdgeInsets.symmetric(horizontal: 1.5),
                                      decoration: BoxDecoration(
                                        color: cxPhaseColor(
                                          context,
                                          p,
                                          s,
                                        ).withValues(alpha: selected?.key == p.key ? 1 : 0.45),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (day != null)
                        Positioned(
                          left: ((day - 0.5) / total * w).clamp(0, w - 2) - 1,
                          top: 0,
                          bottom: 0,
                          child: Column(
                            children: [
                              Text(tr(context, 'today', 'hoy'), style: t.textTheme.labelSmall),
                              Expanded(child: Container(width: 2, color: t.colorScheme.onSurface)),
                            ],
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                for (final p in phases)
                  InkWell(
                    onTap: () => setState(() => _open = p.key),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          selected?.key == p.key ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                          size: 14,
                          color: cxPhaseColor(context, p, s),
                        ),
                        const SizedBox(width: 4),
                        Text(p.name, style: t.textTheme.labelMedium),
                      ],
                    ),
                  ),
              ],
            ),
            if (selected != null) ...[
              const Divider(height: 24),
              Text(selected.name, style: t.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(
                [
                  tr(
                    context,
                    'Days ${selected.startDay}–${selected.endDay} (estimated)',
                    'Días ${selected.startDay}–${selected.endDay} (estimado)',
                  ),
                  if (f.lastStart != null)
                    cxRangeText(
                      context,
                      cxAdd(f.lastStart!, selected.startDay - 1),
                      cxAdd(f.lastStart!, selected.endDay - 1),
                    ),
                ].join(' · '),
                style: t.textTheme.bodySmall,
              ),
              const SizedBox(height: 6),
              Text(
                tr(
                  context,
                  '$logged logged day${logged == 1 ? '' : 's'} in this phase overall, $inCurrent this ${cxCycleWord(context, s)}.',
                  '$logged días registrados en esta fase en total, $inCurrent en este ${cxCycleWord(context, s)}.',
                ),
                style: t.textTheme.bodySmall,
              ),
              if (top.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    tr(context, 'Most recorded: ', 'Lo más registrado: ') +
                        top
                            .take(3)
                            .map((e) {
                              final l = cxSymptomLabels[e.key];
                              return '${l == null ? custom[e.key] ?? e.key : cxL(context, l)} (${e.value})';
                            })
                            .join(', '),
                    style: t.textTheme.bodySmall,
                  ),
                ),
              if (s.phaseInfo && cxPhaseInfo[selected.key] != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    cxL(context, cxPhaseInfo[selected.key]!),
                    style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TodaySection extends ConsumerWidget {
  const _TodaySection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final today = cxDay(DateTime.now());
    final key = CycleStats.dateKey(today);
    final s = ref.watch(cxSettingsProvider);
    final logs = [
      for (final l in ref.watch(cxLogsProvider))
        if (l.date == key) l,
    ];
    final names = cxMemberNames(ref);
    final quick = <(String, String, IconData)>[
      if (s.categories.contains('flow'))
        ('flow', tr(context, 'Bleeding', 'Sangrado'), Icons.water_drop_outlined),
      if (s.categories.contains('symptoms'))
        ('symptoms', tr(context, 'Symptoms', 'Síntomas'), Icons.healing_outlined),
      if (s.categories.contains('feelings'))
        ('feelings', tr(context, 'Feelings', 'Emociones'), Icons.psychology_outlined),
      if (s.categories.contains('sleep')) ('sleep', tr(context, 'Sleep', 'Sueño'), Icons.bedtime_outlined),
      ('note', tr(context, 'Note', 'Nota'), Icons.notes),
    ];
    return CxSection(
      title: tr(context, 'Today', 'Hoy'),
      icon: Icons.today_outlined,
      trailing: TextButtonLike(
        label: tr(context, 'Day record', 'Registro del día'),
        onTap: () => showCxDay(context, today),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final q in quick)
                PrismChip(
                  label: q.$2,
                  selected: false,
                  avatar: Icon(q.$3, size: 16),
                  onTap: () => showCxLog(context, day: today, focus: q.$1),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (logs.isEmpty)
            Text(tr(context, 'Nothing logged today.', 'Nada registrado hoy.'), style: t.textTheme.bodySmall)
          else
            for (final l in logs)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: CxLogTile(
                  log: l,
                  names: names,
                  onTap: () => showCxLog(context, editing: l),
                ),
              ),
        ],
      ),
    );
  }
}

class _InsightsPreview extends ConsumerWidget {
  const _InsightsPreview({required this.goTab});
  final ValueChanged<String> goTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final obs = cxCurrentObservations(ref, cxLang(context));
    final es = cxEs(context);
    return CxSection(
      title: tr(context, 'Insights', 'Observaciones'),
      icon: Icons.insights_outlined,
      trailing: TextButtonLike(label: tr(context, 'See all', 'Ver todo'), onTap: () => goTab('insights')),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [for (final o in obs.take(2)) CxObservationTile(o: o, es: es)],
      ),
    );
  }
}

/// Observations over all data (used by Overview and Insights).
List<CxObservation> cxCurrentObservations(WidgetRef ref, String lang, {DateTime? from, DateTime? to}) {
  final days = ref.watch(cxDayIndexProvider);
  final filtered = from == null && to == null
      ? days
      : {
          for (final e in days.entries)
            if ((from == null || !e.value.day.isBefore(from)) && (to == null || !e.value.day.isAfter(to)))
              e.key: e.value,
        };
  return cxObservations(
    cycles: ref.watch(cxCyclesProvider),
    days: filtered,
    phases: ref.watch(cxPhasesProvider(lang)),
    today: DateTime.now(),
    sleep: ref.watch(cxSleepByDayProvider),
    mood: ref.watch(cxMoodByDayProvider),
  );
}

class CxObservationTile extends StatelessWidget {
  const CxObservationTile({super.key, required this.o, required this.es});
  final CxObservation o;
  final bool es;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final icon = switch (o.kind) {
      'symptom' => Icons.healing_outlined,
      'sleep' => Icons.bedtime_outlined,
      'mood' => Icons.mood,
      'energy' => Icons.bolt_outlined,
      'regularity' || 'length' => Icons.straighten,
      _ => Icons.hourglass_empty,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: PrismSurface(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: t.colorScheme.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(es ? o.es : o.en, style: t.textTheme.bodyMedium),
                  const SizedBox(height: 4),
                  Text(
                    es
                        ? 'Basado en ${o.count} observaciones'
                        : 'Based on ${o.count} observation${o.count == 1 ? '' : 's'}',
                    style: t.textTheme.labelSmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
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

/// All cycle statistics in one surface: rows, not a grid of boxes.
class CxSummary extends ConsumerWidget {
  const CxSummary({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final s = ref.watch(cxSettingsProvider);
    final stats = ref.watch(cycleStatsProvider);
    final cycles = ref.watch(cxCyclesProvider);
    final f = ref.watch(cxForecastProvider);
    final days = ref.watch(cxDayIndexProvider);
    final done = [
      for (final c in cycles)
        if (c.length != null) c.length!,
    ];
    final variation = cycleVariability(done);
    final cyc = cxCycleWord(context, s);
    final per = cxPeriodWord(context, s);
    String d(num v) => tr(context, '${v.round()} days', '${v.round()} días');

    if (cycles.isEmpty) {
      return CxSection(
        title: tr(context, 'Summary', 'Resumen'),
        icon: Icons.summarize_outlined,
        child: Text(
          tr(
            context,
            'Statistics appear once a $per is logged.',
            'Las estadísticas aparecen al registrar un $per.',
          ),
          style: t.textTheme.bodySmall,
        ),
      );
    }
    return CxSection(
      title: tr(context, 'Summary', 'Resumen'),
      icon: Icons.summarize_outlined,
      child: PrismSurface(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Column(
          children: [
            CxMetricRow(
              label: tr(context, 'Average $cyc length', 'Duración media del $cyc'),
              value: stats.averageCycleLength == null ? '–' : d(stats.averageCycleLength!),
              hint: done.isEmpty ? tr(context, 'Needs a completed $cyc', 'Necesita un $cyc completo') : null,
            ),
            CxMetricRow(
              label: tr(context, 'Average $per length', 'Duración media del $per'),
              value: stats.averagePeriodLength == null ? '–' : d(stats.averagePeriodLength!),
            ),
            CxMetricRow(
              label: tr(context, 'Variation', 'Variación'),
              value: variation == null ? '–' : '± ${variation.toStringAsFixed(1)}',
              hint: variation == null
                  ? tr(context, 'Needs 3 completed ${cyc}s', 'Necesita 3 ${cyc}s completos')
                  : null,
            ),
            CxMetricRow(
              label: tr(context, 'Shortest · longest', 'Más corto · más largo'),
              value: done.isEmpty
                  ? '–'
                  : '${d(done.reduce((a, b) => a < b ? a : b))} · ${d(done.reduce((a, b) => a > b ? a : b))}',
            ),
            CxMetricRow(
              label: tr(context, 'Completed ${cyc}s', '${cxCap(cyc)}s completos'),
              value: '${done.length}',
            ),
            CxMetricRow(
              label: tr(context, 'Logged days', 'Días registrados'),
              value: '${days.values.where((x) => x.hasAnything).length}',
            ),
            CxMetricRow(
              label: tr(context, 'Last $per', 'Último $per'),
              value: cxDate(context, cycles.last.start),
            ),
            CxMetricRow(
              label: tr(context, 'Next $per (estimated)', 'Próximo $per (estimado)'),
              value: !s.predictions
                  ? tr(context, 'Off', 'Desactivado')
                  : f.next == null
                  ? '–'
                  : cxRangeText(context, f.next!.earliest, f.next!.latest),
            ),
          ],
        ),
      ),
    );
  }
}

class _Upcoming extends ConsumerWidget {
  const _Upcoming();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final s = ref.watch(cxSettingsProvider);
    final f = ref.watch(cxForecastProvider);
    if (!s.predictions || f.upcoming.isEmpty) return const SizedBox.shrink();
    final per = cxPeriodWord(context, s);
    return CxSection(
      title: tr(context, 'Upcoming estimates', 'Próximas estimaciones'),
      icon: Icons.event_note_outlined,
      child: PrismSurface(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, u) in f.upcoming.indexed) ...[
              if (i > 0) const Divider(height: 14),
              Text(
                tr(
                  context,
                  '${cxCap(per)} ${cxRangeText(context, u.earliest, u.latest)}',
                  '${cxCap(per)} ${cxRangeText(context, u.earliest, u.latest)}',
                ),
                style: t.textTheme.titleSmall,
              ),
              if (s.fertile && u.fertileStart != null)
                Text(
                  tr(
                    context,
                    'Estimated fertile window ${cxRangeText(context, u.fertileStart!, u.fertileEnd!)}',
                    'Ventana fértil estimada ${cxRangeText(context, u.fertileStart!, u.fertileEnd!)}',
                  ),
                  style: t.textTheme.bodySmall,
                ),
            ],
            const SizedBox(height: 8),
            Text(
              tr(
                context,
                'Ranges widen further out. Fertile-window estimates are not reliable contraception.',
                'Los rangos se amplían a futuro. La ventana fértil estimada no es un anticonceptivo fiable.',
              ),
              style: t.textTheme.labelSmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
