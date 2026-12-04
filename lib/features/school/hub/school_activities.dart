import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';

import 'package:prism_plurality/core/router/app_routes.dart';
import 'package:prism_plurality/features/school/hub/school_assignments.dart';
import 'package:prism_plurality/features/school/hub/school_items.dart';
import 'package:prism_plurality/features/school/hub/school_links.dart';
import 'package:prism_plurality/features/school/hub/school_model.dart';
import 'package:prism_plurality/features/school/hub/school_widgets.dart';
import 'package:prism_plurality/features/school/utils/school.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/utils/prism_image_picker.dart';
import 'package:prism_plurality/shared/widgets/prism_expandable_section.dart';

void openActivity(BuildContext context, String id) => context.push(AppRoutePaths.schoolActivity(id));

String activityEmoji(TrackerRecord a) => a.str('icon') ?? templateFor(a.str('template')).emoji;

// ───────────────────────────── Weekly schedule editor ─────────────────────

/// Edits the weekly meetings stored on a class or activity.
Future<void> showScheduleEditor(BuildContext context, WidgetRef ref, TrackerRecord r) async {
  final drafts = [
    for (final m in classSchedule(r)) [m.weekday, m.startMinute, m.endMinute],
  ];
  var saved = false;
  await PrismSheet.show(
    context: context,
    title: tr(context, 'Weekly schedule', 'Horario semanal'),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    if (drafts.isEmpty) Text(tr(ctx, 'No regular times yet.', 'Aún no hay horario fijo.')),
                    for (final (i, m) in drafts.indexed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: PrismSurface(
                          padding: const EdgeInsets.all(10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 4,
                                runSpacing: 4,
                                children: [for (var d = 1; d <= 7; d++) PrismChip(label: MaterialLocalizations.of(ctx).narrowWeekdays[d % 7], selected: m[0] == d, onTap: () => set(() => m[0] = d))],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  PrismButton(
                                    label: minuteLabel(ctx, m[1]),
                                    density: PrismControlDensity.compact,
                                    onPressed: () async {
                                      final x = await pickMinute(ctx, m[1]);
                                      if (x != null) set(() => m[1] = x);
                                    },
                                  ),
                                  const Padding(padding: EdgeInsets.symmetric(horizontal: 6), child: Text('–')),
                                  PrismButton(
                                    label: minuteLabel(ctx, m[2]),
                                    density: PrismControlDensity.compact,
                                    onPressed: () async {
                                      final x = await pickMinute(ctx, m[2]);
                                      if (x != null) set(() => m[2] = x);
                                    },
                                  ),
                                  const Spacer(),
                                  IconButton(tooltip: tr(ctx, 'Remove', 'Quitar'), icon: Icon(AppIcons.close, size: 18), onPressed: () => set(() => drafts.removeAt(i))),
                                ],
                              ),
                              if (m[2] <= m[1]) Text(tr(ctx, 'The end must be after the start.', 'El final debe ser después del inicio.'), style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Row(
              children: [
                PrismButton(
                  label: tr(ctx, 'Add a time', 'Añadir horario'),
                  icon: AppIcons.add,
                  density: PrismControlDensity.compact,
                  onPressed: () => set(() => drafts.add([drafts.isEmpty ? 1 : (drafts.last[0] % 7) + 1, drafts.isEmpty ? 15 * 60 + 30 : drafts.last[1], drafts.isEmpty ? 17 * 60 : drafts.last[2]])),
                ),
                const Spacer(),
                PrismButton(
                  label: tr(ctx, 'Save', 'Guardar'),
                  tone: PrismButtonTone.filled,
                  enabled: !drafts.any((m) => m[2] <= m[1]),
                  onPressed: () {
                    saved = true;
                    Navigator.of(ctx).pop();
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  if (!saved) return;
  await ref
      .read(trackerNotifierProvider.notifier)
      .save(
        r.withFields({
          SchoolField.schedule: drafts.isEmpty ? null : [for (final m in drafts) ClassMeeting(weekday: m[0], startMinute: m[1], endMinute: m[2]).toJson()],
        }),
      );
}

// ───────────────────────────── Add activity ─────────────────────────────

/// Template picker: choose one or more activities to add.
Future<void> showAddActivity(BuildContext context, WidgetRef ref) async {
  final picked = <String>{};
  var go = false;
  await PrismSheet.showFullScreen(
    context: context,
    builder: (ctx, scroll) => StatefulBuilder(
      builder: (ctx, set) {
        final theme = Theme.of(ctx);
        return SafeArea(
          child: Column(
            children: [
              PrismSheetTopBar(title: tr(ctx, 'Add an activity', 'Añadir actividad')),
              Expanded(
                child: ListView(
                  controller: scroll,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  children: [
                    Text(tr(ctx, 'Choose an activity template to preview its tracking options.', 'Elige una plantilla para ver qué puedes registrar.'), style: theme.textTheme.bodyMedium),
                    const SizedBox(height: 12),
                    for (final t in activityTemplates)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: PrismSurface(
                          accentColor: picked.contains(t.id) ? theme.colorScheme.primary : null,
                          onTap: () => set(() => picked.contains(t.id) ? picked.remove(t.id) : picked.add(t.id)),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(t.emoji, style: const TextStyle(fontSize: 28)),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(t.label(ctx), style: theme.textTheme.titleSmall),
                                    Text(t.desc(ctx), style: theme.textTheme.bodySmall),
                                    if (picked.contains(t.id)) ...[
                                      const SizedBox(height: 6),
                                      Wrap(
                                        spacing: 4,
                                        runSpacing: 4,
                                        children: [for (final l in t.logTypes) SchoolPill('${l.emoji} ${l.label(ctx)}'), for (final s in t.sections) SchoolPill('${s.emoji} ${s.label(ctx)}')],
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              Checkbox(value: picked.contains(t.id), onChanged: (v) => set(() => v == true ? picked.add(t.id) : picked.remove(t.id))),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Row(
                  children: [
                    Expanded(child: Text(tr(ctx, '${picked.length} ${picked.length == 1 ? 'activity' : 'activities'} selected', '${picked.length} seleccionada${picked.length == 1 ? '' : 's'}'))),
                    PrismButton(
                      label: tr(ctx, 'Add', 'Añadir'),
                      tone: PrismButtonTone.filled,
                      enabled: picked.isNotEmpty,
                      onPressed: () {
                        go = true;
                        Navigator.of(ctx).pop();
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
  if (!go || !context.mounted) return;
  final actions = ref.read(schoolActionsProvider);
  final s = ref.read(schoolSettingsProvider);
  final modules = {...s.modules};
  String? lastId;
  for (final id in picked) {
    if (!context.mounted) return;
    final t = templateFor(id);
    final label = t.label(context);
    final name = await askText(context, title: tr(context, 'Name your ${t.label(context)}', 'Nombre de ${t.label(context)}'), initial: t.label(context));
    if (name == null || !context.mounted) continue;
    var fields = <String, Object?>{'template': t.id, 'color': trackerPalette[(ref.read(schoolDataProvider).activities.length * 3) % trackerPalette.length], ...actions.profileField()};
    if (t.id == 'sports' && context.mounted) {
      final sport = await pickMany(
        context,
        title: tr(context, 'Which sport?', '¿Qué deporte?'),
        options: [for (final (k, e, en, es) in schoolSports) (k, '$e ${tr(context, en, es)}')],
        selected: const [],
        single: true,
      );
      final k = sport?.firstOrNull;
      if (k != null) {
        final sp = schoolSports.firstWhere((x) => x.$1 == k);
        fields = {...fields, 'sport': k, 'icon': sp.$2};
      }
    }
    final r = await ref
        .read(trackerNotifierProvider.notifier)
        .create(kind: TrackerKind.schoolActivity, title: name.isEmpty ? label : name, memberId: actions.fronter(), sortOrder: ref.read(schoolDataProvider).activities.length, fields: fields);
    lastId = r.id;
    modules.add(t.module);
  }
  if (!modules.containsAll(s.modules) || modules.length != s.modules.length) {
    await actions.saveSettings({'modules': modules.toList()});
  }
  if (picked.length == 1 && lastId != null && context.mounted) {
    openActivity(context, lastId);
  }
}

// ───────────────────────────── Cards ─────────────────────────────

/// Activity card for the home page and the Activities tab.
class ActivityCard extends ConsumerWidget {
  const ActivityCard({super.key, required this.a, this.compact = false});
  final TrackerRecord a;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final t = templateFor(a.str('template'));
    final color = recordColor(a);
    final banner = a.str('banner');
    final subtitle = [
      for (final f in t.fields.take(3))
        if (a.str(f.key) != null && f.key != 'band' && f.key != 'team')
          if (f.key == 'sport')
            schoolSports.where((x) => x.$1 == a.str('sport')).map((x) => tr(context, x.$3, x.$4)).firstOrNull ?? a.str('sport')!
          else
            a.str(f.key)!,
    ].join(' · ');
    final days = {for (final m in activitySchedule(a)) m.weekday};
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: PrismSurface(
        padding: const EdgeInsets.all(10),
        onTap: () => openActivity(context, a.id),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: banner != null
                  ? PrismMediaView(id: banner, width: compact ? 64 : 96, height: compact ? 64 : 84)
                  : Container(
                      width: compact ? 64 : 96,
                      height: compact ? 64 : 84,
                      color: color.withValues(alpha: 0.18),
                      alignment: Alignment.center,
                      child: Text(activityEmoji(a), style: const TextStyle(fontSize: 34)),
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          a.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(width: 6),
                      SchoolPill(a.flag('archived') ? tr(context, 'Archived', 'Archivada') : (a.str('season') ?? tr(context, 'Active', 'Activa')), color: color),
                    ],
                  ),
                  if (subtitle.isNotEmpty) Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
                  if (!compact && days.isNotEmpty) ...[const SizedBox(height: 6), WeekdayDots(days: days, color: color)],
                ],
              ),
            ),
            Icon(AppIcons.chevronRight, size: 18),
          ],
        ),
      ),
    );
  }
}

/// The Activities tab: cards grouped by module.
class ActivitiesTab extends ConsumerStatefulWidget {
  const ActivitiesTab({super.key});
  @override
  ConsumerState<ActivitiesTab> createState() => _ActivitiesTabState();
}

class _ActivitiesTabState extends ConsumerState<ActivitiesTab> {
  bool _archived = false;

  @override
  Widget build(BuildContext context) {
    final d = ref.watch(schoolDataProvider);
    final s = ref.watch(schoolSettingsProvider);
    final visible = [
      for (final a in d.activities)
        if (s.moduleOn(templateFor(a.str('template')).module) && a.flag('archived') == _archived) a,
    ];
    final hiddenCount = d.activities.where((a) => !s.moduleOn(templateFor(a.str('template')).module)).length;
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 12, 16, NavBarInset.of(context) + 24),
      children: [
        Row(
          children: [
            Expanded(
              child: PrismButton(label: tr(context, 'Add an activity', 'Añadir actividad'), icon: AppIcons.add, tone: PrismButtonTone.filled, onPressed: () => showAddActivity(context, ref)),
            ),
            const SizedBox(width: 8),
            PrismChip(label: tr(context, 'Archived', 'Archivadas'), selected: _archived, onTap: () => setState(() => _archived = !_archived)),
          ],
        ),
        const SizedBox(height: 12),
        if (visible.isEmpty)
          SchoolEmpty(
            _archived
                ? tr(context, 'No archived activities.', 'No hay actividades archivadas.')
                : tr(context, 'Add a club, team, band or anything else you do.', 'Añade un club, equipo, banda o lo que hagas.'),
          ),
        for (final m in schoolModules)
          if (visible.any((a) => templateFor(a.str('template')).module == m.id)) ...[
            SchoolHeader('${m.emoji} ${m.label(context)}'),
            for (final a in visible)
              if (templateFor(a.str('template')).module == m.id) ActivityCard(a: a),
          ],
        if (hiddenCount > 0)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              tr(
                context,
                '$hiddenCount hidden because their module is off (Customize School Life). Nothing was deleted.',
                '$hiddenCount ocultas porque su módulo está apagado (Personalizar). No se borró nada.',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
      ],
    );
  }
}

// ───────────────────────────── Session log editor ─────────────────────────

Future<void> showLogEditor(BuildContext context, {TrackerRecord? activity, TrackerRecord? editing, String? type, DateTime? at}) => PrismSheet.showFullScreen(
  context: context,
  builder: (context, scroll) => _LogEditor(activity: activity, editing: editing, type: type, at: at, scroll: scroll),
);

/// School-wide event kinds (logs without an activity).
const schoolEventTypes = <ActLogType>[
  ActLogType('event', '📅', 'School event', 'Evento escolar'),
  ActLogType('change', '🔀', 'Schedule change', 'Cambio de horario'),
  ActLogType('announcement', '📣', 'Announcement', 'Anuncio'),
  ActLogType('exam', '📄', 'Exam day', 'Día de examen'),
  ActLogType('trip', '🚌', 'Field trip', 'Excursión'),
];

class _LogEditor extends ConsumerStatefulWidget {
  const _LogEditor({this.activity, this.editing, this.type, this.at, this.scroll});
  final TrackerRecord? activity;
  final TrackerRecord? editing;
  final String? type;
  final DateTime? at;
  final ScrollController? scroll;

  @override
  ConsumerState<_LogEditor> createState() => _LogEditorState();
}

class _LogEditorState extends ConsumerState<_LogEditor> {
  late final TrackerRecord? _e = widget.editing;
  late final TrackerRecord? _act = widget.activity ?? ref.read(schoolDataProvider).activityById(_e?.parentId);
  late final ActivityTemplate? _t = _act == null ? null : templateFor(_act.str('template'));
  late final List<ActLogType> _types = _t == null ? schoolEventTypes : [..._t.logTypes, ...commonLogTypes];
  late String _type = _e?.str('type') ?? widget.type ?? _types.first.key;
  late final _title = TextEditingController(text: _e?.title ?? '');
  late final _notes = TextEditingController(text: _e?.body ?? '');
  late final _score = TextEditingController(text: _e?.str('score') ?? '');
  late final _opponent = TextEditingController(text: _e?.str('opponent') ?? '');
  late final _hours = TextEditingController(text: _e?.number('hours') == null ? '' : fmtNumber(_e!.number('hours')!));
  late final _technique = TextEditingController(text: _e?.str('technique') ?? '');
  late final _reflection = TextEditingController(text: _e?.str('reflection') ?? '');
  late DateTime _at = _e?.occurredAt ?? widget.at ?? _defaultStart();
  late DateTime? _end = _e?.endedAt ?? _defaultEnd();
  late String? _attendance = _e?.str('attendance') ?? (_e == null && _act != null ? 'present' : null);
  late String? _result = _e?.str('result');
  late final Set<String> _music = (_e?.strings('music') ?? const <String>[]).toSet();
  late String? _member = _e?.memberId ?? (_e == null ? ref.read(schoolActionsProvider).fronter() : null);

  DateTime _defaultStart() {
    final n = DateTime.now();
    final m = _act == null ? null : activitySchedule(_act).where((m) => m.weekday == n.weekday).firstOrNull;
    if (m != null) return dayOnly(n).add(Duration(minutes: m.startMinute));
    return DateTime(n.year, n.month, n.day, n.hour);
  }

  DateTime? _defaultEnd() {
    if (_act == null) return null;
    final m = activitySchedule(_act).where((m) => m.weekday == _at.weekday).firstOrNull;
    if (m != null) return dayOnly(_at).add(Duration(minutes: m.endMinute));
    return _at.add(const Duration(hours: 1));
  }

  bool get _isGame => _type == 'game' && _t?.id == 'sports';
  bool get _isService => _type == 'service';
  bool get _isPractice => _type == 'practice' || _type == 'rehearsal' || _type == 'sectional';

  @override
  void dispose() {
    for (final c in [_title, _notes, _score, _opponent, _hours, _technique, _reflection]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final typeLabel = _types.firstWhere((t) => t.key == _type, orElse: () => _types.first);
    final hours = double.tryParse(_hours.text.trim().replaceAll(',', '.')) ?? (_isService && _end != null ? double.parse((_end!.difference(_at).inMinutes / 60).toStringAsFixed(2)) : null);
    final fields = <String, Object?>{
      'type': _type,
      'attendance': _act == null ? null : _attendance,
      'result': _isGame ? _result : null,
      'score': _isGame && _score.text.trim().isNotEmpty ? _score.text.trim() : null,
      'opponent': _isGame && _opponent.text.trim().isNotEmpty ? _opponent.text.trim() : null,
      'hours': _isService ? hours : null,
      'technique': _isPractice && _technique.text.trim().isNotEmpty ? _technique.text.trim() : null,
      'reflection': _reflection.text.trim().isEmpty ? null : _reflection.text.trim(),
      'music': _music.isEmpty ? null : _music.toList(),
    };
    final title = _title.text.trim().isEmpty ? typeLabel.label(context) : _title.text.trim();
    final n = ref.read(trackerNotifierProvider.notifier);
    final e = _e;
    if (e == null) {
      await n.create(
        kind: TrackerKind.schoolLog,
        title: title,
        body: _notes.text,
        parentId: _act?.id,
        occurredAt: _at,
        endedAt: _end,
        memberId: _member,
        fields: {
          for (final x in fields.entries)
            if (x.value != null) x.key: x.value,
          if (_act == null) ...ref.read(schoolActionsProvider).profileField(),
        },
      );
    } else {
      await n.save(e.copyWith(title: title, body: _notes.text, occurredAt: _at, endedAt: _end, memberId: _member).withFields(fields));
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final d = ref.watch(schoolDataProvider);
    final music = _act == null ? const <TrackerRecord>[] : d.itemsOf(_act.id, 'music');
    return TrackerEditorScaffold(
      title: _act == null ? tr(context, 'School event', 'Evento escolar') : tr(context, 'Log for ${_act.title}', 'Registro de ${_act.title}'),
      canSave: _end == null || !_end!.isBefore(_at),
      onSave: _save,
      scrollController: widget.scroll,
      children: [
        TrackerLabel(tr(context, 'What was it?', '¿Qué fue?')),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [for (final t in _types) PrismChip(label: '${t.emoji} ${t.label(context)}', selected: _type == t.key, onTap: () => setState(() => _type = t.key))],
        ),
        const SizedBox(height: 12),
        PrismTextField(controller: _title, labelText: tr(context, 'Title (optional)', 'Título (opcional)')),
        TrackerLabel(tr(context, 'When', 'Cuándo')),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            PrismButton(
              label: fmtDay(context, _at),
              icon: AppIcons.calendarToday,
              density: PrismControlDensity.compact,
              onPressed: () async {
                final x = await pickDay(context, initial: _at);
                if (x == null) return;
                final shift = dayOnly(x).difference(dayOnly(_at));
                setState(() {
                  _at = _at.add(shift);
                  _end = _end?.add(shift);
                });
              },
            ),
            PrismButton(
              label: fmtTime(context, _at),
              density: PrismControlDensity.compact,
              onPressed: () async {
                final m = await pickMinute(context, _at.hour * 60 + _at.minute);
                if (m != null) setState(() => _at = dayOnly(_at).add(Duration(minutes: m)));
              },
            ),
            PrismButton(
              label: _end == null ? tr(context, 'Add end time', 'Añadir fin') : '→ ${fmtTime(context, _end!)}',
              density: PrismControlDensity.compact,
              onPressed: () async {
                final base = _end ?? _at.add(const Duration(hours: 1));
                final m = await pickMinute(context, base.hour * 60 + base.minute);
                if (m != null) setState(() => _end = dayOnly(_at).add(Duration(minutes: m)));
              },
            ),
            if (_end != null) PrismButton(label: tr(context, 'No end', 'Sin fin'), density: PrismControlDensity.compact, onPressed: () => setState(() => _end = null)),
          ],
        ),
        if (_end != null && _end!.isBefore(_at))
          Text(tr(context, 'The end must be after the start.', 'El final debe ser después del inicio.'), style: TextStyle(color: Theme.of(context).colorScheme.error)),
        if (_act != null) ...[
          TrackerLabel(tr(context, 'Attendance', 'Asistencia')),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final (k, e, en, es) in attendanceStatuses)
                PrismChip(label: '$e ${tr(context, en, es)}', selected: _attendance == k, onTap: () => setState(() => _attendance = _attendance == k ? null : k)),
            ],
          ),
        ],
        if (_isGame) ...[
          TrackerLabel(tr(context, 'Result', 'Resultado')),
          Wrap(
            spacing: 6,
            children: [
              for (final (k, en, es) in const [('win', 'Win', 'Victoria'), ('loss', 'Loss', 'Derrota'), ('tie', 'Tie', 'Empate'), ('none', 'No result', 'Sin resultado')])
                PrismChip(label: tr(context, en, es), selected: _result == k, onTap: () => setState(() => _result = _result == k ? null : k)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: PrismTextField(controller: _opponent, labelText: tr(context, 'Opponent / meet', 'Rival / encuentro')),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: PrismTextField(controller: _score, labelText: tr(context, 'Score / time / place', 'Marcador / tiempo / puesto')),
              ),
            ],
          ),
        ],
        if (_isService) ...[
          const SizedBox(height: 12),
          PrismTextField(
            controller: _hours,
            labelText: tr(context, 'Service hours (blank = from times)', 'Horas de servicio (vacío = según horario)'),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
          ),
        ],
        if (_isPractice) ...[
          const SizedBox(height: 12),
          PrismTextField(controller: _technique, labelText: tr(context, 'Techniques / skills worked on', 'Técnicas / habilidades trabajadas')),
          if (music.isNotEmpty) ...[
            TrackerLabel(tr(context, 'Music practised', 'Música practicada')),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final m in music) PrismChip(label: m.title, selected: _music.contains(m.id), onTap: () => setState(() => _music.contains(m.id) ? _music.remove(m.id) : _music.add(m.id))),
              ],
            ),
          ],
        ],
        const SizedBox(height: 12),
        PrismTextField(controller: _reflection, labelText: tr(context, 'How did it go? (optional)', '¿Qué tal fue? (opcional)'), maxLines: 3),
        const SizedBox(height: 12),
        PrismTextField(controller: _notes, labelText: tr(context, 'Notes', 'Notas'), maxLines: 4),
        TrackerMemberPicker(label: tr(context, 'Who was there?', '¿Quién estaba?'), value: _member, onChanged: (v) => setState(() => _member = v)),
        if (_e != null)
          Padding(
            padding: const EdgeInsets.only(top: 24),
            child: PrismButton(
              label: tr(context, 'Delete', 'Eliminar'),
              icon: AppIcons.delete,
              tone: PrismButtonTone.destructive,
              onPressed: () async {
                final ok = await confirmSchool(context, tr(context, 'Delete this entry?', '¿Eliminar este registro?'));
                if (!ok) return;
                await ref.read(trackerNotifierProvider.notifier).delete(_e.id);
                if (context.mounted) Navigator.of(context).pop();
              },
            ),
          ),
      ],
    );
  }
}

/// A row for a logged session.
class LogTile extends ConsumerWidget {
  const LogTile({super.key, required this.log, this.showParent = false});
  final TrackerRecord log;
  final bool showParent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final d = ref.watch(schoolDataProvider);
    final act = d.activityById(log.parentId);
    final t = act == null ? null : templateFor(act.str('template'));
    final type = [...?t?.logTypes, ...commonLogTypes, ...schoolEventTypes].where((x) => x.key == log.str('type')).firstOrNull;
    final at = log.occurredAt ?? log.createdAt;
    final att = attendanceStatuses.where((x) => x.$1 == log.str('attendance')).firstOrNull;
    final result = switch (log.str('result')) {
      'win' => tr(context, 'Win', 'Victoria'),
      'loss' => tr(context, 'Loss', 'Derrota'),
      'tie' => tr(context, 'Tie', 'Empate'),
      _ => null,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: PrismSurface(
        padding: const EdgeInsets.all(12),
        onTap: () => showLogEditor(context, activity: act, editing: log),
        child: Row(
          children: [
            Text(type?.emoji ?? '📌', style: const TextStyle(fontSize: 22)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(log.title, style: theme.textTheme.titleSmall),
                  Text(
                    [
                      if (showParent && act != null) act.title,
                      fmtDayTime(context, at),
                      if (log.endedAt != null) '→ ${fmtTime(context, log.endedAt!)}',
                      if (att != null) '${att.$2} ${tr(context, att.$3, att.$4)}',
                      ?result,
                      ?log.str('score'),
                      if (log.number('hours') != null) tr(context, '${fmtNumber(log.number('hours')!)} h', '${fmtNumber(log.number('hours')!)} h'),
                    ].join(' · '),
                    style: theme.textTheme.bodySmall,
                  ),
                  if (log.str('reflection') != null)
                    Text(
                      log.str('reflection')!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(fontStyle: FontStyle.italic),
                    ),
                ],
              ),
            ),
            if (log.memberId != null) Text(memberNameFor(ref, log.memberId) ?? '', style: theme.textTheme.labelSmall),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────────── Activity page ─────────────────────────────

class ActivityPage extends ConsumerWidget {
  const ActivityPage({super.key, required this.activityId});
  final String activityId;

  Future<void> _save(WidgetRef ref, TrackerRecord a, Map<String, Object?> f) => ref.read(trackerNotifierProvider.notifier).save(a.withFields(f));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final d = ref.watch(schoolDataProvider);
    final all = ref.watch(trackerKindProvider(TrackerKind.schoolActivity)).value ?? const <TrackerRecord>[];
    final a = all.where((x) => x.id == activityId).firstOrNull;
    if (a == null) {
      return PrismPageScaffold(
        topBar: PrismTopBar(title: tr(context, 'Activity', 'Actividad'), showBackButton: true),
        body: Center(child: Text(tr(context, 'This activity was deleted.', 'Esta actividad se eliminó.'))),
      );
    }
    final t = templateFor(a.str('template'));
    final color = recordColor(a);
    final logs = d.logsOf(a.id);
    final now = DateTime.now();
    final past = logs.where((l) => !(l.occurredAt ?? l.createdAt).isAfter(now)).toList();
    final upcoming = logs.where((l) => (l.occurredAt ?? l.createdAt).isAfter(now)).toList().reversed.toList();
    final att = logAttendance(logs);
    final (w, l, ti) = seasonRecord(logs);
    final hours = serviceHours(logs);
    final hoursGoal = double.tryParse(a.str('hoursGoal') ?? '');
    final memorized = averageProgress([...d.itemsOf(a.id, 'music'), ...d.itemsOf(a.id, 'line')]);
    final fields = [...t.fields.where((f) => f.key != 'sport'), if (t.id == 'sports') ...?sportFields[a.str('sport')], for (final k in a.strings('customFields')) ActField('c:$k', k, k)];
    final banner = a.str('banner');
    final assignments = sortedByDue(d.assignmentsOf(a.id));

    Widget section(String title, IconData icon, List<Widget> children, {bool open = false}) =>
        PrismExpandableSection(title: Text(title), leading: Icon(icon), initiallyExpanded: open, margin: const EdgeInsets.only(bottom: 10), children: children);

    final stats = <String>[
      for (final s in t.stats)
        ...switch (s) {
          ActStat.attendance when att.rate != null => [tr(context, '${(att.rate! * 100).round()}% attendance', '${(att.rate! * 100).round()}% asistencia')],
          ActStat.record when w + l + ti > 0 => [tr(context, 'Season $w–$l${ti > 0 ? '–$ti' : ''}', 'Temporada $w–$l${ti > 0 ? '–$ti' : ''}')],
          ActStat.hours => [
            hoursGoal == null
                ? tr(context, '${fmtNumber(hours)} service hours', '${fmtNumber(hours)} horas de servicio')
                : tr(context, '${fmtNumber(hours)} / ${fmtNumber(hoursGoal)} hours', '${fmtNumber(hours)} / ${fmtNumber(hoursGoal)} horas'),
          ],
          ActStat.memorized when memorized != null => [tr(context, '${memorized.round()}% memorised', '${memorized.round()}% memorizado')],
          _ => const <String>[],
        },
      tr(context, '${past.length} logged', '${past.length} registros'),
    ];

    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: a.title,
        showBackButton: true,
        actions: [
          PrismTopBarAction(
            icon: AppIcons.add,
            tooltip: tr(context, 'Log a session', 'Registrar sesión'),
            onPressed: () => showLogEditor(context, activity: a),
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
                        SchoolGlyph(emoji: activityEmoji(a), color: color, size: 56),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(a.title, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                              Text(
                                [
                                  t.label(context),
                                  if (t.id == 'sports' && a.str('sport') != null)
                                    () {
                                      final sp = schoolSports.where((x) => x.$1 == a.str('sport')).firstOrNull;
                                      return sp == null ? a.str('sport')! : tr(context, sp.$3, sp.$4);
                                    }(),
                                  ?a.str('season'),
                                ].join(' · '),
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                    child: Wrap(spacing: 6, runSpacing: 6, children: [for (final s in stats) SchoolPill(s, color: color)]),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final lt in t.logTypes.take(3))
                  PrismButton(
                    label: '${lt.emoji} ${lt.label(context)}',
                    density: PrismControlDensity.compact,
                    onPressed: () => showLogEditor(context, activity: a, type: lt.key),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            section(tr(context, 'Profile', 'Perfil'), PhosphorIcons.identificationCard(), [
              for (final f in fields)
                PrismListRow(
                  dense: true,
                  padding: EdgeInsets.zero,
                  title: Text(f.label(context)),
                  subtitle: Text((f.key.startsWith('c:') ? _custom(a)[f.key.substring(2)] : a.str(f.key)) ?? tr(context, 'Tap to add', 'Toca para añadir')),
                  onTap: () async {
                    final key = f.key;
                    final v = await askText(context, title: f.label(context), initial: (key.startsWith('c:') ? _custom(a)[key.substring(2)] : a.str(key)) ?? '');
                    if (v == null) return;
                    if (key.startsWith('c:')) {
                      final m = {..._custom(a)};
                      v.isEmpty ? m.remove(key.substring(2)) : m[key.substring(2)] = v;
                      await _save(ref, a, {'custom': m.isEmpty ? null : m});
                    } else {
                      await _save(ref, a, {key: v.isEmpty ? null : v});
                    }
                  },
                ),
              PrismListRow(
                dense: true,
                padding: EdgeInsets.zero,
                title: Text(tr(context, 'Season / term', 'Temporada / periodo')),
                subtitle: Text(a.str('season') ?? tr(context, 'e.g. Marching season', 'p. ej. Temporada de marcha')),
                onTap: () async {
                  final v = await askText(context, title: tr(context, 'Season / term', 'Temporada / periodo'), initial: a.str('season') ?? '');
                  if (v != null) await _save(ref, a, {'season': v.isEmpty ? null : v});
                },
              ),
              if (t.id == 'sports')
                PrismListRow(
                  dense: true,
                  padding: EdgeInsets.zero,
                  title: Text(tr(context, 'Sport', 'Deporte')),
                  subtitle: Text(() {
                    final sp = schoolSports.where((x) => x.$1 == a.str('sport')).firstOrNull;
                    return sp == null ? tr(context, 'Choose', 'Elegir') : '${sp.$2} ${tr(context, sp.$3, sp.$4)}';
                  }()),
                  onTap: () async {
                    final r = await pickMany(
                      context,
                      title: tr(context, 'Which sport?', '¿Qué deporte?'),
                      options: [for (final (k, e, en, es) in schoolSports) (k, '$e ${tr(context, en, es)}')],
                      selected: [?a.str('sport')],
                      single: true,
                    );
                    final k = r?.firstOrNull;
                    if (r != null) {
                      await _save(ref, a, {'sport': k, if (k != null) 'icon': schoolSports.firstWhere((x) => x.$1 == k).$2});
                    }
                  },
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: PrismButton(
                  label: tr(context, 'Add a custom field', 'Añadir campo propio'),
                  icon: AppIcons.add,
                  density: PrismControlDensity.compact,
                  onPressed: () async {
                    final name = await askText(context, title: tr(context, 'Field name', 'Nombre del campo'));
                    if (name == null || name.isEmpty) return;
                    await _save(ref, a, {
                      'customFields': {...a.strings('customFields'), name}.toList(),
                    });
                  },
                ),
              ),
            ], open: true),
            section(tr(context, 'Schedule & sessions', 'Horario y sesiones'), PhosphorIcons.calendarBlank(), [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      activitySchedule(a).isEmpty
                          ? tr(context, 'No regular times.', 'Sin horario fijo.')
                          : activitySchedule(a)
                                .map(
                                  (m) =>
                                      '${DateFormat.E(Localizations.localeOf(context).toString()).format(DateTime(2024, 1, m.weekday))} ${minuteLabel(context, m.startMinute)}–${minuteLabel(context, m.endMinute)}',
                                )
                                .join('\n'),
                    ),
                  ),
                  PrismButton(label: tr(context, 'Edit times', 'Editar horario'), density: PrismControlDensity.compact, onPressed: () => showScheduleEditor(context, ref, a)),
                ],
              ),
              if (upcoming.isNotEmpty) ...[TrackerLabel(tr(context, 'Coming up', 'Próximamente')), for (final x in upcoming.take(5)) LogTile(log: x)],
              TrackerLabel(
                tr(context, 'History', 'Historial'),
                trailing: PrismButton(
                  label: tr(context, 'Log', 'Registrar'),
                  icon: AppIcons.add,
                  density: PrismControlDensity.compact,
                  onPressed: () => showLogEditor(context, activity: a),
                ),
              ),
              if (past.isEmpty) Text(tr(context, 'Nothing logged yet.', 'Aún no hay registros.'), style: theme.textTheme.bodySmall),
              for (final x in past.take(30)) LogTile(log: x),
              if (att.total > 0)
                Text(
                  tr(
                    context,
                    'Attendance: ${att.present} present · ${att.tardy} late · ${att.absent} absent · ${att.excused} excused',
                    'Asistencia: ${att.present} presente · ${att.tardy} tarde · ${att.absent} ausente · ${att.excused} justificada',
                  ),
                  style: theme.textTheme.bodySmall,
                ),
            ], open: true),
            for (final s in t.sections)
              section('${s.emoji} ${s.label(context)}', PhosphorIcons.listChecks(), [
                SchoolItemList(
                  type: s.type,
                  title: s.label(context),
                  parentId: a.id,
                  style: s.style,
                  header: true,
                  withDate: s.type == 'season' || s.type == 'announcement' || s.type == 'award' || s.type == 'equipment',
                  withRange: s.type == 'season',
                  withUrl: s.type == 'music' || s.type == 'line',
                ),
              ]),
            section(tr(context, 'Deadlines & tasks', 'Entregas y tareas'), PhosphorIcons.clipboardText(), [
              for (final x in assignments) AssignmentTile(a: x, compact: true),
              Align(
                alignment: Alignment.centerLeft,
                child: PrismButton(
                  label: tr(context, 'Add a deadline', 'Añadir entrega'),
                  icon: AppIcons.add,
                  density: PrismControlDensity.compact,
                  onPressed: () => showAssignmentEditor(context, classId: a.id, type: 'form'),
                ),
              ),
            ]),
            section(tr(context, 'Notes', 'Notas'), PhosphorIcons.notePencil(), [SchoolNotesList(parentId: a.id)]),
            section(tr(context, 'Connections', 'Conexiones'), PhosphorIcons.link(), [SchoolConnections(record: a)]),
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
                      if (id != null) await _save(ref, a, {'banner': id});
                    },
                  ),
                  if (banner != null) ...[
                    PrismButton(
                      label: tr(context, 'Re-crop', 'Recortar'),
                      density: PrismControlDensity.compact,
                      onPressed: () async {
                        final id = await PrismMedia.recropImage(ref, banner, spec: PrismCropSpec.banner);
                        if (id != null) await _save(ref, a, {'banner': id});
                      },
                    ),
                    PrismButton(label: tr(context, 'Remove banner', 'Quitar banner'), density: PrismControlDensity.compact, onPressed: () => _save(ref, a, {'banner': null})),
                  ],
                  PrismButton(
                    label: tr(context, 'Emoji: ${activityEmoji(a)}', 'Emoji: ${activityEmoji(a)}'),
                    density: PrismControlDensity.compact,
                    onPressed: () async {
                      final v = await askText(context, title: tr(context, 'Emoji', 'Emoji'), initial: activityEmoji(a));
                      if (v != null) await _save(ref, a, {'icon': v.isEmpty ? null : v.characters.take(2).toString()});
                    },
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in trackerPalette)
                    InkResponse(
                      onTap: () => _save(ref, a, {'color': c}),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: Color(c),
                          shape: BoxShape.circle,
                          border: Border.all(width: a.integer('color') == c ? 3 : 0, color: theme.colorScheme.onSurface),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              TrackerMemberPicker(
                label: tr(context, 'Whose activity?', '¿De quién es?'),
                value: a.memberId,
                onChanged: (v) => ref.read(trackerNotifierProvider.notifier).save(a.copyWith(memberId: v)),
              ),
            ]),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                PrismButton(
                  label: a.flag('archived') ? tr(context, 'Unarchive', 'Desarchivar') : tr(context, 'Archive', 'Archivar'),
                  icon: PhosphorIcons.archive(),
                  onPressed: () => _save(ref, a, {'archived': a.flag('archived') ? null : true}),
                ),
                PrismButton(
                  label: tr(context, 'Delete activity', 'Eliminar actividad'),
                  icon: AppIcons.delete,
                  tone: PrismButtonTone.destructive,
                  onPressed: () async {
                    final ok = await confirmSchool(
                      context,
                      tr(context, 'Delete “${a.title}”?', '¿Eliminar “${a.title}”?'),
                      message: tr(
                        context,
                        'Its sessions, lists and notes are deleted too. Archive it instead to keep them.',
                        'También se borran sus sesiones, listas y notas. Archívala para conservarlas.',
                      ),
                    );
                    if (!ok) return;
                    await ref.read(trackerNotifierProvider.notifier).delete(a.id, children: true);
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

  static Map<String, String> _custom(TrackerRecord a) {
    final v = a.fields['custom'];
    return v is Map
        ? {
            for (final e in v.entries)
              if (e.key is String && e.value is String) e.key as String: e.value as String,
          }
        : const {};
  }
}

// ───────────────────────────── Notes ─────────────────────────────

/// Notes under a class, activity or notebook subject. Each note keeps a
/// list of the headmates who wrote in it, so notes can be shared.
class SchoolNotesList extends ConsumerWidget {
  const SchoolNotesList({super.key, this.parentId, this.limit});
  final String? parentId;
  final int? limit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final notes = [
      for (final n in ref.watch(schoolDataProvider).notes)
        if (n.parentId == parentId) n,
    ]..sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
    final shown = limit == null ? notes : notes.take(limit!).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final n in shown)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: PrismSurface(
              padding: const EdgeInsets.all(12),
              onTap: () => showNoteEditor(context, parentId: parentId, editing: n),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(n.title.isEmpty ? tr(context, 'Untitled note', 'Nota sin título') : n.title, style: theme.textTheme.titleSmall),
                  if ((n.body ?? '').isNotEmpty) Text(n.body!, maxLines: 3, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
                  Text(
                    [fmtDay(context, n.modifiedAt), if (n.strings('authors').isNotEmpty) n.strings('authors').map((id) => memberNameFor(ref, id)).nonNulls.join(', ')].join(' · '),
                    style: theme.textTheme.labelSmall,
                  ),
                ],
              ),
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: PrismButton(
            label: tr(context, 'New note', 'Nueva nota'),
            icon: AppIcons.add,
            density: PrismControlDensity.compact,
            onPressed: () => showNoteEditor(context, parentId: parentId),
          ),
        ),
      ],
    );
  }
}

Future<void> showNoteEditor(BuildContext context, {String? parentId, TrackerRecord? editing}) => PrismSheet.showFullScreen(
  context: context,
  builder: (context, scroll) => _NoteEditor(parentId: parentId, editing: editing, scroll: scroll),
);

class _NoteEditor extends ConsumerStatefulWidget {
  const _NoteEditor({this.parentId, this.editing, this.scroll});
  final String? parentId;
  final TrackerRecord? editing;
  final ScrollController? scroll;
  @override
  ConsumerState<_NoteEditor> createState() => _NoteEditorState();
}

class _NoteEditorState extends ConsumerState<_NoteEditor> {
  late final _title = TextEditingController(text: widget.editing?.title ?? '');
  late final _body = TextEditingController(text: widget.editing?.body ?? '');

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final me = currentFronterId(ref);
    final e = widget.editing;
    final authors = {...?e?.strings('authors'), ?me}.toList();
    final n = ref.read(trackerNotifierProvider.notifier);
    if (e == null) {
      await n.create(
        kind: TrackerKind.schoolNote,
        title: _title.text,
        body: _body.text,
        parentId: widget.parentId,
        memberId: me,
        fields: {if (authors.isNotEmpty) 'authors': authors, if (widget.parentId == null) ...ref.read(schoolActionsProvider).profileField()},
      );
    } else {
      await n.save(e.copyWith(title: _title.text, body: _body.text).withFields({'authors': authors.isEmpty ? null : authors}));
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.editing;
    return ListenableBuilder(
      listenable: Listenable.merge([_title, _body]),
      builder: (context, _) => TrackerEditorScaffold(
        title: e == null ? tr(context, 'New note', 'Nueva nota') : tr(context, 'Note', 'Nota'),
        canSave: _title.text.trim().isNotEmpty || _body.text.trim().isNotEmpty,
        onSave: _save,
        scrollController: widget.scroll,
        children: [
          PrismTextField(controller: _title, labelText: tr(context, 'Title', 'Título'), autofocus: e == null),
          const SizedBox(height: 12),
          PrismTextField(controller: _body, labelText: tr(context, 'Note', 'Nota'), maxLines: 16, minLines: 8),
          if (e != null && e.strings('authors').isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(tr(context, 'Written by: ', 'Escrito por: ') + e.strings('authors').map((id) => memberNameFor(ref, id)).nonNulls.join(', '), style: Theme.of(context).textTheme.bodySmall),
            ),
          if (e != null)
            Padding(
              padding: const EdgeInsets.only(top: 24),
              child: PrismButton(
                label: tr(context, 'Delete', 'Eliminar'),
                icon: AppIcons.delete,
                tone: PrismButtonTone.destructive,
                onPressed: () async {
                  final ok = await confirmSchool(context, tr(context, 'Delete this note?', '¿Eliminar esta nota?'));
                  if (!ok) return;
                  await ref.read(trackerNotifierProvider.notifier).delete(e.id);
                  if (context.mounted) Navigator.of(context).pop();
                },
              ),
            ),
        ],
      ),
    );
  }
}
