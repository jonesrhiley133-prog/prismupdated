// Home card for Fitness: a running workout, or this week at a glance with a
// start button. Counts only; no streaks, no calories.
import 'package:go_router/go_router.dart';

import 'package:prism_plurality/core/features/feature_state.dart' show featureEnabledProvider;
import 'package:prism_plurality/core/router/app_routes.dart';
import 'package:prism_plurality/features/fitness/fx/fx_data.dart';
import 'package:prism_plurality/features/fitness/fx/fx_workouts.dart';
import 'package:prism_plurality/features/fitness/health/health_sync.dart' show dayKey;
import 'package:prism_plurality/features/fitness/utils/fitness.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

class FxHomeCard extends ConsumerWidget {
  const FxHomeCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(featureEnabledProvider('fitness'))) return const SizedBox.shrink();
    final t = Theme.of(context);
    final now = DateTime.now();
    final live = ref.watch(fxLiveProvider);
    if (live.isNotEmpty) {
      return PrismSurface(
        onTap: () => context.go(AppRoutePaths.fitness),
        accentColor: t.colorScheme.primary,
        child: Row(
          children: [
            Icon(Icons.directions_run, color: t.colorScheme.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                tr(
                  context,
                  '${fxWorkoutTitle(context, ref, live.first)} in progress · ${fxClock(fxElapsed(live.first, now))}',
                  '${fxWorkoutTitle(context, ref, live.first)} en curso · ${fxClock(fxElapsed(live.first, now))}',
                ),
                style: t.textTheme.bodyMedium,
              ),
            ),
          ],
        ),
      );
    }
    final workouts = ref.watch(fxWorkoutsProvider);
    final ws = weekStart(now);
    final week = totalsBetween(workouts, ws, ws.add(const Duration(days: 7)));
    final steps = ref.watch(fxDaysProvider)[dayKey(now)]?['steps'];
    final planned = ref.watch(fxTemplatesProvider).where((tp) => tp.plannedOn(now)).firstOrNull;
    return PrismSurface(
      onTap: () => context.go(AppRoutePaths.fitness),
      child: Row(
        children: [
          Icon(AppIcons.navFitness, color: t.colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr(context, 'This week', 'Esta semana'), style: t.textTheme.titleSmall),
                Text(
                  [
                    tr(context, '${week.workouts} workouts', '${week.workouts} entrenamientos'),
                    '${week.minutes} min',
                    if (steps != null)
                      tr(context, '${steps.round()} steps today', '${steps.round()} pasos hoy'),
                    if (planned != null) tr(context, '${planned.name} planned', '${planned.name} prevista'),
                  ].join(' · '),
                  style: t.textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          PrismButton(
            label: tr(context, 'Start', 'Empezar'),
            density: PrismControlDensity.compact,
            onPressed: () => fxStartWorkout(context, ref, from: planned),
          ),
        ],
      ),
    );
  }
}
