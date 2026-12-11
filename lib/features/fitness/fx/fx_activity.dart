// Activity: one day at a time. Imported totals with their sources, steps by
// hour (read live from the health app when connected), and a timeline of
// workouts and sleep. Custom activity categories are managed here too.
import 'dart:math' as math;

import 'package:prism_plurality/features/fitness/fx/fx_data.dart';
import 'package:prism_plurality/features/fitness/fx/fx_widgets.dart';
import 'package:prism_plurality/features/fitness/health/health_sync.dart';
import 'package:prism_plurality/features/fitness/views/fitness_editors.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Steps per hour for one day, straight from Health Connect / HealthKit.
/// Null when not connected or the platform refused; never estimated.
final fxHourlyStepsProvider = FutureProvider.autoDispose.family<List<int>?, String>((ref, key) async {
  final g = ref.read(healthGatewayProvider);
  final s = ref.read(healthSettingsProvider);
  if (!g.supported || !s.connected || s.denied.contains(HealthCategory.steps)) return null;
  final p = key.split('-').map(int.parse).toList();
  final day = DateTime(p[0], p[1], p[2]);
  final now = DateTime.now();
  final out = <int>[];
  try {
    for (var h = 0; h < 24; h++) {
      final from = day.add(Duration(hours: h));
      if (from.isAfter(now)) break;
      out.add(await g.steps(from, from.add(const Duration(hours: 1))) ?? 0);
    }
  } catch (_) {
    return null;
  }
  return out;
});

class FxActivityTab extends ConsumerStatefulWidget {
  const FxActivityTab({super.key});
  @override
  ConsumerState<FxActivityTab> createState() => _FxActivityTabState();
}

class _FxActivityTabState extends ConsumerState<FxActivityTab> {
  DateTime _day = fxDay(DateTime.now());

  void _shift(int d) {
    final next = DateTime(_day.year, _day.month, _day.day + d);
    if (next.isAfter(fxDay(DateTime.now()))) return;
    setState(() => _day = next);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final days = ref.watch(fxDaysProvider);
    final day = days[dayKey(_day)];
    final workouts = [
      for (final w in ref.watch(fxWorkoutsProvider))
        if (DateUtils.isSameDay(fxWhen(w), _day)) w,
    ]..sort((a, b) => fxWhen(a).compareTo(fxWhen(b)));
    final isToday = DateUtils.isSameDay(_day, DateTime.now());
    final hourly = ref.watch(fxHourlyStepsProvider(dayKey(_day)));
    const totals = ['steps', 'distanceKm', 'activeMinutes', 'floors', 'calories'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            PrismIconButton(
              icon: Icons.chevron_left,
              tooltip: tr(context, 'Previous day', 'Día anterior'),
              onPressed: () => _shift(-1),
            ),
            Expanded(
              child: InkWell(
                borderRadius: prismCorners(context, 8),
                onTap: () async {
                  final d = await showPrismDatePicker(
                    context: context,
                    initialDate: _day,
                    firstDate: DateTime(2000),
                    lastDate: DateTime.now(),
                  );
                  if (d != null) setState(() => _day = fxDay(d));
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    isToday ? tr(context, 'Today', 'Hoy') : fxDate(context, _day, year: true),
                    textAlign: TextAlign.center,
                    style: t.textTheme.titleMedium,
                  ),
                ),
              ),
            ),
            PrismIconButton(
              icon: Icons.chevron_right,
              tooltip: tr(context, 'Next day', 'Día siguiente'),
              enabled: !isToday,
              onPressed: () => _shift(1),
            ),
          ],
        ),
        FxSection(
          title: tr(context, 'Totals', 'Totales'),
          icon: Icons.summarize_outlined,
          child: day == null || !totals.any((k) => day[k] != null)
              ? FxEmpty(
                  tr(context, 'No imported totals for this day.', 'No hay totales importados para este día.'),
                )
              : PrismSurface(
                  child: Column(
                    children: [
                      for (final k in totals)
                        if (day[k] != null)
                          FxRow(
                            icon: fxMetric(k)!.icon,
                            label: fxMetric(k)!.label(context),
                            hint: day.sources[k],
                            value: fxMetric(k)!.withUnit(day[k]!),
                          ),
                    ],
                  ),
                ),
        ),
        FxSection(
          title: tr(context, 'Steps by hour', 'Pasos por hora'),
          icon: Icons.bar_chart,
          child: hourly.when(
            loading: () => const Padding(padding: EdgeInsets.all(16), child: PrismLoadingState()),
            error: (_, _) => FxEmpty(
              tr(context, 'Couldn\'t read hourly steps.', 'No se pudieron leer los pasos por hora.'),
            ),
            data: (h) => h == null
                ? FxEmpty(
                    tr(
                      context,
                      'Hourly steps are read live from Health Connect or Apple Health, so they only show while connected with step access.',
                      'Los pasos por hora se leen en directo de Health Connect o Apple Health; solo aparecen con conexión y permiso de pasos.',
                    ),
                  )
                : h.every((v) => v == 0)
                ? FxEmpty(tr(context, 'No steps recorded this day.', 'No se registraron pasos este día.'))
                : PrismSurface(child: _HourBars(values: h)),
          ),
        ),
        FxSection(
          title: tr(context, 'Timeline', 'Cronología'),
          icon: Icons.timeline,
          trailing: PrismIconButton(
            icon: Icons.add,
            tooltip: tr(context, 'Log activity', 'Registrar actividad'),
            onPressed: () => showWorkoutEditor(context),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (day?['sleepMinutes'] != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: PrismSurface(
                    child: FxRow(
                      icon: Icons.bedtime_outlined,
                      label: tr(context, 'Sleep ending this day', 'Sueño que terminó este día'),
                      hint: day!.sources['sleepMinutes'],
                      value: fxHm(day['sleepMinutes']!.round()),
                    ),
                  ),
                ),
              for (final w in workouts) FxWorkoutTile(workout: w, showDate: false),
              if (workouts.isEmpty && day?['sleepMinutes'] == null)
                FxEmpty(tr(context, 'Nothing logged for this day.', 'Nada registrado este día.')),
            ],
          ),
        ),
        const _Categories(),
      ],
    );
  }
}

