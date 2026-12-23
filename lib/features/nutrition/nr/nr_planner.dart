// Meal planner: day, week and month views, an idea board, and a recipe
// schedule. Plans are suggestions — nothing is marked as missed, and
// skipping a planned meal is just a tap.
import 'package:intl/intl.dart';

import 'package:prism_plurality/features/nutrition/nr/nr_data.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_library.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_log.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_meals.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_recipes.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_restaurants.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_shopping.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_widgets.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/share_file.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

String nrIsoDay(DateTime d) => nrDay(d).toIso8601String().substring(0, 10);

/// Whether the plan was logged (or skipped) on [day].
bool nrPlanDone(TrackerRecord p, DateTime day) => p.strings('done').contains(nrIsoDay(day));
bool nrPlanSkipped(TrackerRecord p, DateTime day) => p.strings('skipped').contains(nrIsoDay(day));

/// Logs a planned meal: opens the log sheet prefilled from the plan and,
/// once a meal with that name is saved for the day, marks the plan done.
Future<void> nrLogPlan(BuildContext context, WidgetRef ref, TrackerRecord p, DateTime day) async {
  final started = DateTime.now();
  final tpl = ref.read(nrTemplateByKeyProvider)[p.str('tpl')];
  final recipe = ref.read(nrRecipesProvider).where((r) => r.id == p.str('recipe')).firstOrNull;
  final at = p.occurredAt == null
      ? day
      : DateTime(day.year, day.month, day.day, p.occurredAt!.hour, p.occurredAt!.minute);
  if (p.str('rest') != null) {
    await showNrOrderSheet(context, restaurantKey: p.str('rest')!, date: at);
  } else {
    await showNrLogSheet(context, template: tpl, recipe: recipe, cat: p.str('cat'), date: at);
  }
  final logged = ref
      .read(nrMealsProvider)
      .where((m) => m.createdAt.isAfter(started) && nrDay(nrWhen(m)) == nrDay(day))
      .firstOrNull;
  if (logged == null) return;
  final fresh = ref.read(nrPlansProvider).where((x) => x.id == p.id).firstOrNull ?? p;
  await ref.read(trackerNotifierProvider.notifier).save(
    fresh.withFields({
      'done': {...fresh.strings('done'), nrIsoDay(day)}.toList(),
      'logs': {...?(fresh.fields['logs'] as Map?)?.cast<String, Object?>(), nrIsoDay(day): logged.id},
    }),
  );
}

Future<void> nrToggleSkip(WidgetRef ref, TrackerRecord p, DateTime day) {
  final k = nrIsoDay(day);
  final s = p.strings('skipped').toSet();
  s.contains(k) ? s.remove(k) : s.add(k);
  return ref.read(trackerNotifierProvider.notifier).save(p.withFields({'skipped': s.toList()}));
}

class NrPlannerTab extends ConsumerStatefulWidget {
  const NrPlannerTab({super.key, this.member});
  final String? member;
  @override
  ConsumerState<NrPlannerTab> createState() => _NrPlannerTabState();
}

class _NrPlannerTabState extends ConsumerState<NrPlannerTab> {
  String _view = 'week';
  DateTime _day = nrDay(DateTime.now());

  List<TrackerRecord> _on(List<TrackerRecord> plans, DateTime d) => [
    for (final p in nrPlansOn(plans, d))
      if (widget.member == null || nrMatchesMember(p, widget.member) || p.str('prep') == widget.member) p,
  ]..sort((a, b) => (a.occurredAt!.hour * 60 + a.occurredAt!.minute).compareTo(b.occurredAt!.hour * 60 + b.occurredAt!.minute));

  DateTime get _weekStart => _day.subtract(Duration(days: _day.weekday - 1));

  String _weekText(List<TrackerRecord> plans) {
    final b = StringBuffer();
    for (var i = 0; i < 7; i++) {
      final d = _weekStart.add(Duration(days: i));
      final list = _on(plans, d).where((p) => !nrPlanSkipped(p, d)).toList();
      b.writeln(nrDate(context, d));
      if (list.isEmpty) b.writeln('  —');
      for (final p in list) {
        b.writeln('  ${nrTime(context, p.occurredAt!)}  ${p.title}');
      }
    }
    return b.toString();
  }

