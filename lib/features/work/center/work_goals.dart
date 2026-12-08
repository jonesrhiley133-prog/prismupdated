import 'dart:math' as math;

import 'package:intl/intl.dart';

import 'package:prism_plurality/features/work/center/work_calc.dart';
import 'package:prism_plurality/features/work/center/work_data.dart';
import 'package:prism_plurality/features/work/center/work_sheets.dart';
import 'package:prism_plurality/features/work/center/work_widgets.dart';
import 'package:prism_plurality/features/work/utils/money.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

String goalTypeLabel(BuildContext context, String t) => switch (t) {
  'weekly' => tr(context, 'Weekly earnings', 'Ganancias semanales'),
  'monthly' => tr(context, 'Monthly earnings', 'Ganancias mensuales'),
  'earnings' => tr(context, 'Earnings by a date', 'Ganancias hasta una fecha'),
  'savings' => tr(context, 'Savings', 'Ahorro'),
  'hours' => tr(context, 'Hours', 'Horas'),
  'shifts' => tr(context, 'Shifts', 'Turnos'),
  'paycheck' => tr(context, 'Paycheck', 'Nómina'),
  'emergency' => tr(context, 'Emergency fund', 'Fondo de emergencia'),
  'purchase' => tr(context, 'Purchase', 'Compra'),
  _ => tr(context, 'Milestone', 'Hito'),
};

bool _isMoney(String t) => t != 'hours' && t != 'shifts' && t != 'milestone';

/// Progress of a goal: (current, target, window start, window end exclusive).
(int, int, DateTime, DateTime?) goalProgress(
  WorkGoal g,
  WorkInputs inputs,
  List<Paycheck> paychecks,
  DateTime now,
) {
  final (from, to) = switch (g.type) {
    'weekly' => (weekStart(now, inputs.firstWeekday), addDays(weekStart(now, inputs.firstWeekday), 7)),
    'monthly' => (DateTime(now.year, now.month), DateTime(now.year, now.month + 1)),
    _ => (g.start, g.due == null ? null : addDays(g.due!, 1)),
  };
  if (g.method == 'manual' || goalIsSavings(g.type) || g.type == 'milestone') {
    return (g.manualTotal, g.target, from, to);
  }
  if (g.type == 'paycheck') {
    final got = paychecks
        .where(
          (p) =>
              (g.jobId == null || p.jobId == g.jobId) &&
              p.actual != null &&
              !p.actual!.isBefore(from) &&
              (to == null || p.actual!.isBefore(to)),
        )
        .fold<int>(0, (n, p) => n + (p.netCents ?? p.grossCents ?? 0));
    return (got + g.manualTotal, g.target, from, to);
  }
  final end = to == null || to.isAfter(addDays(dayOf(now), 1)) ? addDays(dayOf(now), 1) : to;
  final sum = inputs.summary(from, end, now, jobId: g.jobId).worked;
  final v = switch (g.type) {
    'hours' => sum.seconds,
    'shifts' => sum.shifts,
    _ => sum.cents,
  };
  return (v + g.manualTotal, g.target, from, to);
}

class WorkGoalsPage extends ConsumerStatefulWidget {
  const WorkGoalsPage({super.key});

  @override
  ConsumerState<WorkGoalsPage> createState() => _WorkGoalsPageState();
}

