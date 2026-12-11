// Health and Recovery tabs. Every chart says its unit, time range, source
// and whether the metric is available at all. Nothing is interpreted
// medically, and there is no readiness score: Recovery compares recent
// values with the person's own averages and says how many days that is.
import 'package:go_router/go_router.dart';

import 'package:prism_plurality/features/fitness/fx/fx_data.dart';
import 'package:prism_plurality/features/fitness/fx/fx_widgets.dart';
import 'package:prism_plurality/features/fitness/health/health_sync.dart';
import 'package:prism_plurality/features/fitness/utils/fitness.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/section_switcher.dart';

/// Why a metric has no values: not enabled, refused, unsupported here, or
/// simply nothing recorded yet.
String fxAvailability(BuildContext context, FxMetric m, HealthSettings s, HealthGateway g) {
  final c = m.category;
  if (!g.supported) {
    return tr(
      context,
      'Reading health apps needs Android or iOS. You can still import files.',
      'Leer apps de salud requiere Android o iOS. Aún puedes importar archivos.',
    );
  }
  if (c != null && healthTypesFor(c, ios: g.ios).isEmpty) {
    return g.ios
        ? tr(context, 'Apple Health doesn\'t offer this to apps.', 'Apple Health no ofrece esto a las apps.')
        : tr(
            context,
            'Health Connect doesn\'t offer this to apps.',
            'Health Connect no ofrece esto a las apps.',
          );
  }
  if (!s.connected) {
    return tr(
      context,
      'Connect a health app to import this.',
      'Conecta una app de salud para importar esto.',
    );
  }
  if (c != null && s.denied.contains(c)) {
    return tr(
      context,
      'Permission was refused. You can allow it in Devices & apps.',
      'Se rechazó el permiso. Puedes permitirlo en Dispositivos y apps.',
    );
  }
  if (c != null && !s.categories.contains(c)) {
    return tr(
      context,
      'Not turned on. Choose it in Devices & apps.',
      'No activado. Elígelo en Dispositivos y apps.',
    );
  }
  return tr(
    context,
    'Nothing recorded in this range. Your device or app may not measure it.',
    'Nada registrado en este rango. Tu dispositivo o app puede no medirlo.',
  );
}

/// Metrics drawn as lines (readings) rather than bars (daily totals).
const _lineMetrics = {'heartRateAvg', 'restingHr', 'hrvMs', 'spo2', 'respRate', 'skinTemp'};

class FxHealthTab extends ConsumerStatefulWidget {
  const FxHealthTab({super.key});
  @override
  ConsumerState<FxHealthTab> createState() => _FxHealthTabState();
}

class _FxHealthTabState extends ConsumerState<FxHealthTab> {
  int _range = 30;

