import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import 'package:prism_plurality/core/features/feature_state.dart';
import 'package:prism_plurality/core/router/app_routes.dart';
import 'package:prism_plurality/features/school/hub/school_assignments.dart';
import 'package:prism_plurality/features/school/hub/school_model.dart';
import 'package:prism_plurality/features/school/hub/school_study.dart';
import 'package:prism_plurality/features/school/hub/school_widgets.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/utils/prism_image_picker.dart';
import 'package:prism_plurality/shared/widgets/prism_expandable_section.dart';

// ───────────────────────────── Profile editor ─────────────────────────────

Future<void> showSchoolProfileEditor(BuildContext context, {SchoolProfile? editing}) => PrismSheet.showFullScreen(
  context: context,
  builder: (context, scroll) => _ProfileEditor(editing: editing, scroll: scroll),
);

class _ProfileEditor extends ConsumerStatefulWidget {
  const _ProfileEditor({this.editing, this.scroll});
  final SchoolProfile? editing;
  final ScrollController? scroll;
  @override
  ConsumerState<_ProfileEditor> createState() => _ProfileEditorState();
}

class _ProfileEditorState extends ConsumerState<_ProfileEditor> {
  late final SchoolProfile? _p = widget.editing;
  late final _name = TextEditingController(text: _p?.name ?? '');
  late final _mascot = TextEditingController(text: _p?.mascot ?? '');
  late final _year = TextEditingController(text: _p?.year ?? _defaultYear());
  late final _grade = TextEditingController(text: _p?.grade ?? '');
  late final _semester = TextEditingController(text: _p?.semester ?? '');
  late String? _banner = _p?.banner;
  late String? _mascotImage = _p?.mascotImage;
  late int _color = _p?.color ?? trackerPalette.first;
  late ScheduleType _type = _p?.scheduleType ?? ScheduleType.traditional;
  late DateTime? _anchor = _p?.abAnchor;
  late final Set<int> _days = {...?_p?.schoolDays, if (_p == null) ...[1, 2, 3, 4, 5]};
  late DateTime? _start = _p?.termStart;
  late DateTime? _end = _p?.termEnd;

  static String _defaultYear() {
    final n = DateTime.now();
    final y = n.month >= 7 ? n.year : n.year - 1;
    return '$y–${y + 1}';
  }

