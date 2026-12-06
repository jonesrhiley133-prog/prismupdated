import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:uuid/uuid.dart';

import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/health/health_log_sheet.dart';
import 'package:prism_plurality/features/health/health_model.dart';
import 'package:prism_plurality/features/health/health_widgets.dart';
import 'package:prism_plurality/features/health/hub/health_hub_data.dart';
import 'package:prism_plurality/features/health/hub/health_templates.dart';
import 'package:prism_plurality/features/health/symptom_catalog.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';

IconData templateIcon(String name) => switch (name) {
  'barbell' => PhosphorIcons.barbell(),
  'battery' => PhosphorIcons.batteryMedium(),
  'bone' => PhosphorIcons.bone(),
  'bowl' => PhosphorIcons.bowlFood(),
  'brain' => PhosphorIcons.brain(),
  'cloud' => PhosphorIcons.cloud(),
  'drop' => PhosphorIcons.drop(),
  'ear' => PhosphorIcons.ear(),
  'firstAid' => PhosphorIcons.firstAid(),
  'flower' => PhosphorIcons.flower(),
  'hand' => PhosphorIcons.hand(),
  'heart' => PhosphorIcons.heart(),
  'leaf' => PhosphorIcons.leaf(),
  'lightning' => PhosphorIcons.lightning(),
  'moon' => PhosphorIcons.moon(),
  'moonStars' => PhosphorIcons.moonStars(),
  'person' => PhosphorIcons.person(),
  'pill' => PhosphorIcons.pill(),
  'plus' => PhosphorIcons.plus(),
  'pulse' => PhosphorIcons.pulse(),
  'sun' => PhosphorIcons.sun(),
  'thermometer' => PhosphorIcons.thermometer(),
  'tooth' => PhosphorIcons.tooth(),
  'wind' => PhosphorIcons.wind(),
  _ => PhosphorIcons.clipboardText(),
};

const templateIconNames = ['clipboard', 'heart', 'pulse', 'lightning', 'brain', 'moon', 'sun', 'drop', 'pill', 'thermometer', 'bone', 'tooth', 'ear', 'wind', 'leaf', 'flower', 'person', 'firstAid', 'battery', 'bowl'];

Attribution _defaultWho(String? viewer) => viewer == null ? const Attribution(scope: HealthScope.unsure) : Attribution(subjects: [viewer], author: viewer);

// ───────────────────────────── Quick log ─────────────────────────────

/// Quick mode: a few taps. Pick symptoms, an optional severity and note.
/// "Add detail" opens the full (Detailed) log with what was chosen.
Future<void> showQuickHealthLog(BuildContext context) => PrismSheet.show<void>(
  context: context,
  title: healthEs(context) ? 'Registro rápido' : 'Quick log',
  builder: (ctx) => const _QuickLog(),
);

class _QuickLog extends ConsumerStatefulWidget {
  const _QuickLog();
  @override
  ConsumerState<_QuickLog> createState() => _QuickLogState();
}

class _QuickLogState extends ConsumerState<_QuickLog> {
  final _q = TextEditingController();
  final _note = TextEditingController();
  final List<SymptomTerm> _picked = [];
  Severity? _severity;
  late Attribution _who = _defaultWho(ref.read(healthViewerProvider));
  bool _saving = false;

  @override
  void dispose() {
    _q.dispose();
    _note.dispose();
    super.dispose();
  }

  List<SymptomTerm> _recent() {
    final recs = ref.read(visibleHealthRecordsProvider).value ?? const [];
    final counts = <String, int>{};
    for (final r in recs) {
      if (r.kind != 'health.checkin') continue;
      for (final s in r.symptoms) {
        if (s.termId != null) counts[s.termId!] = (counts[s.termId!] ?? 0) + 1;
      }
    }
    final ids = counts.keys.toList()..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    return [for (final id in ids.take(8)) ?symptomById[id]];
  }