  Future<void> _chooseMetrics() async {
    final hidden = {...ref.read(fxSettingsProvider).hiddenMetrics};
    await PrismSheet.show<void>(
      context: context,
      title: tr(context, 'Shown metrics', 'Métricas visibles'),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final m in fxMetrics)
              PrismSwitchRow(
                title: m.label(ctx),
                value: !hidden.contains(m.key),
                onChanged: (v) {
                  set(() => v ? hidden.remove(m.key) : hidden.add(m.key));
                  fxSaveSettings(ref, {'hiddenMetrics': hidden.toList()});
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final days = ref.watch(fxDaysProvider);
    final s = ref.watch(healthSettingsProvider);
    final g = ref.watch(healthGatewayProvider);
    final hidden = ref.watch(fxSettingsProvider).hiddenMetrics;
    final now = DateTime.now();
    final shown = [
      for (final m in fxMetrics)
        if (!hidden.contains(m.key)) m,
    ];
    final withData = <(FxMetric, List<(DateTime, num, String?)>)>[];
    final without = <FxMetric>[];
    for (final m in shown) {
      final series = fxSeries(days, m.key, now, _range);
      series.isEmpty ? without.add(m) : withData.add((m, series));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: PrismSegmentedControl<int>(
                segments: [
                  PrismSegment(value: 7, label: tr(context, '7 days', '7 días')),
                  PrismSegment(value: 30, label: tr(context, '30 days', '30 días')),
                  PrismSegment(value: 90, label: tr(context, '90 days', '90 días')),
                ],
                selected: _range,
                onChanged: (v) => setState(() => _range = v),
              ),
            ),
            const SizedBox(width: 8),
            PrismIconButton(
              icon: Icons.tune,
              tooltip: tr(context, 'Shown metrics', 'Métricas visibles'),
              onPressed: _chooseMetrics,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          tr(
            context,
            'Values as your apps and devices recorded them. Prism doesn\'t interpret them medically; talk to a clinician about anything that worries you.',
            'Valores tal como los registraron tus apps y dispositivos. Prism no los interpreta médicamente; consulta a un profesional si algo te preocupa.',
          ),
          style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
        ),
        SectionSwitcher(
          id: _range,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (m, series) in withData) _MetricCard(metric: m, series: series, range: _range),
            ],
          ),
        ),
        if (without.isNotEmpty)
          FxSection(
            title: tr(context, 'No data', 'Sin datos'),
            icon: Icons.visibility_off_outlined,
            child: PrismSurface(
              child: Column(
                children: [
                  for (final m in without)
                    FxRow(
                      icon: m.icon,
                      label: m.label(context),
                      hint: fxAvailability(context, m, s, g),
                      value: '—',
                    ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 8),
        TextButtonLikeFx(
          icon: Icons.watch_outlined,
          label: tr(context, 'Devices & apps', 'Dispositivos y apps'),
          onTap: () => context.push('/fitness/devices'),
        ),
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.metric, required this.series, required this.range});
  final FxMetric metric;
  final List<(DateTime, num, String?)> series;
  final int range;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final last = series.last;
    final sources = {for (final p in series) ?p.$3};
    // Sleep is charted in hours so the axis reads naturally.
    final sleep = metric.key.startsWith('sleep');
    final unit = sleep ? 'h' : metric.unit;
    return FxSection(
      title: metric.label(context),
      icon: metric.icon,
      child: PrismSurface(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Text(
                    metric.withUnit(last.$2),
                    style: t.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                Text(fxDate(context, last.$1), style: t.textTheme.bodySmall),
              ],
            ),
            const SizedBox(height: 8),
            FxChart(
              points: [for (final p in series) (p.$1, sleep ? p.$2 / 60 : p.$2.toDouble())],
              unit: unit,
              line: _lineMetrics.contains(metric.key),
              format: (v) => v.toStringAsFixed(sleep ? 1 : metric.decimals),
            ),
            const SizedBox(height: 6),
            Text(
              [
                tr(
                  context,
                  '${series.length} of $range days have a value',
                  '${series.length} de $range días con valor',
                ),
                if (sources.isNotEmpty) tr(context, 'from ${sources.join(', ')}', 'de ${sources.join(', ')}'),
              ].join(' · '),
              style: t.textTheme.bodySmall,
            ),
            if (metric.note != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  tr(context, metric.note!.$1, metric.note!.$2),
                  style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- recovery

class FxRecoveryTab extends ConsumerWidget {
  const FxRecoveryTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final days = ref.watch(fxDaysProvider);
    final fs = ref.watch(fxSettingsProvider);
    final workouts = ref.watch(fxWorkoutsProvider);
    final now = DateTime.now();
    const keys = ['sleepMinutes', 'restingHr', 'hrvMs', 'respRate', 'skinTemp'];

    // Most recent value within the last 3 days, against the 30 days before.
    final rows = <Widget>[];
    final notes = <String>[];
    for (final k in keys) {
      final m = fxMetric(k)!;
      final recent = fxSeries(days, k, now, 3);
      if (recent.isEmpty) continue;
      final last = recent.last;
      final base = fxBaseline(days, k, last.$1.add(const Duration(days: 1)));
      String hint;
      if (base == null || base.$2 < 5) {
        hint = tr(
          context,
          'Not enough history for your own average yet (needs 5 days).',
          'Aún no hay historial suficiente para tu media (hacen falta 5 días).',
        );
      } else {
        final diff = last.$2 - base.$1;
        // Absolute differences: percentages mislead for values near zero,
        // like skin temperature reported as a change from baseline.
        final by = m.withUnit(diff.abs());
        final same = diff.abs() < (k == 'skinTemp' ? 0.1 : base.$1.abs() * 0.03);
        final dir = same
            ? tr(context, 'about the same as', 'casi igual que')
            : diff > 0
            ? tr(context, '$by above', '$by por encima de')
            : tr(context, '$by below', '$by por debajo de');
        hint = tr(
          context,
          '$dir your ${base.$2}-day average (${m.withUnit(base.$1)})',
          '$dir tu media de ${base.$2} días (${m.withUnit(base.$1)})',
        );
        if (k == 'sleepMinutes' && last.$2 < base.$1 * 0.85) {
          notes.add(
            tr(
              context,
              'You slept noticeably less than usual. If it feels right, an easier day is an option.',
              'Dormiste bastante menos de lo habitual. Si te parece bien, un día más suave es una opción.',
            ),
          );
        }
        if (k == 'restingHr' && diff > 5) {
          notes.add(
            tr(
              context,
              'Resting heart rate is higher than your usual. Many things affect it, like stress, heat, illness or a hard session.',
              'La frecuencia en reposo está más alta de lo habitual. Influyen muchas cosas, como estrés, calor, enfermedad o una sesión dura.',
            ),
          );
        }
      }
      rows.add(
        FxRow(
          icon: m.icon,
          label: m.label(context),
          hint: '${fxDate(context, last.$1)} · $hint',
          value: m.withUnit(last.$2),
        ),
      );
    }

    // Training load: last 7 days against the 4 weeks before, from workouts.
    final last7 = totalsBetween(
      workouts,
      fxDay(now).subtract(const Duration(days: 6)),
      fxDay(now).add(const Duration(days: 1)),
    );
    final prior = totalsBetween(
      workouts,
      fxDay(now).subtract(const Duration(days: 34)),
      fxDay(now).subtract(const Duration(days: 6)),
    );
    final priorWeekly = prior.minutes / 4;
    final restDays = [
      for (var i = 0; i < 7; i++)
        if (!workouts.any((w) => DateUtils.isSameDay(fxWhen(w), fxDay(now).subtract(Duration(days: i))))) i,
    ].length;
    if (priorWeekly > 0 && last7.minutes > priorWeekly * 1.5) {
      notes.add(
        tr(
          context,
          'You trained a lot more than your recent weeks. Building up gradually is usually easier on the body.',
          'Entrenaste bastante más que en tus últimas semanas. Aumentar poco a poco suele ser más fácil para el cuerpo.',
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr(
            context,
            'Prism doesn\'t calculate a readiness or recovery score. These are your recent values next to your own averages.',
            'Prism no calcula una puntuación de recuperación. Son tus valores recientes junto a tus propias medias.',
          ),
          style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
        ),
        FxSection(
          title: tr(context, 'Body signals', 'Señales del cuerpo'),
          icon: Icons.monitor_heart_outlined,
          child: rows.isEmpty
              ? FxEmpty(
                  tr(
                    context,
                    'Sleep, resting heart rate, HRV, breathing rate and skin temperature appear here once a health app shares them.',
                    'Sueño, frecuencia en reposo, VFC, respiración y temperatura aparecen aquí cuando una app de salud los comparte.',
                  ),
                )
              : PrismSurface(child: Column(children: rows)),
        ),
        FxSection(
          title: tr(context, 'Training load', 'Carga de entrenamiento'),
          icon: Icons.stacked_line_chart,
          child: PrismSurface(
            child: Column(
              children: [
                FxRow(
                  label: tr(context, 'Workout minutes, last 7 days', 'Minutos de entrenamiento, 7 días'),
                  value: '${last7.minutes} min',
                ),
                FxRow(
                  label: tr(context, 'Weekly average, 4 weeks before', 'Media semanal, 4 semanas antes'),
                  value: '${priorWeekly.round()} min',
                ),
                FxRow(
                  label: tr(context, 'Days without a workout, last 7', 'Días sin entrenar, últimos 7'),
                  value: '$restDays',
                ),
              ],
            ),
          ),
        ),
        FxSection(
          title: tr(context, 'Gentle notes', 'Notas suaves'),
          icon: Icons.spa_outlined,
          child: PrismSurface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PrismSwitchRow(
                  title: tr(context, 'Show suggestions', 'Mostrar sugerencias'),
                  subtitle: tr(
                    context,
                    'Short, optional notes based only on the numbers above.',
                    'Notas breves y opcionales basadas solo en los números de arriba.',
                  ),
                  value: fs.recommendations,
                  onChanged: (v) => fxSaveSettings(ref, {'recommendations': v}),
                ),
                if (fs.recommendations)
                  if (notes.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        tr(context, 'Nothing stands out right now.', 'Nada destaca ahora mismo.'),
                        style: t.textTheme.bodyMedium,
                      ),
                    )
                  else
                    for (final n in notes)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.lightbulb_outline, size: 18, color: t.colorScheme.primary),
                            const SizedBox(width: 8),
                            Expanded(child: Text(n, style: t.textTheme.bodyMedium)),
                          ],
                        ),
                      ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
