import 'package:go_router/go_router.dart';

import 'package:prism_plurality/core/router/app_routes.dart';
import 'package:prism_plurality/features/care/care_data.dart';
import 'package:prism_plurality/features/care/care_needs.dart';
import 'package:prism_plurality/features/care/care_signal.dart';
import 'package:prism_plurality/features/care/care_time_loss.dart';
import 'package:prism_plurality/features/care/care_warning.dart';
import 'package:prism_plurality/features/headmates/headmate_tools.dart';
import 'package:prism_plurality/features/safety_plan/safety_plan.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';
import 'package:prism_plurality/shared/widgets/tab_scroll_reset.dart';

enum CareTab { today, signal, timeLoss, needs, headsUp }

String careTabLabel(BuildContext c, CareTab t) => switch (t) {
  CareTab.today => tr(c, 'Today', 'Hoy'),
  CareTab.signal => tr(c, 'Quiet signal', 'Señal silenciosa'),
  CareTab.timeLoss => tr(c, 'Lost time', 'Tiempo perdido'),
  CareTab.needs => tr(c, 'Basic needs', 'Necesidades'),
  CareTab.headsUp => tr(c, 'Heads-up', 'Aviso'),
};

IconData careTabIcon(CareTab t) => switch (t) {
  CareTab.today => PhosphorIcons.sunHorizon(),
  CareTab.signal => PhosphorIcons.bellSimpleRinging(),
  CareTab.timeLoss => PhosphorIcons.hourglassMedium(),
  CareTab.needs => PhosphorIcons.checkCircle(),
  CareTab.headsUp => PhosphorIcons.cloudSun(),
};

Future<void> openCare(BuildContext context, {CareTab tab = CareTab.today}) => Navigator.of(context, rootNavigator: true).push(
  MaterialPageRoute<void>(builder: (_) => CareScreen(tab: tab)),
);

class CareScreen extends ConsumerStatefulWidget {
  const CareScreen({super.key, this.tab = CareTab.today});
  final CareTab tab;
  @override
  ConsumerState<CareScreen> createState() => _CareScreenState();
}

class _CareScreenState extends ConsumerState<CareScreen> {
  late CareTab _tab = widget.tab;