  Future<void> _save() async {
    if (_saving || (_picked.isEmpty && _note.text.trim().isEmpty)) return;
    setState(() => _saving = true);
    await ref.read(healthStoreProvider).saveCheckin(
      clientId: const Uuid().v4(),
      who: _who,
      symptoms: [for (final t in _picked) HealthSymptom(termId: t.id, label: t.label(healthEs(context)), category: t.category, severity: _severity)],
      quickText: _note.text,
      happenedAt: DateTime.now(),
    );
    if (mounted) {
      Navigator.of(context).pop();
      PrismToast.success(context, message: healthEs(context) ? 'Guardado' : 'Saved');
    }
  }

  @override
  Widget build(BuildContext context) {
    final es = healthEs(context);
    final theme = Theme.of(context);
    final q = _q.text.trim();
    final common = q.isEmpty ? {..._recent(), ...symptomCatalog.take(14)}.toList() : searchSymptoms(q, es).take(14).toList();
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HubSearchField(controller: _q, hint: es ? 'Buscar un síntoma' : 'Search a symptom', onChanged: (_) => setState(() {})),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final t in common)
                PrismChip(
                  label: t.label(es),
                  selected: _picked.any((p) => p.id == t.id),
                  onTap: () => setState(() => _picked.any((p) => p.id == t.id) ? _picked.removeWhere((p) => p.id == t.id) : _picked.add(t)),
                ),
              if (q.isNotEmpty && !common.any((t) => t.label(es).toLowerCase() == q.toLowerCase()))
                PrismChip(
                  label: es ? 'Añadir “$q”' : 'Add “$q”',
                  avatar: Icon(PhosphorIcons.plus(), size: 14),
                  selected: false,
                  onTap: () => setState(() {
                    _picked.add(SymptomTerm('custom:${q.toLowerCase()}', SymptomCategory.other, q, q));
                    _q.clear();
                  }),
                ),
            ],
          ),
          HealthFormLabel(es ? 'Intensidad' : 'Severity', optional: true),
          SeverityPicker(value: _severity, onChanged: (v) => setState(() => _severity = v)),
          HealthFormLabel(es ? 'Sobre quién' : 'Who this is about'),
          AttributionPicker(value: _who, onChanged: (v) => setState(() => _who = v)),
          HealthFormLabel(es ? 'Nota' : 'Note', optional: true),
          PrismTextField(controller: _note, minLines: 1, maxLines: 3, textCapitalization: TextCapitalization.sentences, onChanged: (_) => setState(() {})),
          const SizedBox(height: 14),
          Row(
            children: [
              PrismButton(
                label: es ? 'Más detalle' : 'Add detail',
                onPressed: () {
                  Navigator.of(context).pop();
                  showHealthLog(context);
                },
              ),
              const SizedBox(width: 8),
              Expanded(
                child: PrismButton(
                  label: es ? 'Guardar' : 'Save',
                  tone: PrismButtonTone.filled,
                  expanded: true,
                  enabled: _picked.isNotEmpty || _note.text.trim().isNotEmpty,
                  onPressed: _save,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(es ? 'Puedes añadir actualizaciones más tarde.' : 'You can add updates later.', textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

// ───────────────────────────── Template library ─────────────────────────────

/// Custom mode: the template library and studio.
Future<void> showTemplatePicker(BuildContext context) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _TemplateLibrary(scroll: scroll),
);

class _TemplateLibrary extends ConsumerStatefulWidget {
  const _TemplateLibrary({required this.scroll});
  final ScrollController scroll;
  @override
  ConsumerState<_TemplateLibrary> createState() => _TemplateLibraryState();
}

class _TemplateLibraryState extends ConsumerState<_TemplateLibrary> {
  final _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final es = healthEs(context);
    final theme = Theme.of(context);
    final viewer = ref.watch(healthViewerProvider);
    final all = ref.watch(logTemplatesProvider(viewer));
    final pinned = ref.watch(healthSettingsProvider).pinnedTemplates;
    final q = _q.text.trim().toLowerCase();
    final shown = [for (final t in all) if (q.isEmpty || t.title.toLowerCase().contains(q)) t];
    final pins = [for (final t in shown) if (pinned.contains(t.id)) t];
    final custom = [for (final t in shown) if (!t.builtIn && !pinned.contains(t.id)) t];
    final built = [for (final t in shown) if (t.builtIn && !pinned.contains(t.id)) t];

    Widget tile(LogTemplate t) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: HubInset(
        onTap: () => showTemplateLog(context, t),
        child: Row(
          children: [
            HubIconBadge(templateIcon(t.icon), size: 40),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                  Text(es ? '${t.fields.length} campos' : '${t.fields.length} fields', style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            IconButton(
              tooltip: pinned.contains(t.id) ? (es ? 'Desfijar' : 'Unpin') : (es ? 'Fijar' : 'Pin'),
              icon: Icon(pinned.contains(t.id) ? PhosphorIcons.pushPin(PhosphorIconsStyle.fill) : PhosphorIcons.pushPin(), size: 18),
              onPressed: () {
                final next = [...pinned];
                next.contains(t.id) ? next.remove(t.id) : next.add(t.id);
                ref.read(healthHubActionsProvider).updateSettings({'pinned': next});
              },
            ),
            IconButton(
              tooltip: t.builtIn ? (es ? 'Duplicar y editar' : 'Duplicate and edit') : (es ? 'Editar' : 'Edit'),
              icon: Icon(t.builtIn ? PhosphorIcons.copy() : PhosphorIcons.pencilSimple(), size: 18),
              onPressed: () => showTemplateStudio(context, base: t, editing: t.builtIn ? null : t),
            ),
          ],
        ),
      ),
    );

    return SafeArea(
      child: ListView(
        controller: widget.scroll,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Row(
            children: [
              Expanded(child: Text(es ? 'Plantillas' : 'Templates', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800))),
              IconButton(tooltip: es ? 'Importar' : 'Import', icon: Icon(PhosphorIcons.downloadSimple()), onPressed: () => _import(context)),
              IconButton(tooltip: es ? 'Nueva plantilla' : 'New template', icon: Icon(PhosphorIcons.plusCircle()), onPressed: () => showTemplateStudio(context)),
            ],
          ),
          HubSearchField(controller: _q, hint: es ? 'Buscar plantillas' : 'Search templates', onChanged: (_) => setState(() {})),
          if (pins.isNotEmpty) ...[HealthFormLabel(es ? 'Fijadas' : 'Pinned'), for (final t in pins) tile(t)],
          if (custom.isNotEmpty) ...[HealthFormLabel(es ? 'Mis plantillas' : 'My templates'), for (final t in custom) tile(t)],
          HealthFormLabel(es ? 'Incluidas' : 'Included'),
          for (final t in built) tile(t),
        ],
      ),
    );
  }

  Future<void> _import(BuildContext context) async {
    final es = healthEs(context);
    final data = await Clipboard.getData('text/plain');
    LogTemplate? t;
    try {
      final j = jsonDecode(data?.text ?? '');
      if (j is Map<String, dynamic>) t = LogTemplate.fromJson(j);
    } catch (_) {}
    if (!context.mounted) return;
    if (t == null) {
      PrismToast.error(context, message: es ? 'No hay una plantilla válida en el portapapeles.' : 'No valid template on the clipboard.');
      return;
    }
    await saveLogTemplate(ref, t);
    if (context.mounted) PrismToast.success(context, message: es ? 'Plantilla importada' : 'Template imported');
  }
}

// ───────────────────────────── Filling a template ─────────────────────────────

/// Logs an entry with [template]. Symptom answers become normal symptoms
/// (so they appear in the timeline, Body Map and exports); everything else
/// is kept with the entry as answers.
Future<void> showTemplateLog(BuildContext context, LogTemplate template) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _TemplateLog(scroll: scroll, template: template),
);