class _WorkGoalsPageState extends ConsumerState<WorkGoalsPage> {
  String _filter = 'active';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final goals = ref.watch(workGoalsProvider);
    final shown = goals.where((g) => _filter == 'all' || g.status == _filter).toList();
    final earnings = shown.where((g) => !goalIsSavings(g.type)).toList();
    final savings = shown.where((g) => goalIsSavings(g.type)).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final f in const ['active', 'paused', 'completed', 'archived', 'all']) ...[
                      PrismChip(
                        label: switch (f) {
                          'active' => tr(context, 'Active', 'Activas'),
                          'paused' => tr(context, 'Paused', 'En pausa'),
                          'completed' => tr(context, 'Completed', 'Completadas'),
                          'archived' => tr(context, 'Archived', 'Archivadas'),
                          _ => tr(context, 'All', 'Todas'),
                        },
                        selected: _filter == f,
                        onTap: () => setState(() => _filter = f),
                      ),
                      const SizedBox(width: 6),
                    ],
                  ],
                ),
              ),
            ),
            WorkCircleButton(
              icon: Icons.add,
              tooltip: tr(context, 'New goal', 'Nueva meta'),
              onPressed: () => showWorkGoalEditor(context),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (shown.isEmpty)
          WorkPanel(
            child: Column(
              children: [
                Icon(Icons.flag_outlined, size: 36, color: theme.colorScheme.primary),
                const SizedBox(height: 8),
                Text(tr(context, 'No goals here.', 'No hay metas aquí.'), style: theme.textTheme.titleMedium),
                Text(
                  tr(
                    context,
                    'Goals can track earnings, hours, shifts or money set aside.',
                    'Las metas pueden seguir ganancias, horas, turnos o ahorro.',
                  ),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        if (earnings.isNotEmpty) ...[
          WorkSectionHeader(icon: Icons.work_outline, title: tr(context, 'Work goals', 'Metas de trabajo')),
          const SizedBox(height: 8),
          for (final g in earnings) _GoalCard(goal: g),
        ],
        if (savings.isNotEmpty) ...[
          const SizedBox(height: 6),
          WorkSectionHeader(
            icon: Icons.savings_outlined,
            title: tr(context, 'Savings goals', 'Metas de ahorro'),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 2, 4, 8),
            child: Text(
              tr(
                context,
                'Savings grow only from what you add, not from what you earn.',
                'El ahorro solo crece con lo que añades, no con lo que ganas.',
              ),
              style: theme.textTheme.labelSmall,
            ),
          ),
          for (final g in savings) _GoalCard(goal: g),
        ],
      ],
    );
  }
}