  @override
  void dispose() {
    for (final c in [_name, _mascot, _year, _grade, _semester]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    String? t(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    final fields = <String, Object?>{
      'banner': _banner,
      'mascot': t(_mascot),
      'mascotImage': _mascotImage,
      'year': t(_year),
      'grade': t(_grade),
      'semester': t(_semester),
      'color': _color,
      'scheduleType': _type == ScheduleType.traditional ? null : _type.name,
      'abAnchor': _type == ScheduleType.ab ? (_anchor ?? dayOnly(DateTime.now())).toIso8601String() : null,
      'days': _days.length == 5 && !_days.contains(6) && !_days.contains(7) ? null : (_days.toList()..sort()),
      'termStart': _start?.toIso8601String(),
      'termEnd': _end?.toIso8601String(),
    };
    final p = _p;
    if (p == null) {
      await ref.read(schoolActionsProvider).createProfile(_name.text.trim(), {
        for (final e in fields.entries)
          if (e.value != null) e.key: e.value,
      });
    } else {
      await ref.read(trackerNotifierProvider.notifier).save(p.record.copyWith(title: _name.text.trim()).withFields(fields));
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = _p;
    return ListenableBuilder(
      listenable: _name,
      builder: (context, _) => TrackerEditorScaffold(
        title: p == null ? tr(context, 'New school profile', 'Nuevo perfil escolar') : tr(context, 'School profile', 'Perfil escolar'),
        canSave: _name.text.trim().isNotEmpty && _days.isNotEmpty,
        onSave: _save,
        scrollController: widget.scroll,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(PrismTokens.radiusMedium),
            child: InkWell(
              onTap: () async {
                final id = await PrismMedia.pickImage(ref, spec: PrismCropSpec.banner);
                if (id != null) setState(() => _banner = id);
              },
              child: SizedBox(
                height: 120,
                child: _banner != null
                    ? PrismMediaView(id: _banner!)
                    : ColoredBox(
                        color: Color(_color).withValues(alpha: 0.2),
                        child: Center(child: Text(tr(context, 'Tap to add a banner', 'Toca para añadir un banner'))),
                      ),
              ),
            ),
          ),
          if (_banner != null)
            Wrap(
              spacing: 8,
              children: [
                PrismButton(
                  label: tr(context, 'Re-crop', 'Recortar'),
                  density: PrismControlDensity.compact,
                  onPressed: () async {
                    final id = await PrismMedia.recropImage(ref, _banner!, spec: PrismCropSpec.banner);
                    if (id != null) setState(() => _banner = id);
                  },
                ),
                PrismButton(label: tr(context, 'Remove banner', 'Quitar banner'), density: PrismControlDensity.compact, onPressed: () => setState(() => _banner = null)),
              ],
            ),
          const SizedBox(height: 12),
          PrismTextField(controller: _name, labelText: tr(context, 'School name', 'Nombre del centro'), autofocus: p == null),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: PrismTextField(controller: _year, labelText: tr(context, 'Academic year', 'Curso académico'))),
              const SizedBox(width: 8),
              Expanded(child: PrismTextField(controller: _grade, labelText: tr(context, 'Grade level', 'Curso / nivel'))),
            ],
          ),
          const SizedBox(height: 12),
          PrismTextField(controller: _semester, labelText: tr(context, 'Semester / term', 'Semestre / trimestre')),
          TrackerLabel(tr(context, 'Mascot', 'Mascota')),
          Row(
            children: [
              SchoolGlyph(image: _mascotImage, emoji: _mascot.text.characters.firstOrNull, icon: PhosphorIcons.pawPrint(), color: Color(_color), size: 52),
              const SizedBox(width: 10),
              Expanded(child: PrismTextField(controller: _mascot, labelText: tr(context, 'Mascot (emoji or name)', 'Mascota (emoji o nombre)'))),
              IconButton(
                tooltip: tr(context, 'Mascot picture', 'Imagen de la mascota'),
                icon: Icon(PhosphorIcons.image()),
                onPressed: () async {
                  final id = await PrismMedia.pickImage(ref, spec: PrismCropSpec.square);
                  if (id != null) setState(() => _mascotImage = id);
                },
              ),
              if (_mascotImage != null)
                IconButton(tooltip: tr(context, 'Remove picture', 'Quitar imagen'), icon: Icon(AppIcons.close), onPressed: () => setState(() => _mascotImage = null)),
            ],
          ),
          TrackerLabel(tr(context, 'School colour', 'Color del centro')),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in trackerPalette)
                InkResponse(
                  onTap: () => setState(() => _color = c),
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: Color(c),
                      shape: BoxShape.circle,
                      border: Border.all(width: _color == c ? 3 : 0, color: theme.colorScheme.onSurface),
                    ),
                  ),
                ),
            ],
          ),
          TrackerLabel(tr(context, 'School days', 'Días lectivos')),
          Wrap(
            spacing: 4,
            children: [
              for (var d = 1; d <= 7; d++)
                PrismChip(
                  label: MaterialLocalizations.of(context).narrowWeekdays[d % 7],
                  selected: _days.contains(d),
                  onTap: () => setState(() => _days.contains(d) ? _days.remove(d) : _days.add(d)),
                ),
            ],
          ),
          TrackerLabel(tr(context, 'Schedule type', 'Tipo de horario')),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final (t, en, es) in const [
                (ScheduleType.traditional, 'Traditional', 'Tradicional'),
                (ScheduleType.block, 'Block', 'Por bloques'),
                (ScheduleType.ab, 'Alternating A/B days', 'Días A/B alternos'),
              ])
                PrismChip(label: tr(context, en, es), selected: _type == t, onTap: () => setState(() => _type = t)),
            ],
          ),
          if (_type == ScheduleType.ab) ...[
            const SizedBox(height: 8),
            Text(tr(context, 'Pick any school day that was an A day; days off are skipped when counting.', 'Elige un día lectivo que fue día A; los días libres no cuentan.'), style: theme.textTheme.bodySmall),
            const SizedBox(height: 4),
            PrismButton(
              label: tr(context, 'A day: ${fmtDay(context, _anchor ?? DateTime.now())}', 'Día A: ${fmtDay(context, _anchor ?? DateTime.now())}'),
              density: PrismControlDensity.compact,
              onPressed: () async {
                final d = await pickDay(context, initial: _anchor);
                if (d != null) setState(() => _anchor = d);
              },
            ),
          ],
          TrackerLabel(tr(context, 'Term dates', 'Fechas del periodo')),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              PrismButton(
                label: _start == null ? tr(context, 'Start date', 'Inicio') : tr(context, 'Starts ${fmtDay(context, _start!)}', 'Empieza ${fmtDay(context, _start!)}'),
                density: PrismControlDensity.compact,
                onPressed: () async {
                  final d = await pickDay(context, initial: _start);
                  if (d != null) setState(() => _start = d);
                },
              ),
              PrismButton(
                label: _end == null ? tr(context, 'End date', 'Fin') : tr(context, 'Ends ${fmtDay(context, _end!)}', 'Termina ${fmtDay(context, _end!)}'),
                density: PrismControlDensity.compact,
                onPressed: () async {
                  final d = await pickDay(context, initial: _end ?? _start);
                  if (d != null) setState(() => _end = d);
                },
              ),
            ],
          ),
          if (p != null) ...[
            const SizedBox(height: 24),
            PrismButton(
              label: p.archived ? tr(context, 'Unarchive this year', 'Desarchivar este curso') : tr(context, 'Archive this year', 'Archivar este curso'),
              icon: PhosphorIcons.archive(),
              onPressed: () async {
                await ref.read(trackerNotifierProvider.notifier).save(p.record.withFields({'archived': p.archived ? null : true}));
                if (context.mounted) Navigator.of(context).pop();
              },
            ),
          ],
        ],
      ),
    );
  }
}