class _TemplateLog extends ConsumerStatefulWidget {
  const _TemplateLog({required this.scroll, required this.template});
  final ScrollController scroll;
  final LogTemplate template;
  @override
  ConsumerState<_TemplateLog> createState() => _TemplateLogState();
}

class _TemplateLogState extends ConsumerState<_TemplateLog> {
  late final Map<String, Object?> _a = {for (final f in widget.template.fields) if (f.defaultValue != null) f.id: f.defaultValue};
  final List<SymptomTerm> _symptoms = [];
  late Attribution _who = _defaultWho(ref.read(healthViewerProvider));
  bool _saving = false;

  bool get _valid => widget.template.fields.every((f) => !f.required || !f.visible(_a) || (f.type == TField.symptoms ? _symptoms.isNotEmpty : _a[f.id] != null && _a[f.id] != ''));

  Future<void> _save() async {
    if (_saving || !_valid) return;
    setState(() => _saving = true);
    final es = healthEs(context);
    final sev = Severity.values.where((s) => s.name == _a['severity']).firstOrNull;
    final rec = await ref.read(healthStoreProvider).saveCheckin(
      clientId: const Uuid().v4(),
      who: _who,
      symptoms: [for (final t in _symptoms) HealthSymptom(termId: t.id, label: t.label(es), category: t.category, severity: sev)],
      quickText: _a['notes'] as String?,
      happenedAt: DateTime.now(),
    );
    final answers = {
      for (final f in widget.template.fields)
        if (f.visible(_a) && f.type != TField.symptoms && f.id != 'notes' && _a[f.id] != null) f.id: _a[f.id],
    };
    await ref.read(trackerNotifierProvider.notifier).save(rec.withFields({
      'template': widget.template.id,
      'templateTitle': widget.template.title,
      'answers': answers,
      'answerLabels': {for (final f in widget.template.fields) if (answers.containsKey(f.id)) f.id: f.label},
    }));
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final es = healthEs(context);
    final t = widget.template;
    return SafeArea(
      child: Column(
        children: [
          HealthSheetBar(title: t.title, canSave: _valid && !_saving, onSave: _save),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: ListView(
                  controller: widget.scroll,
                  padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.viewInsetsOf(context).bottom + 32),
                  children: [
                    HealthFormLabel(es ? 'Sobre quién' : 'Who this is about', top: 8),
                    AttributionPicker(value: _who, onChanged: (v) => setState(() => _who = v)),
                    for (final f in t.fields)
                      if (f.visible(_a)) _field(context, f),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _field(BuildContext context, TemplateField f) {
    final es = healthEs(context);
    final v = _a[f.id];
    void set(Object? x) => setState(() => _a[f.id] = x);
    final body = switch (f.type) {
      TField.symptoms => _SymptomField(category: f.category, picked: _symptoms, onChanged: () => setState(() {})),
      TField.severity => SeverityPicker(value: Severity.values.where((s) => s.name == v).firstOrNull, onChanged: (s) => set(s?.name)),
      TField.choice => Wrap(spacing: 6, runSpacing: 6, children: [for (final o in f.options) PrismChip(label: o, selected: v == o, onTap: () => set(v == o ? null : o))]),
      TField.multi => Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final o in f.options)
            PrismChip(
              label: o,
              selected: (v as List?)?.contains(o) ?? false,
              onTap: () {
                final l = <String>[if (v is List) ...v.cast<String>()];
                l.contains(o) ? l.remove(o) : l.add(o);
                set(l.isEmpty ? null : l);
              },
            ),
        ],
      ),
      TField.slider => Row(
        children: [
          Expanded(
            child: Slider(
              value: ((v as num?) ?? f.min).toDouble().clamp(f.min.toDouble(), f.max.toDouble()),
              min: f.min.toDouble(),
              max: f.max.toDouble(),
              divisions: (f.max - f.min).toInt().clamp(1, 100),
              label: '${v ?? f.min}',
              onChanged: (x) => set(x.round()),
            ),
          ),
          SizedBox(width: 36, child: Text(v == null ? '—' : '$v', textAlign: TextAlign.end)),
        ],
      ),
      TField.rating => Wrap(
        spacing: 6,
        children: [for (var i = f.min.toInt(); i <= f.max.toInt(); i++) PrismChip(label: '$i', selected: v == i, onTap: () => set(v == i ? null : i))],
      ),
      TField.check => Align(alignment: Alignment.centerLeft, child: Checkbox(value: v == true, onChanged: (x) => set(x == true ? true : null))),
      TField.number => PrismTextField(
        initialValue: v?.toString(),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        hintText: f.unit,
        onChanged: (x) => set(num.tryParse(x.replaceAll(',', '.'))),
      ),
      TField.date => Align(
        alignment: Alignment.centerLeft,
        child: PrismButton(
          label: v == null ? (es ? 'Elegir fecha' : 'Pick a date') : (v as String).substring(0, 10),
          icon: PhosphorIcons.calendarBlank(),
          density: PrismControlDensity.compact,
          onPressed: () async {
            final d = await showPrismDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2000));
            if (d != null) set(d.toIso8601String());
          },
        ),
      ),
      TField.time => Align(
        alignment: Alignment.centerLeft,
        child: PrismButton(
          label: v == null ? (es ? 'Elegir hora' : 'Pick a time') : v as String,
          icon: PhosphorIcons.clock(),
          density: PrismControlDensity.compact,
          onPressed: () async {
            final t = await showPrismTimePicker(context: context, initialTime: TimeOfDay.now());
            if (t != null) set('${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
          },
        ),
      ),
      _ => PrismTextField(initialValue: v as String?, minLines: 1, maxLines: 5, textCapitalization: TextCapitalization.sentences, onChanged: (x) => set(x.trim().isEmpty ? null : x)),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [HealthFormLabel('${f.label}${f.unit != null && f.type != TField.number ? ' (${f.unit})' : ''}', optional: !f.required), body],
    );
  }
}

class _SymptomField extends StatefulWidget {
  const _SymptomField({required this.picked, required this.onChanged, this.category});
  final List<SymptomTerm> picked;
  final VoidCallback onChanged;
  final String? category;
  @override
  State<_SymptomField> createState() => _SymptomFieldState();
}

class _SymptomFieldState extends State<_SymptomField> {
  final _q = TextEditingController();
  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final es = healthEs(context);
    final cat = SymptomCategory.values.where((c) => c.name == widget.category).firstOrNull;
    final q = _q.text.trim();
    final list = q.isEmpty ? [for (final t in symptomCatalog) if (cat == null || t.category == cat) t].take(cat == null ? 14 : 30).toList() : searchSymptoms(q, es).take(14).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HubSearchField(controller: _q, hint: es ? 'Buscar o añadir' : 'Search or add', onChanged: (_) => setState(() {})),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final t in {...widget.picked, ...list})
              PrismChip(
                label: t.label(es),
                selected: widget.picked.any((p) => p.id == t.id),
                onTap: () {
                  widget.picked.any((p) => p.id == t.id) ? widget.picked.removeWhere((p) => p.id == t.id) : widget.picked.add(t);
                  widget.onChanged();
                },
              ),
            if (q.isNotEmpty)
              PrismChip(
                label: es ? 'Añadir “$q”' : 'Add “$q”',
                avatar: Icon(PhosphorIcons.plus(), size: 14),
                selected: false,
                onTap: () {
                  widget.picked.add(SymptomTerm('custom:${q.toLowerCase()}', cat ?? SymptomCategory.other, q, q));
                  _q.clear();
                  widget.onChanged();
                },
              ),
          ],
        ),
      ],
    );
  }
}