  Future<void> _shopForWeek(List<TrackerRecord> plans) async {
    final recipes = {for (final r in ref.read(nrRecipesProvider)) r.id: r};
    final pantry = ref.read(nrPantryProvider);
    final names = <String>{};
    for (var i = 0; i < 7; i++) {
      final d = _weekStart.add(Duration(days: i));
      for (final p in _on(plans, d)) {
        final r = recipes[p.str('recipe')];
        if (r == null || nrPlanSkipped(p, d) || nrPlanDone(p, d)) continue;
        names.addAll(nrMissingIngredients(r, pantry).map((x) => x.name));
      }
    }
    if (!mounted) return;
    if (names.isEmpty) {
      PrismToast.show(
        context,
        message: nrL(context, 'Nothing missing for this week’s recipes.', 'No falta nada para las recetas de la semana.'),
      );
      return;
    }
    final n = await nrAddToShopping(ref, names.toList());
    if (mounted) PrismToast.show(context, message: nrL(context, 'Added $n to shopping', '$n añadidos a compras'));
  }

  @override
  Widget build(BuildContext context) {
    final plans = ref.watch(nrPlansProvider);
    final t = Theme.of(context);
    final ideas = [for (final p in plans) if (p.flag('idea')) p];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (k, en, es) in const [
                ('day', 'Day', 'Día'),
                ('week', 'Week', 'Semana'),
                ('month', 'Month', 'Mes'),
                ('ideas', 'Idea board', 'Ideas'),
                ('recipes', 'Recipe schedule', 'Recetas planificadas'),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: PrismChip(label: nrL(context, en, es), selected: _view == k, onTap: () => setState(() => _view = k)),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (_view == 'day' || _view == 'week')
          NrDateStrip(
            selected: _day,
            onChanged: (d) => setState(() => _day = nrDay(d)),
            marks: {
              for (var i = -7; i < 21; i++)
                if (_on(plans, _weekStart.add(Duration(days: i))).isNotEmpty) _weekStart.add(Duration(days: i)),
            },
          ),
        Row(
          children: [
            Expanded(
              child: Text(
                nrL(context, 'Plans are ideas, not rules. Change them whenever you like.', 'Los planes son ideas, no reglas. Cámbialos cuando quieras.'),
                style: t.textTheme.bodySmall,
              ),
            ),
            PrismIconButton(
              icon: Icons.add,
              tooltip: nrL(context, 'Plan a meal', 'Planificar'),
              onPressed: () => showNrPlanEditor(context, date: _view == 'ideas' ? null : _day, idea: _view == 'ideas'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        SectionSwitcher(
          id: _view,
          child: switch (_view) {
            'day' => _DayPlans(day: _day, plans: _on(plans, _day)),
            'month' => _Month(
              month: DateTime(_day.year, _day.month),
              countOn: (d) => _on(plans, d).length,
              onMonth: (m) => setState(() => _day = m),
              onDay: (d) => setState(() {
                _day = d;
                _view = 'day';
              }),
            ),
            'ideas' => _Ideas(ideas: ideas),
            'recipes' => _RecipeSchedule(plans: plans, on: _on),
            _ => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < 7; i++) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 10, bottom: 4),
                    child: Text(
                      nrDate(context, _weekStart.add(Duration(days: i))),
                      style: t.textTheme.labelLarge?.copyWith(color: t.colorScheme.primary),
                    ),
                  ),
                  _DayPlans(day: _weekStart.add(Duration(days: i)), plans: _on(plans, _weekStart.add(Duration(days: i))), compact: true),
                ],
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    PrismButton(
                      icon: Icons.add_shopping_cart,
                      label: nrL(context, 'Shop for this week', 'Comprar para la semana'),
                      onPressed: () => _shopForWeek(plans),
                    ),
                    PrismButton(
                      icon: Icons.ios_share,
                      label: nrL(context, 'Share week', 'Compartir semana'),
                      onPressed: () => shareTextFile(context, 'meal-plan-${nrIsoDay(_weekStart)}.txt', _weekText(plans)),
                    ),
                  ],
                ),
              ],
            ),
          },
        ),
      ],
    );
  }
}

