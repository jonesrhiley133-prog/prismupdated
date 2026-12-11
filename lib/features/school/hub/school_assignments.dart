import 'package:collection/collection.dart';

import 'package:prism_plurality/features/school/hub/school_model.dart';
import 'package:prism_plurality/features/school/hub/school_widgets.dart';
import 'package:prism_plurality/features/school/utils/school.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

// ───────────────────────────── Editor ─────────────────────────────

Future<void> showAssignmentEditor(
  BuildContext context, {
  TrackerRecord? editing,
  String? classId,
  String? type,
  DateTime? due,
}) => PrismSheet.showFullScreen(
  context: context,
  builder: (context, scroll) => AssignmentEditorSheet(
    editing: editing,
    classId: classId,
    type: type,
    due: due,
    scroll: scroll,
  ),
);

/// Reminder choices: minutes before the due time.
const assignmentReminderOffsets = <(int, String, String)>[
  (60, '1 hour before', '1 hora antes'),
  (180, '3 hours before', '3 horas antes'),
  (1440, '1 day before', '1 día antes'),
  (2880, '2 days before', '2 días antes'),
  (10080, '1 week before', '1 semana antes'),
];

class AssignmentEditorSheet extends ConsumerStatefulWidget {
  const AssignmentEditorSheet({
    super.key,
    this.editing,
    this.classId,
    this.type,
    this.due,
    this.scroll,
  });
  final TrackerRecord? editing;
  final String? classId;
  final String? type;
  final DateTime? due;
  final ScrollController? scroll;

  @override
  ConsumerState<AssignmentEditorSheet> createState() =>
      _AssignmentEditorState();
}

String _num(num? v) => v == null
    ? ''
    : v == v.roundToDouble()
    ? v.round().toString()
    : v.toString();

double? _d(String s) =>
    s.trim().isEmpty ? null : double.tryParse(s.trim().replaceAll(',', '.'));

class _AssignmentEditorState extends ConsumerState<AssignmentEditorSheet> {
  late final TrackerRecord? _e = widget.editing;
  late final _title = TextEditingController(text: _e?.title ?? '');
  late final _notes = TextEditingController(text: _e?.body ?? '');
  late final _earned = TextEditingController(
    text: _num(_e?.number(SchoolField.earned)),
  );
  late final _possible = TextEditingController(
    text: _num(_e?.number(SchoolField.possible)),
  );
  late final _weight = TextEditingController(
    text: _num(_e?.number(SchoolField.weight)),
  );
  late final _estimate = TextEditingController(
    text: _num(_e?.integer('estimate')),
  );
  late String? _parent = _e?.parentId ?? widget.classId;
  late String _type = _e?.str(SchoolField.type) ?? widget.type ?? 'homework';
  late String _status = _e == null ? 'todo' : assignmentStatus(_e);
  late int _priority = _e?.integer(SchoolField.priority) ?? 2;
  late int? _difficulty = _e?.integer('difficulty');
  late String? _category = _e?.str('category');
  late String? _repeat = _e?.str('repeat');
  late DateTime? _repeatUntil = DateTime.tryParse(_e?.str('repeatUntil') ?? '');
  late Set<int> _remind = {
    for (final v in (_e?.fields['remind'] as List?) ?? const [])
      if (v is int) v,
  };
  late List<Subtask> _subtasks = _e == null ? [] : [...subtasksOf(_e)];
  late bool _group = _e?.flag('isGroup') ?? false;
  late List<GroupTask> _groupTasks = _e == null ? [] : [...groupTasksOf(_e)];
  late List<String> _attachments = _e?.strings('attachments') ?? [];
  late String? _exam = _e?.str('exam');
  late String? _member =
      _e?.memberId ?? (_e == null ? currentFronterId(ref) : null);
  late DateTime? _due = _e?.occurredAt ?? widget.due ?? _defaultDue();

  static DateTime _defaultDue() {
    final n = DateTime.now().add(const Duration(days: 1));
    return DateTime(n.year, n.month, n.day, 23, 59);
  }

  bool get _gradeOk {
    if (_earned.text.trim().isEmpty && _possible.text.trim().isEmpty) {
      return true;
    }
    final e = _d(_earned.text), p = _d(_possible.text);
    return e != null && p != null && p > 0 && e >= 0;
  }

