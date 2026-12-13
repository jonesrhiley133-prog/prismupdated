// Cycle logging: the full log sheet (bleeding, symptoms, feelings and other
// observations, attributed to headmates) and the daily record sheet that
// gathers everything recorded on one day across Prism.
import 'package:prism_plurality/shared/widgets/prism_reveal.dart';
import 'package:intl/intl.dart';

import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/domain/models/mood_entry.dart';
import 'package:prism_plurality/features/cycle/cx/cx_catalog.dart';
import 'package:prism_plurality/features/cycle/cx/cx_data.dart';
import 'package:prism_plurality/features/cycle/cx/cx_widgets.dart';
import 'package:prism_plurality/features/cycle/providers/cycle_providers.dart';
import 'package:prism_plurality/features/cycle/utils/cycle_stats.dart';
import 'package:prism_plurality/features/cycle/views/cycle_shared.dart';
import 'package:prism_plurality/features/dissociation/dx_data.dart';
import 'package:prism_plurality/features/dissociation/dx_log.dart';
import 'package:prism_plurality/features/dissociation/dx_timeline.dart';
import 'package:prism_plurality/features/health/health_log_sheet.dart';
import 'package:prism_plurality/features/health/health_model.dart';
import 'package:prism_plurality/features/health/hub/health_hub_data.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/mood/center/mood_check_in.dart';
import 'package:prism_plurality/features/mood/providers/mood_providers.dart';
import 'package:prism_plurality/features/sleep_log/providers/sleep_log_providers.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/member_search_sheet.dart';

/// Opens the log editor. [focus] scrolls to a category first (`flow`,
/// `symptoms`, `feelings`…).
Future<void> showCxLog(BuildContext context, {DateTime? day, CxLog? editing, String? focus}) =>
    PrismSheet.showFullScreen<void>(
      context: context,
      builder: (ctx, scroll) => CxLogSheet(day: day, editing: editing, focus: focus, scroll: scroll),
    );

class CxLogSheet extends ConsumerStatefulWidget {
  const CxLogSheet({super.key, this.day, this.editing, this.focus, required this.scroll});
  final DateTime? day;
  final CxLog? editing;
  final String? focus;
  final ScrollController scroll;

  @override
  ConsumerState<CxLogSheet> createState() => _CxLogSheetState();
}

class _CxLogSheetState extends ConsumerState<CxLogSheet> {
  late final CxLog? _e = widget.editing;
  late DateTime _day = cxDay(widget.day ?? _e?.day ?? DateTime.now());
  late TimeOfDay? _start = _e?.start == null ? null : TimeOfDay.fromDateTime(_e!.start!);
  late TimeOfDay? _end = _e?.end == null ? null : TimeOfDay.fromDateTime(_e!.end!);
  late String? _member = _e == null ? ref.read(cxActionsProvider).defaultMember() : _e.memberId;
  late List<String> _also = [
    for (final m in _e?.members ?? const <String>[])
      if (m != _e?.memberId) m,
  ];
  late bool _private = _e?.isPrivate ?? false;
  late int? _flow = _e?.flow;
  late final _flowDesc = TextEditingController(text: _e?.flowDesc ?? '');
  late final Map<String, int> _sym = {...?_e?.symptoms};
  late final Map<String, int> _symMin = {
    for (final k in _sym.keys)
      if (_e?.symptomMinutes(k) != null) k: _e!.symptomMinutes(k)!,
  };
  late final Map<String, Set<String>> _symAreas = {
    for (final k in _sym.keys) k: {...?_e?.symptomAreas(k)},
  };
  late final Map<String, int> _feel = {...?_e?.feelings};
  late int? _sleepQ = _e?.sleepQuality;
  late int? _water = _e?.water;
  late String? _appetite = _e?.appetite;
  late final _temp = TextEditingController(text: _e?.temperature?.toString() ?? '');
  late final _activity = TextEditingController(text: _e?.activityMinutes?.toString() ?? '');
  late int? _func = _e?.functioning;
  late final Set<String> _care = {...?_e?.care};
  late int? _discomfort = _e?.discomfort;
  late final _obs = TextEditingController(text: _e?.observation ?? '');
  late final _med = TextEditingController(text: _e?.medication ?? '');
  late final _event = TextEditingController(text: _e?.event ?? '');
  late final _note = TextEditingController(text: _e?.note ?? '');
  String? _openCategory;
  bool _saving = false;
  final _keys = <String, GlobalKey>{};

