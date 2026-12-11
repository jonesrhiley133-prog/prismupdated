// Workouts: start (blank or from a routine), the live workout with
// pause/resume, set tracking and rest timer, saved routines/templates and
// per-exercise progress.
import 'dart:async';

import 'package:prism_plurality/features/fitness/fx/fx_data.dart';
import 'package:prism_plurality/features/fitness/fx/fx_widgets.dart';
import 'package:prism_plurality/features/fitness/utils/fitness.dart';
import 'package:prism_plurality/features/fitness/views/fitness_editors.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Activity keys to offer: built-ins plus custom categories.
List<String> fxActivityKeys(WidgetRef ref) => [
  ...fitnessActivities,
  for (final c in ref.read(fxCategoriesProvider)) c.key,
];

Future<String?> fxPickActivity(BuildContext context, WidgetRef ref, {String? title}) =>
    PrismSheet.show<String>(
      context: context,
      title: title ?? tr(context, 'Which activity?', '¿Qué actividad?'),
      builder: (ctx) => Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final a in fxActivityKeys(ref))
            PrismChip(
              label: fxActivityLabel(ctx, ref, a),
              selected: false,
              onTap: () => Navigator.of(ctx).pop(a),
            ),
        ],
      ),
    );

/// Starts a live workout, optionally from a routine.
Future<void> fxStartWorkout(BuildContext context, WidgetRef ref, {FxTemplate? from}) async {
  final activity = from?.activity ?? await fxPickActivity(context, ref);
  if (activity == null || !context.mounted) return;
  await ref
      .read(trackerNotifierProvider.notifier)
      .create(
        kind: TrackerKind.fitnessWorkout,
        title: from?.name ?? fxActivityLabel(context, ref, activity),
        occurredAt: DateTime.now(),
        memberId: currentFronterId(ref),
        fields: {
          FitField.activity: activity,
          'live': true,
          if (from != null) 'templateId': from.r.id,
          if (from != null && from.sets.isNotEmpty) FitField.sets: [for (final s in from.sets) s.toJson()],
          if (from?.restSeconds != null) 'restSeconds': from!.restSeconds,
        },
      );
}

/// A workout in progress. Its start, pauses and logged sets are stored on
/// the record, so it survives closing Prism.
class FxLiveCard extends ConsumerStatefulWidget {
  const FxLiveCard({super.key, required this.workout});
  final TrackerRecord workout;
  @override
  ConsumerState<FxLiveCard> createState() => _FxLiveCardState();
}