  bool get _valid =>
      _title.text.trim().isNotEmpty &&
      _gradeOk &&
      (_weight.text.trim().isEmpty ||
          ((_d(_weight.text) ?? -1) >= 0 && _d(_weight.text)! <= 100)) &&
      (_estimate.text.trim().isEmpty ||
          (int.tryParse(_estimate.text.trim()) ?? -1) > 0);

  @override
  void dispose() {
    for (final c in [_title, _notes, _earned, _possible, _weight, _estimate]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final s = ref.read(schoolSettingsProvider);
    final done = s.status(_status).done;
    final fields = <String, Object?>{
      SchoolField.type: _type,
      SchoolField.status: _status,
      SchoolField.priority: _priority,
      'difficulty': _difficulty,
      'estimate': int.tryParse(_estimate.text.trim()),
      SchoolField.weight: _d(_weight.text),
      SchoolField.earned: _d(_earned.text),
      SchoolField.possible: _d(_possible.text),
      'category': _category,
      'repeat': _repeat,
      'repeatUntil': _repeat == null ? null : _repeatUntil?.toIso8601String(),
      'remind': _remind.isEmpty ? null : (_remind.toList()..sort()),
      'subtasks': _subtasks.isEmpty
          ? null
          : [for (final t in _subtasks) t.toJson()],
      'isGroup': _group ? true : null,
      'group': !_group || _groupTasks.isEmpty
          ? null
          : [for (final t in _groupTasks) t.toJson()],
      'attachments': _attachments.isEmpty ? null : _attachments,
      'exam': _type == 'exam' ? _exam : null,
    };
    final n = ref.read(trackerNotifierProvider.notifier);
    final e = _e;
    if (e == null) {
      await n.create(
        kind: TrackerKind.schoolAssignment,
        title: _title.text,
        body: _notes.text,
        parentId: _parent,
        occurredAt: _due,
        endedAt: done ? DateTime.now() : null,
        memberId: _member,
        fields: {
          ...fields,
          if (_parent == null)
            ...ref.read(schoolActionsProvider).profileField(),
        },
      );
    } else {
      final changedStatus = assignmentStatus(e) != _status;
      final updated = e
          .copyWith(
            title: _title.text.trim(),
            body: _notes.text,
            parentId: _parent,
            occurredAt: _due,
            memberId: _member,
          )
          .withFields(fields);
      await n.save(
        updated.withFields({SchoolField.status: assignmentStatus(e)}),
      );
      if (changedStatus) {
        await ref.read(schoolActionsProvider).setStatus(updated, _status);
      }
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _addSubtask() async {
    final t = await askText(
      context,
      title: tr(context, 'Add a step', 'Añadir un paso'),
    );
    if (t != null && t.isNotEmpty) {
      setState(() => _subtasks = [..._subtasks, Subtask(t, false)]);
    }
  }

  Future<void> _addGroupTask() async {
    final who = await askText(
      context,
      title: tr(context, 'Who?', '¿Quién?'),
      label: tr(context, 'Name', 'Nombre'),
    );
    if (who == null || who.isEmpty || !mounted) return;
    final task = await askText(
      context,
      title: tr(context, 'Their part', 'Su parte'),
    );
    if (task == null) return;
    setState(() => _groupTasks = [..._groupTasks, GroupTask(who, task, false)]);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = ref.watch(schoolSettingsProvider);
    final d = ref.watch(schoolDataProvider);
    final parentRec = d.classById(_parent);
    final cats = parentRec == null
        ? const <GradeCategory>[]
        : gradeCategories(parentRec);
    final types = [...schoolAssignmentTypes.map((t) => t.$1), ...s.customTypes];
    Widget label(String t) => TrackerLabel(t);
    return ListenableBuilder(
      listenable: Listenable.merge([
        _title,
        _earned,
        _possible,
        _weight,
        _estimate,
      ]),
      builder: (context, _) => TrackerEditorScaffold(
        title: _e == null
            ? tr(
                context,
                'New ${s.term(context, 'assignment').toLowerCase()}',
                'Nueva ${s.term(context, 'assignment').toLowerCase()}',
              )
            : tr(
                context,
                'Edit ${s.term(context, 'assignment').toLowerCase()}',
                'Editar ${s.term(context, 'assignment').toLowerCase()}',
              ),
        canSave: _valid,
        onSave: _save,
        scrollController: widget.scroll,
        children: [
          PrismTextField(
            controller: _title,
            labelText: tr(context, 'Title', 'Título'),
            autofocus: _e == null,
          ),
          label(tr(context, 'For', 'Para')),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              PrismChip(
                label: tr(context, 'Nothing specific', 'Nada concreto'),
                selected: _parent == null,
                onTap: () => setState(() => _parent = null),
              ),
              for (final c in d.classes.where((c) => !c.flag('finished')))
                PrismChip(
                  label: c.title,
                  selected: _parent == c.id,
                  selectedColor: recordColor(c),
                  onTap: () => setState(() {
                    _parent = c.id;
                    _member = c.memberId ?? _member;
                  }),
                ),
              for (final a in d.activities.where((a) => !a.flag('archived')))
                PrismChip(
                  label:
                      '${a.str('icon') ?? templateFor(a.str('template')).emoji} ${a.title}',
                  selected: _parent == a.id,
                  selectedColor: recordColor(a),
                  onTap: () => setState(() => _parent = a.id),
                ),
            ],
          ),
          label(tr(context, 'Type', 'Tipo')),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final t in types)
                PrismChip(
                  label: '${typeEmoji(t)} ${typeLabel(context, t)}',
                  selected: _type == t,
                  onTap: () => setState(() => _type = t),
                ),
            ],
          ),
          if (_type == 'exam') ...[
            label(tr(context, 'Exam', 'Examen')),
            Wrap(
              spacing: 6,
              children: [
                for (final (k, en, es) in const [
                  ('unit', 'Unit', 'Unidad'),
                  ('midterm', 'Midterm / semester', 'Parcial / semestral'),
                  ('final', 'Final', 'Final'),
                ])
                  PrismChip(
                    label: tr(context, en, es),
                    selected: _exam == k,
                    onTap: () => setState(() => _exam = _exam == k ? null : k),
                  ),
              ],
            ),
          ],
          label(tr(context, 'Due', 'Entrega')),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              PrismButton(
                label: _due == null
                    ? tr(context, 'No due date', 'Sin fecha')
                    : fmtDay(context, _due!),
                icon: AppIcons.calendarToday,
                density: PrismControlDensity.compact,
                onPressed: () async {
                  final x = await pickDay(context, initial: _due);
                  if (x != null) {
                    setState(
                      () => _due = DateTime(
                        x.year,
                        x.month,
                        x.day,
                        _due?.hour ?? 23,
                        _due?.minute ?? 59,
                      ),
                    );
                  }
                },
              ),
              if (_due != null)
                PrismButton(
                  label: fmtTime(context, _due!),
                  density: PrismControlDensity.compact,
                  onPressed: () async {
                    final m = await pickMinute(
                      context,
                      _due!.hour * 60 + _due!.minute,
                    );
                    if (m != null) {
                      setState(
                        () => _due = DateTime(
                          _due!.year,
                          _due!.month,
                          _due!.day,
                        ).add(Duration(minutes: m)),
                      );
                    }
                  },
                ),
              if (_due != null)
                PrismButton(
                  label: tr(context, 'Clear', 'Quitar'),
                  density: PrismControlDensity.compact,
                  onPressed: () => setState(() => _due = null),
                ),
            ],
          ),
          if (_due != null) ...[
            label(tr(context, 'Repeat', 'Repetir')),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final (k, en, es) in const [
                  (null, 'Never', 'Nunca'),
                  ('daily', 'Daily', 'Cada día'),
                  ('weekly', 'Weekly', 'Cada semana'),
                  ('biweekly', 'Every 2 weeks', 'Cada 2 semanas'),
                  ('monthly', 'Monthly', 'Cada mes'),
                ])
                  PrismChip(
                    label: tr(context, en, es),
                    selected: _repeat == k,
                    onTap: () => setState(() => _repeat = k),
                  ),
              ],
            ),
            if (_repeat != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Wrap(
                  spacing: 8,
                  children: [
                    PrismButton(
                      label: _repeatUntil == null
                          ? tr(
                              context,
                              'Repeat until… (optional)',
                              'Repetir hasta… (opcional)',
                            )
                          : tr(
                              context,
                              'Until ${fmtDay(context, _repeatUntil!)}',
                              'Hasta ${fmtDay(context, _repeatUntil!)}',
                            ),
                      density: PrismControlDensity.compact,
                      onPressed: () async {
                        final x = await pickDay(context, initial: _repeatUntil);
                        if (x != null) setState(() => _repeatUntil = x);
                      },
                    ),
                    if (_repeatUntil != null)
                      PrismButton(
                        label: tr(context, 'No end', 'Sin fin'),
                        density: PrismControlDensity.compact,
                        onPressed: () => setState(() => _repeatUntil = null),
                      ),
                  ],
                ),
              ),
            label(tr(context, 'Remind me', 'Recordármelo')),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final (m, en, es) in assignmentReminderOffsets)
                  PrismChip(
                    label: tr(context, en, es),
                    selected: _remind.contains(m),
                    onTap: () => setState(
                      () => _remind = _remind.contains(m)
                          ? ({..._remind}..remove(m))
                          : {..._remind, m},
                    ),
                  ),
              ],
            ),
          ],
          label(tr(context, 'Status', 'Estado')),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final st in s.statuses)
                PrismChip(
                  label: st.label(context),
                  selected: _status == st.id,
                  selectedColor: Color(st.color),
                  onTap: () => setState(() => _status = st.id),
                ),
            ],
          ),
          label(tr(context, 'Priority', 'Prioridad')),
          PrismSegmentedControl<int>(
            segments: [
              PrismSegment(value: 1, label: tr(context, 'Low', 'Baja')),
              PrismSegment(value: 2, label: tr(context, 'Normal', 'Normal')),
              PrismSegment(value: 3, label: tr(context, 'High', 'Alta')),
            ],
            selected: _priority,
            onChanged: (p) => setState(() => _priority = p),
          ),
          label(
            tr(
              context,
              'How hard does it feel?',
              '¿Qué tan difícil se siente?',
            ),
          ),
          Wrap(
            spacing: 6,
            children: [
              for (var i = 1; i <= 5; i++)
                PrismChip(
                  label: '${'●' * i}${'○' * (5 - i)}',
                  selected: _difficulty == i,
                  onTap: () =>
                      setState(() => _difficulty = _difficulty == i ? null : i),
                ),
            ],
          ),
          const SizedBox(height: 12),
          PrismTextField(
            controller: _estimate,
            labelText: tr(context, 'Estimated minutes', 'Minutos estimados'),
            keyboardType: TextInputType.number,
          ),
          TrackerLabel(
            tr(context, 'Steps', 'Pasos'),
            trailing: PrismButton(
              label: tr(context, 'Add', 'Añadir'),
              icon: AppIcons.add,
              density: PrismControlDensity.compact,
              onPressed: _addSubtask,
            ),
          ),
          for (final (i, t) in _subtasks.indexed)
            Row(
              children: [
                Checkbox(
                  value: t.done,
                  onChanged: (v) => setState(() {
                    _subtasks = [..._subtasks]
                      ..[i] = Subtask(t.text, v ?? false);
                  }),
                ),
                Expanded(child: Text(t.text)),
                IconButton(
                  tooltip: tr(context, 'Remove', 'Quitar'),
                  icon: Icon(AppIcons.close, size: 18),
                  onPressed: () =>
                      setState(() => _subtasks = [..._subtasks]..removeAt(i)),
                ),
              ],
            ),
          PrismSwitchRow(
            title: tr(context, 'Group project', 'Proyecto en grupo'),
            subtitle: tr(
              context,
              'Track who is doing which part',
              'Anota quién hace cada parte',
            ),
            value: _group,
            onChanged: (v) => setState(() => _group = v),
          ),
          if (_group) ...[
            for (final (i, t) in _groupTasks.indexed)
              Row(
                children: [
                  Checkbox(
                    value: t.done,
                    onChanged: (v) => setState(() {
                      _groupTasks = [..._groupTasks]
                        ..[i] = GroupTask(t.who, t.task, v ?? false);
                    }),
                  ),
                  Expanded(
                    child: Text(
                      t.task.isEmpty ? t.who : '${t.who} — ${t.task}',
                    ),
                  ),
                  IconButton(
                    tooltip: tr(context, 'Remove', 'Quitar'),
                    icon: Icon(AppIcons.close, size: 18),
                    onPressed: () => setState(
                      () => _groupTasks = [..._groupTasks]..removeAt(i),
                    ),
                  ),
                ],
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: PrismButton(
                label: tr(context, 'Add a responsibility', 'Añadir una parte'),
                icon: AppIcons.add,
                density: PrismControlDensity.compact,
                onPressed: _addGroupTask,
              ),
            ),
          ],
          label(tr(context, 'Grade', 'Nota')),
          Row(
            children: [
              Expanded(
                child: PrismTextField(
                  controller: _earned,
                  labelText: tr(context, 'Earned', 'Obtenido'),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Text('/'),
              ),
              Expanded(
                child: PrismTextField(
                  controller: _possible,
                  labelText: tr(context, 'Possible', 'Posible'),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                ),
              ),
            ],
          ),
          if (!_gradeOk)
            Text(
              tr(
                context,
                'Enter both numbers, with “possible” above 0.',
                'Escribe ambos números, con “posible” mayor que 0.',
              ),
              style: TextStyle(color: theme.colorScheme.error),
            ),
          if (cats.isNotEmpty) ...[
            label(tr(context, 'Grade category', 'Categoría de nota')),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final c in cats)
                  PrismChip(
                    label: '${c.name} · ${_num(c.weight)}%',
                    selected: _category == c.name,
                    onTap: () => setState(
                      () => _category = _category == c.name ? null : c.name,
                    ),
                  ),
              ],
            ),
          ] else ...[
            const SizedBox(height: 12),
            PrismTextField(
              controller: _weight,
              labelText: tr(
                context,
                'Weight % (optional)',
                'Peso % (opcional)',
              ),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
            ),
          ],
          TrackerLabel(
            tr(context, 'Attachments', 'Adjuntos'),
            trailing: PrismButton(
              label: tr(context, 'Add images', 'Añadir imágenes'),
              icon: AppIcons.add,
              density: PrismControlDensity.compact,
              onPressed: () async {
                final ids = await PrismMedia.pickImages(ref);
                if (ids.isNotEmpty) {
                  setState(() => _attachments = [..._attachments, ...ids]);
                }
              },
            ),
          ),
          if (_attachments.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final id in _attachments)
                  Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: PrismMediaView(id: id, width: 84, height: 84),
                      ),
                      Positioned(
                        right: 0,
                        top: 0,
                        child: IconButton(
                          tooltip: tr(context, 'Remove', 'Quitar'),
                          icon: Icon(AppIcons.close, size: 16),
                          onPressed: () => setState(
                            () => _attachments = [..._attachments]..remove(id),
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          TrackerMemberPicker(
            label: tr(context, 'Whose is it?', '¿De quién es?'),
            value: _member,
            onChanged: (v) => setState(() => _member = v),
          ),
          const SizedBox(height: 12),
          PrismTextField(
            controller: _notes,
            labelText: tr(context, 'Notes', 'Notas'),
            maxLines: 5,
          ),
          if (_e != null)
            Padding(
              padding: const EdgeInsets.only(top: 24),
              child: PrismButton(
                label: tr(context, 'Delete', 'Eliminar'),
                icon: AppIcons.delete,
                tone: PrismButtonTone.destructive,
                onPressed: () async {
                  final ok = await confirmSchool(
                    context,
                    tr(
                      context,
                      'Delete “${_e.title}”?',
                      '¿Eliminar “${_e.title}”?',
                    ),
                  );
                  if (!ok) return;
                  await ref
                      .read(trackerNotifierProvider.notifier)
                      .delete(_e.id);
                  if (context.mounted) Navigator.of(context).pop();
                },
              ),
            ),
        ],
      ),
    );
  }
}