// ───────────────────────────── Customize sheet ─────────────────────────────

const _homeItemOptions = <(String, String, String)>[
  ('agenda', 'Today’s agenda', 'Agenda de hoy'),
  ('deadlines', 'Upcoming deadlines', 'Próximas entregas'),
  ('study', 'Running study timer', 'Temporizador de estudio'),
  ('activities', 'Next activity', 'Próxima actividad'),
  ('reminders', 'School reminders', 'Avisos escolares'),
];

Future<void> showSchoolCustomize(BuildContext context) => PrismSheet.showFullScreen(
  context: context,
  builder: (context, scroll) => _CustomizeSheet(scroll: scroll),
);

class _CustomizeSheet extends ConsumerWidget {
  const _CustomizeSheet({this.scroll});
  final ScrollController? scroll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final s = ref.watch(schoolSettingsProvider);
    final a = ref.read(schoolActionsProvider);
    final profiles = ref.watch(schoolProfilesProvider);
    final active = ref.watch(activeSchoolProfileProvider);
    final me = currentFronterId(ref);
    final myPrefs = s.prefsFor(me) ?? (me == null ? null : s.headmates[me]);

    Widget section(String title, IconData icon, List<Widget> children, {bool open = false}) => PrismExpandableSection(
      title: Text(title),
      leading: Icon(icon),
      initiallyExpanded: open,
      margin: const EdgeInsets.only(bottom: 10),
      children: children,
    );

