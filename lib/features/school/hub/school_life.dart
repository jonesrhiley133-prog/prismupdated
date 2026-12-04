import 'package:prism_plurality/features/school/hub/school_activities.dart';
import 'package:prism_plurality/features/school/hub/school_items.dart';
import 'package:prism_plurality/features/school/hub/school_model.dart';
import 'package:prism_plurality/features/school/hub/school_widgets.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Common classroom sensory and comfort needs.
const sensoryOptions = <(String, String, String)>[
  ('noise', 'Loud rooms', 'Aulas ruidosas'),
  ('lights', 'Bright lights', 'Luces fuertes'),
  ('crowds', 'Crowded halls', 'Pasillos llenos'),
  ('smells', 'Strong smells', 'Olores fuertes'),
  ('temperature', 'Temperature', 'Temperatura'),
  ('seating', 'Seating', 'Asiento'),
  ('fidget', 'Needs to fidget', 'Necesita moverse'),
  ('headphones', 'Headphones help', 'Los auriculares ayudan'),
  ('breaks', 'Movement breaks', 'Pausas para moverse'),
  ('transitions', 'Transitions', 'Transiciones'),
];

const reflectionMoods = <(int, String)>[(1, '😣'), (2, '😕'), (3, '😐'), (4, '🙂'), (5, '😄')];

Future<void> showReflectionEditor(BuildContext context, {TrackerRecord? editing}) => PrismSheet.showFullScreen(
  context: context,
  builder: (context, scroll) => _ReflectionEditor(editing: editing, scroll: scroll),
);

class _ReflectionEditor extends ConsumerStatefulWidget {
  const _ReflectionEditor({this.editing, this.scroll});
  final TrackerRecord? editing;
  final ScrollController? scroll;
  @override
  ConsumerState<_ReflectionEditor> createState() => _ReflectionEditorState();
}

class _ReflectionEditorState extends ConsumerState<_ReflectionEditor> {
  late final TrackerRecord? _e = widget.editing;
  late int? _mood = _e?.integer('mood');
  late int? _energy = _e?.integer('energy');
  late final Set<String> _sensory = {...?_e?.strings('sensory')};
  late final _went = TextEditingController(text: _e?.str('went') ?? '');
  late final _hard = TextEditingController(text: _e?.str('hard') ?? '');
  late final _body = TextEditingController(text: _e?.body ?? '');
  late DateTime _at = _e?.occurredAt ?? DateTime.now();
  late String? _member = _e?.memberId ?? (_e == null ? ref.read(schoolActionsProvider).fronter() : null);

  @override
  void dispose() {
    _went.dispose();
    _hard.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    String? t(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    final fields = <String, Object?>{
      'mood': _mood,
      'energy': _energy,
      'sensory': _sensory.isEmpty ? null : _sensory.toList(),
      'went': t(_went),
      'hard': t(_hard),
    };
    final n = ref.read(trackerNotifierProvider.notifier);
    final e = _e;
    final title = tr(context, 'School day', 'Día de clase');
    if (e == null) {
      await n.create(
        kind: TrackerKind.schoolReflection,
        title: title,
        body: _body.text,
        occurredAt: _at,
        memberId: _member,
        fields: {
          for (final x in fields.entries)
            if (x.value != null) x.key: x.value,
          ...ref.read(schoolActionsProvider).profileField(),
        },
      );
    } else {
      await n.save(e.copyWith(body: _body.text, occurredAt: _at, memberId: _member).withFields(fields));
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final e = _e;
    return TrackerEditorScaffold(
      title: tr(context, 'School reflection', 'Reflexión escolar'),
      canSave: true,
      onSave: _save,
      scrollController: widget.scroll,
      children: [
        PrismButton(
          label: fmtDay(context, _at),
          icon: AppIcons.calendarToday,
          density: PrismControlDensity.compact,
          onPressed: () async {
            final d = await pickDay(context, initial: _at);
            if (d != null) setState(() => _at = d.add(Duration(hours: _at.hour, minutes: _at.minute)));
          },
        ),
        TrackerLabel(tr(context, 'How was the day?', '¿Qué tal el día?')),
        Wrap(
          spacing: 6,
          children: [
            for (final (v, e) in reflectionMoods)
              PrismChip(label: e, selected: _mood == v, onTap: () => setState(() => _mood = _mood == v ? null : v)),
          ],
        ),
        TrackerLabel(tr(context, 'Energy after school', 'Energía después de clase')),
        Wrap(
          spacing: 6,
          children: [
            for (final (v, en, es) in const [(1, 'Drained', 'Agotado'), (2, 'Low', 'Baja'), (3, 'Okay', 'Normal'), (4, 'Good', 'Buena'), (5, 'Great', 'Genial')])
              PrismChip(label: tr(context, en, es), selected: _energy == v, onTap: () => setState(() => _energy = _energy == v ? null : v)),
          ],
        ),
        TrackerLabel(tr(context, 'Sensory notes', 'Notas sensoriales')),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final (k, en, es) in sensoryOptions)
              PrismChip(label: tr(context, en, es), selected: _sensory.contains(k), onTap: () => setState(() => _sensory.contains(k) ? _sensory.remove(k) : _sensory.add(k))),
          ],
        ),
        const SizedBox(height: 12),
        PrismTextField(controller: _went, labelText: tr(context, 'What went well', 'Qué fue bien'), maxLines: 2),
        const SizedBox(height: 12),
        PrismTextField(controller: _hard, labelText: tr(context, 'What was hard', 'Qué costó'), maxLines: 2),
        const SizedBox(height: 12),
        PrismTextField(controller: _body, labelText: tr(context, 'Journal', 'Diario'), maxLines: 8, minLines: 4),
        TrackerMemberPicker(label: tr(context, 'Who is writing?', '¿Quién escribe?'), value: _member, onChanged: (v) => setState(() => _member = v)),
        if (e != null)
          Padding(
            padding: const EdgeInsets.only(top: 24),
            child: PrismButton(
              label: tr(context, 'Delete', 'Eliminar'),
              icon: AppIcons.delete,
              tone: PrismButtonTone.destructive,
              onPressed: () async {
                final ok = await confirmSchool(context, tr(context, 'Delete this reflection?', '¿Eliminar esta reflexión?'));
                if (!ok) return;
                await ref.read(trackerNotifierProvider.notifier).delete(e.id);
                if (context.mounted) Navigator.of(context).pop();
              },
            ),
          ),
      ],
    );
  }
}