// ───────────────────────────── Tile ─────────────────────────────

class AssignmentTile extends ConsumerWidget {
  const AssignmentTile({super.key, required this.a, this.compact = false});
  final TrackerRecord a;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final s = ref.watch(schoolSettingsProvider);
    final d = ref.watch(schoolDataProvider);
    final parent = d.parentOf(a);
    final st = s.status(assignmentStatus(a));
    final done = st.done;
    final due = a.occurredAt;
    final overdue = !done && due != null && due.isBefore(DateTime.now());
    final steps = subtasksOf(a);
    final score = assignmentScore(a);
    final color = parent == null
        ? theme.colorScheme.primary
        : recordColor(parent);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: PrismSurface(
        padding: const EdgeInsets.fromLTRB(4, 8, 12, 8),
        onTap: () => showAssignmentEditor(context, editing: a),
        child: Row(
          children: [
            Checkbox(
              value: done,
              onChanged: (v) => ref
                  .read(schoolActionsProvider)
                  .setStatus(a, v == true ? 'done' : 'todo'),
            ),
            Container(
              width: 4,
              height: 36,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${typeEmoji(a.str(SchoolField.type))} ${a.title}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      decoration: done ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  Text(
                    [
                      ?parent?.title,
                      if (due != null) fmtDayTime(context, due),
                      if (steps.isNotEmpty)
                        '${steps.where((t) => t.done).length}/${steps.length} ${tr(context, 'steps', 'pasos')}',
                      if (score != null) '${(score * 100).toStringAsFixed(0)}%',
                      if (!compact && a.integer('estimate') != null)
                        '~${a.integer('estimate')} min',
                    ].join(' · '),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: overdue ? theme.colorScheme.error : null,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                SchoolPill(st.label(context), color: Color(st.color)),
                if (a.integer(SchoolField.priority) == 3)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      tr(context, 'High priority', 'Prioridad alta'),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────────── Manager ─────────────────────────────

enum AssignView { list, board, calendar }

enum AssignFilter { dueSoon, upcoming, overdue, completed, all }

class AssignmentsView extends ConsumerStatefulWidget {
  const AssignmentsView({super.key});
  @override
  ConsumerState<AssignmentsView> createState() => _AssignmentsViewState();
}

class _AssignmentsViewState extends ConsumerState<AssignmentsView> {
  AssignView _view = AssignView.list;
  AssignFilter _filter = AssignFilter.dueSoon;
  String? _parent;
  String? _type;
  String? _member;
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime? _day;

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(schoolSettingsProvider);
    final d = ref.watch(schoolDataProvider);
    final now = DateTime.now();
    final base = [
      for (final a in d.assignments)
        if ((_parent == null || a.parentId == _parent) &&
            (_type == null || a.str(SchoolField.type) == _type) &&
            (_member == null || a.memberId == null || a.memberId == _member))
          a,
    ];
    List<TrackerRecord> filtered() {
      final week = now.add(const Duration(days: 7));
      final out = [
        for (final a in base)
          if (switch (_filter) {
            AssignFilter.dueSoon =>
              !assignmentDone(s, a) &&
                  (a.occurredAt == null || a.occurredAt!.isBefore(week)),
            AssignFilter.upcoming =>
              !assignmentDone(s, a) &&
                  a.occurredAt != null &&
                  !a.occurredAt!.isBefore(week),
            AssignFilter.overdue =>
              !assignmentDone(s, a) &&
                  a.occurredAt != null &&
                  a.occurredAt!.isBefore(now),
            AssignFilter.completed => assignmentDone(s, a),
            AssignFilter.all => true,
          })
            a,
      ];
      out.sort((x, y) {
        final a = x.occurredAt, b = y.occurredAt;
        if (a == null && b == null) return 0;
        if (a == null) return 1;
        if (b == null) return -1;
        return _filter == AssignFilter.completed
            ? b.compareTo(a)
            : a.compareTo(b);
      });
      return out;
    }

    final parents = [
      ...d.classes.where((c) => !c.flag('finished')),
      ...d.activities.where((a) => !a.flag('archived')),
    ];
    final usedTypes = {for (final a in d.assignments) ?a.str(SchoolField.type)};
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 12, 16, NavBarInset.of(context) + 24),
      children: [
        Row(
          children: [
            Expanded(
              child: PrismSegmentedControl<AssignView>(
                segments: [
                  PrismSegment(
                    value: AssignView.list,
                    label: tr(context, 'List', 'Lista'),
                  ),
                  PrismSegment(
                    value: AssignView.board,
                    label: tr(context, 'Board', 'Tablero'),
                  ),
                  PrismSegment(
                    value: AssignView.calendar,
                    label: tr(context, 'Calendar', 'Calendario'),
                  ),
                ],
                selected: _view,
                onChanged: (v) => setState(() => _view = v),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              if (_view == AssignView.list)
                for (final f in AssignFilter.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: PrismChip(
                      label: switch (f) {
                        AssignFilter.dueSoon => tr(
                          context,
                          'Due soon',
                          'Pronto',
                        ),
                        AssignFilter.upcoming => tr(
                          context,
                          'Upcoming',
                          'Más adelante',
                        ),
                        AssignFilter.overdue => tr(
                          context,
                          'Overdue',
                          'Atrasadas',
                        ),
                        AssignFilter.completed => tr(
                          context,
                          'Completed',
                          'Hechas',
                        ),
                        AssignFilter.all => tr(context, 'All', 'Todas'),
                      },
                      selected: _filter == f,
                      onTap: () => setState(() => _filter = f),
                    ),
                  ),
            ],
          ),
        ),
        if (parents.isNotEmpty || usedTypes.length > 1) ...[
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final p in parents)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: PrismChip(
                      label: p.title,
                      selected: _parent == p.id,
                      selectedColor: recordColor(p),
                      onTap: () => setState(
                        () => _parent = _parent == p.id ? null : p.id,
                      ),
                    ),
                  ),
                if (usedTypes.length > 1)
                  for (final t in usedTypes)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: PrismChip(
                        label: '${typeEmoji(t)} ${typeLabel(context, t)}',
                        selected: _type == t,
                        onTap: () =>
                            setState(() => _type = _type == t ? null : t),
                      ),
                    ),
              ],
            ),
          ),
        ],
        TrackerMemberFilter(
          value: _member,
          onChanged: (m) => setState(() => _member = m),
          onlyIds: {for (final a in d.assignments) ?a.memberId},
        ),
        const SizedBox(height: 8),
        SectionSwitcher(
          id: _view,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ...switch (_view) {
                AssignView.list => [
                  if (filtered().isEmpty)
                    SchoolEmpty(
                      _filter == AssignFilter.completed
                          ? tr(
                              context,
                              'Nothing finished yet.',
                              'Aún no hay nada terminado.',
                            )
                          : tr(
                              context,
                              'You’re all caught up here.',
                              'Lo tienes todo al día.',
                            ),
                      action: tr(context, 'Add', 'Añadir'),
                      onAction: () => showAssignmentEditor(context, classId: _parent),
                    ),
                  for (final a in filtered()) AssignmentTile(a: a),
                ],
                AssignView.board => [_Board(items: base)],
                AssignView.calendar => [
                  _MonthGrid(
                    month: _month,
                    selected: _day,
                    items: base,
                    onMonth: (m) => setState(() => _month = m),
                    onDay: (x) => setState(() => _day = x),
                  ),
                  const SizedBox(height: 10),
                  if (_day != null) ...[
                    SchoolHeader(
                      fmtDay(context, _day!),
                      action: tr(context, 'Add', 'Añadir'),
                      onAction: () => showAssignmentEditor(
                        context,
                        classId: _parent,
                        due: DateTime(_day!.year, _day!.month, _day!.day, 23, 59),
                      ),
                    ),
                    for (final a in base)
                      if (a.occurredAt != null &&
                          dayOnly(a.occurredAt!) == dayOnly(_day!))
                        AssignmentTile(a: a),
                  ],
                ],
              },
            ],
          ),
        ),
      ],
    );
  }
}