    Widget minuteChips(int? value, List<int?> options, String Function(int?) label, ValueChanged<int?> onTap) => Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [for (final o in options) PrismChip(label: label(o), selected: value == o, onTap: () => onTap(o))],
    );

    return SafeArea(
      child: Column(
        children: [
          PrismSheetTopBar(title: tr(context, 'Customize School Life', 'Personalizar vida escolar')),
          Expanded(
            child: ListView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                section(tr(context, 'Modules', 'Módulos'), PhosphorIcons.squaresFour(), [
                  Text(tr(context, 'Turned-off modules are hidden. Their data is kept and comes back when you turn them on.', 'Los módulos apagados se ocultan. Sus datos se conservan.'), style: theme.textTheme.bodySmall),
                  for (final m in schoolModules)
                    PrismSwitchRow(
                      padding: EdgeInsets.zero,
                      title: '${m.emoji} ${m.label(context)}',
                      subtitle: m.desc(context),
                      value: s.moduleOn(m.id),
                      onChanged: (v) => a.toggleModule(m.id, v),
                    ),
                ], open: true),
                section(tr(context, 'School profiles & years', 'Perfiles y cursos'), PhosphorIcons.buildings(), [
                  for (final p in profiles)
                    PrismListRow(
                      dense: true,
                      padding: EdgeInsets.zero,
                      leading: SchoolGlyph(image: p.mascotImage, emoji: p.mascot?.characters.firstOrNull, icon: AppIcons.navSchool, color: Color(p.color), size: 36),
                      title: Text(p.name),
                      subtitle: Text([?p.year, ?p.grade, if (p.archived) tr(context, 'archived', 'archivado')].join(' · ')),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (active?.id == p.id) SchoolPill(tr(context, 'Showing', 'Activo')) else PrismButton(label: tr(context, 'Show', 'Ver'), density: PrismControlDensity.compact, onPressed: () => a.setActiveProfile(p.id)),
                          IconButton(tooltip: tr(context, 'Edit', 'Editar'), icon: Icon(AppIcons.edit, size: 18), onPressed: () => showSchoolProfileEditor(context, editing: p)),
                        ],
                      ),
                    ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: PrismButton(label: tr(context, 'New profile or year', 'Nuevo perfil o curso'), icon: AppIcons.add, density: PrismControlDensity.compact, onPressed: () => showSchoolProfileEditor(context)),
                  ),
                  if (profiles.length > 1)
                    Text(tr(context, 'Each profile keeps its own classes, activities and assignments. Archive past years to keep them out of the way.', 'Cada perfil tiene sus clases, actividades y tareas. Archiva cursos anteriores.'), style: theme.textTheme.bodySmall),
                ]),
                section(tr(context, 'Overview layout', 'Diseño del resumen'), PhosphorIcons.layout(), [
                  PrismSegmentedControl<SchoolDensity>(
                    segments: [
                      PrismSegment(value: SchoolDensity.compact, label: tr(context, 'Compact', 'Compacto')),
                      PrismSegment(value: SchoolDensity.comfortable, label: tr(context, 'Comfortable', 'Cómodo')),
                      PrismSegment(value: SchoolDensity.detailed, label: tr(context, 'Detailed', 'Detallado')),
                    ],
                    selected: s.density,
                    onChanged: (v) => a.saveSettings({'density': v.name}),
                  ),
                  Text(tr(context, 'Drag to reorder. Eye hides a section, arrow starts it collapsed.', 'Arrastra para ordenar. El ojo oculta, la flecha la deja plegada.'), style: theme.textTheme.bodySmall),
                  ReorderableListView(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    buildDefaultDragHandles: false,
                    onReorderItem: (from, to) {
                      final order = [...s.sections];
                      final x = order.removeAt(from);
                      order.insert(to, x);
                      a.saveSettings({'order': order});
                    },
                    children: [
                      for (final (i, id) in s.sections.indexed)
                        Row(
                          key: ValueKey(id),
                          children: [
                            ReorderableDragStartListener(index: i, child: Padding(padding: const EdgeInsets.all(8), child: Icon(PhosphorIcons.dotsSixVertical(), size: 18))),
                            Expanded(
                              child: Text(
                                schoolSectionLabel(context, id),
                                style: theme.textTheme.bodyMedium?.copyWith(color: s.hidden.contains(id) ? theme.disabledColor : null),
                              ),
                            ),
                            IconButton(
                              tooltip: s.collapsed.contains(id) ? tr(context, 'Start expanded', 'Empezar abierta') : tr(context, 'Start collapsed', 'Empezar plegada'),
                              icon: Icon(s.collapsed.contains(id) ? PhosphorIcons.caretRight() : PhosphorIcons.caretDown(), size: 18),
                              onPressed: () {
                                final c = {...s.collapsed};
                                c.contains(id) ? c.remove(id) : c.add(id);
                                a.saveSettings({'collapsed': c.toList()});
                              },
                            ),
                            IconButton(
                              tooltip: s.hidden.contains(id) ? tr(context, 'Show', 'Mostrar') : tr(context, 'Hide', 'Ocultar'),
                              icon: Icon(s.hidden.contains(id) ? PhosphorIcons.eyeSlash() : PhosphorIcons.eye(), size: 18),
                              onPressed: () {
                                final h = {...s.hidden};
                                h.contains(id) ? h.remove(id) : h.add(id);
                                a.saveSettings({'hidden': h.toList()});
                              },
                            ),
                          ],
                        ),
                    ],
                  ),
                  PrismButton(label: tr(context, 'Reset layout', 'Restablecer diseño'), density: PrismControlDensity.compact, onPressed: () => a.saveSettings({'order': null, 'hidden': null, 'collapsed': null})),
                ]),
                section(tr(context, 'Headmates', 'Headmates'), PhosphorIcons.usersFour(), [
                  PrismSwitchRow(
                    padding: EdgeInsets.zero,
                    title: tr(context, 'Link new entries to who is fronting', 'Asociar entradas a quien está al frente'),
                    subtitle: tr(context, 'Attendance, sessions and notes remember who was there.', 'La asistencia, sesiones y notas recuerdan quién estaba.'),
                    value: s.associateFronting,
                    onChanged: (v) => a.saveSettings({'associateFronting': v ? null : false}),
                  ),
                  PrismSwitchRow(
                    padding: EdgeInsets.zero,
                    title: tr(context, 'Use the fronter’s own layout', 'Usar el diseño de quien está al frente'),
                    subtitle: tr(context, 'Each headmate can have their own density and hidden sections.', 'Cada headmate puede tener su propia densidad y secciones ocultas.'),
                    value: s.followFronter,
                    onChanged: (v) => a.saveSettings({'followFronter': v ? true : null}),
                  ),
                  if (s.followFronter && me != null) ...[
                    Text(tr(context, 'Layout for ${memberNameFor(ref, me) ?? ''}', 'Diseño de ${memberNameFor(ref, me) ?? ''}'), style: theme.textTheme.labelLarge),
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final (v, en, es) in [(null, 'Shared', 'Compartido'), (SchoolDensity.compact, 'Compact', 'Compacto'), (SchoolDensity.comfortable, 'Comfortable', 'Cómodo'), (SchoolDensity.detailed, 'Detailed', 'Detallado')])
                          PrismChip(
                            label: tr(context, en, es),
                            selected: myPrefs?.density == v,
                            onTap: () {
                              final p = myPrefs ?? const HeadmateSchoolPrefs();
                              a.setHeadmatePrefs(me, HeadmateSchoolPrefs(density: v, hiddenSections: p.hiddenSections, focusMinutes: p.focusMinutes, breakMinutes: p.breakMinutes, studyNotes: p.studyNotes));
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final id in schoolSectionIds)
                          PrismChip(
                            label: schoolSectionLabel(context, id),
                            selected: !(myPrefs?.hiddenSections.contains(id) ?? false),
                            onTap: () {
                              final p = myPrefs ?? const HeadmateSchoolPrefs();
                              final h = {...p.hiddenSections};
                              h.contains(id) ? h.remove(id) : h.add(id);
                              a.setHeadmatePrefs(me, HeadmateSchoolPrefs(density: p.density, hiddenSections: h.toList(), focusMinutes: p.focusMinutes, breakMinutes: p.breakMinutes, studyNotes: p.studyNotes));
                            },
                          ),
                      ],
                    ),
                  ],
                ]),
                section(tr(context, 'Words & labels', 'Palabras y etiquetas'), PhosphorIcons.textAa(), [
                  for (final (k, en, es) in schoolTermKeys)
                    PrismListRow(
                      dense: true,
                      padding: EdgeInsets.zero,
                      title: Text(tr(context, en, es)),
                      subtitle: Text(s.terms[k] ?? tr(context, 'Default', 'Por defecto')),
                      onTap: () async {
                        final v = await askText(context, title: tr(context, 'Call “$en”…', 'Llamar a “$es”…'), initial: s.terms[k] ?? '');
                        if (v == null) return;
                        final next = {...s.terms};
                        v.isEmpty ? next.remove(k) : next[k] = v;
                        await a.saveSettings({'terms': next.isEmpty ? null : next});
                      },
                    ),
                ]),
                section(tr(context, 'Assignment statuses & types', 'Estados y tipos de tareas'), PhosphorIcons.tag(), [
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final st in builtinStatuses) SchoolPill(st.label(context), color: Color(st.color)),
                      for (final st in s.customStatuses)
                        InputChipLike(
                          label: st.label(context),
                          color: Color(st.color),
                          onRemove: () => a.saveSettings({'statuses': [for (final x in s.customStatuses) if (x.id != st.id) x.toJson()]}),
                        ),
                    ],
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: PrismButton(
                      label: tr(context, 'Add status', 'Añadir estado'),
                      icon: AppIcons.add,
                      density: PrismControlDensity.compact,
                      onPressed: () async {
                        final name = await askText(context, title: tr(context, 'Status name', 'Nombre del estado'));
                        if (name == null || name.isEmpty || !context.mounted) return;
                        final done = await confirmSchool(context, tr(context, 'Does “$name” count as finished?', '¿“$name” cuenta como terminada?'), confirm: tr(context, 'Yes, finished', 'Sí, terminada'));
                        final st = StatusDef('c${DateTime.now().millisecondsSinceEpoch}', name, name, trackerPalette[s.customStatuses.length % trackerPalette.length], done: done);
                        await a.saveSettings({'statuses': [...s.customStatuses.map((x) => x.toJson()), st.toJson()]});
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final t in s.customTypes)
                        InputChipLike(label: t, onRemove: () => a.saveSettings({'types': [for (final x in s.customTypes) if (x != t) x]})),
                    ],
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: PrismButton(
                      label: tr(context, 'Add assignment type', 'Añadir tipo de tarea'),
                      icon: AppIcons.add,
                      density: PrismControlDensity.compact,
                      onPressed: () async {
                        final name = await askText(context, title: tr(context, 'Type name', 'Nombre del tipo'));
                        if (name == null || name.isEmpty) return;
                        await a.saveSettings({'types': {...s.customTypes, name}.toList()});
                      },
                    ),
                  ),
                ]),
                section(tr(context, 'Reminders', 'Recordatorios'), PhosphorIcons.bell(), [
                  PrismSwitchRow(
                    padding: EdgeInsets.zero,
                    title: tr(context, 'Assignment reminders', 'Recordatorios de tareas'),
                    subtitle: tr(context, 'The evening before something is due, plus any reminders set on the assignment.', 'La tarde anterior a la entrega y los que pongas en cada tarea.'),
                    value: s.remindAssignments,
                    onChanged: (v) => a.saveSettings({'remindAssignments': v ? null : false}),
                  ),
                  if (s.remindAssignments) ...[
                    Text(tr(context, 'Evening reminder at', 'Recordatorio a las'), style: theme.textTheme.labelMedium),
                    minuteChips(s.remindHour, const [16, 17, 18, 19, 20, 21], (h) => minuteLabel(context, h! * 60), (h) => a.saveSettings({'remindHour': h})),
                  ],
                  const SizedBox(height: 8),
                  Text(tr(context, 'Before each class', 'Antes de cada clase'), style: theme.textTheme.labelMedium),
                  minuteChips(s.remindClassesMin, const [null, 5, 10, 15], (m) => m == null ? tr(context, 'Off', 'No') : '$m min', (m) => a.saveSettings({'remindClasses': m})),
                  const SizedBox(height: 8),
                  Text(tr(context, 'Before practices, rehearsals and meetings', 'Antes de entrenos, ensayos y reuniones'), style: theme.textTheme.labelMedium),
                  minuteChips(s.remindActivitiesMin, const [null, 15, 30, 60], (m) => m == null ? tr(context, 'Off', 'No') : '$m min', (m) => a.saveSettings({'remindActivities': m})),
                ]),
                section(tr(context, 'Study timer', 'Temporizador'), AppIcons.timer, [
                  Text(tr(context, 'Focus', 'Enfoque'), style: theme.textTheme.labelMedium),
                  minuteChips(s.pomodoroWork, const [15, 20, 25, 30, 45, 50], (m) => '$m min', (m) => a.saveSettings({'pomoWork': m})),
                  Text(tr(context, 'Short break', 'Descanso corto'), style: theme.textTheme.labelMedium),
                  minuteChips(s.pomodoroBreak, const [3, 5, 10], (m) => '$m min', (m) => a.saveSettings({'pomoBreak': m})),
                  Text(tr(context, 'Long break', 'Descanso largo'), style: theme.textTheme.labelMedium),
                  minuteChips(s.pomodoroLong, const [10, 15, 20, 30], (m) => '$m min', (m) => a.saveSettings({'pomoLong': m})),
                  Text(tr(context, 'Long break every', 'Descanso largo cada'), style: theme.textTheme.labelMedium),
                  minuteChips(s.pomodoroEvery, const [2, 3, 4, 5], (m) => tr(context, '$m rounds', '$m rondas'), (m) => a.saveSettings({'pomoEvery': m})),
                ]),
                section(tr(context, 'Prism homepage', 'Inicio de Prism'), PhosphorIcons.house(), [
                  Text(
                    tr(context, 'Add the “School today” card from Home › Customize, then choose what it shows:', 'Añade la tarjeta “Hoy en clase” desde Inicio › Personalizar y elige qué muestra:'),
                    style: theme.textTheme.bodySmall,
                  ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final (k, en, es) in _homeItemOptions)
                        PrismChip(
                          label: tr(context, en, es),
                          selected: s.homeItems.contains(k),
                          onTap: () {
                            final h = {...s.homeItems};
                            h.contains(k) ? h.remove(k) : h.add(k);
                            a.saveSettings({'homeItems': h.toList()});
                          },
                        ),
                    ],
                  ),
                ]),
                section(tr(context, 'Data', 'Datos'), PhosphorIcons.database(), [
                  Text(tr(context, 'Everything is stored on this device and works offline. Sync and backups include School Life like the rest of Prism.', 'Todo se guarda en este dispositivo y funciona sin conexión. La sincronización y las copias incluyen la vida escolar.'), style: theme.textTheme.bodySmall),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: PrismButton(
                      label: tr(context, 'Copy School Life as JSON', 'Copiar vida escolar como JSON'),
                      icon: PhosphorIcons.copy(),
                      density: PrismControlDensity.compact,
                      onPressed: () async {
                        final byKind = {for (final k in schoolKinds) k: ref.read(trackerKindProvider(k)).value ?? const <TrackerRecord>[]};
                        await Clipboard.setData(ClipboardData(text: exportSchoolJson(byKind)));
                        if (context.mounted) PrismToast.success(context, message: tr(context, 'Copied', 'Copiado'));
                      },
                    ),
                  ),
                ]),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A removable pill.