/// School life & wellbeing: reflections, comfort, routines, supplies.
class LifeTab extends ConsumerWidget {
  const LifeTab({super.key, this.header});
  final Widget? header;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final d = ref.watch(schoolDataProvider);
    final s = ref.watch(schoolSettingsProvider);
    final actions = ref.read(schoolActionsProvider);
    final reflections = [...d.reflections]..sort((a, b) => (b.occurredAt ?? b.createdAt).compareTo(a.occurredAt ?? a.createdAt));
    final events = [for (final l in d.logs) if (l.parentId == null) l]
      ..sort((a, b) => (b.occurredAt ?? b.createdAt).compareTo(a.occurredAt ?? a.createdAt));
    final now = DateTime.now();
    final upcomingEvents = events.where((e) => !(e.occurredAt ?? e.createdAt).isBefore(dayOnly(now))).toList().reversed.toList();

    Future<void> editSetting(String key, String title, String? initial, {int maxLines = 1}) async {
      final v = await askText(context, title: title, initial: initial ?? '', maxLines: maxLines);
      if (v != null) await actions.saveSettings({key: v.isEmpty ? null : v});
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 12, 16, NavBarInset.of(context) + 24),
      children: [
        ?header,
        SchoolPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SchoolHeader(tr(context, 'Reflections & school journal', 'Reflexiones y diario escolar'), icon: PhosphorIcons.notebook(), action: tr(context, 'Write', 'Escribir'), onAction: () => showReflectionEditor(context)),
              if (reflections.isEmpty) Text(tr(context, 'A quick check-in after school helps spot what drains or helps.', 'Un repaso rápido después de clase ayuda a ver qué agota y qué ayuda.'), style: theme.textTheme.bodySmall),
              for (final r in reflections.take(6))
                PrismListRow(
                  dense: true,
                  padding: EdgeInsets.zero,
                  leading: Text(reflectionMoods.where((m) => m.$1 == r.integer('mood')).firstOrNull?.$2 ?? '📝', style: const TextStyle(fontSize: 22)),
                  title: Text(fmtDay(context, r.occurredAt ?? r.createdAt)),
                  subtitle: Text(
                    [?r.str('went'), ?r.str('hard'), if ((r.body ?? '').isNotEmpty) r.body!].join(' · '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: r.memberId == null ? null : Text(memberNameFor(ref, r.memberId) ?? '', style: theme.textTheme.labelSmall),
                  onTap: () => showReflectionEditor(context, editing: r),
                ),
            ],
          ),
        ),
        SchoolPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SchoolHeader(tr(context, 'Events & announcements', 'Eventos y anuncios'), icon: PhosphorIcons.megaphone(), action: tr(context, 'Add', 'Añadir'), onAction: () => showLogEditor(context)),
              if (events.isEmpty) Text(tr(context, 'Assemblies, early dismissals, picture day, schedule changes…', 'Asambleas, salidas tempranas, día de fotos, cambios de horario…'), style: theme.textTheme.bodySmall),
              for (final e in [...upcomingEvents.take(5), ...events.where((e) => (e.occurredAt ?? e.createdAt).isBefore(dayOnly(now))).take(3)]) LogTile(log: e),
            ],
          ),
        ),
        SchoolPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SchoolHeader(tr(context, 'Classroom comfort', 'Comodidad en clase'), icon: PhosphorIcons.armchair()),
              Text(tr(context, 'What affects you at school', 'Lo que te afecta en clase'), style: theme.textTheme.labelMedium),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final (k, en, es) in sensoryOptions)
                    PrismChip(
                      label: tr(context, en, es),
                      selected: s.sensory.contains(k),
                      onTap: () {
                        final next = {...s.sensory};
                        next.contains(k) ? next.remove(k) : next.add(k);
                        actions.saveSettings({'sensory': next.isEmpty ? null : next.toList()});
                      },
                    ),
                ],
              ),
              const SizedBox(height: 8),
              PrismListRow(
                dense: true,
                padding: EdgeInsets.zero,
                title: Text(tr(context, 'What helps', 'Lo que ayuda')),
                subtitle: Text(s.comfortNotes ?? tr(context, 'e.g. sit near the door, sunglasses in the cafeteria', 'p. ej. sentarse cerca de la puerta')),
                onTap: () => editSetting('comfortNotes', tr(context, 'What helps', 'Lo que ayuda'), s.comfortNotes, maxLines: 5),
              ),
            ],
          ),
        ),
        SchoolPanel(
          child: SchoolItemList(
            type: 'accommodation',
            title: tr(context, 'Accommodations', 'Adaptaciones'),
            emptyText: tr(context, 'Extra time, breaks, notes provided, quiet testing room…', 'Tiempo extra, pausas, apuntes, sala silenciosa…'),
          ),
        ),
        SchoolPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SchoolHeader(tr(context, 'Support & daily schedule', 'Apoyo y horario'), icon: PhosphorIcons.lifebuoy()),
              PrismListRow(
                dense: true,
                padding: EdgeInsets.zero,
                title: Text(tr(context, 'Counselor', 'Orientador/a')),
                subtitle: Text(s.counselor ?? tr(context, 'Tap to add', 'Toca para añadir')),
                onTap: () => editSetting('counselor', tr(context, 'Counselor', 'Orientador/a'), s.counselor),
              ),
              PrismListRow(
                dense: true,
                padding: EdgeInsets.zero,
                title: Text(tr(context, 'Counselor contact / office', 'Contacto / despacho')),
                subtitle: Text(s.counselorContact ?? tr(context, 'Tap to add', 'Toca para añadir')),
                onTap: () => editSetting('counselorContact', tr(context, 'Counselor contact / office', 'Contacto / despacho'), s.counselorContact),
              ),
              PrismListRow(
                dense: true,
                padding: EdgeInsets.zero,
                title: Text(tr(context, 'Lunch', 'Almuerzo')),
                subtitle: Text(
                  s.lunchStart == null ? tr(context, 'Tap to set', 'Toca para fijar') : '${minuteLabel(context, s.lunchStart!)}–${minuteLabel(context, s.lunchEnd ?? s.lunchStart! + 30)}',
                ),
                trailing: s.lunchStart == null
                    ? null
                    : IconButton(
                        tooltip: tr(context, 'Clear', 'Borrar'),
                        icon: Icon(AppIcons.close, size: 18),
                        onPressed: () => actions.saveSettings({'lunchStart': null, 'lunchEnd': null}),
                      ),
                onTap: () async {
                  final a = await pickMinute(context, s.lunchStart ?? 12 * 60);
                  if (a == null || !context.mounted) return;
                  final b = await pickMinute(context, s.lunchEnd ?? a + 30);
                  if (b == null) return;
                  await actions.saveSettings({'lunchStart': a, 'lunchEnd': b > a ? b : a + 30});
                },
              ),
            ],
          ),
        ),
        SchoolPanel(
          child: SchoolItemList(type: 'routineAm', title: tr(context, 'Morning routine', 'Rutina de mañana'), style: ActListStyle.checklist, routine: true),
        ),
        SchoolPanel(
          child: SchoolItemList(type: 'routinePm', title: tr(context, 'After-school routine', 'Rutina después de clase'), style: ActListStyle.checklist, routine: true),
        ),
        SchoolPanel(
          child: SchoolItemList(type: 'supply', title: tr(context, 'Supplies', 'Material'), style: ActListStyle.checklist),
        ),
        SchoolPanel(
          child: SchoolItemList(type: 'duty', title: tr(context, 'Personal responsibilities', 'Responsabilidades'), style: ActListStyle.checklist, withDate: true),
        ),
        SchoolPanel(
          child: SchoolItemList(
            type: 'holiday',
            title: tr(context, 'Holidays & days off', 'Vacaciones y días libres'),
            withDate: true,
            withRange: true,
            emptyText: tr(context, 'Days off are skipped in your schedule and A/B rotation.', 'Los días libres se saltan en el horario y la rotación A/B.'),
          ),
        ),
      ],
    );
  }
}