/// Kanban board: one column per status; drag a card to change it.
class _Board extends ConsumerWidget {
  const _Board({required this.items});
  final List<TrackerRecord> items;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final s = ref.watch(schoolSettingsProvider);
    final d = ref.watch(schoolDataProvider);
    return SizedBox(
      height: 520,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final st in s.statuses)
            DragTarget<TrackerRecord>(
              onWillAcceptWithDetails: (x) => assignmentStatus(x.data) != st.id,
              onAcceptWithDetails: (x) =>
                  ref.read(schoolActionsProvider).setStatus(x.data, st.id),
              builder: (context, cand, _) {
                final col = [
                  for (final a in items)
                    if (assignmentStatus(a) == st.id) a,
                ];
                return Container(
                  width: 230,
                  margin: const EdgeInsets.only(right: 10),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: cand.isNotEmpty
                        ? Color(st.color).withValues(alpha: 0.18)
                        : theme.colorScheme.surfaceContainerHighest.withValues(
                            alpha: 0.35,
                          ),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: Color(st.color).withValues(alpha: 0.4),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(4),
                        child: Row(
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: Color(st.color),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                st.label(context),
                                style: theme.textTheme.titleSmall,
                              ),
                            ),
                            Text(
                              '${col.length}',
                              style: theme.textTheme.labelMedium,
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: ListView(
                          children: [
                            for (final a in col)
                              LongPressDraggable<TrackerRecord>(
                                data: a,
                                feedback: Material(
                                  color: Colors.transparent,
                                  child: SizedBox(
                                    width: 210,
                                    child: _BoardCard(
                                      a: a,
                                      parent: d.parentOf(a),
                                    ),
                                  ),
                                ),
                                childWhenDragging: Opacity(
                                  opacity: 0.35,
                                  child: _BoardCard(
                                    a: a,
                                    parent: d.parentOf(a),
                                  ),
                                ),
                                child: _BoardCard(a: a, parent: d.parentOf(a)),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _BoardCard extends StatelessWidget {
  const _BoardCard({required this.a, this.parent});
  final TrackerRecord a;
  final TrackerRecord? parent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final due = a.occurredAt;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: PrismSurface(
        padding: const EdgeInsets.all(10),
        onTap: () => showAssignmentEditor(context, editing: a),
        accentColor: parent == null ? null : recordColor(parent),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${typeEmoji(a.str(SchoolField.type))} ${a.title}',
              style: theme.textTheme.titleSmall,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
            if (parent != null || due != null)
              Text(
                [
                  ?parent?.title,
                  if (due != null) fmtDay(context, due),
                ].join(' · '),
                style: theme.textTheme.bodySmall,
              ),
          ],
        ),
      ),
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.month,
    required this.items,
    required this.onMonth,
    required this.onDay,
    this.selected,
  });
  final DateTime month;
  final List<TrackerRecord> items;
  final ValueChanged<DateTime> onMonth;
  final ValueChanged<DateTime> onDay;
  final DateTime? selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final first = DateTime(month.year, month.month);
    final days = DateTime(month.year, month.month + 1, 0).day;
    final lead = first.weekday - 1;
    final counts = <int, int>{};
    for (final a in items) {
      final t = a.occurredAt;
      if (t != null && t.year == month.year && t.month == month.month) {
        counts[t.day] = (counts[t.day] ?? 0) + 1;
      }
    }
    final today = dayOnly(DateTime.now());
    return PrismSurface(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: tr(context, 'Previous month', 'Mes anterior'),
                icon: Icon(PhosphorIcons.caretLeft()),
                onPressed: () => onMonth(DateTime(month.year, month.month - 1)),
              ),
              Expanded(
                child: Text(
                  MaterialLocalizations.of(context).formatMonthYear(month),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              IconButton(
                tooltip: tr(context, 'Next month', 'Mes siguiente'),
                icon: Icon(PhosphorIcons.caretRight()),
                onPressed: () => onMonth(DateTime(month.year, month.month + 1)),
              ),
            ],
          ),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 1,
            children: [
              for (var i = 0; i < lead; i++) const SizedBox.shrink(),
              for (var day = 1; day <= days; day++)
                Builder(
                  builder: (context) {
                    final date = DateTime(month.year, month.month, day);
                    final isSel =
                        selected != null && dayOnly(selected!) == date;
                    final n = counts[day] ?? 0;
                    return InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => onDay(date),
                      child: Container(
                        margin: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: isSel
                              ? theme.colorScheme.primary.withValues(
                                  alpha: 0.25,
                                )
                              : null,
                          borderRadius: BorderRadius.circular(12),
                          border: date == today
                              ? Border.all(color: theme.colorScheme.primary)
                              : null,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text('$day', style: theme.textTheme.labelMedium),
                            if (n > 0)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (var k = 0; k < n.clamp(0, 3); k++)
                                    Container(
                                      width: 5,
                                      height: 5,
                                      margin: const EdgeInsets.all(1),
                                      decoration: BoxDecoration(
                                        color: theme.colorScheme.primary,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Assignments for a class or activity page.
List<TrackerRecord> sortedByDue(Iterable<TrackerRecord> list) =>
    list.sorted((a, b) {
      final x = a.occurredAt, y = b.occurredAt;
      if (x == null && y == null) return 0;
      if (x == null) return 1;
      if (y == null) return -1;
      return x.compareTo(y);
    });