// ───────────────────────────── Template studio ─────────────────────────────

String fieldTypeLabel(String t, bool es) => switch (t) {
  TField.symptoms => es ? 'Síntomas' : 'Symptoms',
  TField.severity => es ? 'Intensidad' : 'Severity',
  TField.choice => es ? 'Una opción' : 'Single choice',
  TField.multi => es ? 'Varias opciones' : 'Multiple choice',
  TField.slider => es ? 'Deslizador' : 'Slider',
  TField.rating => es ? 'Valoración' : 'Rating',
  TField.check => es ? 'Casilla' : 'Checkbox',
  TField.number => es ? 'Número' : 'Number',
  TField.date => es ? 'Fecha' : 'Date',
  TField.time => es ? 'Hora' : 'Time',
  _ => es ? 'Texto' : 'Text',
};

/// Build or edit a template: title, icon, fields (type, options, required,
/// shown only if another answer matches) and who it is for.
Future<void> showTemplateStudio(BuildContext context, {LogTemplate? base, LogTemplate? editing}) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _Studio(scroll: scroll, base: base, editing: editing),
);

class _Studio extends ConsumerStatefulWidget {
  const _Studio({required this.scroll, this.base, this.editing});
  final ScrollController scroll;
  final LogTemplate? base;
  final LogTemplate? editing;
  @override
  ConsumerState<_Studio> createState() => _StudioState();
}

