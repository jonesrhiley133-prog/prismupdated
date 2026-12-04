import 'package:go_router/go_router.dart';

import 'package:prism_plurality/core/router/app_routes.dart';
import 'package:prism_plurality/domain/models/fronting_session.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/school/hub/school_activities.dart';
import 'package:prism_plurality/features/school/hub/school_assignments.dart';
import 'package:prism_plurality/features/school/hub/school_items.dart';
import 'package:prism_plurality/features/school/hub/school_links.dart';
import 'package:prism_plurality/features/school/hub/school_model.dart';
import 'package:prism_plurality/features/school/hub/school_widgets.dart';
import 'package:prism_plurality/features/school/utils/school.dart';
import 'package:prism_plurality/features/school/views/school_editors.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/utils/prism_image_picker.dart';
import 'package:prism_plurality/shared/widgets/prism_expandable_section.dart';

void openClass(BuildContext context, String id) =>
    context.push(AppRoutePaths.schoolClass(id));

const classLevels = <(String, String, String)>[
  ('regular', 'Regular', 'Normal'),
  ('honors', 'Honors', 'Honores'),
  ('ap', 'AP', 'AP'),
  ('ib', 'IB', 'IB'),
  ('dual', 'Dual enrollment', 'Doble matrícula'),
];

/// Minutes each member fronted during [cls]'s meetings over the last
/// [weeks] weeks, by member id.
Map<String, int> frontingDuringClass(
  TrackerRecord cls,
  List<FrontingSession> sessions, {
  DateTime? now,
  int weeks = 8,
}) {
  final n = now ?? DateTime.now();
  final out = <String, int>{};
  final meetings = classSchedule(cls);
  if (meetings.isEmpty) return out;
  for (var i = 0; i < weeks * 7; i++) {
    final day = dayOnly(n).subtract(Duration(days: i));
    for (final m in meetings) {
      if (m.weekday != day.weekday) continue;
      final a = day.add(Duration(minutes: m.startMinute));
      final b = day.add(Duration(minutes: m.endMinute));
      if (a.isAfter(n)) continue;
      for (final s in sessions) {
        final id = s.memberId;
        if (id == null) continue;
        final sa = s.startTime;
        final sb = s.endTime ?? n;
        final from = sa.isAfter(a) ? sa : a;
        final to = sb.isBefore(b) ? sb : b;
        final mins = to.difference(from).inMinutes;
        if (mins > 0) out[id] = (out[id] ?? 0) + mins;
      }
    }
  }
  return out;
}

// ───────────────────────────── Classes tab ─────────────────────────────

class ClassesTab extends ConsumerStatefulWidget {
  const ClassesTab({super.key});
  @override
  ConsumerState<ClassesTab> createState() => _ClassesTabState();
}

class _ClassesTabState extends ConsumerState<ClassesTab> {
  bool _finished = false;

  @override
  Widget build(BuildContext context) {
    final d = ref.watch(schoolDataProvider);
    final s = ref.watch(schoolSettingsProvider);
    final theme = Theme.of(context);
    final now = DateTime.now();
    final classes = [
      for (final c in d.classes)
        if (c.flag('finished') == _finished) c,
    ];
    final today = classesOn(d, now);
    final letter = abLetter(d, now);
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 12, 16, NavBarInset.of(context) + 24),
      children: [
        Row(
          children: [
            Expanded(
              child: PrismButton(
                label: tr(context, 'Add a ${s.term(context, 'class').toLowerCase()}', 'Añadir ${s.term(context, 'class').toLowerCase()}'),
                icon: AppIcons.add,
                tone: PrismButtonTone.filled,
                onPressed: () => showClassEditor(context),
              ),
            ),
            const SizedBox(width: 8),
            PrismChip(
              label: tr(context, 'Finished', 'Terminadas'),
              selected: _finished,
              onTap: () => setState(() => _finished = !_finished),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (!_finished && d.profile?.scheduleType == ScheduleType.ab && letter != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              tr(context, 'Today is an $letter day.', 'Hoy es día $letter.'),
              style: theme.textTheme.titleSmall,
            ),
          ),
        if (!_finished && today.isNotEmpty) ...[
          SchoolHeader(tr(context, 'Today', 'Hoy')),
          for (final (c, m) in today)
            _ClassRow(
              c: c,
              subtitle: '${minuteLabel(context, m.startMinute)}–${minuteLabel(context, m.endMinute)}${c.str(SchoolField.room) == null ? '' : ' · ${c.str(SchoolField.room)}'}',
            ),
          const SizedBox(height: 8),
          SchoolHeader(tr(context, 'All', 'Todas')),
        ],
        if (classes.isEmpty)
          SchoolEmpty(
            _finished
                ? tr(context, 'Finished classes appear here once you archive a final grade.', 'Las clases terminadas aparecen aquí al archivar una nota final.')
                : tr(context, 'Add your classes to see your schedule, grades and attendance.', 'Añade tus clases para ver horario, notas y asistencia.'),
          ),
        for (final c in classes) _ClassRow(c: c),
      ],
    );
  }
}

