// Home card for Cycle. Discreet by default (no "period" wording, since Home
// can be seen by others), hidden details while the Cycle lock is on, and no
// estimate when estimates are turned off.
import 'package:go_router/go_router.dart';

import 'package:prism_plurality/core/features/feature_state.dart' show featureEnabledProvider;
import 'package:prism_plurality/core/router/app_routes.dart';
import 'package:prism_plurality/features/cycle/cx/cx_data.dart';
import 'package:prism_plurality/features/cycle/cx/cx_log.dart';
import 'package:prism_plurality/features/cycle/cx/cx_widgets.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

class CxHomeCard extends ConsumerWidget {
  const CxHomeCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(featureEnabledProvider('cycle'))) return const SizedBox.shrink();
    final t = Theme.of(context);
    final s = ref.watch(cxSettingsProvider);
    final f = ref.watch(cxForecastProvider);
    final word = cxCap(s.discreet ? tr(context, 'tracker', 'registro') : cxCycleWord(context, s));
    final String line;
    if (s.lock) {
      line = tr(context, 'Locked. Open to see details.', 'Bloqueado. Ábrelo para ver detalles.');
    } else {
      final next = f.enabled && s.predictions ? f.upcoming.firstOrNull : null;
      line = [
        if (f.cycleDay != null) tr(context, 'Day ${f.cycleDay}', 'Día ${f.cycleDay}'),
        if (next != null)
          s.discreet
              ? tr(
                  context,
                  'next ${cxRangeText(context, next.earliest, next.latest)}',
                  'próximo ${cxRangeText(context, next.earliest, next.latest)}',
                )
              : tr(
                  context,
                  'next ${cxPeriodWord(context, s)} ${cxRangeText(context, next.earliest, next.latest)} (estimate)',
                  'próximo ${cxPeriodWord(context, s)} ${cxRangeText(context, next.earliest, next.latest)} (estimación)',
                ),
        if (f.cycleDay == null && next == null) tr(context, 'Nothing logged yet', 'Aún no hay registros'),
      ].join(' · ');
    }
    return PrismSurface(
      onTap: () => context.push(AppRoutePaths.cycle),
      child: Row(
        children: [
          Icon(AppIcons.navCycle, color: t.colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(word, style: t.textTheme.titleSmall),
                Text(line, style: t.textTheme.bodyMedium),
              ],
            ),
          ),
          if (!s.lock)
            PrismButton(
              label: tr(context, 'Log', 'Registrar'),
              density: PrismControlDensity.compact,
              onPressed: () => showCxLog(context),
            ),
        ],
      ),
    );
  }
}