class _FxLiveCardState extends ConsumerState<FxLiveCard> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && !_paused) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  TrackerRecord get w => widget.workout;
  bool get _paused => w.str('pausedAt') != null;
  TrackerNotifier get _n => ref.read(trackerNotifierProvider.notifier);
  List<int> get _done => [for (final v in (w.fields['doneSets'] as List?) ?? const []) (v as num).toInt()];

  Future<void> _togglePause() async {
    final now = DateTime.now();
    if (_paused) {
      final at = DateTime.parse(w.str('pausedAt')!);
      await _n.save(
        w.withFields({
          'pausedAt': null,
          'pausedMs': (w.integer('pausedMs') ?? 0) + now.difference(at).inMilliseconds,
        }),
      );
    } else {
      await _n.save(w.withFields({'pausedAt': now.toIso8601String()}));
    }
  }

  Future<void> _logSet(int i, int delta) async {
    final sets = workoutSets(w);
    final done = [..._done];
    while (done.length < sets.length) {
      done.add(0);
    }
    done[i] = (done[i] + delta).clamp(0, sets[i].sets);
    await _n.save(w.withFields({'doneSets': done}));
    if (delta > 0 && done[i] < sets[i].sets && mounted) {
      await showFxTimer(context, restSeconds: w.integer('restSeconds'));
    }
  }

  Future<void> _addExercise() async {
    final name = await _askText(context, tr(context, 'Exercise', 'Ejercicio'));
    if (name == null || name.isEmpty) return;
    final sets = [...workoutSets(w), ExerciseSet(exercise: name, sets: 3, reps: 10)];
    await _n.save(
      w.withFields({
        FitField.sets: [for (final s in sets) s.toJson()],
      }),
    );
  }

  Future<void> _finish() async {
    final now = DateTime.now();
    final elapsed = fxElapsed(w, now);
    final effort = await PrismSheet.show<int>(
      context: context,
      title: tr(context, 'How hard did that feel?', '¿Qué tan duro se sintió?'),
      builder: (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            tr(
              ctx,
              'Perceived exertion, 1 (very easy) to 10 (maximal). Optional.',
              'Esfuerzo percibido, de 1 (muy fácil) a 10 (máximo). Opcional.',
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var i = 1; i <= 10; i++)
                PrismChip(label: '$i', selected: false, onTap: () => Navigator.of(ctx).pop(i)),
            ],
          ),
          const SizedBox(height: 12),
          PrismButton(label: tr(ctx, 'Skip', 'Omitir'), onPressed: () => Navigator.of(ctx).pop(0)),
        ],
      ),
    );
    if (effort == null || !mounted) return;
    final sets = workoutSets(w);
    final done = _done;
    final keptSets = [
      for (final (i, s) in sets.indexed)
        if (done.isEmpty || (i < done.length && done[i] > 0))
          ExerciseSet(
            exercise: s.exercise,
            sets: done.isEmpty ? s.sets : done[i],
            reps: s.reps,
            weightKg: s.weightKg,
          ),
    ];
    final saved = w.copyWith(endedAt: now).withFields({
      'live': null,
      'pausedAt': null,
      'pausedMs': null,
      'doneSets': null,
      FitField.minutes: (elapsed.inSeconds / 60).ceil().clamp(1, 100000),
      FitField.effort: effort == 0 ? null : effort,
      FitField.sets: keptSets.isEmpty ? null : [for (final s in keptSets) s.toJson()],
    });
    await _n.save(saved);
    if (mounted) PrismToast.show(context, message: tr(context, 'Workout saved', 'Entrenamiento guardado'));
  }

  Future<void> _discard() async {
    final ok = await PrismDialog.confirm(
      context: context,
      title: tr(context, 'Discard this workout?', '¿Descartar este entrenamiento?'),
      message: tr(context, 'Nothing from it will be saved.', 'No se guardará nada.'),
      confirmLabel: tr(context, 'Discard', 'Descartar'),
      destructive: true,
    );
    if (ok) await _n.delete(w.id);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final c = t.colorScheme;
    final sets = workoutSets(w);
    final done = _done;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: PrismSurface(
        accentColor: c.primary,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(_paused ? Icons.pause_circle_outline : Icons.directions_run, color: c.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(fxWorkoutTitle(context, ref, w), style: t.textTheme.titleSmall),
                      Text(
                        _paused ? tr(context, 'Paused', 'En pausa') : tr(context, 'In progress', 'En curso'),
                        style: t.textTheme.bodySmall?.copyWith(color: c.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                Text(
                  fxClock(fxElapsed(w, DateTime.now())),
                  style: t.textTheme.headlineSmall?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            if (sets.isNotEmpty) ...[
              const SizedBox(height: 8),
              for (final (i, s) in sets.indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          [
                            s.exercise,
                            '${s.sets}×${s.reps}',
                            if (s.weightKg > 0) '${fxNum(s.weightKg)} kg',
                          ].join(' · '),
                          style: t.textTheme.bodyMedium,
                        ),
                      ),
                      PrismIconButton(
                        icon: Icons.remove,
                        size: 34,
                        tooltip: tr(context, 'Undo a set', 'Deshacer serie'),
                        onPressed: () => _logSet(i, -1),
                      ),
                      SizedBox(
                        width: 44,
                        child: Text(
                          '${i < done.length ? done[i] : 0}/${s.sets}',
                          textAlign: TextAlign.center,
                          style: t.textTheme.titleSmall,
                        ),
                      ),
                      PrismIconButton(
                        icon: Icons.check,
                        size: 34,
                        tooltip: tr(context, 'Log a set', 'Registrar serie'),
                        onPressed: () => _logSet(i, 1),
                      ),
                    ],
                  ),
                ),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                PrismButton(
                  label: _paused ? tr(context, 'Resume', 'Reanudar') : tr(context, 'Pause', 'Pausar'),
                  icon: _paused ? Icons.play_arrow : Icons.pause,
                  onPressed: _togglePause,
                ),
                PrismButton(
                  label: tr(context, 'Rest timer', 'Descanso'),
                  icon: Icons.timer_outlined,
                  onPressed: () => showFxTimer(context, restSeconds: w.integer('restSeconds')),
                ),
                PrismButton(
                  label: tr(context, 'Exercise', 'Ejercicio'),
                  icon: Icons.add,
                  onPressed: _addExercise,
                ),
                PrismButton(
                  label: tr(context, 'Finish', 'Terminar'),
                  icon: Icons.flag_outlined,
                  tone: PrismButtonTone.filled,
                  onPressed: _finish,
                ),
                PrismIconButton(
                  icon: Icons.delete_outline,
                  tooltip: tr(context, 'Discard', 'Descartar'),
                  onPressed: _discard,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Future<String?> _askText(BuildContext context, String title) async {
  final c = TextEditingController();
  final ok = await PrismDialog.show<bool>(
    context: context,
    title: title,
    builder: (_) => PrismTextField(controller: c, autofocus: true),
    actions: [
      PrismButton(
        label: tr(context, 'Cancel', 'Cancelar'),
        onPressed: () => Navigator.of(context, rootNavigator: true).pop(false),
      ),
      PrismButton(
        label: tr(context, 'Save', 'Guardar'),
        tone: PrismButtonTone.filled,
        onPressed: () => Navigator.of(context, rootNavigator: true).pop(true),
      ),
    ],
  );
  final v = c.text.trim();
  c.dispose();
  return ok == true ? v : null;
}

class FxWorkoutsTab extends ConsumerWidget {
  const FxWorkoutsTab({super.key, required this.goTab});
  final ValueChanged<String> goTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final live = ref.watch(fxLiveProvider);
    final templates = ref.watch(fxTemplatesProvider);
    final workouts = ref.watch(fxWorkoutsProvider);
    final stats = exerciseHistory(workouts);
    final now = DateTime.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final w in live) FxLiveCard(workout: w),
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
            PrismButton(
              label: tr(context, 'Log past workout', 'Registrar uno pasado'),
              icon: Icons.edit_note,
              onPressed: () => showWorkoutEditor(context),
            ),
            PrismButton(
              label: tr(context, 'Timer', 'Temporizador'),
              icon: Icons.timer_outlined,
              onPressed: () => showFxTimer(context),
            ),
          ],
        ),
        FxSection(
          title: tr(context, 'Routines & templates', 'Rutinas y plantillas'),
          icon: Icons.list_alt,
          trailing: PrismIconButton(
            icon: Icons.add,
            tooltip: tr(context, 'New routine', 'Nueva rutina'),
            onPressed: () => showFxTemplateEditor(context),
          ),
          child: templates.isEmpty
              ? FxEmpty(
                  tr(
                    context,
                    'Save a routine (exercises, sets, reps, rest) to start it in one tap.',
                    'Guarda una rutina (ejercicios, series, repeticiones, descanso) para empezarla con un toque.',
                  ),
                )
              : Column(
                  children: [
                    for (final tp in templates)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: PrismSurface(
                          onTap: () => showFxTemplateEditor(context, editing: tp),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(tp.name, style: t.textTheme.titleSmall),
                                    Text(
                                      [
                                        fxActivityLabel(context, ref, tp.activity),
                                        if (tp.sets.isNotEmpty)
                                          tr(
                                            context,
                                            '${tp.sets.length} exercises',
                                            '${tp.sets.length} ejercicios',
                                          ),
                                        if (tp.restSeconds != null)
                                          tr(
                                            context,
                                            'rest ${fxClock(Duration(seconds: tp.restSeconds!))}',
                                            'descanso ${fxClock(Duration(seconds: tp.restSeconds!))}',
                                          ),
                                        if (tp.days.isNotEmpty) _daysText(context, tp.days),
                                      ].join(' · '),
                                      style: t.textTheme.bodySmall,
                                    ),
                                    if (tp.plannedOn(now))
                                      Text(
                                        tr(context, 'Planned for today', 'Prevista para hoy'),
                                        style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.primary),
                                      ),
                                  ],
                                ),
                              ),
                              PrismIconButton(
                                icon: Icons.play_arrow,
                                tooltip: tr(context, 'Start', 'Empezar'),
                                onPressed: () => fxStartWorkout(context, ref, from: tp),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
        ),
        FxSection(
          title: tr(context, 'Exercise progress', 'Progreso por ejercicio'),
          icon: Icons.fitness_center,
          child: stats.isEmpty
              ? FxEmpty(
                  tr(
                    context,
                    'Exercises you log with sets and reps show here.',
                    'Aquí aparecen los ejercicios que registres con series y repeticiones.',
                  ),
                )
              : PrismSurface(
                  child: Column(
                    children: [
                      for (final s in stats.take(12))
                        FxRow(
                          label: s.exercise,
                          hint: [
                            tr(context, '${s.sessions} sessions', '${s.sessions} sesiones'),
                            if (s.totalVolume > 0)
                              tr(
                                context,
                                'volume ${s.totalVolume.round()} kg',
                                'volumen ${s.totalVolume.round()} kg',
                              ),
                            tr(
                              context,
                              'last ${fxDate(context, s.lastDone)}',
                              'última ${fxDate(context, s.lastDone)}',
                            ),
                          ].join(' · '),
                          value: [
                            if (s.bestWeightKg > 0) '${fxNum(s.bestWeightKg)} kg',
                            if (s.bestReps > 0) '${s.bestReps} reps',
                          ].join(' · '),
                        ),
                    ],
                  ),
                ),
        ),
        FxSection(
          title: tr(context, 'Recent workouts', 'Entrenamientos recientes'),
          icon: Icons.history,
          trailing: workouts.length > 5
              ? TextButtonLikeFx(label: tr(context, 'All', 'Todos'), onTap: () => goTab('history'))
              : null,
          child: workouts.isEmpty
              ? FxEmpty(tr(context, 'No workouts yet.', 'Aún no hay entrenamientos.'))
              : Column(children: [for (final w in workouts.take(5)) FxWorkoutTile(workout: w)]),
        ),
      ],
    );
  }
}