class _ClassRow extends ConsumerWidget {
  const _ClassRow({required this.c, this.subtitle});
  final TrackerRecord c;
  final String? subtitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(schoolDataProvider);
    final s = ref.watch(schoolSettingsProvider);
    final theme = Theme.of(context);
    final pct = classGrade(c, d.assignmentsOf(c.id));
    final open = d.assignmentsOf(c.id).where((a) => !assignmentDone(s, a)).length;
    final color = recordColor(c);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: PrismSurface(
        padding: const EdgeInsets.all(12),
        onTap: () => openClass(context, c.id),
        child: Row(
          children: [
            SchoolGlyph(emoji: c.str('icon'), image: c.str('banner'), icon: PhosphorIcons.bookOpen(), color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(c.title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                  Text(
                    subtitle ??
                        [
                          ?c.str(SchoolField.teacher),
                          ?c.str(SchoolField.room),
                          if (open > 0) tr(context, '$open open', '$open pendientes'),
                        ].join(' · '),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            if (pct != null)
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(s.letter(pct), style: theme.textTheme.titleMedium?.copyWith(color: color, fontWeight: FontWeight.w800)),
                  Text('${pct.toStringAsFixed(1)}%', style: theme.textTheme.labelSmall),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────────── Class page ─────────────────────────────

class ClassPage extends ConsumerStatefulWidget {
  const ClassPage({super.key, required this.classId});
  final String classId;
  @override
  ConsumerState<ClassPage> createState() => _ClassPageState();
}

class _ClassPageState extends ConsumerState<ClassPage> {
  final Map<String, double> _whatIf = {};

  Future<void> _save(TrackerRecord c, Map<String, Object?> f) =>
      ref.read(trackerNotifierProvider.notifier).save(c.withFields(f));

  Future<void> _editText(TrackerRecord c, String key, String title, {TextInputType? keyboard, int maxLines = 1}) async {
    final v = await askText(context, title: title, initial: c.str(key) ?? '', keyboard: keyboard, maxLines: maxLines);
    if (v != null) await _save(c, {key: v.isEmpty ? null : v});
  }

  Future<void> _editCategories(TrackerRecord c) async {
    final drafts = [for (final g in gradeCategories(c)) [TextEditingController(text: g.name), TextEditingController(text: fmtNumber(g.weight))]];
    var saved = false;
    await PrismSheet.show(
      context: context,
      title: tr(context, 'Grade categories', 'Categorías de notas'),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) {
          final total = drafts.fold(0.0, (t, r) => t + (double.tryParse(r[1].text) ?? 0));
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  tr(ctx, 'Weights are relative; they don\'t have to add to 100. Leave empty to use points.', 'Los pesos son relativos; no hace falta que sumen 100. Vacío = por puntos.'),
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                for (final (i, r) in drafts.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Expanded(flex: 3, child: PrismTextField(controller: r[0], labelText: tr(ctx, 'Category', 'Categoría'))),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 2,
                          child: PrismTextField(
                            controller: r[1],
                            labelText: tr(ctx, 'Weight %', 'Peso %'),
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            onChanged: (_) => set(() {}),
                          ),
                        ),
                        IconButton(
                          tooltip: tr(ctx, 'Remove', 'Quitar'),
                          icon: Icon(AppIcons.close, size: 18),
                          onPressed: () => set(() => drafts.removeAt(i)),
                        ),
                      ],
                    ),
                  ),
                if (drafts.isNotEmpty)
                  Text(tr(ctx, 'Total: ${fmtNumber(total)}', 'Total: ${fmtNumber(total)}'), style: Theme.of(ctx).textTheme.labelMedium),
                const SizedBox(height: 8),
                Row(
                  children: [
                    PrismButton(
                      label: tr(ctx, 'Add category', 'Añadir categoría'),
                      icon: AppIcons.add,
                      density: PrismControlDensity.compact,
                      onPressed: () => set(() => drafts.add([TextEditingController(), TextEditingController()])),
                    ),
                    const Spacer(),
                    PrismButton(
                      label: tr(ctx, 'Save', 'Guardar'),
                      tone: PrismButtonTone.filled,
                      onPressed: () {
                        saved = true;
                        Navigator.of(ctx).pop();
                      },
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
    final cats = [
      for (final r in drafts)
        if (r[0].text.trim().isNotEmpty && (double.tryParse(r[1].text.replaceAll(',', '.')) ?? 0) > 0)
          GradeCategory(r[0].text.trim(), double.parse(r[1].text.replaceAll(',', '.'))).toJson(),
    ];
    for (final r in drafts) {
      r[0].dispose();
      r[1].dispose();
    }
    if (saved) await _save(c, {'categories': cats.isEmpty ? null : cats});
  }

  Future<void> _editExperience(TrackerRecord c, String memberId) async {
    final m = _experiences(c);
    final v = await askText(
      context,
      title: tr(context, 'Notes for ${memberNameFor(ref, memberId) ?? ''}', 'Notas de ${memberNameFor(ref, memberId) ?? ''}'),
      initial: m[memberId] ?? '',
      label: tr(context, 'How this class feels, what helps, preferences', 'Cómo se siente la clase, qué ayuda, preferencias'),
      maxLines: 5,
    );
    if (v == null) return;
    final next = {...m};
    v.isEmpty ? next.remove(memberId) : next[memberId] = v;
    await _save(c, {'experiences': next.isEmpty ? null : next});
  }

  static Map<String, String> _experiences(TrackerRecord c) {
    final v = c.fields['experiences'];
    return v is Map
        ? {
            for (final e in v.entries)
              if (e.key is String && e.value is String) e.key as String: e.value as String,
          }
        : const {};
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final d = ref.watch(schoolDataProvider);
    final s = ref.watch(schoolSettingsProvider);
    final all = ref.watch(trackerKindProvider(TrackerKind.schoolClass)).value ?? const <TrackerRecord>[];
    final c = all.where((x) => x.id == widget.classId).firstOrNull;
    if (c == null) {
      return PrismPageScaffold(
        topBar: PrismTopBar(title: s.term(context, 'class'), showBackButton: true),
        body: Center(child: Text(tr(context, 'This class was deleted.', 'Esta clase se eliminó.'))),
      );
    }
    final color = recordColor(c);
    final banner = c.str('banner');
    final assignments = sortedByDue(d.assignmentsOf(c.id));
    final pct = classGrade(c, assignments);
    final whatIfPct = _whatIf.isEmpty ? null : classGrade(c, assignments, whatIf: _whatIf);
    final target = c.number(SchoolField.targetPercent);
    final cats = gradeCategories(c);
    final att = attendanceStats([for (final a in d.attendance) if (a.parentId == c.id) a]);
    final attRecords = [for (final a in d.attendance) if (a.parentId == c.id) a]
      ..sort((a, b) => (b.occurredAt ?? b.createdAt).compareTo(a.occurredAt ?? a.createdAt));
    final studyMin = d.study.where((x) => x.parentId == c.id).fold(0, (t, x) => t + (x.integer(SchoolField.minutes) ?? 0));
    final exams = assignments.where((a) => const {'exam', 'test', 'quiz'}.contains(a.str('type'))).toList();
    final groups = assignments.where((a) => a.flag('isGroup')).toList();
    final decks = d.decks.where((x) => x.parentId == c.id).toList();
    final ungraded = assignments.where((a) => assignmentScore(a) == null && !assignmentDone(s, a)).toList();
    final fronting = s.associateFronting
        ? frontingDuringClass(c, ref.watch(frontingHistoryProvider(600)).value ?? const [])
        : const <String, int>{};
    final experiences = _experiences(c);
    final level = classLevels.where((l) => l.$1 == c.str('level')).firstOrNull;

    Widget section(String title, IconData icon, List<Widget> children, {bool open = false}) => PrismExpandableSection(
      title: Text(title),
      leading: Icon(icon),
      initiallyExpanded: open,
      margin: const EdgeInsets.only(bottom: 10),
      children: children,
    );

    Widget row(String label, String? value, VoidCallback onTap) => PrismListRow(
      dense: true,
      padding: EdgeInsets.zero,
      title: Text(label),
      subtitle: Text(value ?? tr(context, 'Tap to add', 'Toca para añadir')),
      onTap: onTap,
    );

    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: c.title,
        showBackButton: true,
        actions: [
          PrismTopBarAction(
            icon: AppIcons.edit,
            tooltip: tr(context, 'Edit', 'Editar'),
            onPressed: () => showClassEditor(context, editing: c),
          ),
        ],
      ),
      topBarMaxWidth: PrismTokens.contentMaxWidth,
      bodyPadding: EdgeInsets.zero,
      body: ClampedBody(
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, 8, 16, NavBarInset.of(context) + 24),
          children: [
            PrismSurface(
              padding: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(PrismTokens.radiusMedium)),
                    child: SizedBox(
                      height: banner == null ? 48 : 140,
                      child: banner == null ? ColoredBox(color: color.withValues(alpha: 0.2)) : PrismMediaView(id: banner),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        SchoolGlyph(emoji: c.str('icon'), icon: PhosphorIcons.bookOpen(), color: color, size: 56),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(c.title, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                              Text(
                                [
                                  ?c.str(SchoolField.teacher),
                                  if (c.str(SchoolField.room) != null) tr(context, 'Room ${c.str(SchoolField.room)}', 'Aula ${c.str(SchoolField.room)}'),
                                  if (level != null && level.$1 != 'regular') tr(context, level.$2, level.$3),
                                ].join(' · '),
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        if (pct != null)
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(s.letter(pct), style: theme.textTheme.headlineSmall?.copyWith(color: color, fontWeight: FontWeight.w800)),
                              Text('${pct.toStringAsFixed(1)}%', style: theme.textTheme.labelSmall),
                            ],
                          ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (att.rate != null) SchoolPill(tr(context, '${(att.rate! * 100).round()}% attendance', '${(att.rate! * 100).round()}% asistencia'), color: color),
                        if (att.tardy > 0) SchoolPill(tr(context, '${att.tardy} tardy', '${att.tardy} tarde'), color: color),
                        if (studyMin > 0) SchoolPill(tr(context, '${(studyMin / 60).toStringAsFixed(1)} h studied', '${(studyMin / 60).toStringAsFixed(1)} h de estudio'), color: color),
                        SchoolPill(tr(context, '${assignments.where((a) => !assignmentDone(s, a)).length} open', '${assignments.where((a) => !assignmentDone(s, a)).length} pendientes'), color: color),
                        if (c.number(SchoolField.credits) != null) SchoolPill(tr(context, '${fmtNumber(c.number(SchoolField.credits)!)} credits', '${fmtNumber(c.number(SchoolField.credits)!)} créditos'), color: color),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                PrismButton(
                  label: tr(context, 'Add assignment', 'Añadir tarea'),
                  icon: AppIcons.add,
                  density: PrismControlDensity.compact,
                  onPressed: () => showAssignmentEditor(context, classId: c.id),
                ),
                PrismButton(
                  label: tr(context, 'Log study', 'Registrar estudio'),
                  icon: AppIcons.timer,
                  density: PrismControlDensity.compact,
                  onPressed: () => showStudyEditor(context, classId: c.id),
                ),
              ],
            ),
            const SizedBox(height: 12),
            section(tr(context, 'Attendance', 'Asistencia'), PhosphorIcons.userCheck(), [
              Text(tr(context, 'Log today', 'Registrar hoy'), style: theme.textTheme.labelMedium),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final (k, e, en, es) in attendanceStatuses)
                    PrismChip(
                      label: '$e ${tr(context, en, es)}',
                      selected: attRecords.any((r) => r.str('status') == k && dayOnly(r.occurredAt ?? r.createdAt) == dayOnly(DateTime.now())),
                      onTap: () async {
                        final todayRec = attRecords.where((r) => dayOnly(r.occurredAt ?? r.createdAt) == dayOnly(DateTime.now())).firstOrNull;
                        if (todayRec != null) {
                          await _save(todayRec, {'status': k});
                        } else {
                          await ref.read(schoolActionsProvider).logAttendance(c, k);
                        }
                      },
                    ),
                ],
              ),
              if (att.total > 0)
                Text(
                  tr(context, '${att.present} present · ${att.tardy} tardy · ${att.absent} absent · ${att.excused} excused',
                      '${att.present} presente · ${att.tardy} tarde · ${att.absent} ausente · ${att.excused} justificada'),
                  style: theme.textTheme.bodySmall,
                ),
              for (final r in attRecords.take(8))
                Row(
                  children: [
                    Expanded(child: Text(fmtDay(context, r.occurredAt ?? r.createdAt), style: theme.textTheme.bodySmall)),
                    Text(() {
                      final st = attendanceStatuses.where((x) => x.$1 == r.str('status')).firstOrNull;
                      return st == null ? '' : '${st.$2} ${tr(context, st.$3, st.$4)}';
                    }(), style: theme.textTheme.bodySmall),
                    IconButton(
                      tooltip: tr(context, 'Delete', 'Eliminar'),
                      icon: Icon(AppIcons.delete, size: 16),
                      onPressed: () => ref.read(trackerNotifierProvider.notifier).delete(r.id),
                    ),
                  ],
                ),
            ], open: true),
            section(tr(context, 'Grades', 'Notas'), PhosphorIcons.chartBar(), [
              if (pct == null)
                Text(tr(context, 'No graded work yet. Add points earned to an assignment to see a grade.', 'Aún no hay trabajos calificados. Añade puntos a una tarea para ver la nota.'), style: theme.textTheme.bodySmall)
              else ...[
                SchoolBar(value: (pct / 100).clamp(0, 1), color: color),
                Text(
                  [
                    tr(context, 'Current ${pct.toStringAsFixed(1)}% (${s.letter(pct)})', 'Actual ${pct.toStringAsFixed(1)}% (${s.letter(pct)})'),
                    if (target != null) tr(context, 'target ${fmtNumber(target)}%', 'meta ${fmtNumber(target)}%'),
                  ].join(' · '),
                  style: theme.textTheme.bodySmall,
                ),
              ],
              TrackerLabel(
                tr(context, 'Weighted categories', 'Categorías ponderadas'),
                trailing: PrismButton(label: tr(context, 'Edit', 'Editar'), density: PrismControlDensity.compact, onPressed: () => _editCategories(c)),
              ),
              if (cats.isEmpty)
                Text(tr(context, 'Not weighted — every point counts the same.', 'Sin ponderar — todos los puntos valen igual.'), style: theme.textTheme.bodySmall),
              for (final g in cats)
                Text('${g.name} · ${fmtNumber(g.weight)}%', style: theme.textTheme.bodyMedium),
              if (ungraded.isNotEmpty) ...[
                TrackerLabel(tr(context, 'What-if calculator', 'Calculadora hipotética')),
                Text(tr(context, 'Slide to try scores on ungraded work. Nothing is saved.', 'Desliza para probar notas en trabajos sin calificar. No se guarda nada.'), style: theme.textTheme.bodySmall),
                for (final a in ungraded.take(8))
                  Row(
                    children: [
                      Expanded(flex: 2, child: Text(a.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
                      Expanded(
                        flex: 3,
                        child: Slider(
                          value: _whatIf[a.id] ?? 0.85,
                          onChanged: (v) => setState(() => _whatIf[a.id] = v),
                        ),
                      ),
                      SizedBox(width: 44, child: Text(_whatIf.containsKey(a.id) ? '${((_whatIf[a.id]!) * 100).round()}%' : '—')),
                    ],
                  ),
                if (whatIfPct != null)
                  Row(
                    children: [
                      Expanded(child: Text(tr(context, 'Projected: ${whatIfPct.toStringAsFixed(1)}% (${s.letter(whatIfPct)})', 'Proyectado: ${whatIfPct.toStringAsFixed(1)}% (${s.letter(whatIfPct)})'), style: theme.textTheme.titleSmall)),
                      PrismButton(label: tr(context, 'Reset', 'Reiniciar'), density: PrismControlDensity.compact, onPressed: () => setState(_whatIf.clear)),
                    ],
                  ),
              ],
              Align(
                alignment: Alignment.centerLeft,
                child: PrismButton(
                  label: tr(context, 'Archive final grade', 'Archivar nota final'),
                  icon: PhosphorIcons.archive(),
                  density: PrismControlDensity.compact,
                  onPressed: () async {
                    final term = await askText(context, title: tr(context, 'Which term?', '¿Qué periodo?'), initial: d.profile?.semester ?? d.profile?.year ?? '');
                    if (term == null) return;
                    await ref.read(schoolActionsProvider).archiveClassGrade(c, term);
                    if (context.mounted) PrismToast.success(context, message: tr(context, 'Saved to your grade history', 'Guardado en tu historial'));
                  },
                ),
              ),
            ], open: true),
            section(tr(context, 'Assignments', 'Tareas'), PhosphorIcons.clipboardText(), [
              if (assignments.isEmpty) Text(tr(context, 'Nothing yet.', 'Nada todavía.'), style: theme.textTheme.bodySmall),
              for (final a in assignments.take(40)) AssignmentTile(a: a, compact: true),
            ], open: true),
            if (exams.isNotEmpty)
              section(tr(context, 'Tests & exams', 'Exámenes'), PhosphorIcons.exam(), [
                for (final a in exams) AssignmentTile(a: a, compact: true),
              ]),
            if (groups.isNotEmpty)
              section(tr(context, 'Group projects', 'Proyectos en grupo'), PhosphorIcons.usersThree(), [
                for (final a in groups) AssignmentTile(a: a, compact: true),
              ]),
            section(tr(context, 'Teacher & room', 'Profesor y aula'), PhosphorIcons.chalkboardTeacher(), [
              row(tr(context, 'Teacher', 'Profesor/a'), c.str(SchoolField.teacher), () => _editText(c, SchoolField.teacher, tr(context, 'Teacher', 'Profesor/a'))),
              row(tr(context, 'Contact', 'Contacto'), c.str('teacherContact'), () => _editText(c, 'teacherContact', tr(context, 'Email or phone', 'Correo o teléfono'))),
              row(tr(context, 'Office hours', 'Tutorías'), c.str('officeHours'), () => _editText(c, 'officeHours', tr(context, 'Office hours', 'Tutorías'))),
              row(tr(context, 'Room', 'Aula'), c.str(SchoolField.room), () => _editText(c, SchoolField.room, tr(context, 'Room', 'Aula'))),
              row(tr(context, 'Seat', 'Asiento'), c.str('seat'), () => _editText(c, 'seat', tr(context, 'Where you sit', 'Dónde te sientas'))),
              row(tr(context, 'Period', 'Periodo'), c.str('period'), () => _editText(c, 'period', tr(context, 'Period / block', 'Periodo / bloque'))),
              TrackerLabel(tr(context, 'Level', 'Nivel')),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final (k, en, es) in classLevels)
                    PrismChip(label: tr(context, en, es), selected: (c.str('level') ?? 'regular') == k, onTap: () => _save(c, {'level': k == 'regular' ? null : k})),
                ],
              ),
            ]),
            section(tr(context, 'Schedule', 'Horario'), PhosphorIcons.calendarBlank(), [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      classSchedule(c).isEmpty
                          ? tr(context, 'No regular times.', 'Sin horario fijo.')
                          : classSchedule(c).map((m) => '${MaterialLocalizations.of(context).narrowWeekdays[m.weekday % 7]} ${minuteLabel(context, m.startMinute)}–${minuteLabel(context, m.endMinute)}').join('\n'),
                    ),
                  ),
                  PrismButton(label: tr(context, 'Edit times', 'Editar horario'), density: PrismControlDensity.compact, onPressed: () => showScheduleEditor(context, ref, c)),
                ],
              ),
              if (d.profile?.scheduleType == ScheduleType.ab) ...[
                TrackerLabel(tr(context, 'Meets on', 'Se reúne en')),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final (k, label) in [(null, tr(context, 'Both days', 'Ambos días')), ('A', tr(context, 'A days', 'Días A')), ('B', tr(context, 'B days', 'Días B'))])
                      PrismChip(label: label, selected: c.str('abDay') == k, onTap: () => _save(c, {'abDay': k})),
                  ],
                ),
              ],
            ]),
            section(tr(context, 'Resources & materials', 'Recursos y materiales'), PhosphorIcons.folderOpen(), [
              SchoolItemList(type: 'resource', title: tr(context, 'Resources', 'Recursos'), parentId: c.id, withUrl: true, header: false),
              TrackerLabel(tr(context, 'Flashcard decks', 'Mazos de tarjetas')),
              if (decks.isEmpty) Text(tr(context, 'Make decks in the Study tab.', 'Crea mazos en la pestaña Estudio.'), style: theme.textTheme.bodySmall),
              for (final k in decks) Text('🗂️ ${k.title} · ${d.cards.where((x) => x.parentId == k.id).length}'),
            ]),
            section(tr(context, 'Notes', 'Notas'), PhosphorIcons.notePencil(), [SchoolNotesList(parentId: c.id)]),
            section(tr(context, 'Headmates in this class', 'Headmates en esta clase'), PhosphorIcons.usersFour(), [
              if (fronting.isNotEmpty) ...[
                Text(tr(context, 'Fronting during class time, last 8 weeks', 'Al frente en horario de clase, últimas 8 semanas'), style: theme.textTheme.labelMedium),
                for (final e in (fronting.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).take(6))
                  Text('${memberNameFor(ref, e.key) ?? '?'} · ${(e.value / 60).toStringAsFixed(1)} h', style: theme.textTheme.bodyMedium),
                const SizedBox(height: 6),
              ],
              for (final e in experiences.entries)
                PrismSurface(
                  padding: const EdgeInsets.all(10),
                  onTap: () => _editExperience(c, e.key),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(memberNameFor(ref, e.key) ?? '?', style: theme.textTheme.titleSmall),
                      Text(e.value, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: PrismButton(
                  label: tr(context, 'Add notes for the current fronter', 'Añadir notas de quien está al frente'),
                  icon: AppIcons.add,
                  density: PrismControlDensity.compact,
                  onPressed: () {
                    final me = currentFronterId(ref);
                    if (me == null) {
                      PrismToast.show(context, message: tr(context, 'Nobody is fronting right now.', 'Nadie está al frente ahora.'));
                      return;
                    }
                    _editExperience(c, me);
                  },
                ),
              ),
            ]),
            section(tr(context, 'Connections', 'Conexiones'), PhosphorIcons.link(), [
              SchoolConnections(record: c, peopleLabel: tr(context, 'Teachers & classmates', 'Profesores y compañeros')),
            ]),
            section(tr(context, 'Appearance', 'Apariencia'), PhosphorIcons.palette(), [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  PrismButton(
                    label: banner == null ? tr(context, 'Add banner', 'Añadir banner') : tr(context, 'Change banner', 'Cambiar banner'),
                    icon: PhosphorIcons.image(),
                    density: PrismControlDensity.compact,
                    onPressed: () async {
                      final id = await PrismMedia.pickImage(ref, spec: PrismCropSpec.banner);
                      if (id != null) await _save(c, {'banner': id});
                    },
                  ),
                  if (banner != null) ...[
                    PrismButton(
                      label: tr(context, 'Re-crop', 'Recortar'),
                      density: PrismControlDensity.compact,
                      onPressed: () async {
                        final id = await PrismMedia.recropImage(ref, banner, spec: PrismCropSpec.banner);
                        if (id != null) await _save(c, {'banner': id});
                      },
                    ),
                    PrismButton(label: tr(context, 'Remove banner', 'Quitar banner'), density: PrismControlDensity.compact, onPressed: () => _save(c, {'banner': null})),
                  ],
                  PrismButton(
                    label: tr(context, 'Emoji: ${c.str('icon') ?? '—'}', 'Emoji: ${c.str('icon') ?? '—'}'),
                    density: PrismControlDensity.compact,
                    onPressed: () async {
                      final v = await askText(context, title: tr(context, 'Emoji', 'Emoji'), initial: c.str('icon') ?? '');
                      if (v != null) await _save(c, {'icon': v.isEmpty ? null : v.characters.take(2).toString()});
                    },
                  ),
                ],
              ),
            ]),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (c.flag('finished'))
                  PrismButton(label: tr(context, 'Mark as current', 'Marcar como actual'), onPressed: () => _save(c, {'finished': null})),
                PrismButton(
                  label: tr(context, 'Delete class', 'Eliminar clase'),
                  icon: AppIcons.delete,
                  tone: PrismButtonTone.destructive,
                  onPressed: () async {
                    final ok = await confirmSchool(
                      context,
                      tr(context, 'Delete “${c.title}”?', '¿Eliminar “${c.title}”?'),
                      message: tr(context, 'Its assignments, attendance and notes are deleted too.', 'También se borran sus tareas, asistencia y notas.'),
                    );
                    if (!ok) return;
                    await ref.read(trackerNotifierProvider.notifier).delete(c.id, children: true);
                    if (context.mounted) context.pop();
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