class _HourBars extends StatelessWidget {
  const _HourBars({required this.values});
  final List<int> values;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final hi = values.fold(1, math.max);
    final peak = values.indexOf(hi);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label: tr(
            context,
            'Most steps between $peak:00 and ${peak + 1}:00: $hi',
            'Más pasos entre las $peak:00 y las ${peak + 1}:00: $hi',
          ),
          child: SizedBox(
            height: 90,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var h = 0; h < 24; h++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 1),
                      child: FractionallySizedBox(
                        heightFactor: h < values.length ? (values[h] / hi).clamp(0.02, 1).toDouble() : 0.02,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: h < values.length
                                ? t.colorScheme.primary
                                : t.colorScheme.onSurface.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final l in const ['0', '6', '12', '18', '24']) Text(l, style: t.textTheme.labelSmall),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          tr(context, 'Busiest hour: $peak:00 ($hi steps)', 'Hora con más pasos: $peak:00 ($hi pasos)'),
          style: t.textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _Categories extends ConsumerWidget {
  const _Categories();

  Future<void> _edit(BuildContext context, WidgetRef ref, [FxCategory? c]) async {
    final ctl = TextEditingController(text: c?.name ?? '');
    var color = c?.color;
    var distance = c?.distance ?? false;
    final ok = await PrismSheet.show<bool>(
      context: context,
      title: c == null
          ? tr(context, 'New category', 'Nueva categoría')
          : tr(context, 'Edit category', 'Editar categoría'),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            PrismTextField(controller: ctl, labelText: tr(ctx, 'Name', 'Nombre'), autofocus: c == null),
            const SizedBox(height: 12),
            ColorChoiceRow(value: color, onChanged: (v) => set(() => color = v)),
            PrismSwitchRow(
              title: tr(ctx, 'Tracks distance', 'Registra distancia'),
              value: distance,
              onChanged: (v) => set(() => distance = v),
            ),
            const SizedBox(height: 8),
            PrismButton(
              label: tr(ctx, 'Save', 'Guardar'),
              tone: PrismButtonTone.filled,
              onPressed: () => Navigator.of(ctx).pop(true),
            ),
            if (c != null) ...[
              const SizedBox(height: 8),
              PrismButton(
                label: tr(ctx, 'Delete category', 'Eliminar categoría'),
                tone: PrismButtonTone.destructive,
                onPressed: () => Navigator.of(ctx).pop(false),
              ),
            ],
          ],
        ),
      ),
    );
    final name = ctl.text.trim();
    ctl.dispose();
    final n = ref.read(trackerNotifierProvider.notifier);
    if (ok == false && c != null) {
      await n.delete(c.r.id);
    } else if (ok == true && name.isNotEmpty) {
      final fields = {'color': color, 'distance': distance};
      if (c == null) {
        await n.create(kind: FxKind.category, title: name, fields: fields);
      } else {
        await n.save(c.r.copyWith(title: name).withFields(fields));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cats = ref.watch(fxCategoriesProvider);
    return FxSection(
      title: tr(context, 'Your activity categories', 'Tus categorías de actividad'),
      icon: Icons.category_outlined,
      trailing: PrismIconButton(
        icon: Icons.add,
        tooltip: tr(context, 'New category', 'Nueva categoría'),
        onPressed: () => _edit(context, ref),
      ),
      child: cats.isEmpty
          ? FxEmpty(
              tr(
                context,
                'Add your own activities (wheelchair pushing, gardening, physio…) to use when logging.',
                'Añade tus propias actividades (silla de ruedas, jardinería, fisio…) para usarlas al registrar.',
              ),
            )
          : Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final c in cats)
                  PrismChip(
                    label: c.name,
                    selected: false,
                    tintColor: c.color == null ? null : Color(c.color!),
                    onTap: () => _edit(context, ref, c),
                  ),
              ],
            ),
    );
  }
}