class _GoalCard extends ConsumerWidget {
  const _GoalCard({required this.goal});
  final WorkGoal goal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final g = goal;
    final now = DateTime.now();
    final cur = ref.watch(workSettingsProvider).currency;
    final (v, target, _, to) = goalProgress(
      g,
      ref.watch(workInputsProvider),
      ref.watch(paychecksProvider),
      now,
    );
    final pct = target <= 0 ? 0.0 : (v / target).clamp(0.0, 1.0);
    String fmt(int x) => switch (g.type) {
      'hours' => fmtDuration(x),
      'shifts' => '$x',
      'milestone' => '$x',
      _ => workMoney(x, cur),
    };
    final color = g.color == null ? theme.colorScheme.primary : Color(g.color!);
    final daysLeft = to == null ? null : to.difference(dayOf(now)).inDays;
    String? pace;
    if (g.status == 'active' && daysLeft != null && daysLeft > 0 && v < target) {
      final perWeek = (target - v) / daysLeft * 7;
      pace = tr(
        context,
        'About ${fmt(perWeek.round())} a week would get there.',
        'Unos ${fmt(perWeek.round())} por semana bastarían.',
      );
      if (g.type == 'hours' && perWeek > 40 * 3600) {
        pace = tr(
          context,
          'That pace is a lot. Moving the date or the target is completely fine.',
          'Es un ritmo muy alto. Cambiar la fecha o la meta está bien.',
        );
      }
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: WorkPanel(
        onTap: () => showWorkGoalEditor(context, editing: g),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    color: color.withValues(alpha: 0.18),
                  ),
                  child: Text(g.icon, style: const TextStyle(fontSize: 22)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(g.name, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                      Text(
                        [
                          goalTypeLabel(context, g.type),
                          if (g.due != null)
                            tr(
                              context,
                              'by ${DateFormat.MMMd().format(g.due!)}',
                              'para el ${DateFormat.MMMd().format(g.due!)}',
                            ),
                          if (g.status != 'active') g.status,
                        ].join(' · '),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Text(
                  '${(pct * 100).round()}%',
                  style: theme.textTheme.titleMedium?.copyWith(color: color, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: pct,
                minHeight: 10,
                color: color,
                backgroundColor: theme.colorScheme.onSurface.withValues(alpha: 0.08),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(child: Text('${fmt(v)} / ${fmt(target)}', style: theme.textTheme.labelLarge)),
                if (g.method == 'manual' ||
                    goalIsSavings(g.type) ||
                    g.type == 'milestone' ||
                    g.type == 'paycheck')
                  PrismButton(
                    label: tr(context, 'Add', 'Añadir'),
                    icon: Icons.add,
                    density: PrismControlDensity.compact,
                    onPressed: () => _contribute(context, ref),
                  ),
              ],
            ),
            if (pace != null) Text(pace, style: theme.textTheme.labelSmall),
            if (pct >= 1 && g.status == 'active')
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        tr(context, 'Reached. Nicely done.', 'Conseguida. Bien hecho.'),
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                    PrismButton(
                      label: tr(context, 'Mark complete', 'Completar'),
                      density: PrismControlDensity.compact,
                      onPressed: () =>
                          ref.read(workActionsProvider).save(g.record.withFields({'status': 'completed'})),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _contribute(BuildContext context, WidgetRef ref) async {
    final amt = TextEditingController();
    final note = TextEditingController();
    final money = _isMoney(goal.type);
    final ok = await PrismDialog.show<bool>(
      context: context,
      title: tr(context, 'Add progress', 'Añadir progreso'),
      builder: (_) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PrismTextField(
            controller: amt,
            autofocus: true,
            labelText: money ? tr(context, 'Amount', 'Importe') : tr(context, 'How much', 'Cuánto'),
            keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
          ),
          const SizedBox(height: 8),
          PrismTextField(controller: note, labelText: tr(context, 'Note (optional)', 'Nota (opcional)')),
        ],
      ),
      actions: [
        PrismButton(
          label: tr(context, 'Cancel', 'Cancelar'),
          onPressed: () => Navigator.of(context, rootNavigator: true).pop(false),
        ),
        PrismButton(
          label: tr(context, 'Add', 'Añadir'),
          tone: PrismButtonTone.filled,
          onPressed: () => Navigator.of(context, rootNavigator: true).pop(true),
        ),
      ],
    );
    final v = money ? parseMoneyToCents(amt.text) : int.tryParse(amt.text.trim());
    if (ok == true && v != null && v != 0) {
      await ref
          .read(workActionsProvider)
          .save(
            goal.record.withFields({
              'contrib': [
                for (final (at, a, n) in goal.contributions)
                  {'at': at.toIso8601String(), 'amt': a, 'note': n},
                {'at': DateTime.now().toIso8601String(), 'amt': v, 'note': note.text.trim()},
              ],
            }),
          );
    }
    amt.dispose();
    note.dispose();
  }
}

// ── Editor ───────────────────────────────────────────────────────────────────

Future<void> showWorkGoalEditor(BuildContext context, {WorkGoal? editing}) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _GoalEditor(editing: editing, scroll: scroll),
);

const _goalIcons = ['🎯', '💰', '🏦', '🛟', '🎁', '✈️', '🎮', '📚', '🚗', '🏠', '⏱️', '⭐', '🌱', '🎉'];
const _goalColors = [
  0xFF6366F1,
  0xFFA78BFA,
  0xFFEC4899,
  0xFFF97316,
  0xFFF5B942,
  0xFF4ADE80,
  0xFF2EC4B6,
  0xFF38BDF8,
];

class _GoalEditor extends ConsumerStatefulWidget {
  const _GoalEditor({this.editing, required this.scroll});
  final WorkGoal? editing;
  final ScrollController scroll;

  @override
  ConsumerState<_GoalEditor> createState() => _GoalEditorState();
}

class _GoalEditorState extends ConsumerState<_GoalEditor> {
  WorkGoal? get e => widget.editing;
  late final _name = TextEditingController(text: e?.name ?? '');
  late final _desc = TextEditingController(text: e?.description ?? '');
  late String _type = e?.type ?? 'weekly';
  late final _target = TextEditingController(text: e == null ? '' : _targetText(e!));
  late DateTime _start = e?.start ?? dayOf(DateTime.now());
  late DateTime? _due = e?.due;
  late String? _job = e?.jobId;
  late String _icon = e?.icon ?? '🎯';
  late int? _color = e?.color;
  late String _method = e?.method ?? 'auto';
  late String _status = e?.status ?? 'active';

  static String _targetText(WorkGoal g) => switch (g.type) {
    'hours' => (g.target / 3600).toStringAsFixed(1),
    'shifts' || 'milestone' => '${g.target}',
    _ => (g.target / 100).toStringAsFixed(2),
  };

  @override
  void dispose() {
    _name.dispose();
    _desc.dispose();
    _target.dispose();
    super.dispose();
  }

  int? _parsedTarget() => switch (_type) {
    'hours' => ((double.tryParse(_target.text.replaceAll(',', '.')) ?? 0) * 3600).round(),
    'shifts' || 'milestone' => int.tryParse(_target.text.trim()),
    _ => parseMoneyToCents(_target.text),
  };

  Future<void> _save() async {
    final target = _parsedTarget();
    if (_name.text.trim().isEmpty || target == null || target <= 0) {
      PrismToast.error(context, message: tr(context, 'Add a name and a target.', 'Añade nombre y objetivo.'));
      return;
    }
    final fields = <String, Object?>{
      'type': _type,
      'target': target,
      'start': dayKey(_start),
      'due': _due == null ? null : dayKey(_due!),
      'job': _job,
      'icon': _icon,
      'color': _color,
      'method': goalIsSavings(_type) || _type == 'milestone' ? 'manual' : _method,
      'status': _status,
    };
    final a = ref.read(workActionsProvider);
    final body = _desc.text.trim().isEmpty ? null : _desc.text.trim();
    if (e == null) {
      await a.create(WorkKind.goal, title: _name.text.trim(), body: body, fields: fields);
    } else {
      await a.save(e!.record.copyWith(title: _name.text.trim(), body: body).withFields(fields));
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final jobs = ref.watch(jobProfilesProvider);
    final unit = switch (_type) {
      'hours' => tr(context, 'Target hours', 'Horas objetivo'),
      'shifts' => tr(context, 'Target shifts', 'Turnos objetivo'),
      'milestone' => tr(context, 'Target count', 'Cantidad objetivo'),
      _ => tr(context, 'Target amount', 'Importe objetivo'),
    };
    return WorkEditorScaffold(
      title: e == null ? tr(context, 'New goal', 'Nueva meta') : tr(context, 'Edit goal', 'Editar meta'),
      scroll: widget.scroll,
      onSave: _save,
      children: [
        WorkFormSection(
          title: tr(context, 'Goal', 'Meta'),
          children: [
            PrismTextField(
              controller: _name,
              labelText: tr(context, 'Name', 'Nombre'),
              textCapitalization: TextCapitalization.sentences,
            ),
            PrismSelect<String>(
              value: _type,
              labelText: tr(context, 'Type', 'Tipo'),
              items: [for (final t in goalTypes) PrismSelectItem(value: t, label: goalTypeLabel(context, t))],
              onChanged: (v) => setState(() => _type = v ?? _type),
            ),
            PrismTextField(
              controller: _target,
              labelText: unit,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
            ),
            if (goalIsSavings(_type))
              Text(
                tr(
                  context,
                  'Savings are tracked by what you add here, kept apart from earnings.',
                  'El ahorro se mide por lo que añades aquí, aparte de las ganancias.',
                ),
                style: theme.textTheme.labelSmall,
              )
            else if (_type != 'milestone')
              PrismSelect<String>(
                value: _method,
                labelText: tr(context, 'Progress', 'Progreso'),
                items: [
                  PrismSelectItem(
                    value: 'auto',
                    label: tr(context, 'From logged work', 'Desde el trabajo registrado'),
                  ),
                  PrismSelectItem(value: 'manual', label: tr(context, 'I’ll add it myself', 'Lo añadiré yo')),
                ],
                onChanged: (v) => setState(() => _method = v ?? 'auto'),
              ),
            if (_type != 'weekly' && _type != 'monthly')
              Row(
                children: [
                  Expanded(
                    child: WorkPickerField(
                      label: tr(context, 'Starts', 'Empieza'),
                      value: workDateLabel(_start),
                      onTap: () async {
                        final d = await showPrismDatePicker(context: context, initialDate: _start);
                        if (d != null) setState(() => _start = d);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: WorkPickerField(
                      label: tr(context, 'Target date', 'Fecha'),
                      value: _due == null ? tr(context, 'None', 'Ninguna') : workDateLabel(_due!),
                      onTap: () async {
                        final d = await showPrismDatePicker(
                          context: context,
                          initialDate: _due ?? addDays(DateTime.now(), 30),
                        );
                        setState(() => _due = d);
                      },
                    ),
                  ),
                ],
              ),
            PrismSelect<String?>(
              value: _job,
              labelText: tr(context, 'Job', 'Trabajo'),
              items: [
                PrismSelectItem(value: null, label: tr(context, 'All jobs', 'Todos')),
                for (final j in jobs) PrismSelectItem(value: j.id, label: j.name),
              ],
              onChanged: (v) => setState(() => _job = v),
            ),
            PrismTextField(
              controller: _desc,
              minLines: 2,
              maxLines: 5,
              hintText: tr(context, 'Why it matters (optional)', 'Por qué importa (opcional)'),
            ),
          ],
        ),
        WorkFormSection(
          title: tr(context, 'Look', 'Aspecto'),
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final i in _goalIcons)
                  PrismChip(label: i, selected: _icon == i, onTap: () => setState(() => _icon = i)),
              ],
            ),
            Wrap(
              spacing: 8,
              children: [
                for (final c in _goalColors)
                  GestureDetector(
                    onTap: () => setState(() => _color = c),
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(c),
                        border: Border.all(
                          color: _color == c ? theme.colorScheme.onSurface : Colors.transparent,
                          width: 2.5,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
        if (e != null)
          WorkFormSection(
            title: tr(context, 'Status', 'Estado'),
            children: [
              Wrap(
                spacing: 6,
                children: [
                  for (final s in const ['active', 'paused', 'completed', 'archived'])
                    PrismChip(
                      label: s[0].toUpperCase() + s.substring(1),
                      selected: _status == s,
                      onTap: () => setState(() => _status = s),
                    ),
                ],
              ),
              if (e!.contributions.isNotEmpty) ...[
                Text(tr(context, 'Added progress', 'Progreso añadido'), style: theme.textTheme.labelLarge),
                for (final (at, a, n) in e!.contributions.reversed.take(
                  math.min(10, e!.contributions.length),
                ))
                  Text(
                    '${DateFormat.MMMd().format(at)} · ${_isMoney(_type) ? workMoney(a, ref.read(workSettingsProvider).currency) : '$a'}${n.isEmpty ? '' : ' · $n'}',
                    style: theme.textTheme.bodySmall,
                  ),
              ],
              PrismButton(
                label: tr(context, 'Delete goal', 'Borrar meta'),
                icon: Icons.delete_outline,
                tone: PrismButtonTone.destructive,
                onPressed: () async {
                  final ok = await PrismDialog.confirm(
                    context: context,
                    title: tr(context, 'Delete goal?', '¿Borrar meta?'),
                    message: tr(
                      context,
                      'Archiving keeps it out of the way instead.',
                      'Archivar la aparta sin borrarla.',
                    ),
                    confirmLabel: tr(context, 'Delete', 'Borrar'),
                    destructive: true,
                  );
                  if (!ok) return;
                  await ref.read(workActionsProvider).delete(e!.record);
                  if (context.mounted) Navigator.of(context).pop();
                },
              ),
            ],
          ),
      ],
    );
  }
}