  @override
  void initState() {
    super.initState();
    if (widget.focus != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final c = _keys[widget.focus]?.currentContext;
        if (c != null && c.mounted) Scrollable.ensureVisible(c, duration: const Duration(milliseconds: 250));
      });
    }
  }

  @override
  void dispose() {
    for (final c in [_flowDesc, _temp, _activity, _obs, _med, _event, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  DateTime? _at(TimeOfDay? t) =>
      t == null ? null : DateTime(_day.year, _day.month, _day.day, t.hour, t.minute);

  Future<void> _save() async {
    setState(() => _saving = true);
    final temp = double.tryParse(_temp.text.replaceAll(',', '.'));
    final act = int.tryParse(_activity.text);
    final fields = <String, Object?>{
      'flow': _flow,
      'flowDesc': _flowDesc.text.trim().isEmpty ? null : _flowDesc.text.trim(),
      'sym': _sym.isEmpty
          ? null
          : {
              for (final e in _sym.entries)
                e.key: {
                  's': e.value,
                  if (_symMin[e.key] != null) 'd': _symMin[e.key],
                  if ((_symAreas[e.key] ?? const {}).isNotEmpty) 'a': _symAreas[e.key]!.toList(),
                },
            },
      'feel': _feel.isEmpty ? null : _feel,
      'sleepQ': _sleepQ,
      'water': _water,
      'appetite': _appetite,
      'temp': temp,
      'activity': act,
      'func': _func,
      'care': _care.isEmpty ? null : _care.toList(),
      'discomfort': _discomfort,
      'obs': _obs.text.trim().isEmpty ? null : _obs.text.trim(),
      'med': _med.text.trim().isEmpty ? null : _med.text.trim(),
      'event': _event.text.trim().isEmpty ? null : _event.text.trim(),
    };
    await ref
        .read(cxActionsProvider)
        .saveLog(
          existing: _e,
          day: _day,
          start: _at(_start),
          end: _at(_end),
          memberId: _member,
          members: _member == null && _also.isEmpty ? const [] : {?_member, ..._also}.toList(),
          isPrivate: _private && (_member != null || _also.isNotEmpty),
          fields: fields,
          note: _note.text,
        );
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final ok = await PrismDialog.confirm(
      context: context,
      title: tr(context, 'Delete this log?', '¿Eliminar este registro?'),
      message: tr(
        context,
        'Only this log is removed. Other logs and the shared day record stay.',
        'Solo se elimina este registro. Los demás y el registro compartido del día se mantienen.',
      ),
      confirmLabel: tr(context, 'Delete', 'Eliminar'),
      cancelLabel: tr(context, 'Cancel', 'Cancelar'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    await ref.read(cxActionsProvider).deleteLog(_e!);
    if (mounted) Navigator.of(context).pop();
  }

  Widget _section(String key, String title, Widget child, {IconData? icon}) {
    final k = _keys[key] ??= GlobalKey();
    return KeyedSubtree(
      key: k,
      child: CxSection(title: title, icon: icon, child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final s = ref.watch(cxSettingsProvider);
    final cats = s.categories;
    final members = ref.watch(allMembersProvider).value ?? const <Member>[];
    final names = cxMemberNames(ref);
    final hiddenSym = s.hiddenSymptoms;
    final custom = ref.watch(cxCustomSymptomsProvider);
    final per = cxPeriodWord(context, s);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _e == null
                      ? tr(context, 'New log', 'Nuevo registro')
                      : tr(context, 'Edit log', 'Editar registro'),
                  style: t.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              if (_e != null)
                PrismIconButton(
                  icon: Icons.delete_outline,
                  tooltip: tr(context, 'Delete', 'Eliminar'),
                  onPressed: _delete,
                ),
              PrismButton(
                label: tr(context, 'Save', 'Guardar'),
                tone: PrismButtonTone.filled,
                enabled: !_saving,
                onPressed: _save,
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            controller: widget.scroll,
            padding: EdgeInsets.fromLTRB(16, 0, 16, 32 + MediaQuery.of(context).viewInsets.bottom),
            children: [
              // When and who.
              PrismSurface(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PrismListRow(
                      dense: true,
                      leading: const Icon(Icons.event_outlined),
                      title: Text(cxDate(context, _day, year: true)),
                      trailing: const Icon(Icons.edit_calendar_outlined, size: 18),
                      onTap: () async {
                        final d = await showPrismDatePicker(
                          context: context,
                          initialDate: _day,
                          firstDate: DateTime(2000),
                          lastDate: DateTime.now().add(const Duration(days: 1)),
                        );
                        if (d != null) setState(() => _day = cxDay(d));
                      },
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: PrismListRow(
                            dense: true,
                            leading: const Icon(Icons.schedule),
                            title: Text(
                              _start == null
                                  ? tr(context, 'Start time', 'Hora inicio')
                                  : _start!.format(context),
                            ),
                            onTap: () async {
                              final v = await showPrismTimePicker(
                                context: context,
                                initialTime: _start ?? TimeOfDay.now(),
                              );
                              if (v != null) setState(() => _start = v);
                            },
                          ),
                        ),
                        Expanded(
                          child: PrismListRow(
                            dense: true,
                            title: Text(
                              _end == null ? tr(context, 'End time', 'Hora fin') : _end!.format(context),
                            ),
                            onTap: () async {
                              final v = await showPrismTimePicker(
                                context: context,
                                initialTime: _end ?? TimeOfDay.now(),
                              );
                              if (v != null) setState(() => _end = v);
                            },
                          ),
                        ),
                        if (_start != null || _end != null)
                          PrismIconButton(
                            icon: Icons.close,
                            tooltip: tr(context, 'Clear times', 'Quitar horas'),
                            onPressed: () => setState(() => _start = _end = null),
                          ),
                      ],
                    ),
                    if (members.isNotEmpty) ...[
                      TrackerMemberPicker(
                        label: tr(context, 'Whose experience is this?', '¿De quién es esta experiencia?'),
                        noneLabel: tr(context, 'Shared / unattributed', 'Compartido / sin atribuir'),
                        value: _member,
                        onChanged: (v) => setState(() => _member = v),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          for (final m in _also)
                            PrismChip(
                              label: names[m] ?? m,
                              selected: true,
                              onTap: () => setState(() => _also.remove(m)),
                            ),
                          PrismChip(
                            label: tr(context, 'Others contributing…', 'Otros que aportan…'),
                            selected: false,
                            avatar: const Icon(Icons.group_add_outlined, size: 16),
                            onTap: () async {
                              final picked = await MemberSearchSheet.showMulti(
                                context,
                                members: ref.read(activeMembersProvider).value ?? const [],
                                termPlural: tr(context, 'headmates', 'integrantes'),
                                initialSelected: _also.toSet(),
                                allowEmptySelection: true,
                              );
                              if (picked != null) {
                                setState(() => _also = picked.where((m) => m != _member).toList());
                              }
                            },
                          ),
                        ],
                      ),
                      PrismSwitchRow(
                        title: tr(context, 'Private', 'Privado'),
                        subtitle: _member == null && _also.isEmpty
                            ? tr(context, 'Choose who this belongs to first.', 'Elige primero de quién es.')
                            : tr(
                                context,
                                'Only the headmates on this log can see it while fronting.',
                                'Solo lo ven las integrantes de este registro cuando están al frente.',
                              ),
                        value: _private && (_member != null || _also.isNotEmpty),
                        enabled: _member != null || _also.isNotEmpty,
                        onChanged: (v) => setState(() => _private = v),
                      ),
                    ],
                  ],
                ),
              ),
              if (cats.contains('flow'))
                _section(
                  'flow',
                  tr(context, 'Bleeding', 'Sangrado'),
                  icon: Icons.water_drop_outlined,
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (var f = 0; f <= 4; f++)
                            PrismChip(
                              label: cxFlowLabel(context, f),
                              selected: _flow == f,
                              avatar: f == 0 ? null : CxFlowDrops(flow: f, size: 12),
                              onTap: () => setState(() => _flow = _flow == f ? null : f),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      PrismTextField(
                        controller: _flowDesc,
                        labelText: tr(
                          context,
                          'Describe it in your own words (optional)',
                          'Descríbelo a tu manera (opcional)',
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        tr(
                          context,
                          'Add another log with a time for changes through the day. Bleeding is part of the shared $per record.',
                          'Añade otro registro con hora para cambios durante el día. El sangrado forma parte del registro compartido del $per.',
                        ),
                        style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              if (cats.contains('symptoms'))
                _section(
                  'symptoms',
                  tr(context, 'Physical symptoms', 'Síntomas físicos'),
                  icon: Icons.healing_outlined,
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final c in cxSymptomCategories)
                        if (c.key != 'legacy_mood' || c.symptoms.keys.any(_sym.containsKey))
                          _SymptomGroup(
                            title: cxL(context, c.label),
                            open: _openCategory == c.key || c.symptoms.keys.any(_sym.containsKey),
                            onToggle: () =>
                                setState(() => _openCategory = _openCategory == c.key ? null : c.key),
                            count: c.symptoms.keys.where(_sym.containsKey).length,
                            children: [
                              for (final e in c.symptoms.entries)
                                if (!hiddenSym.contains(e.key) || _sym.containsKey(e.key))
                                  _symptomTile(e.key, cxL(context, e.value)),
                            ],
                          ),
                      _SymptomGroup(
                        title: tr(context, 'Your own', 'Propios'),
                        open: _openCategory == 'custom' || custom.any((c) => _sym.containsKey(c.title)),
                        onToggle: () =>
                            setState(() => _openCategory = _openCategory == 'custom' ? null : 'custom'),
                        count: custom.where((c) => _sym.containsKey(c.title)).length,
                        children: [
                          for (final c in custom) _symptomTile(c.title, c.title),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: PrismButton(
                              label: tr(context, 'Add a symptom', 'Añadir síntoma'),
                              icon: Icons.add,
                              onPressed: () async {
                                final name = await cxAsk(
                                  context,
                                  tr(context, 'Symptom name', 'Nombre del síntoma'),
                                );
                                if (name != null && name.trim().isNotEmpty) {
                                  await ref.read(cxActionsProvider).addCustomSymptom(name);
                                  setState(() => _sym[name.trim()] = 1);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: PrismButton(
                          label: tr(context, 'Use the Health body map', 'Usar el mapa corporal de Salud'),
                          icon: Icons.accessibility_new,
                          onPressed: () => showHealthLog(context),
                        ),
                      ),
                    ],
                  ),
                ),
              if (cats.contains('feelings'))
                _section(
                  'feelings',
                  tr(context, 'Feelings & thinking', 'Emociones y mente'),
                  icon: Icons.psychology_outlined,
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          PrismButton(
                            label: tr(context, 'Mood check-in', 'Registro de ánimo'),
                            icon: Icons.mood,
                            onPressed: () => showMoodCheckIn(
                              context,
                              memberId: _member,
                              at: _at(_start) ?? _day.add(const Duration(hours: 12)),
                            ),
                          ),
                          PrismButton(
                            label: tr(context, 'Log dissociation', 'Registrar disociación'),
                            icon: Icons.blur_on,
                            onPressed: () => showDxLog(context),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        tr(
                          context,
                          'Mood and dissociation are saved in their own features and show up on this day.',
                          'El ánimo y la disociación se guardan en sus funciones y aparecen en este día.',
                        ),
                        style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: 10),
                      for (final f in cxFeelings.entries)
                        CxScale(
                          label: cxL(context, f.value),
                          value: _feel[f.key],
                          onChanged: (v) =>
                              setState(() => v == null ? _feel.remove(f.key) : _feel[f.key] = v),
                          low: cxPositiveFeelings.contains(f.key)
                              ? tr(context, 'low', 'baja')
                              : tr(context, 'none', 'nada'),
                          high: cxPositiveFeelings.contains(f.key)
                              ? tr(context, 'high', 'alta')
                              : tr(context, 'a lot', 'mucho'),
                        ),
                    ],
                  ),
                ),
              if (cats.contains('sleep'))
                _section(
                  'sleep',
                  tr(context, 'Sleep quality', 'Calidad del sueño'),
                  icon: Icons.bedtime_outlined,
                  CxScale(
                    label: tr(context, 'How was last night?', '¿Qué tal anoche?'),
                    value: _sleepQ,
                    onChanged: (v) => setState(() => _sleepQ = v),
                    low: tr(context, 'poor', 'malo'),
                    high: tr(context, 'good', 'bueno'),
                  ),
                ),
              if (cats.contains('hydration'))
                _section(
                  'hydration',
                  tr(context, 'Hydration', 'Hidratación'),
                  icon: Icons.local_drink_outlined,
                  Row(
                    children: [
                      PrismIconButton(
                        icon: Icons.remove,
                        tooltip: tr(context, 'Less', 'Menos'),
                        onPressed: () => setState(
                          () => _water = ((_water ?? 0) - 1).clamp(0, 40) == 0 ? null : (_water ?? 0) - 1,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          _water == null
                              ? tr(context, 'Not logged', 'Sin registrar')
                              : tr(context, '$_water drinks', '$_water bebidas'),
                          textAlign: TextAlign.center,
                          style: t.textTheme.titleMedium,
                        ),
                      ),
                      PrismIconButton(
                        icon: Icons.add,
                        tooltip: tr(context, 'More', 'Más'),
                        onPressed: () => setState(() => _water = ((_water ?? 0) + 1).clamp(0, 40)),
                      ),
                    ],
                  ),
                ),
              if (cats.contains('appetite'))
                _section(
                  'appetite',
                  tr(context, 'Appetite', 'Apetito'),
                  icon: Icons.restaurant_outlined,
                  CxChoice<String>(
                    options: [
                      ('less', tr(context, 'Less than usual', 'Menos de lo normal')),
                      ('usual', tr(context, 'Usual', 'Normal')),
                      ('more', tr(context, 'More than usual', 'Más de lo normal')),
                      ('changed', tr(context, 'Different cravings', 'Antojos distintos')),
                    ],
                    value: _appetite,
                    onChanged: (v) => setState(() => _appetite = v),
                  ),
                ),
              if (cats.contains('medication'))
                _section(
                  'medication',
                  tr(context, 'Medication', 'Medicación'),
                  icon: Icons.medication_outlined,
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      PrismTextField(
                        controller: _med,
                        labelText: tr(context, 'What and how much (optional)', 'Qué y cuánto (opcional)'),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        tr(
                          context,
                          'Doses recorded in Health → Medications also appear on this day.',
                          'Las dosis registradas en Salud → Medicación también aparecen en este día.',
                        ),
                        style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              if (cats.contains('temperature'))
                _section(
                  'temperature',
                  tr(context, 'Temperature', 'Temperatura'),
                  icon: Icons.thermostat_outlined,
                  PrismTextField(
                    controller: _temp,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    labelText: tr(context, 'Temperature (°${s.tempUnit})', 'Temperatura (°${s.tempUnit})'),
                  ),
                ),
              if (cats.contains('activity'))
                _section(
                  'activity',
                  tr(context, 'Physical activity', 'Actividad física'),
                  icon: Icons.directions_walk,
                  PrismTextField(
                    controller: _activity,
                    keyboardType: TextInputType.number,
                    labelText: tr(
                      context,
                      'Minutes of movement (optional)',
                      'Minutos de movimiento (opcional)',
                    ),
                  ),
                ),
              if (cats.contains('functioning'))
                _section(
                  'functioning',
                  tr(context, 'Daily functioning', 'Funcionamiento diario'),
                  icon: Icons.checklist,
                  CxScale(
                    label: tr(context, 'How manageable was today?', '¿Qué tan llevadero fue hoy?'),
                    value: _func,
                    onChanged: (v) => setState(() => _func = v),
                    low: tr(context, 'very hard', 'muy difícil'),
                    high: tr(context, 'easy', 'fácil'),
                  ),
                ),
              if (cats.contains('care'))
                _section(
                  'care',
                  tr(context, 'Personal care', 'Autocuidado'),
                  icon: Icons.spa_outlined,
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final c in cxCareOptions.entries)
                        PrismChip(
                          label: cxL(context, c.value),
                          selected: _care.contains(c.key),
                          onTap: () =>
                              setState(() => _care.contains(c.key) ? _care.remove(c.key) : _care.add(c.key)),
                        ),
                    ],
                  ),
                ),
              if (cats.contains('discomfort'))
                _section(
                  'discomfort',
                  tr(context, 'General discomfort', 'Malestar general'),
                  icon: Icons.sentiment_dissatisfied_outlined,
                  CxScale(
                    label: tr(context, 'Overall discomfort', 'Malestar general'),
                    value: _discomfort,
                    min: 0,
                    max: 10,
                    onChanged: (v) => setState(() => _discomfort = v),
                    low: tr(context, 'none', 'nada'),
                    high: tr(context, 'worst', 'máximo'),
                  ),
                ),
              if (cats.contains('observations'))
                _section(
                  'observations',
                  tr(context, 'Observations & events', 'Observaciones y eventos'),
                  icon: Icons.edit_note,
                  Column(
                    children: [
                      PrismTextField(
                        controller: _obs,
                        labelText: tr(context, 'Something you noticed', 'Algo que notaste'),
                      ),
                      const SizedBox(height: 8),
                      PrismTextField(
                        controller: _event,
                        labelText: tr(
                          context,
                          'Calendar event (shows on the calendar)',
                          'Evento (aparece en el calendario)',
                        ),
                      ),
                    ],
                  ),
                ),
              _section(
                'note',
                tr(context, 'Note', 'Nota'),
                icon: Icons.notes,
                PrismTextField(
                  controller: _note,
                  maxLines: 4,
                  labelText: tr(context, 'Anything else', 'Algo más'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _symptomTile(String key, String label) {
    final t = Theme.of(context);
    final on = _sym.containsKey(key);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PrismChip(
            label: label,
            selected: on,
            onTap: () => setState(() {
              if (on) {
                _sym.remove(key);
                _symMin.remove(key);
                _symAreas.remove(key);
              } else {
                _sym[key] = 1;
              }
            }),
          ),
          if (on)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 0, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      for (final sv in cxSeverity.entries)
                        PrismChip(
                          label: cxL(context, sv.value),
                          selected: _sym[key] == sv.key,
                          onTap: () => setState(() => _sym[key] = sv.key),
                        ),
                      PrismChip(
                        label: _symMin[key] == null
                            ? tr(context, 'How long?', '¿Cuánto duró?')
                            : _fmtMin(context, _symMin[key]!),
                        selected: _symMin[key] != null,
                        avatar: const Icon(Icons.timer_outlined, size: 14),
                        onTap: () async {
                          final v = await _askMinutes(context, _symMin[key]);
                          setState(() => v == null ? _symMin.remove(key) : _symMin[key] = v);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(tr(context, 'Where?', '¿Dónde?'), style: t.textTheme.labelSmall),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      for (final a in cxBodyAreas.entries)
                        PrismChip(
                          label: cxL(context, a.value),
                          selected: _symAreas[key]?.contains(a.key) ?? false,
                          onTap: () => setState(() {
                            final s = _symAreas[key] ??= {};
                            if (!s.remove(a.key)) s.add(a.key);
                          }),
                        ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

String _fmtMin(BuildContext c, int m) => m >= 60
    ? tr(
        c,
        '${m ~/ 60}h ${m % 60 == 0 ? '' : '${m % 60}m'}',
        '${m ~/ 60} h ${m % 60 == 0 ? '' : '${m % 60} min'}',
      ).trim()
    : tr(c, '$m min', '$m min');

Future<int?> _askMinutes(BuildContext context, int? current) async {
  final v = await cxAsk(context, tr(context, 'Minutes', 'Minutos'), initial: current?.toString() ?? '');
  final n = int.tryParse(v?.trim() ?? '');
  return n == null || n <= 0 ? null : n.clamp(1, 60 * 72);
}

class _SymptomGroup extends StatelessWidget {
  const _SymptomGroup({
    required this.title,
    required this.open,
    required this.onToggle,
    required this.count,
    required this.children,
  });
  final String title;
  final bool open;
  final VoidCallback onToggle;
  final int count;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PrismListRow(
          dense: true,
          title: Text(title, style: t.textTheme.titleSmall),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (count > 0)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Text(
                    '$count',
                    style: t.textTheme.labelLarge?.copyWith(color: t.colorScheme.primary),
                  ),
                ),
              Icon(open ? Icons.expand_less : Icons.expand_more),
            ],
          ),
          onTap: onToggle,
        ),
        PrismReveal(open: open, child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
          )),
      ],
    );
  }
}

// ─────────────────────────────── Day record ──────────────────────────────

/// Everything recorded on [day]: the shared bleeding level, every cycle
/// log, estimates (clearly marked), and what Mood, Dissociation, Health,
/// Medications, Appointments and Sleep have for that day.
Future<void> showCxDay(BuildContext context, DateTime day) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => CxDaySheet(day: cxDay(day), scroll: scroll),
);

class CxDaySheet extends ConsumerWidget {
  const CxDaySheet({super.key, required this.day, required this.scroll});
  final DateTime day;
  final ScrollController scroll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final key = CycleStats.dateKey(day);
    final s = ref.watch(cxSettingsProvider);
    final entry = ref.watch(cycleEntriesByDateProvider)[key];
    final logs = [
      for (final l in ref.watch(cxLogsProvider))
        if (l.date == key) l,
    ]..sort((a, b) => (a.start ?? a.record.createdAt).compareTo(b.start ?? b.record.createdAt));
    final f = ref.watch(cxForecastProvider);
    final cycles = ref.watch(cxCyclesProvider);
    final starts = [for (final c in cycles) c.start];
    final cd = cycleDayOnDay(day, starts);
    final phases = ref.watch(cxPhasesProvider(cxLang(context)));
    final phase = cxPhaseFor(cd, phases);
    final names = cxMemberNames(ref);
    final moods = [
      for (final m in ref.watch(moodEntriesProvider).value ?? const <MoodEntry>[])
        if (cxDay(m.recordedAt.toLocal()) == day) m,
    ];
    final dx = [
      for (final e in ref.watch(dxEntriesProvider))
        if (e.start != null && cxDay(e.start!.toLocal()) == day) e,
    ];
    final meds = ref.watch(medicationsProvider);
    final medEvents = [
      for (final e in ref.watch(medEventsProvider))
        if (cxDay(e.at) == day) e,
    ];
    final appts = appointmentsOn(ref.watch(appointmentsProvider), day);
    final health = [
      for (final r in ref.watch(visibleHealthRecordsProvider).value ?? const <TrackerRecord>[])
        if (r.kind == TrackerKind.healthCheckin && cxDay((r.occurredAt ?? r.createdAt).toLocal()) == day) r,
    ];
    final nights = [
      for (final n in ref.watch(sleepNightsProvider).value ?? const [])
        if (n.end != null && cxDay(n.end!) == day) n,
    ];
    final hidden = ref
        .watch(cxAllLogsProvider)
        .where((l) => l.date == key && !l.visibleTo(ref.watch(cxViewerProvider)))
        .length;
    final flow = entry?.flow ?? 0;
    final future = day.isAfter(cxDay(DateTime.now()));
    final per = cxPeriodWord(context, s);

    Widget estimate(String text, IconData icon) => Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Icon(icon, size: 16, color: t.colorScheme.onSurfaceVariant),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: t.textTheme.bodySmall)),
        ],
      ),
    );

    return ListView(
      controller: scroll,
      padding: EdgeInsets.fromLTRB(16, 4, 16, 32 + MediaQuery.of(context).padding.bottom),
      children: [
        Text(
          cxDate(context, day, year: true),
          style: t.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
        if (cd != null)
          Text(
            [
              tr(
                context,
                '${cxCap(cxCycleWord(context, s))} day $cd',
                'Día $cd del ${cxCycleWord(context, s)}',
              ),
              if (phase != null)
                tr(context, '${phase.name} phase (estimated)', 'Fase ${phase.name} (estimada)'),
            ].join(' · '),
            style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant),
          ),
        const SizedBox(height: 12),
        if (!future)
          PrismSurface(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        tr(context, 'Bleeding (shared record)', 'Sangrado (registro compartido)'),
                        style: t.textTheme.titleSmall,
                      ),
                    ),
                    Icon(Icons.edit_outlined, size: 16, color: t.colorScheme.onSurfaceVariant),
                    const SizedBox(width: 4),
                    Text(tr(context, 'Recorded', 'Registrado'), style: t.textTheme.labelSmall),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (var i = 0; i <= 4; i++)
                      PrismChip(
                        label: cxFlowLabel(context, i),
                        selected: flow == i,
                        avatar: i == 0 ? null : CxFlowDrops(flow: i, size: 12),
                        onTap: () => ref.read(cxActionsProvider).setDayFlow(day, i),
                      ),
                  ],
                ),
                if (entry?.note != null) ...[
                  const SizedBox(height: 8),
                  Text(entry!.note!, style: t.textTheme.bodyMedium),
                ],
              ],
            ),
          ),
        if (f.estimatedPeriodOn(day) || f.fertileOn(day) || f.ovulationOn(day))
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: PrismSurface(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr(context, 'Estimates — not recorded events', 'Estimaciones, no eventos registrados'),
                    style: t.textTheme.labelLarge,
                  ),
                  const SizedBox(height: 6),
                  if (f.estimatedPeriodOn(day))
                    estimate(
                      tr(context, 'Estimated $per day', 'Día de $per estimado'),
                      Icons.water_drop_outlined,
                    ),
                  if (s.fertile && f.fertileOn(day))
                    estimate(
                      tr(
                        context,
                        'Inside the estimated fertile window',
                        'Dentro de la ventana fértil estimada',
                      ),
                      Icons.eco_outlined,
                    ),
                  if (s.fertile && f.ovulationOn(day))
                    estimate(
                      tr(
                        context,
                        'Estimated ovulation (calendar estimate)',
                        'Ovulación estimada (calendario)',
                      ),
                      Icons.radio_button_checked,
                    ),
                ],
              ),
            ),
          ),
        CxSection(
          title: tr(context, 'Logs', 'Registros'),
          icon: Icons.list_alt,
          trailing: PrismButton(
            label: tr(context, 'Add', 'Añadir'),
            icon: Icons.add,
            onPressed: () => showCxLog(context, day: day),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (logs.isEmpty)
                Text(
                  tr(context, 'No logs for this day yet.', 'Aún no hay registros para este día.'),
                  style: t.textTheme.bodySmall,
                ),
              for (final l in logs)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: CxLogTile(
                    log: l,
                    names: names,
                    onTap: () => showCxLog(context, editing: l),
                  ),
                ),
              if (hidden > 0)
                Text(
                  tr(context, '$hidden private log(s) not shown.', '$hidden registro(s) privado(s) ocultos.'),
                  style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
                ),
            ],
          ),
        ),
        CxSection(
          title: tr(context, 'Elsewhere in Prism', 'En otras partes de Prism'),
          icon: Icons.hub_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final m in moods)
                PrismListRow(
                  dense: true,
                  leading: const Icon(Icons.mood),
                  title: Text(tr(context, 'Mood ${m.mood}/5', 'Ánimo ${m.mood}/5')),
                  subtitle: Text(
                    [
                      DateFormat.jm().format(m.recordedAt.toLocal()),
                      if (m.memberId != null) names[m.memberId] ?? '',
                      ...m.emotions.take(3),
                    ].where((x) => x.isNotEmpty).join(' · '),
                  ),
                  onTap: () => showMoodCheckIn(context, editing: m),
                ),
              for (final e in dx)
                PrismListRow(
                  dense: true,
                  leading: const Icon(Icons.blur_on),
                  title: Text(tr(context, 'Dissociation log', 'Registro de disociación')),
                  subtitle: Text(DateFormat.jm().format(e.start!.toLocal())),
                  onTap: () => showDxEntry(context, e.id),
                ),
              for (final e in medEvents)
                PrismListRow(
                  dense: true,
                  leading: const Icon(Icons.medication_outlined),
                  title: Text(
                    meds.where((m) => m.id == e.medId).firstOrNull?.name ??
                        tr(context, 'Medication', 'Medicación'),
                  ),
                  subtitle: Text('${DateFormat.jm().format(e.at)} · ${e.status}'),
                ),
              for (final a in appts)
                PrismListRow(
                  dense: true,
                  leading: const Icon(Icons.event_available_outlined),
                  title: Text(a.title.isEmpty ? tr(context, 'Appointment', 'Cita') : a.title),
                  subtitle: Text(DateFormat.jm().format(a.start)),
                ),
              for (final n in nights)
                PrismListRow(
                  dense: true,
                  leading: const Icon(Icons.bedtime_outlined),
                  title: Text(
                    tr(
                      context,
                      'Slept ${n.asleep.inHours}h ${n.asleep.inMinutes % 60}m',
                      'Durmió ${n.asleep.inHours} h ${n.asleep.inMinutes % 60} min',
                    ),
                  ),
                  subtitle: n.quality == null
                      ? null
                      : Text(tr(context, 'Quality ${n.quality}/5', 'Calidad ${n.quality}/5')),
                ),
              for (final r in health)
                PrismListRow(
                  dense: true,
                  leading: const Icon(Icons.monitor_heart_outlined),
                  title: Text(r.title.isEmpty ? tr(context, 'Health log', 'Registro de salud') : r.title),
                  subtitle: Text(DateFormat.jm().format((r.occurredAt ?? r.createdAt).toLocal())),
                  onTap: () => showHealthLog(context, existing: r),
                ),
              if (moods.isEmpty &&
                  dx.isEmpty &&
                  medEvents.isEmpty &&
                  appts.isEmpty &&
                  nights.isEmpty &&
                  health.isEmpty)
                Text(
                  tr(
                    context,
                    'Nothing from other features on this day.',
                    'Nada de otras funciones este día.',
                  ),
                  style: t.textTheme.bodySmall,
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            PrismButton(
              label: tr(context, 'Body signs', 'Señales del cuerpo'),
              icon: Icons.thermostat_outlined,
              onPressed: () => showCxSigns(context, day),
            ),
            PrismButton(
              label: tr(context, 'Day note', 'Nota del día'),
              icon: Icons.sticky_note_2_outlined,
              onPressed: () async {
                final v = await cxAsk(
                  context,
                  tr(context, 'Day note (shared)', 'Nota del día (compartida)'),
                  initial: entry?.note ?? '',
                );
                if (v != null) await ref.read(cxActionsProvider).setDayFlow(day, entry?.flow ?? 0, note: v);
              },
            ),
            PrismButton(
              label: tr(context, 'Mood check-in', 'Registro de ánimo'),
              icon: Icons.mood,
              onPressed: () => showMoodCheckIn(context, at: day.add(const Duration(hours: 12))),
            ),
            PrismButton(
              label: tr(context, 'Health log', 'Registro de salud'),
              icon: Icons.accessibility_new,
              onPressed: () => showHealthLog(context),
            ),
          ],
        ),
      ],
    );
  }
}