String _daysText(BuildContext context, Set<int> days) {
  final loc = Localizations.localeOf(context).toLanguageTag();
  return (days.toList()..sort()).map((d) => fxWeekdayShort(loc, DateTime(2024, 1, d))).join(' ');
}

// ---------------------------------------------------------------- template editor

Future<void> showFxTemplateEditor(BuildContext context, {FxTemplate? editing}) => PrismSheet.showFullScreen(
  context: context,
  builder: (context, scroll) => _TemplateEditor(editing: editing, scroll: scroll),
);

class _Line {
  _Line([ExerciseSet? s])
    : name = TextEditingController(text: s?.exercise ?? ''),
      sets = TextEditingController(text: '${s?.sets ?? 3}'),
      reps = TextEditingController(text: '${s?.reps ?? 10}'),
      kg = TextEditingController(text: s == null || s.weightKg == 0 ? '' : fxNum(s.weightKg));
  final TextEditingController name, sets, reps, kg;
  void dispose() {
    name.dispose();
    sets.dispose();
    reps.dispose();
    kg.dispose();
  }
}

class _TemplateEditor extends ConsumerStatefulWidget {
  const _TemplateEditor({this.editing, required this.scroll});
  final FxTemplate? editing;
  final ScrollController scroll;
  @override
  ConsumerState<_TemplateEditor> createState() => _TemplateEditorState();
}

