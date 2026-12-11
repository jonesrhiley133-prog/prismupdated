// Fitness Overview: what's happening now and today, then the week. Rows and
// one chart instead of a grid of stat boxes.
import 'package:go_router/go_router.dart';

import 'package:prism_plurality/core/features/feature_state.dart';
import 'package:prism_plurality/features/fitness/fx/fx_data.dart';
import 'package:prism_plurality/features/fitness/fx/fx_widgets.dart';
import 'package:prism_plurality/features/fitness/fx/fx_workouts.dart';
import 'package:prism_plurality/features/fitness/health/health_banner.dart';
import 'package:prism_plurality/features/fitness/health/health_sync.dart';
import 'package:prism_plurality/features/fitness/utils/fitness.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

class FxOverviewTab extends ConsumerWidget {
  const FxOverviewTab({super.key, required this.goTab});
  final ValueChanged<String> goTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final now = DateTime.now();
    final live = ref.watch(fxLiveProvider);
    final workouts = ref.watch(fxWorkoutsProvider);
    final days = ref.watch(fxDaysProvider);
    final hs = ref.watch(healthSettingsProvider);
    final fs = ref.watch(fxSettingsProvider);
    final templates = ref.watch(fxTemplatesProvider).where((tp) => tp.plannedOn(now)).toList();
    final goals = ref.watch(trackerKindProvider(TrackerKind.fitnessGoal)).value ?? const <TrackerRecord>[];
    final today = days[dayKey(now)];
    final todayWorkouts = [
      for (final w in workouts)
        if (DateUtils.isSameDay(fxWhen(w), now)) w,
    ];
    final ws = weekStart(now);
    final week = totalsBetween(workouts, ws, ws.add(const Duration(days: 7)));
    final weeks = weeklyTotals(workouts, now);
    var weekSteps = 0;
    for (var d = ws; !d.isAfter(fxDay(now)); d = DateTime(d.year, d.month, d.day + 1)) {
      weekSteps += (days[dayKey(d)]?['steps'] ?? 0).round();
    }
    final integration = ref.watch(featureEnabledProvider('healthIntegration'));
    const todayKeys = ['steps', 'distanceKm', 'activeMinutes', 'floors', 'sleepMinutes', 'restingHr'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const HealthFitnessBanner(),
        for (final w in live) FxLiveCard(workout: w),
        if (live.isEmpty)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              PrismButton(
                label: tr(context, 'Start workout', 'Empezar entrenamiento'),
                icon: Icons.play_arrow,
                tone: PrismButtonTone.filled,
                onPressed: () => fxStartWorkout(context, ref),
              ),
              for (final tp in templates.take(3))
                PrismButton(
                  label: tp.name,
                  icon: Icons.list_alt,
                  onPressed: () => fxStartWorkout(context, ref, from: tp),
                ),
            ],
          ),
        FxSection(
          title: tr(context, 'Today', 'Hoy'),
          icon: Icons.today_outlined,
          child: PrismSurface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final k in todayKeys)
                  if (today?[k] != null && !fs.hiddenMetrics.contains(k))
                    FxRow(
                      icon: fxMetric(k)!.icon,
                      label: k == 'sleepMinutes'
                          ? tr(context, 'Sleep last night', 'Sueño anoche')
                          : fxMetric(k)!.label(context),
                      hint: today!.sources[k],
                      value: fxMetric(k)!.withUnit(today[k]!),
                    ),
                FxRow(
                  icon: Icons.fitness_center,
                  label: tr(context, 'Workouts', 'Entrenamientos'),
                  hint: todayWorkouts.isEmpty
                      ? null
                      : todayWorkouts.map((w) => fxWorkoutTitle(context, ref, w)).take(3).join(', '),
                  value: todayWorkouts.isEmpty
                      ? tr(context, 'None yet', 'Ninguno aún')
                      : '${todayWorkouts.length} · ${todayWorkouts.fold(0, (s, w) => s + workoutMinutes(w))} min',
                  onTap: () => goTab('activity'),
                ),
                if (today == null && integration)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      hs.connected
                          ? tr(
                              context,
                              'No health data for today yet. It appears after the next sync.',
                              'Aún no hay datos de salud de hoy. Aparecerán tras la próxima sincronización.',
                            )
                          : tr(
                              context,
                              'Steps, sleep and heart data appear here when you connect a health app.',
                              'Pasos, sueño y datos cardiacos aparecen aquí al conectar una app de salud.',
                            ),
                      style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
                    ),
                  ),
                if (today == null && integration && !hs.connected)
                  TextButtonLikeFx(
                    icon: Icons.watch_outlined,
                    label: tr(context, 'Devices & apps', 'Dispositivos y apps'),
                    onTap: () => context.push('/fitness/devices'),
                  ),
              ],
            ),
          ),
        ),
        FxSection(
          title: tr(context, 'This week', 'Esta semana'),
          icon: Icons.date_range_outlined,
          child: PrismSurface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FxRow(label: tr(context, 'Workouts', 'Entrenamientos'), value: '${week.workouts}'),
                FxRow(
                  label: tr(context, 'Workout minutes', 'Minutos de entrenamiento'),
                  value: '${week.minutes} min',
                ),
                if (week.km > 0)
                  FxRow(
                    label: tr(context, 'Distance in workouts', 'Distancia en entrenamientos'),
                    value: '${week.km.toStringAsFixed(1)} km',
                  ),
                if (weekSteps > 0)
                  FxRow(label: tr(context, 'Steps so far', 'Pasos hasta ahora'), value: '$weekSteps'),
                FxRow(
                  label: tr(context, 'Active weeks', 'Semanas activas'),
                  hint: tr(
                    context,
                    'Weeks with any workout, out of the last 8. Nothing resets.',
                    'Semanas con algún entrenamiento, de las últimas 8. Nada se reinicia.',
                  ),
                  value: '${fxActiveWeeks(workouts, now)}/8',
                ),
                const SizedBox(height: 10),
                Text(
                  tr(context, 'Workout minutes per week', 'Minutos de entrenamiento por semana'),
                  style: t.textTheme.labelLarge,
                ),
                const SizedBox(height: 6),
                FxChart(
                  points: [for (final (d, tot) in weeks) (d, tot.minutes.toDouble())],
                  unit: 'min',
                  height: 140,
                ),
              ],
            ),
          ),
        ),
        if (goals.isNotEmpty)
          FxSection(
            title: tr(context, 'Goals', 'Metas'),
            icon: Icons.flag_outlined,
            trailing: TextButtonLikeFx(label: tr(context, 'All', 'Todas'), onTap: () => goTab('goals')),
            child: PrismSurface(
              child: Column(
                children: [
                  for (final g in goals.take(3))
                    Builder(
                      builder: (context) {
                        final (cur, target) = fxGoalProgress(g, workouts, days, now);
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Expanded(child: Text(g.title)),
                                  Text('${fxNum(cur)} / ${fxNum(target)}', style: t.textTheme.titleSmall),
                                ],
                              ),
                              const SizedBox(height: 4),
                              TrackerBar(value: target == 0 ? 0 : (cur / target).clamp(0, 1).toDouble()),
                            ],
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
          ),
        if (workouts.isEmpty && today == null)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: FxEmpty(
              tr(
                context,
                'Start or log a workout, or connect a health app, to see your activity here.',
                'Empieza o registra un entrenamiento, o conecta una app de salud, para ver tu actividad aquí.',
              ),
              icon: Icons.directions_walk,
            ),
          ),
      ],
    );
  }
}