class _DayPlans extends ConsumerWidget {
  const _DayPlans({required this.day, required this.plans, this.compact = false});
  final DateTime day;
  final List<TrackerRecord> plans;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (plans.isEmpty) {
      return compact
          ? Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 2),
              child: Text(nrL(context, 'Nothing planned', 'Nada planificado'), style: Theme.of(context).textTheme.bodySmall),
            )
          : NrEmpty(
              nrL(context, 'Nothing planned for this day.', 'Nada planificado para este día.'),
              icon: Icons.event_note_outlined,
              action: nrL(context, 'Plan a meal', 'Planificar'),
              onAction: () => showNrPlanEditor(context, date: day),
            );
    }
    return Column(children: [for (final p in plans) NrPlanRow(plan: p, day: day)]);
  }
}

/// A planned meal on a given day, with log / skip actions.
class NrPlanRow extends ConsumerWidget {
  const NrPlanRow({super.key, required this.plan, required this.day});
  final TrackerRecord plan;
  final DateTime day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = plan;
    final cats = ref.watch(nrMealCatsProvider(Localizations.localeOf(context).languageCode));
    final members = ref.watch(nrMembersByIdProvider);
    final done = nrPlanDone(p, day);
    final skipped = nrPlanSkipped(p, day);
    final t = Theme.of(context);
    final rest = ref.watch(nrRestaurantByKeyProvider)[p.str('rest')];
    final line = [
      if (p.occurredAt != null) nrTime(context, p.occurredAt!),
      ?cats.where((c) => c.id == p.str('cat')).firstOrNull?.name,
      ?rest?.name,
      if (p.str('prep') != null) nrL(context, 'Prep: ${nrMemberName(members, p.str('prep'))}', 'Prepara: ${nrMemberName(members, p.str('prep'))}'),
      if (p.str('recur') == 'weekly') nrL(context, 'Weekly', 'Semanal'),
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: PrismSurface(
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        onTap: () => showNrPlanEditor(context, editing: p),
        child: Row(
          children: [
            Icon(
              done ? Icons.check_circle : nrCatIcon(cats, p.str('cat')),
              color: done ? t.colorScheme.primary : t.colorScheme.onSurfaceVariant,
              size: 22,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: skipped ? t.textTheme.bodyLarge?.copyWith(color: t.colorScheme.onSurfaceVariant) : null,
                  ),
                  Text(
                    skipped ? nrL(context, 'Skipped — that’s fine', 'Omitido, no pasa nada') : line,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            NrMemberStack(ids: nrMembersOf(p)),
            if (!done && !skipped)
              PrismButton(label: nrL(context, 'Log', 'Registrar'), onPressed: () => nrLogPlan(context, ref, p, day), density: PrismControlDensity.compact),
            PrismPopupMenu<String>(
              icon: Icons.more_vert,
              onSelected: (v) async {
                switch (v) {
                  case 'skip':
                    await nrToggleSkip(ref, p, day);
                  case 'move':
                    final d = await showPrismDatePicker(
                      context: context,
                      initialDate: day,
                      firstDate: DateTime(2000),
                      lastDate: DateTime.now().add(const Duration(days: 3650)),
                    );
                    if (d == null) return;
                    final at = p.occurredAt ?? day;
                    await ref.read(trackerNotifierProvider.notifier).save(
                      p.copyWith(occurredAt: DateTime(d.year, d.month, d.day, at.hour, at.minute)),
                    );
                  case 'open':
                    final logId = (p.fields['logs'] as Map?)?[nrIsoDay(day)] as String?;
                    if (logId != null) await showNrMealDetail(context, logId);
                  case 'idea':
                    await ref.read(trackerNotifierProvider.notifier).save(p.withFields({'idea': true, 'recur': null}));
                }
              },
              items: [
                PrismMenuItem(value: 'skip', icon: Icons.redo, label: skipped ? nrL(context, 'Un-skip', 'Quitar omisión') : nrL(context, 'Skip this time', 'Omitir esta vez')),
                PrismMenuItem(value: 'move', icon: Icons.event_outlined, label: nrL(context, 'Move to another day', 'Mover a otro día')),
                if (done) PrismMenuItem(value: 'open', icon: Icons.open_in_new, label: nrL(context, 'Open the log', 'Abrir registro')),
                PrismMenuItem(value: 'idea', icon: Icons.lightbulb_outline, label: nrL(context, 'Move to idea board', 'Mover a ideas')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Month extends StatelessWidget {
  const _Month({required this.month, required this.countOn, required this.onMonth, required this.onDay});
  final DateTime month;
  final int Function(DateTime) countOn;
  final ValueChanged<DateTime> onMonth;
  final ValueChanged<DateTime> onDay;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final first = DateTime(month.year, month.month);
    final days = DateTime(month.year, month.month + 1, 0).day;
    final lead = first.weekday - 1;
    final today = nrDay(DateTime.now());
    final fmt = DateFormat.yMMMM(context.dateLocale);
    return Column(
      children: [
        Row(
          children: [
            PrismIconButton(icon: Icons.chevron_left, tooltip: '', onPressed: () => onMonth(DateTime(month.year, month.month - 1))),
            Expanded(child: Text(fmt.format(month), textAlign: TextAlign.center, style: t.textTheme.titleSmall)),
            PrismIconButton(icon: Icons.chevron_right, tooltip: '', onPressed: () => onMonth(DateTime(month.year, month.month + 1))),
          ],
        ),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 4,
          crossAxisSpacing: 4,
          children: [
            for (var i = 0; i < lead; i++) const SizedBox(),
            for (var d = 1; d <= days; d++)
              Builder(
                builder: (context) {
                  final day = DateTime(month.year, month.month, d);
                  final n = countOn(day);
                  return Material(
                    color: n > 0 ? t.colorScheme.primaryContainer : lookFillOf(context, t.colorScheme.surfaceContainerLow),
                    borderRadius: BorderRadius.circular(PrismShapes.of(context).radius(10)),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(PrismShapes.of(context).radius(10)),
                      onTap: () => onDay(day),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '$d',
                            style: t.textTheme.labelMedium?.copyWith(
                              fontWeight: day == today ? FontWeight.w800 : null,
                              color: n > 0 ? t.colorScheme.onPrimaryContainer : null,
                            ),
                          ),
                          if (n > 0) Text('$n', style: t.textTheme.labelSmall?.copyWith(color: t.colorScheme.onPrimaryContainer)),
                        ],
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      ],
    );
  }
}

class _Ideas extends ConsumerWidget {
  const _Ideas({required this.ideas});
  final List<TrackerRecord> ideas;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ideas.isEmpty) {
      return NrEmpty(
        nrL(context, 'Keep meal ideas here without picking a day.', 'Guarda ideas de comidas sin elegir día.'),
        icon: Icons.lightbulb_outline,
        action: nrL(context, 'Add an idea', 'Añadir idea'),
        onAction: () => showNrPlanEditor(context, idea: true),
      );
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final p in ideas)
          Row(mainAxisSize: MainAxisSize.min, children: [
            PrismChip(label: p.title, selected: false, onTap: () => showNrPlanEditor(context, editing: p)),
            IconButton(
            tooltip: nrL(context, 'Schedule', 'Programar'),
            icon: const Icon(Icons.event_available, size: 18),
            visualDensity: VisualDensity.compact,
            onPressed: () async {
              final d = await showPrismDatePicker(
                context: context,
                initialDate: DateTime.now(),
                firstDate: DateTime(2000),
                lastDate: DateTime.now().add(const Duration(days: 3650)),
              );
              if (d == null) return;
              await ref.read(trackerNotifierProvider.notifier).save(
                p.copyWith(occurredAt: DateTime(d.year, d.month, d.day, 18)).withFields({'idea': null}),
              );
            },
          ),
          ]),
      ],
    );
  }
}

class _RecipeSchedule extends ConsumerWidget {
  const _RecipeSchedule({required this.plans, required this.on});
  final List<TrackerRecord> plans;
  final List<TrackerRecord> Function(List<TrackerRecord>, DateTime) on;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recipes = {for (final r in ref.watch(nrRecipesProvider)) r.id: r};
    final today = nrDay(DateTime.now());
    final rows = <(DateTime, TrackerRecord, TrackerRecord)>[];
    for (var i = 0; i < 28; i++) {
      final d = today.add(Duration(days: i));
      for (final p in on(plans, d)) {
        final r = recipes[p.str('recipe')];
        if (r != null && !nrPlanSkipped(p, d)) rows.add((d, p, r));
      }
    }
    if (rows.isEmpty) {
      return NrEmpty(
        nrL(context, 'Recipes you plan for the next four weeks appear here.', 'Aquí aparecen las recetas planificadas para las próximas cuatro semanas.'),
        icon: Icons.receipt_long_outlined,
      );
    }
    final pantry = ref.watch(nrPantryProvider);
    return Column(
      children: [
        for (final (d, p, r) in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: PrismSurface(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              onTap: () => showNrRecipeDetail(context, r.id),
              child: Row(
                children: [
                  NrThumb(media: r.strings('media').firstOrNull, icon: Icons.receipt_long_outlined, size: 36),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(r.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                        Text(
                          [
                            nrDate(context, d),
                            if (p.occurredAt != null) nrTime(context, p.occurredAt!),
                            if (nrMissingIngredients(r, pantry).isNotEmpty)
                              nrL(context, '${nrMissingIngredients(r, pantry).length} to buy', '${nrMissingIngredients(r, pantry).length} por comprar'),
                          ].join(' · '),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  if (nrPlanDone(p, d)) Icon(Icons.check_circle, color: Theme.of(context).colorScheme.primary, size: 20),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

// ── Editor ───────────────────────────────────────────────────────────────────

Future<void> showNrPlanEditor(BuildContext context, {TrackerRecord? editing, DateTime? date, bool idea = false}) =>
    PrismSheet.showFullScreen(
      context: context,
      builder: (ctx, scroll) => _PlanEditor(editing: editing, date: date, idea: idea, scroll: scroll),
    );

class _PlanEditor extends ConsumerStatefulWidget {
  const _PlanEditor({this.editing, this.date, this.idea = false, required this.scroll});
  final TrackerRecord? editing;
  final DateTime? date;
  final bool idea;
  final ScrollController scroll;
  @override
  ConsumerState<_PlanEditor> createState() => _PlanEditorState();
}

class _PlanEditorState extends ConsumerState<_PlanEditor> {
  late final e = widget.editing;
  late final _title = TextEditingController(text: e?.title);
  late final _note = TextEditingController(text: e?.body);
  late bool _idea = e?.flag('idea') ?? widget.idea;
  late DateTime _at = e?.occurredAt ??
      () {
        final d = widget.date ?? DateTime.now();
        return DateTime(d.year, d.month, d.day, 18);
      }();
  late String? _cat = e?.str('cat') ?? nrGuessCat(_at);
  late String? _tpl = e?.str('tpl');
  late String? _recipe = e?.str('recipe');
  late String? _rest = e?.str('rest');
  late bool _weekly = e?.str('recur') == 'weekly';
  late String? _prep = e?.str('prep');
  late String? _member = e?.memberId;
  late Set<String> _shared = {...?e?.strings('members')};

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final fields = <String, Object?>{
      'cat': _cat,
      'tpl': _tpl,
      'recipe': _recipe,
      'rest': _rest,
      'idea': _idea ? true : null,
      'recur': _weekly && !_idea ? 'weekly' : null,
      'prep': _prep,
      'members': _shared.isEmpty ? null : _shared.toList(),
    };
    final n = ref.read(trackerNotifierProvider.notifier);
    final title = _title.text.trim();
    final body = _note.text.trim().isEmpty ? null : _note.text.trim();
    if (e == null) {
      await n.create(
        kind: NrKind.plan,
        title: title,
        body: body,
        occurredAt: _idea ? null : _at,
        memberId: _member,
        fields: {
          for (final x in fields.entries)
            if (x.value != null) x.key: x.value,
        },
      );
    } else {
      await n.save(e!.copyWith(title: title, body: body, occurredAt: _idea ? null : _at, memberId: _member).withFields(fields));
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final cats = ref.watch(nrMealCatsProvider(Localizations.localeOf(context).languageCode));
    final tpl = ref.watch(nrTemplateByKeyProvider)[_tpl];
    final recipe = ref.watch(nrRecipesProvider).where((r) => r.id == _recipe).firstOrNull;
    final rest = ref.watch(nrRestaurantByKeyProvider)[_rest];
    return TrackerEditorScaffold(
      title: e == null ? nrL(context, 'Plan a meal', 'Planificar comida') : nrL(context, 'Planned meal', 'Comida planificada'),
      canSave: _title.text.trim().isNotEmpty,
      scrollController: widget.scroll,
      onSave: _save,
      children: [
        PrismTextField(controller: _title, labelText: nrL(context, 'What', 'Qué'), onChanged: (_) => setState(() {})),
        const SizedBox(height: 8),
        PrismSwitchRow(
          title: nrL(context, 'Just an idea (no day yet)', 'Solo una idea (sin día)'),
          value: _idea,
          onChanged: (v) => setState(() => _idea = v),
        ),
        if (!_idea) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              PrismButton(
                icon: Icons.event,
                label: nrDate(context, _at),
                onPressed: () async {
                  final d = await showPrismDatePicker(
                    context: context,
                    initialDate: _at,
                    firstDate: DateTime(2000),
                    lastDate: DateTime.now().add(const Duration(days: 3650)),
                  );
                  if (d != null) setState(() => _at = DateTime(d.year, d.month, d.day, _at.hour, _at.minute));
                },
              ),
              PrismButton(
                icon: Icons.schedule,
                label: nrTime(context, _at),
                onPressed: () async {
                  final tm = await showPrismTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_at));
                  if (tm != null) setState(() => _at = DateTime(_at.year, _at.month, _at.day, tm.hour, tm.minute));
                },
              ),
            ],
          ),
          PrismSwitchRow(
            title: nrL(context, 'Repeat every week', 'Repetir cada semana'),
            value: _weekly,
            onChanged: (v) => setState(() => _weekly = v),
          ),
        ],
        TrackerLabel(nrL(context, 'Meal', 'Comida')),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final c in cats)
              PrismChip(label: c.name, avatar: Icon(c.icon, size: 15), selected: _cat == c.id, onTap: () => setState(() => _cat = c.id)),
          ],
        ),
        TrackerLabel(nrL(context, 'Link (optional)', 'Vincular (opcional)')),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            PrismChip(
              avatar: const Icon(Icons.menu_book_outlined, size: 15),
              label: tpl?.name ?? nrL(context, 'Food template', 'Plantilla'),
              selected: tpl != null,
              onTap: () async {
                if (tpl != null) return setState(() => _tpl = null);
                final x = await nrPickTemplate(context);
                if (x != null) {
                  setState(() {
                    _tpl = x.key;
                    if (_title.text.trim().isEmpty) _title.text = x.name;
                  });
                }
              },
            ),
            PrismChip(
              avatar: const Icon(Icons.receipt_long_outlined, size: 15),
              label: recipe?.title ?? nrL(context, 'Recipe', 'Receta'),
              selected: recipe != null,
              onTap: () async {
                if (recipe != null) return setState(() => _recipe = null);
                final x = await nrPickRecipe(context);
                if (x != null) {
                  setState(() {
                    _recipe = x.id;
                    if (_title.text.trim().isEmpty) _title.text = x.title;
                  });
                }
              },
            ),
            PrismChip(
              avatar: const Icon(Icons.storefront_outlined, size: 15),
              label: rest?.name ?? nrL(context, 'Restaurant', 'Restaurante'),
              selected: rest != null,
              onTap: () async {
                if (rest != null) return setState(() => _rest = null);
                final x = await nrPickRestaurant(context);
                if (x != null) {
                  setState(() {
                    _rest = x.key;
                    if (_title.text.trim().isEmpty) _title.text = x.name;
                  });
                }
              },
            ),
          ],
        ),
        TrackerLabel(nrL(context, 'For', 'Para')),
        NrWhoPicker(
          member: _member,
          shared: _shared,
          onMember: (v) => setState(() => _member = v),
          onShared: (v) => setState(() => _shared = v),
        ),
        const SizedBox(height: 8),
        TrackerMemberPicker(
          label: nrL(context, 'Who’s preparing it', 'Quién lo prepara'),
          value: _prep,
          noneLabel: nrL(context, 'Not decided', 'Sin decidir'),
          onChanged: (v) => setState(() => _prep = v),
        ),
        const SizedBox(height: 8),
        PrismTextField(controller: _note, labelText: nrL(context, 'Notes', 'Notas'), maxLines: 3),
        if (e != null) ...[
          const SizedBox(height: 12),
          PrismButton(
            icon: Icons.delete_outline,
            tone: PrismButtonTone.destructive,
            label: nrL(context, 'Remove plan', 'Quitar plan'),
            onPressed: () async {
              await ref.read(trackerNotifierProvider.notifier).delete(e!.id);
              if (context.mounted) Navigator.of(context).pop();
            },
          ),
        ],
      ],
    );
  }
}