class _TemplateEditorState extends ConsumerState<_TemplateEditor> {
  late final _name = TextEditingController(text: widget.editing?.name ?? '');
  late String _activity = widget.editing?.activity ?? 'strength';
  late int? _rest = widget.editing?.restSeconds;
  late final Set<int> _days = {...?widget.editing?.days};
  late final List<_Line> _lines = [for (final s in widget.editing?.sets ?? const <ExerciseSet>[]) _Line(s)];

  @override
  void dispose() {
    _name.dispose();
    for (final l in _lines) {
      l.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final sets = [
      for (final l in _lines)
        if (l.name.text.trim().isNotEmpty)
          ExerciseSet(
            exercise: l.name.text.trim(),
            sets: int.tryParse(l.sets.text.trim()) ?? 1,
            reps: int.tryParse(l.reps.text.trim()) ?? 0,
            weightKg: double.tryParse(l.kg.text.trim().replaceAll(',', '.')) ?? 0,
          ),
    ];
    final fields = <String, Object?>{
      FitField.activity: _activity,
      FitField.sets: sets.isEmpty ? null : [for (final s in sets) s.toJson()],
      'restSeconds': _rest,
      'days': _days.isEmpty ? null : (_days.toList()..sort()),
    };
    final n = ref.read(trackerNotifierProvider.notifier);
    final name = _name.text.trim().isEmpty ? fxActivityLabel(context, ref, _activity) : _name.text.trim();
    if (widget.editing == null) {
      await n.create(
        kind: FxKind.template,
        title: name,
        fields: fields,
        sortOrder: ref.read(fxTemplatesProvider).length,
      );
    } else {
      await n.save(widget.editing!.r.copyWith(title: name).withFields(fields));
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final loc = Localizations.localeOf(context).toLanguageTag();
    return TrackerEditorScaffold(
      title: widget.editing == null
          ? tr(context, 'New routine', 'Nueva rutina')
          : tr(context, 'Edit routine', 'Editar rutina'),
      canSave: true,
      onSave: _save,
      scrollController: widget.scroll,
      children: [
        PrismTextField(controller: _name, labelText: tr(context, 'Name', 'Nombre')),
        TrackerLabel(tr(context, 'Activity', 'Actividad')),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final a in fxActivityKeys(ref))
              PrismChip(
                label: fxActivityLabel(context, ref, a),
                selected: _activity == a,
                onTap: () => setState(() => _activity = a),
              ),
          ],
        ),
        TrackerLabel(tr(context, 'Exercises', 'Ejercicios')),
        for (final (i, l) in _lines.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Expanded(
                  flex: 4,
                  child: PrismTextField(controller: l.name, labelText: tr(context, 'Exercise', 'Ejercicio')),
                ),
                const SizedBox(width: 6),
                Expanded(
                  flex: 2,
                  child: PrismTextField(
                    controller: l.sets,
                    labelText: tr(context, 'Sets', 'Series'),
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  flex: 2,
                  child: PrismTextField(
                    controller: l.reps,
                    labelText: tr(context, 'Reps', 'Reps'),
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  flex: 2,
                  child: PrismTextField(
                    controller: l.kg,
                    labelText: 'kg',
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                ),
                PrismIconButton(
                  icon: Icons.close,
                  size: 34,
                  tooltip: tr(context, 'Remove', 'Quitar'),
                  onPressed: () => setState(() => _lines.removeAt(i).dispose()),
                ),
              ],
            ),
          ),
        TextButtonLikeFx(
          icon: Icons.add,
          label: tr(context, 'Add exercise', 'Añadir ejercicio'),
          onTap: () => setState(() => _lines.add(_Line())),
        ),
        TrackerLabel(tr(context, 'Rest between sets', 'Descanso entre series')),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            PrismChip(
              label: tr(context, 'Default', 'Predeterminado'),
              selected: _rest == null,
              onTap: () => setState(() => _rest = null),
            ),
            for (final s in const [30, 45, 60, 90, 120, 180, 300])
              PrismChip(
                label: fxClock(Duration(seconds: s)),
                selected: _rest == s,
                onTap: () => setState(() => _rest = s),
              ),
          ],
        ),
        TrackerLabel(tr(context, 'Planned days (optional)', 'Días previstos (opcional)')),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (var d = 1; d <= 7; d++)
              PrismChip(
                label: fxWeekdayShort(loc, DateTime(2024, 1, d)),
                selected: _days.contains(d),
                onTap: () => setState(() => _days.contains(d) ? _days.remove(d) : _days.add(d)),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          tr(
            context,
            'Planned days only show the routine on Overview that day. Missing one changes nothing.',
            'Los días previstos solo muestran la rutina en el Resumen ese día. Saltarla no cambia nada.',
          ),
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (widget.editing != null) ...[
          const SizedBox(height: 16),
          PrismButton(
            label: tr(context, 'Delete routine', 'Eliminar rutina'),
            icon: Icons.delete_outline,
            tone: PrismButtonTone.destructive,
            onPressed: () async {
              await ref.read(trackerNotifierProvider.notifier).delete(widget.editing!.r.id);
              if (context.mounted) Navigator.of(context).pop();
            },
          ),
        ],
      ],
    );
  }
}