class InputChipLike extends StatelessWidget {
  const InputChipLike({super.key, required this.label, required this.onRemove, this.color});
  final String label;
  final VoidCallback onRemove;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.only(left: 10),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelMedium),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: tr(context, 'Remove', 'Quitar'),
            icon: Icon(AppIcons.close, size: 14),
            onPressed: onRemove,
          ),
        ],
      ),
    );
  }
}

// ───────────────────────────── Home card ─────────────────────────────

/// "School today" card for the Prism homepage.
class SchoolHomeCard extends ConsumerWidget {
  const SchoolHomeCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(featureEnabledProvider('school'))) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final d = ref.watch(schoolDataProvider);
    final s = ref.watch(schoolSettingsProvider);
    final now = DateTime.now();
    final agenda = agendaFor(d, s, now).where((e) => (e.end ?? e.start).isAfter(now)).take(3).toList();
    final due = openAssignments(d, s).where((a) => a.occurredAt != null && a.occurredAt!.isBefore(now.add(const Duration(days: 3)))).take(3).toList();
    final live = d.study.where((x) => x.flag('live') && x.endedAt == null).toList();
    final reminders = [
      for (final l in d.logs)
        if (l.parentId == null && (l.occurredAt ?? l.createdAt).isAfter(dayOnly(now)) && (l.occurredAt ?? l.createdAt).isBefore(now.add(const Duration(days: 7)))) l,
    ];
    final nextActivity = agendaFor(d, s, now).where((e) => e.kind == AgendaKind.activity && e.start.isAfter(now)).firstOrNull;
    final items = s.homeItems;
    final empty = (!items.contains('agenda') || agenda.isEmpty) &&
        (!items.contains('deadlines') || due.isEmpty) &&
        (!items.contains('study') || live.isEmpty) &&
        (!items.contains('activities') || nextActivity == null) &&
        (!items.contains('reminders') || reminders.isEmpty);
    return PrismSurface(
      onTap: () => context.push(AppRoutePaths.school),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(AppIcons.navSchool, size: 20, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(child: Text(tr(context, 'School today', 'Hoy en clase'), style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
              if (d.profile?.scheduleType == ScheduleType.ab && abLetter(d, now) != null) SchoolPill(tr(context, '${abLetter(d, now)} day', 'Día ${abLetter(d, now)}')),
            ],
          ),
          const SizedBox(height: 8),
          if (empty) Text(isSchoolDay(d, now) ? tr(context, 'Nothing else today.', 'Nada más por hoy.') : tr(context, 'No school today.', 'Hoy no hay clase.'), style: theme.textTheme.bodySmall),
          if (items.contains('study')) for (final x in live) LiveStudyCard(session: x),
          if (items.contains('agenda'))
            for (final e in agenda)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    SizedBox(width: 64, child: Text(fmtTime(context, e.start), style: theme.textTheme.labelMedium)),
                    Expanded(child: Text('${e.emoji ?? ''} ${e.title}'.trim(), maxLines: 1, overflow: TextOverflow.ellipsis)),
                  ],
                ),
              ),
          if (items.contains('activities') && nextActivity != null && !(items.contains('agenda') && agenda.contains(nextActivity)))
            Text(tr(context, 'Next: ${nextActivity.title} at ${fmtTime(context, nextActivity.start)}', 'Luego: ${nextActivity.title} a las ${fmtTime(context, nextActivity.start)}'), style: theme.textTheme.bodySmall),
          if (items.contains('deadlines') && due.isNotEmpty) ...[
            const SizedBox(height: 6),
            for (final a in due) AssignmentTile(a: a, compact: true),
          ],
          if (items.contains('reminders'))
            for (final r in reminders.take(2)) Text('📣 ${r.title} · ${fmtDay(context, r.occurredAt ?? r.createdAt)}', style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

// ───────────────────────────── Calendar ─────────────────────────────

/// School agenda rows for the Calendar day view.
class CalendarSchoolForDay extends ConsumerWidget {
  const CalendarSchoolForDay({super.key, required this.day});
  final DateTime day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(featureEnabledProvider('school'))) return const SizedBox.shrink();
    final d = ref.watch(schoolDataProvider);
    final s = ref.watch(schoolSettingsProvider);
    final entries = agendaFor(d, s, day).where((e) => e.kind != AgendaKind.lunch).toList();
    if (entries.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(tr(context, 'School', 'Escuela'), style: theme.textTheme.labelLarge),
          for (final e in entries)
            InkWell(
              onTap: e.record == null
                  ? null
                  : () => switch (e.kind) {
                      AgendaKind.classMeeting => context.push(AppRoutePaths.schoolClass(e.record!.id)),
                      AgendaKind.activity => context.push(AppRoutePaths.schoolActivity(e.record!.id)),
                      AgendaKind.assignment => showAssignmentEditor(context, editing: e.record),
                      _ => context.push(AppRoutePaths.school),
                    },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(color: e.color == null ? theme.colorScheme.primary : Color(e.color!), shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: Text('${e.emoji ?? ''} ${e.title}'.trim(), maxLines: 1, overflow: TextOverflow.ellipsis)),
                    Text(
                      e.kind == AgendaKind.assignment ? tr(context, 'due', 'entrega') : fmtTime(context, e.start),
                      style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