class _StudioState extends ConsumerState<_Studio> {
  late final _title = TextEditingController(text: widget.editing?.title ?? (widget.base == null ? '' : '${widget.base!.title} (copy)'));
  late String _icon = widget.base?.icon ?? 'clipboard';
  late List<TemplateField> _fields = [...?widget.base?.fields];
  late Set<String> _members = {...?widget.editing?.members};

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) return;
    final t = LogTemplate(id: widget.editing?.id ?? '', title: _title.text.trim(), icon: _icon, fields: _fields, builtIn: false, members: _members.toList());
    await saveLogTemplate(ref, t, editing: widget.editing?.record);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _editField([int? index]) async {
    final f = await PrismSheet.show<TemplateField>(
      context: context,
      title: index == null ? (healthEs(context) ? 'Nuevo campo' : 'New field') : (healthEs(context) ? 'Editar campo' : 'Edit field'),
      builder: (ctx) => _FieldForm(existing: index == null ? null : _fields[index], others: [for (final (i, x) in _fields.indexed) if (i != index) x]),
    );
    if (f == null) return;
    setState(() => index == null ? _fields = [..._fields, f] : _fields = ([..._fields]..[index] = f));
  }

  @override
  Widget build(BuildContext context) {
    final es = healthEs(context);
    final theme = Theme.of(context);
    final members = ref.watch(userVisibleMembersProvider).value ?? const <Member>[];
    final prefer = ref.watch(memberNamePreferDisplayProvider);
    return SafeArea(
      child: Column(
        children: [
          HealthSheetBar(title: es ? 'Estudio de plantillas' : 'Template studio', canSave: _title.text.trim().isNotEmpty, onSave: _save),
          Expanded(
            child: ListView(
              controller: widget.scroll,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
              children: [
                HealthFormLabel(es ? 'Nombre' : 'Name', top: 8),
                PrismTextField(controller: _title, textCapitalization: TextCapitalization.sentences, onChanged: (_) => setState(() {})),
                HealthFormLabel(es ? 'Icono' : 'Icon'),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final n in templateIconNames)
                      Semantics(
                        selected: _icon == n,
                        button: true,
                        label: n,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => setState(() => _icon = n),
                          child: Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(color: _icon == n ? theme.colorScheme.primaryContainer : theme.colorScheme.surfaceContainerHigh, borderRadius: BorderRadius.circular(12)),
                            child: Icon(templateIcon(n), size: 20),
                          ),
                        ),
                      ),
                  ],
                ),
                HealthFormLabel(es ? 'Campos' : 'Fields'),
                ReorderableListView(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  buildDefaultDragHandles: false,
                  onReorder: (a, b) => setState(() {
                    final f = _fields.removeAt(a);
                    _fields.insert(b > a ? b - 1 : b, f);
                  }),
                  children: [
                    for (final (i, f) in _fields.indexed)
                      Padding(
                        key: ValueKey('${f.id}-$i'),
                        padding: const EdgeInsets.only(bottom: 6),
                        child: HubInset(
                          onTap: () => _editField(i),
                          child: Row(
                            children: [
                              ReorderableDragStartListener(index: i, child: Icon(PhosphorIcons.dotsSixVertical())),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(f.label, style: theme.textTheme.titleSmall),
                                    Text(
                                      [fieldTypeLabel(f.type, es), if (f.required) es ? 'obligatorio' : 'required', if (f.showIf != null) es ? 'condicional' : 'conditional'].join(' · '),
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(tooltip: es ? 'Quitar' : 'Remove', icon: Icon(PhosphorIcons.trash(), size: 18), onPressed: () => setState(() => _fields = [..._fields]..removeAt(i))),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                HubDashedButton(label: es ? 'Añadir campo' : 'Add field', icon: PhosphorIcons.plus(), onTap: () => _editField()),
                if (members.isNotEmpty) ...[
                  HealthFormLabel(es ? 'Para quién' : 'Who it’s for', optional: true),
                  Text(es ? 'Sin selección: para todos.' : 'None selected: everyone.', style: theme.textTheme.bodySmall),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final m in members)
                        PrismChip(
                          label: m.effectiveName(preferDisplayName: prefer),
                          selected: _members.contains(m.id),
                          onTap: () => setState(() => _members.contains(m.id) ? _members.remove(m.id) : _members.add(m.id)),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 18),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    PrismButton(
                      label: es ? 'Copiar como JSON' : 'Copy as JSON',
                      icon: PhosphorIcons.export(),
                      onPressed: () async {
                        final t = LogTemplate(id: '', title: _title.text.trim(), icon: _icon, fields: _fields, builtIn: false);
                        await Clipboard.setData(ClipboardData(text: jsonEncode(t.toJson()..remove('members'))));
                        if (context.mounted) PrismToast.success(context, message: es ? 'Copiado' : 'Copied');
                      },
                    ),
                    if (widget.editing?.record != null)
                      PrismButton(
                        label: es ? 'Eliminar plantilla' : 'Delete template',
                        icon: PhosphorIcons.trash(),
                        tone: PrismButtonTone.destructive,
                        onPressed: () async {
                          final ok = await PrismDialog.confirm(
                            context: context,
                            title: es ? '¿Eliminar plantilla?' : 'Delete template?',
                            message: es ? 'Los registros hechos con ella se conservan.' : 'Entries made with it are kept.',
                            confirmLabel: es ? 'Eliminar' : 'Delete',
                            cancelLabel: es ? 'Cancelar' : 'Cancel',
                            destructive: true,
                          );
                          if (!ok) return;
                          await ref.read(healthHubActionsProvider).deleteRecord(widget.editing!.record!);
                          if (context.mounted) Navigator.of(context).pop();
                        },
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

class _FieldForm extends StatefulWidget {
  const _FieldForm({this.existing, required this.others});
  final TemplateField? existing;
  final List<TemplateField> others;
  @override
  State<_FieldForm> createState() => _FieldFormState();
}

class _FieldFormState extends State<_FieldForm> {
  late String _type = widget.existing?.type ?? TField.text;
  late final _label = TextEditingController(text: widget.existing?.label ?? '');
  late final _options = TextEditingController(text: widget.existing?.options.join(', ') ?? '');
  late final _unit = TextEditingController(text: widget.existing?.unit ?? '');
  late bool _required = widget.existing?.required ?? false;
  late num _min = widget.existing?.min ?? 0;
  late num _max = widget.existing?.max ?? 10;
  late String? _ifField = widget.existing?.showIf?.$1;
  late Object? _ifValue = widget.existing?.showIf?.$2;

  @override
  void dispose() {
    _label.dispose();
    _options.dispose();
    _unit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final es = healthEs(context);
    final hasOptions = _type == TField.choice || _type == TField.multi;
    final ranged = _type == TField.slider || _type == TField.rating;
    final cond = widget.others.where((f) => f.type == TField.choice || f.type == TField.multi || f.type == TField.check).toList();
    final condField = cond.where((f) => f.id == _ifField).firstOrNull;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(spacing: 6, runSpacing: 6, children: [for (final t in TField.values) PrismChip(label: fieldTypeLabel(t, es), selected: _type == t, onTap: () => setState(() => _type = t))]),
            HealthFormLabel(es ? 'Etiqueta' : 'Label'),
            PrismTextField(controller: _label, autofocus: widget.existing == null, textCapitalization: TextCapitalization.sentences, onChanged: (_) => setState(() {})),
            if (hasOptions) ...[HealthFormLabel(es ? 'Opciones (separadas por comas)' : 'Options (comma separated)'), PrismTextField(controller: _options)],
            if (_type == TField.number) ...[HealthFormLabel(es ? 'Unidad' : 'Unit', optional: true), PrismTextField(controller: _unit)],
            if (ranged) ...[
              HealthFormLabel(es ? 'Rango' : 'Range'),
              Wrap(
                spacing: 6,
                children: [
                  for (final r in const [(0, 10), (1, 5), (1, 10), (0, 100)])
                    PrismChip(label: '${r.$1}–${r.$2}', selected: _min == r.$1 && _max == r.$2, onTap: () => setState(() {
                      _min = r.$1;
                      _max = r.$2;
                    })),
                ],
              ),
            ],
            PrismSwitchRow(title: es ? 'Obligatorio' : 'Required', value: _required, onChanged: (v) => setState(() => _required = v), padding: const EdgeInsets.symmetric(vertical: 8)),
            if (cond.isNotEmpty) ...[
              HealthFormLabel(es ? 'Mostrar solo si…' : 'Show only if…', optional: true),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  PrismChip(label: es ? 'Siempre' : 'Always', selected: _ifField == null, onTap: () => setState(() => _ifField = null)),
                  for (final f in cond) PrismChip(label: f.label, selected: _ifField == f.id, onTap: () => setState(() {
                    _ifField = f.id;
                    _ifValue = f.type == TField.check ? true : f.options.firstOrNull;
                  })),
                ],
              ),
              if (condField != null && condField.type != TField.check) ...[
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 6, children: [for (final o in condField.options) PrismChip(label: o, selected: _ifValue == o, onTap: () => setState(() => _ifValue = o))]),
              ],
            ],
            const SizedBox(height: 14),
            PrismButton(
              label: es ? 'Listo' : 'Done',
              tone: PrismButtonTone.filled,
              expanded: true,
              enabled: _label.text.trim().isNotEmpty,
              onPressed: () => Navigator.of(context).pop(TemplateField(
                id: widget.existing?.id ?? (_type == TField.symptoms ? 'symptoms' : _type == TField.severity ? 'severity' : 'f${DateTime.now().microsecondsSinceEpoch}'),
                type: _type,
                label: _label.text.trim(),
                options: hasOptions ? [for (final o in _options.text.split(',')) if (o.trim().isNotEmpty) o.trim()] : const [],
                unit: _unit.text.trim().isEmpty ? null : _unit.text.trim(),
                required: _required,
                min: _min,
                max: _max,
                showIf: _ifField == null ? null : (_ifField!, _ifValue),
                category: widget.existing?.category,
              )),
            ),
          ],
        ),
      ),
    );
  }
}