  @override
  Widget build(BuildContext context) {
    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: tr(context, 'Care', 'Cuidado'),
        subtitle: tr(context, 'Looking after the body and each other', 'Cuidar del cuerpo y de cada uno'),
        showBackButton: Navigator.of(context).canPop(),
      ),
      topBarMaxWidth: PrismTokens.contentMaxWidth,
      bodyPadding: EdgeInsets.zero,
      body: TabScrollReset(
        id: _tab,
        child: ClampedBody(
          child: ListView(
            padding: EdgeInsets.only(top: 8, bottom: 32 + NavBarInset.of(context)),
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    for (final t in CareTab.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: PrismChip(
                          label: careTabLabel(context, t),
                          avatar: Icon(careTabIcon(t), size: 16),
                          selected: _tab == t,
                          onTap: () => setState(() => _tab = t),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SectionSwitcher(
                  id: _tab,
                  child: switch (_tab) {
                    CareTab.today => CareTodayView(onTab: (t) => setState(() => _tab = t)),
                    CareTab.signal => const QuietSignalView(),
                    CareTab.timeLoss => const TimeLossView(),
                    CareTab.needs => const NeedsView(),
                    CareTab.headsUp => const HeadsUpView(),
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class CareTodayView extends ConsumerWidget {
  const CareTodayView({super.key, required this.onTab});
  final ValueChanged<CareTab> onTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final s = ref.watch(careSettingsProvider);
    final low = ref.watch(lowCapacityProvider);
    final auto = ref.watch(lowCapacityAutoProvider);

    Widget tile(IconData icon, String label, VoidCallback onTap) => Expanded(
      child: HubInset(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        child: Column(
          children: [
            Icon(icon, size: 24, color: cs.primary),
            const SizedBox(height: 6),
            Text(label, textAlign: TextAlign.center, style: theme.textTheme.labelMedium),
          ],
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const OpenSignalsBanner(),
        const HeadsUpCard(always: true),
        const SizedBox(height: 12),
        Row(
          children: [
            tile(PhosphorIcons.bellSimpleRinging(), tr(context, 'Quiet signal', 'Señal'), () => showSendSignal(context)),
            const SizedBox(width: 8),
            tile(PhosphorIcons.hourglassMedium(), tr(context, 'I lost time', 'Perdí tiempo'), () => showTimeLossEditor(context)),
            const SizedBox(width: 8),
            tile(PhosphorIcons.checkCircle(), tr(context, 'Needs check', 'Necesidades'), () => showNeedsCheck(context)),
          ],
        ),
        const SizedBox(height: 12),
        HubCard(
          title: tr(context, 'Low-capacity mode', 'Modo baja energía'),
          icon: PhosphorIcons.batteryLow(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                tr(
                  context,
                  'For hard days. Home shrinks to the basics (medication, food and water, rest, your support plan), and birthday, holiday and horoscope notifications pause. Medication and other reminders keep working.',
                  'Para días difíciles. Inicio se reduce a lo básico (medicación, comida y agua, descanso, tu plan de apoyo) y se pausan los avisos de cumpleaños, festivos y horóscopo. La medicación y otros recordatorios siguen funcionando.',
                ),
                style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 8),
              PrismSwitchRow(
                title: tr(context, 'Low-capacity mode', 'Modo baja energía'),
                subtitle: auto ? tr(context, 'On because of who is fronting', 'Activado por quien está al frente') : null,
                value: low,
                padding: EdgeInsets.zero,
                enabled: !auto,
                onChanged: (v) => setLowCapacity(ref, v),
              ),
              const SizedBox(height: 10),
              Text(tr(context, 'Turn on by itself when these headmates front', 'Activar solo cuando estén al frente'), style: theme.textTheme.labelLarge),
              const SizedBox(height: 6),
              HmMemberChips(
                selected: s.lowCapacityMembers.toSet(),
                onChanged: (v) => saveCareSettings(ref, {'lowCapMembers': [...v]}),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        HubCard(
          title: tr(context, 'More', 'Más'),
          icon: PhosphorIcons.dotsThreeOutline(),
          child: Column(
            children: [
              for (final t in [CareTab.signal, CareTab.timeLoss, CareTab.needs, CareTab.headsUp])
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: HubInset(
                    onTap: () => onTab(t),
                    child: Row(
                      children: [
                        Icon(careTabIcon(t), size: 18, color: cs.primary),
                        const SizedBox(width: 10),
                        Expanded(child: Text(careTabLabel(context, t), style: theme.textTheme.bodyLarge)),
                        Icon(PhosphorIcons.caretRight(), size: 16),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// What Home shows while low-capacity mode is on.
class LowCapacityHomeCard extends ConsumerWidget {
  const LowCapacityHomeCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final auto = ref.watch(lowCapacityAutoProvider);

    Widget tile(IconData icon, String label, VoidCallback onTap) => Expanded(
      child: HubInset(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 6),
        child: Column(
          children: [
            Icon(icon, size: 28, color: cs.primary),
            const SizedBox(height: 8),
            Text(label, textAlign: TextAlign.center, style: theme.textTheme.labelLarge),
          ],
        ),
      ),
    );

    return HubCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              HubIconBadge(PhosphorIcons.batteryLow(), size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr(context, 'Just the basics today', 'Hoy, solo lo básico'), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                    Text(tr(context, 'That’s enough.', 'Con eso basta.'), style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              tile(PhosphorIcons.pill(), tr(context, 'Meds', 'Medicación'), () => context.push(AppRoutePaths.health)),
              const SizedBox(width: 8),
              tile(PhosphorIcons.forkKnife(), tr(context, 'Food & water', 'Comer y beber'), () => showNeedsCheck(context)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              tile(PhosphorIcons.bed(), tr(context, 'Rest', 'Descansar'), () => context.push(AppRoutePaths.sleep)),
              const SizedBox(width: 8),
              tile(PhosphorIcons.lifebuoy(), tr(context, 'Support plan', 'Plan de apoyo'), () => openSafetyPlans(context)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              tile(PhosphorIcons.bellSimpleRinging(), tr(context, 'Quiet signal', 'Señal'), () => showSendSignal(context)),
              const SizedBox(width: 8),
              tile(PhosphorIcons.hourglassMedium(), tr(context, 'I lost time', 'Perdí tiempo'), () => showTimeLossEditor(context)),
            ],
          ),
          const SizedBox(height: 12),
          if (auto)
            Text(
              tr(context, 'On because of who is fronting. Change this in Care.', 'Activado por quien está al frente. Cámbialo en Cuidado.'),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            )
          else
            Center(
              child: PrismButton(
                label: tr(context, 'Show full Home', 'Mostrar Inicio completo'),
                density: PrismControlDensity.compact,
                onPressed: () => setLowCapacity(ref, false),
              ),
            ),
        ],
      ),
    );
  }
}

/// Signals and the heads-up, above everything else on Home.
class CareHomeBanners extends ConsumerWidget {
  const CareHomeBanners({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = ref.watch(openSignalsProvider).isNotEmpty;
    final heads = ref.watch(headsUpProvider) != null;
    if (!open && !heads) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const OpenSignalsBanner(),
          if (heads) const HeadsUpCard(),
        ],
      ),
    );
  }
}
