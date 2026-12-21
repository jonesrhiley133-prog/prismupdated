import 'package:prism_plurality/features/care/care_data.dart';
import 'package:prism_plurality/shared/widgets/prism_spinner.dart';
import 'package:prism_plurality/features/care/care_needs.dart';
import 'package:prism_plurality/features/health/hub/health_hub_data.dart';
import 'package:prism_plurality/features/insights/views/cross_patterns_section.dart';
import 'package:prism_plurality/features/safety_plan/safety_plan.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';

String ewLabel(BuildContext c, String s) => switch (s) {
  EwSignal.sleep => tr(c, 'Sleep', 'Sueño'),
  EwSignal.mood => tr(c, 'Mood', 'Ánimo'),
  EwSignal.switches => tr(c, 'Switches', 'Cambios'),
  EwSignal.dissociation => tr(c, 'Dissociation', 'Disociación'),
  EwSignal.symptoms => tr(c, 'Health symptoms', 'Síntomas'),
  EwSignal.missedMeds => tr(c, 'Missed doses', 'Dosis olvidadas'),
  EwSignal.timeLoss => tr(c, 'Lost time', 'Tiempo perdido'),
  _ => s,
};

IconData ewIcon(String s) => switch (s) {
  EwSignal.sleep => PhosphorIcons.moon(),
  EwSignal.mood => PhosphorIcons.smiley(),
  EwSignal.switches => PhosphorIcons.arrowsLeftRight(),
  EwSignal.dissociation => PhosphorIcons.cloudFog(),
  EwSignal.symptoms => PhosphorIcons.heartbeat(),
  EwSignal.missedMeds => PhosphorIcons.pill(),
  _ => PhosphorIcons.hourglassMedium(),
};

/// "5.2 h" / "3.1 a day" / "2 this week", for one reading's value.
String ewValue(BuildContext c, String s, double v, {required bool recent}) {
  String n(double x) => x >= 10 || x == x.roundToDouble() ? x.round().toString() : x.toStringAsFixed(1);
  return switch (s) {
    EwSignal.sleep => '${n(v)} h',
    EwSignal.mood => '${n(v)}/5',
    EwSignal.missedMeds || EwSignal.timeLoss => recent ? tr(c, '${n(v)} this week', '${n(v)} esta semana') : tr(c, '${n(v)} a week', '${n(v)} por semana'),
    _ => tr(c, '${n(v)} a day', '${n(v)} al día'),
  };
}

/// Every reading, whether or not it's worse.
final earlyWarningProvider = Provider.autoDispose<List<EwReading>?>((ref) {
  final now = DateTime.now();
  final days = ref.watch(crossPatternDaysProvider(DateTime(now.year, now.month, now.day)));
  if (days == null) return null;
  final s = ref.watch(careSettingsProvider);
  return earlyWarning(
    days: days,
    today: now,
    only: s.signals.toSet(),
    missed: [
      for (final e in ref.watch(medEventsProvider))
        if (e.status == MedStatus.missed || e.status == MedStatus.skipped) e.scheduledFor ?? e.at,
    ],
    lost: [for (final t in ref.watch(timeLossProvider)) t.cameTo],
  );
});

/// The readings to show in the heads-up, or null when it shouldn't show.
final headsUpProvider = Provider.autoDispose<List<EwReading>?>((ref) {
  final s = ref.watch(careSettingsProvider);
  if (!s.headsUp) return null;
  final worse = [for (final r in ref.watch(earlyWarningProvider) ?? const <EwReading>[]) if (r.worse) r];
  if (worse.length < s.minSignals) return null;
  final d = s.dismissedAt;
  if (d != null && DateTime.now().difference(d).inDays < 5) return null;
  return worse;
});

/// The heads-up card for Home and the care page.
class HeadsUpCard extends ConsumerWidget {
  const HeadsUpCard({super.key, this.always = false});

