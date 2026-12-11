// Goals (flexible, never punitive) and History (filterable, paginated,
// exportable, with optional attribution of imports to who was fronting).
import 'dart:convert';

import 'package:intl/intl.dart';

import 'package:prism_plurality/features/fitness/fx/fx_data.dart';
import 'package:prism_plurality/features/fitness/fx/fx_widgets.dart';
import 'package:prism_plurality/features/fitness/utils/fitness.dart';
import 'package:prism_plurality/features/fitness/views/fitness_editors.dart';
import 'package:prism_plurality/shared/share_file.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

class FxGoalsTab extends ConsumerWidget {
  const FxGoalsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final goals = ref.watch(trackerKindProvider(TrackerKind.fitnessGoal)).value ?? const <TrackerRecord>[];
    final workouts = ref.watch(fxWorkoutsProvider);
    final days = ref.watch(fxDaysProvider);
    final now = DateTime.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr(
            context,
            'Goals are flexible targets for a week, a month or a day. Missing one doesn\'t reset or remove anything. Prism doesn\'t offer calorie or weight-loss goals.',
            'Las metas son objetivos flexibles para una semana, un mes o un día. No cumplir una no reinicia ni quita nada. Prism no ofrece metas de calorías ni de pérdida de peso.',
          ),
          style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        if (goals.isEmpty)
          FxEmpty(
            tr(
              context,
              'No goals yet. Add one if it helps; it\'s fine not to.',
              'Aún no hay metas. Añade una si te ayuda; también está bien no hacerlo.',
            ),
            icon: Icons.flag_outlined,
          ),
        for (final g in goals)
          Builder(
            builder: (context) {
              final (cur, target) = fxGoalProgress(g, workouts, days, now);
              final period = g.str(FitField.period) ?? 'week';
              final metric = g.str(FitField.metric) ?? 'workouts';
              final reached = target > 0 && cur >= target;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: PrismSurface(
                  onTap: () => showFitnessGoalEditor(context, editing: g),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text(g.title, style: t.textTheme.titleSmall)),
                          Text('${fxNum(cur)} / ${fxNum(target)}', style: t.textTheme.titleSmall),
                        ],
                      ),
                      const SizedBox(height: 6),
                      TrackerBar(value: target == 0 ? 0 : (cur / target).clamp(0, 1).toDouble(), height: 8),
                      const SizedBox(height: 4),
                      Text(
                        [
                          fxGoalMetricLabel(context, metric),
                          switch (period) {
                            'month' => tr(context, 'this month', 'este mes'),
                            'day' => tr(context, 'today', 'hoy'),
                            _ => tr(context, 'this week', 'esta semana'),
                          },
                          if (reached) tr(context, 'reached', 'alcanzada'),
                          if (metric == 'calories')
                            tr(context, 'kept from an older version', 'de una versión anterior'),
                        ].join(' · '),
                        style: t.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        const SizedBox(height: 8),
        PrismButton(
          label: tr(context, 'New goal', 'Nueva meta'),
          icon: Icons.add,
          onPressed: () => showFitnessGoalEditor(context),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- history

class FxHistoryTab extends ConsumerStatefulWidget {
  const FxHistoryTab({super.key});
  @override
  ConsumerState<FxHistoryTab> createState() => _FxHistoryTabState();
}

class _FxHistoryTabState extends ConsumerState<FxHistoryTab> {
  int? _days; // null = all time
  DateTimeRange? _custom;
  String? _activity;
  String? _member;
  bool _unattributed = false;
  String _origin = 'all'; // all, manual, imported
  String? _source;
  int _shown = 30;

  List<TrackerRecord> _filter(List<TrackerRecord> all) {
    final now = DateTime.now();
    final from = _custom?.start ?? (_days == null ? null : fxDay(now).subtract(Duration(days: _days! - 1)));
    final to = _custom?.end.add(const Duration(days: 1));
    return [
      for (final w in all)
        if ((from == null || !fxWhen(w).isBefore(from)) &&
            (to == null || fxWhen(w).isBefore(to)) &&
            (_activity == null || workoutActivity(w) == _activity) &&
            (!_unattributed || w.memberId == null) &&
            (_member == null || w.memberId == _member) &&
            (_origin == 'all' || (_origin == 'imported') == w.flag('imported')) &&
            (_source == null || w.str('source') == _source))
          w,
    ];
  }

  Future<void> _export(List<TrackerRecord> rows) async {
    final format = await PrismSheet.show<String>(
      context: context,
      title: tr(context, 'Export ${rows.length} workouts', 'Exportar ${rows.length} entrenamientos'),
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PrismButton(label: 'CSV', onPressed: () => Navigator.of(ctx).pop('csv')),
          const SizedBox(height: 8),
          PrismButton(label: 'JSON', onPressed: () => Navigator.of(ctx).pop('json')),
        ],
      ),
    );
    if (format == null || !mounted) return;
    final stamp = DateTime.now().toIso8601String().substring(0, 10);
    if (format == 'json') {
      final data = [
        for (final w in rows)
          {
            'start': fxWhen(w).toIso8601String(),
            'end': w.endedAt?.toIso8601String(),
            'title': w.title,
            ...w.fields,
          },
      ];
      await shareTextFile(
        context,
        'prism-workouts-$stamp.json',
        const JsonEncoder.withIndent('  ').convert(data),
      );
    } else {
      String q(Object? v) => '"${'${v ?? ''}'.replaceAll('"', '""')}"';
      final lines = [
        'start,end,activity,title,minutes,distance_km,effort,source,imported',
        for (final w in rows)
          [
            fxWhen(w).toIso8601String(),
            w.endedAt?.toIso8601String(),
            workoutActivity(w),
            w.title,
            w.integer(FitField.minutes),
            w.number(FitField.distanceKm),
            w.integer(FitField.effort),
            w.str('source'),
            w.flag('imported'),
          ].map(q).join(','),
      ];
      await shareTextFile(context, 'prism-workouts-$stamp.csv', lines.join('\n'));
    }
  }

  Future<void> _attribute(List<TrackerRecord> workouts) async {
    final plan = await fxAttributionPlan(ref, workouts);
    if (!mounted) return;
    if (plan.isEmpty) {
      PrismToast.show(
        context,
        message: tr(
          context,
          'No unattributed imports match a fronting record.',
          'Ninguna importación sin asignar coincide con un registro de frente.',
        ),
      );
      return;
    }
    final ok = await PrismDialog.confirm(
      context: context,
      title: tr(
        context,
        'Attribute ${plan.length} imported workouts?',
        '¿Asignar ${plan.length} entrenamientos importados?',
      ),
      message: tr(
        context,
        'Each one goes to whoever was fronting when it was recorded (its start time, not when it synced). Others stay shared-body. You can change any of them later.',
        'Cada uno se asigna a quien estaba al frente cuando se registró (su hora de inicio, no la de sincronización). El resto queda como cuerpo compartido. Puedes cambiarlos luego.',
      ),
      confirmLabel: tr(context, 'Attribute', 'Asignar'),
    );
    if (!ok) return;
    final n = ref.read(trackerNotifierProvider.notifier);
    for (final (w, m) in plan) {
      await n.save(w.copyWith(memberId: m).withFields({'attributedFrom': 'fronting'}));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final all = ref.watch(fxWorkoutsProvider);
    final fs = ref.watch(fxSettingsProvider);
    final rows = _filter(all);
    final activities = {for (final w in all) workoutActivity(w)}.toList();
    final sources = {for (final w in all) ?w.str('source')}.toList()..sort();
    final unattributedImports = all.where((w) => w.flag('imported') && w.memberId == null).length;

    Widget chips(List<Widget> c) => SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [for (final w in c) Padding(padding: const EdgeInsets.only(right: 6), child: w)],
      ),
    );

    final out = <Widget>[
      chips([
        for (final (d, en, es) in const [
          (7, '7 days', '7 días'),
          (30, '30 days', '30 días'),
          (90, '90 days', '90 días'),
          (null, 'All', 'Todo'),
        ])
          PrismChip(
            label: tr(context, en, es),
            selected: _custom == null && _days == d,
            onTap: () => setState(() {
              _days = d;
              _custom = null;
              _shown = 30;
            }),
          ),
        PrismChip(
          label: _custom == null
              ? tr(context, 'Custom…', 'Personalizado…')
              : '${fxDate(context, _custom!.start)} – ${fxDate(context, _custom!.end)}',
          selected: _custom != null,
          onTap: () async {
            final a = await showPrismDatePicker(
              context: context,
              initialDate: DateTime.now().subtract(const Duration(days: 30)),
              firstDate: DateTime(2000),
              lastDate: DateTime.now(),
            );
            if (a == null || !context.mounted) return;
            final b = await showPrismDatePicker(
              context: context,
              initialDate: DateTime.now(),
              firstDate: a,
              lastDate: DateTime.now(),
            );
            if (b == null) return;
            setState(() {
              _custom = DateTimeRange(start: fxDay(a), end: fxDay(b));
              _shown = 30;
            });
          },
        ),
      ]),
      const SizedBox(height: 6),
      chips([
        for (final (o, en, es) in const [
          ('all', 'Manual & imported', 'Manual e importado'),
          ('manual', 'Manual', 'Manual'),
          ('imported', 'Imported', 'Importado'),
        ])
          PrismChip(
            label: tr(context, en, es),
            selected: _origin == o,
            onTap: () => setState(() => _origin = o),
          ),
        for (final s in sources)
          PrismChip(
            label: s,
            selected: _source == s,
            onTap: () => setState(() => _source = _source == s ? null : s),
          ),
      ]),
      if (activities.length > 1) ...[
        const SizedBox(height: 6),
        chips([
          PrismChip(
            label: tr(context, 'Any activity', 'Cualquier actividad'),
            selected: _activity == null,
            onTap: () => setState(() => _activity = null),
          ),
          for (final a in activities)
            PrismChip(
              label: fxActivityLabel(context, ref, a),
              selected: _activity == a,
              onTap: () => setState(() => _activity = a),
            ),
        ]),
      ],
      const SizedBox(height: 6),
      chips([
        PrismChip(
          label: tr(context, 'Shared body', 'Cuerpo compartido'),
          selected: _unattributed,
          onTap: () => setState(() {
            _unattributed = !_unattributed;
            if (_unattributed) _member = null;
          }),
        ),
      ]),
      TrackerMemberFilter(
        value: _member,
        onChanged: (m) => setState(() {
          _member = m;
          if (m != null) _unattributed = false;
        }),
        onlyIds: {for (final w in all) ?w.memberId},
      ),
      if (fs.attributeImports && unattributedImports > 0)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: PrismSurface(
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    tr(
                      context,
                      '$unattributedImports imported workouts are shared-body.',
                      '$unattributedImports entrenamientos importados son de cuerpo compartido.',
                    ),
                    style: t.textTheme.bodyMedium,
                  ),
                ),
                PrismButton(
                  label: tr(context, 'Match to fronting', 'Asignar por frente'),
                  onPressed: () => _attribute(all),
                ),
              ],
            ),
          ),
        ),
      Padding(
        padding: const EdgeInsets.only(top: 10, bottom: 4),
        child: Row(
          children: [
            Expanded(
              child: Text(
                tr(
                  context,
                  '${rows.length} workouts · ${rows.fold(0, (s, w) => s + workoutMinutes(w))} min',
                  '${rows.length} entrenamientos · ${rows.fold(0, (s, w) => s + workoutMinutes(w))} min',
                ),
                style: t.textTheme.labelLarge,
              ),
            ),
            if (rows.isNotEmpty)
              PrismIconButton(
                icon: Icons.ios_share,
                tooltip: tr(context, 'Export', 'Exportar'),
                onPressed: () => _export(rows),
              ),
          ],
        ),
      ),
      if (rows.isEmpty)
        FxEmpty(
          tr(context, 'No workouts match these filters.', 'Ningún entrenamiento coincide con estos filtros.'),
        ),
    ];
    String? month;
    final loc = Localizations.localeOf(context).toLanguageTag();
    for (final w in rows.take(_shown)) {
      final m = DateFormat.yMMMM(loc).format(fxWhen(w));
      if (m != month) {
        month = m;
        out.add(TrackerLabel(m));
      }
      out.add(FxWorkoutTile(workout: w));
    }
    if (rows.length > _shown) {
      out.add(
        PrismButton(
          label: tr(
            context,
            'Show more (${rows.length - _shown} left)',
            'Mostrar más (quedan ${rows.length - _shown})',
          ),
          onPressed: () => setState(() => _shown += 30),
        ),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: out);
  }
}