int? cycleDayOnDay(DateTime day, List<DateTime> starts) {
  DateTime? last;
  for (final s in starts) {
    if (!s.isAfter(day)) last = s;
  }
  if (last == null) return null;
  final n = cxDaysBetween(last, day) + 1;
  return n > 90 ? null : n;
}

/// A compact summary of one log.
class CxLogTile extends StatelessWidget {
  const CxLogTile({super.key, required this.log, required this.names, this.onTap, this.showDate = false});
  final CxLog log;
  final Map<String, String> names;
  final VoidCallback? onTap;
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final parts = <String>[
      if (log.flow != null) cxFlowLabel(context, log.flow!),
      for (final e in log.symptoms.entries)
        '${cxSymptomLabels[e.key] == null ? e.key : cxL(context, cxSymptomLabels[e.key]!)} (${cxL(context, cxSeverity[e.value] ?? cxSeverity[1]!)})',
      for (final e in log.feelings.entries)
        '${cxFeelings[e.key] == null ? e.key : cxL(context, cxFeelings[e.key]!)} ${e.value}/5',
      if (log.sleepQuality != null) tr(context, 'Sleep ${log.sleepQuality}/5', 'Sueño ${log.sleepQuality}/5'),
      if (log.water != null) tr(context, '${log.water} drinks', '${log.water} bebidas'),
      if (log.discomfort != null)
        tr(context, 'Discomfort ${log.discomfort}/10', 'Malestar ${log.discomfort}/10'),
      if (log.event != null) '${tr(context, 'Event', 'Evento')}: ${log.event}',
      ?log.observation,
    ];
    final who = log.members.map((m) => names[m] ?? '?').join(', ');
    final when = [
      if (showDate) cxDate(context, log.day),
      if (log.start != null) DateFormat.jm().format(log.start!),
      if (log.end != null) '– ${DateFormat.jm().format(log.end!)}',
    ].join(' ');
    return PrismSurface(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (log.flow != null && log.flow! > 0) ...[
                CxFlowDrops(flow: log.flow!, size: 12),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(
                  who.isEmpty ? tr(context, 'Shared', 'Compartido') : who,
                  style: t.textTheme.titleSmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (log.isPrivate) Icon(Icons.lock_outline, size: 14, color: t.colorScheme.onSurfaceVariant),
              if (when.isNotEmpty) ...[
                const SizedBox(width: 6),
                Text(when, style: t.textTheme.labelSmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
              ],
            ],
          ),
          if (parts.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              parts.join(' · '),
              style: t.textTheme.bodySmall,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          if (log.note != null) ...[
            const SizedBox(height: 4),
            Text(
              log.note!,
              style: t.textTheme.bodySmall?.copyWith(fontStyle: FontStyle.italic),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }
}

/// Body signs for a day (temperature, cervical fluid, tests…), using the
/// existing per-day wellness record.
Future<void> showCxSigns(BuildContext context, DateTime day) => PrismSheet.show<void>(
  context: context,
  title: tr(context, 'Body signs', 'Señales del cuerpo'),
  builder: (_) => _SignsSheet(day: day),
);

class _SignsSheet extends ConsumerStatefulWidget {
  const _SignsSheet({required this.day});
  final DateTime day;
  @override
  ConsumerState<_SignsSheet> createState() => _SignsSheetState();
}

class _SignsSheetState extends ConsumerState<_SignsSheet> {
  late final _c = CycleWellnessController()
    ..load(
      (ref.read(trackerKindProvider(TrackerKind.cycleWellness)).value ?? const <TrackerRecord>[])
          .where((w) => w.title == CycleStats.dateKey(widget.day))
          .firstOrNull,
    );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
    child: SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CycleWellnessSection(day: widget.day, controller: _c),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: PrismButton(
              label: tr(context, 'Save', 'Guardar'),
              tone: PrismButtonTone.filled,
              onPressed: () async {
                if (!_c.valid) return;
                await _c.save(ref.read(trackerNotifierProvider.notifier), widget.day);
                if (context.mounted) Navigator.of(context).pop();
              },
            ),
          ),
        ],
      ),
    ),
  );
}