  /// Show an "all steady" card instead of nothing.
  final bool always;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final worse = ref.watch(headsUpProvider);
    final low = ref.watch(lowCapacityProvider);
    if (worse == null) {
      if (!always) return const SizedBox.shrink();
      final s = ref.watch(careSettingsProvider);
      return HubCard(
        child: Row(
          children: [
            HubIconBadge(PhosphorIcons.sun(), size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                !s.headsUp
                    ? tr(context, 'The heads-up is off.', 'El aviso está desactivado.')
                    : tr(context, 'Nothing looks harder than usual right now.', 'Ahora mismo nada parece más difícil de lo habitual.'),
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ],
        ),
      );
    }
    final color = cs.tertiary;
    return HubCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              HubIconBadge(PhosphorIcons.cloudSun(), color: color, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr(context, 'This week looks harder than usual', 'Esta semana parece más difícil de lo habitual'), style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(
                      tr(context, 'Compared with your own usual. Be gentle with yourselves.', 'Comparado con lo habitual para vosotros. Cuidaos.'),
                      style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final r in worse)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Icon(ewIcon(r.signal), size: 16, color: color),
                  const SizedBox(width: 8),
                  Expanded(child: Text(ewLabel(context, r.signal), style: theme.textTheme.bodyMedium)),
                  Text(
                    '${ewValue(context, r.signal, r.recent, recent: true)} · ${tr(context, 'usually', 'normalmente')} ${ewValue(context, r.signal, r.usual, recent: false)}',
                    style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              PrismButton(
                label: tr(context, 'Support plan', 'Plan de apoyo'),
                icon: PhosphorIcons.lifebuoy(),
                tone: PrismButtonTone.filled,
                density: PrismControlDensity.compact,
                onPressed: () => openSafetyPlans(context),
              ),
              PrismButton(
                label: tr(context, 'Needs check', 'Necesidades'),
                icon: PhosphorIcons.checkCircle(),
                density: PrismControlDensity.compact,
                onPressed: () => showNeedsCheck(context),
              ),
              if (!low)
                PrismButton(
                  label: tr(context, 'Low-capacity mode', 'Modo baja energía'),
                  icon: PhosphorIcons.batteryLow(),
                  density: PrismControlDensity.compact,
                  onPressed: () => setLowCapacity(ref, true),
                ),
              PrismButton(
                label: tr(context, 'Not now', 'Ahora no'),
                density: PrismControlDensity.compact,
                onPressed: () => saveCareSettings(ref, {'ewDismissed': DateTime.now().toUtc().toIso8601String()}),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Future<void> setLowCapacity(WidgetRef ref, bool on) => saveCareSettings(ref, {
  'lowCap': on,
  'lowCapSince': on ? DateTime.now().toUtc().toIso8601String() : null,
});

/// Heads-up settings and every signal next to its usual level.
class HeadsUpView extends ConsumerWidget {
  const HeadsUpView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final s = ref.watch(careSettingsProvider);
    final readings = ref.watch(earlyWarningProvider);
    final enabled = s.signals.toSet();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr(
            context,
            'Prism compares the last week with the six weeks before it. When several things move the wrong way at once, a calm heads-up appears on Home. It only uses what you already log, and it never leaves your device.',
            'Prism compara la última semana con las seis anteriores. Si varias cosas empeoran a la vez, aparece un aviso tranquilo en Inicio. Solo usa lo que ya registras y nunca sale de tu dispositivo.',
          ),
          style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        const HeadsUpCard(always: true),
        const SizedBox(height: 12),
        HubCard(
          title: tr(context, 'This week against your usual', 'Esta semana frente a lo habitual'),
          icon: PhosphorIcons.chartLineUp(),
          child: readings == null
              ? Padding(padding: const EdgeInsets.all(12), child: Center(child: PrismSpinner(color: cs.primary)))
              : readings.isEmpty
              ? Text(
                  tr(context, 'Not enough logged yet. Readings appear after a few weeks of sleep, mood, fronting or other logs.', 'Aún no hay suficientes registros. Aparecen tras unas semanas de sueño, ánimo, frente u otros registros.'),
                  style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                )
              : Column(
                  children: [
                    for (final r in readings)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: HubInset(
                          child: Row(
                            children: [
                              Icon(ewIcon(r.signal), size: 18, color: r.worse ? cs.tertiary : cs.onSurfaceVariant),
                              const SizedBox(width: 10),
                              Expanded(child: Text(ewLabel(context, r.signal), style: theme.textTheme.bodyMedium)),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(ewValue(context, r.signal, r.recent, recent: true), style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
                                  Text('${tr(context, 'usually', 'normalmente')} ${ewValue(context, r.signal, r.usual, recent: false)}', style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
                                ],
                              ),
                              if (r.worse) ...[const SizedBox(width: 8), HubPill(tr(context, 'Harder', 'Peor'), color: cs.tertiary)],
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 12),
        HubCard(
          title: tr(context, 'Settings', 'Ajustes'),
          icon: PhosphorIcons.slidersHorizontal(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PrismSwitchRow(
                title: tr(context, 'Show the heads-up', 'Mostrar el aviso'),
                subtitle: tr(context, 'On Home and here', 'En Inicio y aquí'),
                value: s.headsUp,
                padding: EdgeInsets.zero,
                onChanged: (v) => saveCareSettings(ref, {'ewOn': v}),
              ),
              const SizedBox(height: 12),
              Text(tr(context, 'Watch', 'Vigilar'), style: theme.textTheme.labelLarge),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final sig in EwSignal.values)
                    PrismChip(
                      label: ewLabel(context, sig),
                      avatar: Icon(ewIcon(sig), size: 15),
                      selected: enabled.contains(sig),
                      onTap: () {
                        final next = {...enabled};
                        next.contains(sig) ? next.remove(sig) : next.add(sig);
                        saveCareSettings(ref, {'ewSignals': [for (final x in EwSignal.values) if (next.contains(x)) x]});
                      },
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Text(tr(context, 'Show it when this many look harder', 'Mostrarlo cuando empeoren'), style: theme.textTheme.labelLarge),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                children: [
                  for (final n in [1, 2, 3, 4])
                    PrismChip(
                      label: '$n',
                      selected: s.minSignals == n,
                      onTap: () => saveCareSettings(ref, {'ewMin': n}),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                tr(context, 'This is a nudge, not a diagnosis. Hard weeks happen; the heads-up just helps you notice sooner.', 'Es un empujón, no un diagnóstico. Las semanas difíciles pasan; el aviso solo ayuda a notarlo antes.'),
                style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
