import 'dart:async';

import 'package:collection/collection.dart';

import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/dissociation/dx_data.dart';
import 'package:prism_plurality/features/dissociation/dx_widgets.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/subsystems/hub/subsystem_data.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Opens the log editor. [mode] is quick, detailed or retro. Pass [editing]
/// to change a saved entry, a draft or a running timer's details.
Future<void> showDxLog(
  BuildContext context, {
  String? mode,
  DxEntry? editing,
  String? templateId,
  List<String> initial = const [],
  DateTime? at,
}) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) =>
      DxLogEditor(mode: mode, editing: editing, templateId: templateId, initial: initial, at: at, scroll: scroll),
);

class DxLogEditor extends ConsumerStatefulWidget {
  const DxLogEditor({
    super.key,
    this.mode,
    this.editing,
    this.templateId,
    this.initial = const [],
    this.at,
    required this.scroll,
  });
  final List<String> initial;

  /// When the experience happened (logging a past day from the calendar).
  final DateTime? at;
  final String? mode;
  final DxEntry? editing;
  final String? templateId;
  final ScrollController scroll;

  @override
  ConsumerState<DxLogEditor> createState() => _DxLogEditorState();
}

class _DxLogEditorState extends ConsumerState<DxLogEditor> {
  late final DxActions _actions = ref.read(dxActionsProvider);
  late final DxSettings _s = ref.read(dxSettingsProvider);
  late String _mode;
  late String _templateId;
  // Cached so the draft autosave in dispose() never touches ref.
  List<DxChoice> _choicesCache = const [];
  DxTemplate? _tplCache;

  // Answers.
  final Set<String> _exp = {};
  int? _intensity;
  final Map<String, double> _measures = {};
  final Set<String> _ctx = {};
  final Set<String> _contrib = {};
  bool _contribMode = false;
  DxWho _who = DxWho.none;
  final Set<String> _members = {};
  String? _sub;
  late DateTime _start;
  DateTime? _end;
  DxCertainty _startC = DxCertainty.exact;
  DxCertainty _endC = DxCertainty.exact;
  bool _approxDate = false;
  bool _private = false;
  bool _later = false;
  final Map<String, Object?> _answers = {};
  final List<DxGroundingUse> _grounding = [];
  late final _note = TextEditingController();
  late final _timeNote = TextEditingController();
  late final _search = TextEditingController();
  String _openCat = '';

  bool _saved = false;
  bool _saving = false;

  bool get _isEdit => widget.editing != null;

  @override
  void initState() {
    super.initState();
    _actions;
    final e = widget.editing;
    _mode = e?.mode == 'ongoing' ? 'detailed' : (e?.mode ?? widget.mode ?? _s.defaultMode);
    if (_mode != 'quick' && _mode != 'detailed' && _mode != 'retro') _mode = 'quick';
    _templateId = e?.templateId ?? widget.templateId ?? _s.defaultTemplate;
    _start = widget.at ?? DateTime.now();
    if (e != null) {
      final d = DxDraft.fromEntry(e);
      _exp.addAll(d.experiences);
      _intensity = d.intensity;
      _measures.addAll(d.measures);
      _ctx.addAll(d.context);
      _contrib.addAll(d.contributing);
      _who = d.who;
      _members.addAll(d.members);
      _sub = d.subsystemId;
      _start = d.start ?? _start;
      _end = d.end;
      _startC = d.startCertainty;
      _endC = d.endCertainty;
      _approxDate = d.approxDate;
      _private = d.isPrivate;
      _later = d.describeLater;
      _answers.addAll(d.answers);
      _grounding.addAll(d.grounding);
      _note.text = d.note ?? '';
      _timeNote.text = d.timeNote ?? '';
    } else {
      _exp.addAll(widget.initial);
      if (_mode == 'retro') _startC = DxCertainty.approx;
      if (_s.autoFronter) {
        final f = ref.read(currentFronterProvider).value;
        if (f != null) {
          _who = DxWho.fronter;
          _members.add(f.id);
        }
      }
      final tpl = dxTemplateById(ref.read(dxTemplatesProvider(false)), _templateId);
      for (final q in tpl.fields) {
        if (q.defaultValue != null) _answers[q.id] = q.defaultValue;
      }
      if (tpl.memberId != null && _members.isEmpty) {
        _who = DxWho.single;
        _members.add(tpl.memberId!);
      }
    }
  }

  @override
  void dispose() {
    // Closing without saving keeps what was typed as a draft.
    if (!_saved && !_isEdit) {
      final d = _draft();
      if (!d.isEmpty) {
        unawaited(
          _actions
              .save(d, mode: _mode, status: 'draft', choices: _choicesCache, template: _tplCache)
              .catchError((_) => ''),
        );
      }
    }
    _note.dispose();
    _timeNote.dispose();
    _search.dispose();
    super.dispose();
  }

  DxTemplate get _tpl => _tplCache = dxTemplateById(ref.read(dxTemplatesProvider(false)), _templateId);

  DxDraft _draft() => DxDraft(
    experiences: _exp.toList(),
    intensity: _intensity,
    measures: Map.of(_measures),
    context: _ctx.toList(),
    contributing: _contrib.toList(),
    who: _who,
    members: _members.toList(),
    subsystemId: _who == DxWho.subsystem ? _sub : null,
    start: _start,
    end: _end,
    startCertainty: _startC,
    endCertainty: _endC,
    approxDate: _approxDate,
    timeNote: _timeNote.text,
    note: _note.text.trim().isEmpty ? null : _note.text.trim(),
    answers: Map.of(_answers),
    grounding: List.of(_grounding),
    isPrivate: _private,
    describeLater: _later,
  );

  String? _intensityLabel(bool es) {
    final v = _intensity;
    if (v == null) return null;
    if (v < 0) return es ? 'No sé' : 'Unsure';
    final steps = dxScaleSteps(_s.scale, es, _s.customScale);
    if (v < 1 || v > steps.length) return '$v';
    final step = steps[v - 1];
    return _s.scale == 'labels' || _s.scale == 'custom' ? step : step;
  }

  Future<void> _save({bool asDraft = false}) async {
    if (_saving) return;
    final es = dxEs(context);
    if (!asDraft && _exp.isEmpty && !_later) {
      PrismToast.show(
        context,
        message: tr(
          context,
          'Pick at least one experience, or choose "Log now, describe later".',
          'Elige al menos una experiencia o "Registrar ahora, describir después".',
        ),
      );
      return;
    }
    if (_end != null && _end!.isBefore(_start)) {
      PrismToast.show(
        context,
        message: tr(context, 'The end is before the start.', 'El final es anterior al inicio.'),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final e = widget.editing;
      final status = asDraft ? 'draft' : (e?.isOngoing == true ? 'ongoing' : 'complete');
      await _actions.save(
        _draft(),
        existing: e,
        mode: _mode,
        status: status,
        choices: ref.read(dxChoicesProvider(es)),
        intensityLabel: _intensityLabel(es),
        template: _tpl,
      );
      _saved = true;
      if (!mounted) return;
      Navigator.of(context).pop();
      PrismToast.show(
        context,
        message: asDraft ? tr(context, 'Draft saved', 'Borrador guardado') : tr(context, 'Saved', 'Guardado'),
      );
    } catch (err) {
      if (mounted) PrismToast.error(context, message: '$err');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // ── Sections ───────────────────────────────────────────────────────────────

  Widget _group(String key, DxTemplate t, Widget child, {String? hint}) {
    final es = dxEs(context);
    final sec = dxSections.firstWhereOrNull((s) => s.key == key);
    final ph = t.placeholders[key];
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: DxPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(sec?.icon ?? Icons.tune, size: 20, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    t.sectionName(key, es),
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                if (key != 'experience')
                  Text(tr(context, 'Optional', 'Opcional'), style: Theme.of(context).textTheme.labelSmall),
              ],
            ),
            if ((ph ?? hint) != null) ...[const SizedBox(height: 4), DxHint(ph ?? hint!)],
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }

  Widget _experience(DxTemplate t) {
    final es = dxEs(context);
    final all = ref.watch(dxChoicesProvider(es));
    final q = _search.text.trim().toLowerCase();
    final cats = t.categories.isEmpty ? dxCategories.map((c) => c.key).toList() : [...t.categories, 'gen'];
    Widget chips(Iterable<DxChoice> list) => Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final c in list)
          PrismChip(
            label: c.emoji == null ? c.label : '${c.emoji} ${c.label}',
            selected: _exp.contains(c.key),
            selectedColor: c.color == null ? dxCategoryColor(context, c.category) : Color(c.color!),
            onTap: () => setState(() => _exp.contains(c.key) ? _exp.remove(c.key) : _exp.add(c.key)),
          ),
      ],
    );
    final quick = _mode == 'quick';
    final firstChoices = [
      for (final k in dxQuickOptions) ?all.firstWhereOrNull((c) => c.key == k),
      for (final c in all)
        if (c.favorite && !dxQuickOptions.contains(c.key)) c,
      for (final k in _exp)
        if (!dxQuickOptions.contains(k) && !(all.firstWhereOrNull((c) => c.key == k)?.favorite ?? false))
          ?all.firstWhereOrNull((c) => c.key == k),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        chips(firstChoices),
        const SizedBox(height: 10),
        PrismSwitchRow(
          title: tr(context, 'Log now, describe later', 'Registrar ahora, describir después'),
          subtitle: tr(
            context,
            'Saves the time; add details whenever you like.',
            'Guarda la hora; añade detalles cuando quieras.',
          ),
          value: _later,
          padding: const EdgeInsets.symmetric(vertical: 6),
          onChanged: (v) => setState(() => _later = v),
        ),
        if (!quick || _openCat.isNotEmpty || q.isNotEmpty) ...[
          const SizedBox(height: 6),
          PrismTextField(
            controller: _search,
            hintText: tr(context, 'Search descriptors', 'Buscar descriptores'),
            prefixIcon: const Icon(Icons.search),
            onChanged: (_) => setState(() {}),
          ),
        ],
        const SizedBox(height: 10),
        if (q.isNotEmpty)
          chips(all.where((c) => c.label.toLowerCase().contains(q)))
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final k in cats)
                if (dxCategories.any((c) => c.key == k))
                  PrismChip(
                    label: dxCategory(k).label(es),
                    avatar: Icon(dxCategory(k).icon, size: 16),
                    selected: _openCat == k,
                    variant: PrismChipVariant.inline,
                    onTap: () => setState(() => _openCat = _openCat == k ? '' : k),
                  ),
            ],
          ),
        if (_openCat.isNotEmpty && q.isEmpty) ...[
          const SizedBox(height: 12),
          chips(all.where((c) => c.category == _openCat)),
        ],
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: PrismButton(
            label: tr(context, 'New descriptor', 'Nuevo descriptor'),
            icon: Icons.add,
            density: PrismControlDensity.compact,
            onPressed: () => showDxDescriptorEditor(context, category: _openCat.isEmpty ? 'gen' : _openCat),
          ),
        ),
      ],
    );
  }

  Widget _intensityPicker() {
    final es = dxEs(context);
    final steps = dxScaleSteps(_s.scale, es, _s.customScale);
    if (_s.scale == 'none') {
      return DxHint(
        tr(context, 'Intensity is turned off in Settings.', 'La intensidad está desactivada en Ajustes.'),
      );
    }
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_s.scale == '10')
          Row(
            children: [
              Expanded(
                child: Slider(
                  value: (_intensity == null || _intensity! < 1 ? 0 : _intensity!).toDouble(),
                  min: 0,
                  max: 10,
                  divisions: 10,
                  label: _intensity == null || _intensity! < 1 ? '—' : '$_intensity',
                  onChanged: (v) => setState(() => _intensity = v.round() == 0 ? null : v.round()),
                ),
              ),
              SizedBox(
                width: 36,
                child: Text(
                  _intensity == null || _intensity! < 1 ? '—' : '$_intensity',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
              ),
            ],
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (i, label) in steps.indexed)
                PrismChip(
                  label: _s.scale == 'color' ? (es ? 'Nivel ${i + 1}' : 'Level ${i + 1}') : label,
                  avatar: _s.scale == 'color'
                      ? Container(
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(color: Color(dxColorSteps[i]), shape: BoxShape.circle),
                        )
                      : null,
                  selected: _intensity == i + 1,
                  onTap: () => setState(() => _intensity = _intensity == i + 1 ? null : i + 1),
                ),
            ],
          ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            PrismChip(
              label: tr(context, 'Unsure', 'No sé'),
              selected: _intensity == -1,
              variant: PrismChipVariant.inline,
              onTap: () => setState(() => _intensity = _intensity == -1 ? null : -1),
            ),
            if (_intensity != null)
              PrismChip(
                label: tr(context, 'Clear', 'Quitar'),
                selected: false,
                variant: PrismChipVariant.inline,
                onTap: () => setState(() => _intensity = null),
              ),
          ],
        ),
        const SizedBox(height: 6),
        DxHint(
          tr(
            context,
            'Intensity is how strong it felt, separate from distress.',
            'La intensidad es cuán fuerte se sintió, aparte del malestar.',
          ),
        ),
      ],
    );
  }

  Future<DateTime?> _pickDateTime(DateTime initial) async {
    final d = await showPrismDatePicker(
      context: context,
      initialDate: initial,
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (d == null || !mounted) return null;
    final t = await showPrismTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(initial));
    return DateTime(d.year, d.month, d.day, t?.hour ?? initial.hour, t?.minute ?? initial.minute);
  }

  Widget _certainty(DxCertainty v, ValueChanged<DxCertainty> onChanged) => DxChoiceWrap<DxCertainty>(
    options: DxCertainty.values,
    label: (c) => switch (c) {
      DxCertainty.exact => tr(context, 'Exact', 'Exacta'),
      DxCertainty.approx => tr(context, 'Approximate', 'Aproximada'),
      DxCertainty.unknown => tr(context, 'Unknown', 'Desconocida'),
    },
    selected: (c) => c == v,
    onTap: onChanged,
  );

  Widget _time() {
    final es = dxEs(context);
    final h24 = _s.h24;
    final theme = Theme.of(context);
    Widget field(String label, String value, VoidCallback onTap, {Widget? trailing}) => DxInset(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          const Icon(Icons.schedule, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: theme.textTheme.labelSmall),
                Text(value, style: theme.textTheme.titleSmall),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        field(
          tr(context, 'Started', 'Empezó'),
          _startC == DxCertainty.unknown
              ? tr(context, 'Unknown', 'Desconocida')
              : '${dxDate(_start, es: es)} · ${dxTime(_start, h24: h24)}',
          () async {
            final v = await _pickDateTime(_start);
            if (v == null || !mounted) return;
            if (_end != null && !_end!.isAfter(v)) {
              PrismToast.error(
                context,
                message: tr(
                  context,
                  'The start must be before the end.',
                  'El inicio debe ser antes del final.',
                ),
              );
              return;
            }
            setState(() => _start = v);
          },
        ),
        const SizedBox(height: 8),
        _certainty(_startC, (c) => setState(() => _startC = c)),
        const SizedBox(height: 12),
        field(
          tr(context, 'Ended (optional)', 'Terminó (opcional)'),
          _end == null
              ? tr(context, 'Not set', 'Sin fijar')
              : '${dxDate(_end!, es: es)} · ${dxTime(_end!, h24: h24)}',
          () async {
            final v = await _pickDateTime(_end ?? DateTime.now());
            if (v == null || !mounted) return;
            if (_startC != DxCertainty.unknown && !v.isAfter(_start)) {
              PrismToast.error(
                context,
                message: tr(
                  context,
                  'The end must be after the start.',
                  'El final debe ser después del inicio.',
                ),
              );
              return;
            }
            setState(() => _end = v);
          },
          trailing: _end == null
              ? null
              : PrismIconButton(
                  icon: Icons.close,
                  tooltip: tr(context, 'Clear end', 'Quitar final'),
                  size: 34,
                  onPressed: () => setState(() => _end = null),
                ),
        ),
        if (_end != null) ...[const SizedBox(height: 8), _certainty(_endC, (c) => setState(() => _endC = c))],
        if (_mode != 'quick') ...[
          const SizedBox(height: 10),
          PrismSwitchRow(
            title: tr(context, 'The date is approximate too', 'La fecha también es aproximada'),
            value: _approxDate,
            padding: const EdgeInsets.symmetric(vertical: 6),
            onChanged: (v) => setState(() => _approxDate = v),
          ),
          PrismTextField(
            controller: _timeNote,
            labelText: tr(context, 'In your words (optional)', 'Con tus palabras (opcional)'),
            hintText: tr(context, 'e.g. sometime after lunch', 'p. ej. en algún momento después de comer'),
          ),
        ],
      ],
    );
  }

  Widget _whoPicker() {
    final es = dxEs(context);
    final members = ref.watch(dxMembersProvider);
    final subs = ref.watch(subsystemsProvider);
    final fronter = ref.watch(currentFronterProvider).value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DxChoiceWrap<DxWho>(
          options: DxWho.values,
          label: (w) => switch (w) {
            DxWho.none => tr(context, 'Not specified', 'Sin especificar'),
            DxWho.single => tr(context, 'One headmate', 'Un headmate'),
            DxWho.multi => tr(context, 'Several', 'Varios'),
            DxWho.fronter => tr(context, 'Current fronter', 'Al frente ahora'),
            DxWho.subsystem => tr(context, 'Subsystem', 'Subsistema'),
            DxWho.system => tr(context, 'Whole system', 'Todo el sistema'),
            DxWho.unknown => tr(context, 'Unknown', 'Desconocido'),
          },
          selected: (w) => w == _who,
          onTap: (w) => setState(() {
            _who = w;
            if (w == DxWho.fronter) {
              _members
                ..clear()
                ..addAll([?fronter?.id]);
            } else if (w == DxWho.none || w == DxWho.system || w == DxWho.unknown || w == DxWho.subsystem) {
              _members.clear();
            } else if (w == DxWho.single && _members.length > 1) {
              final first = _members.first;
              _members
                ..clear()
                ..add(first);
            }
          }),
        ),
        if (_who == DxWho.fronter && fronter == null) ...[
          const SizedBox(height: 8),
          DxHint(tr(context, 'No one is logged as fronting right now.', 'Nadie figura al frente ahora.')),
        ],
        if (_who == DxWho.single || _who == DxWho.multi) ...[
          const SizedBox(height: 12),
          if (members.isEmpty)
            DxHint(tr(context, 'No headmates yet.', 'Aún no hay headmates.'))
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final Member m in members)
                  PrismChip(
                    label: '${m.emoji} ${ref.watch(dxMemberNamesProvider)[m.id] ?? m.name}',
                    selected: _members.contains(m.id),
                    onTap: () => setState(() {
                      if (_who == DxWho.single) {
                        final had = _members.contains(m.id);
                        _members.clear();
                        if (!had) _members.add(m.id);
                      } else {
                        _members.contains(m.id) ? _members.remove(m.id) : _members.add(m.id);
                      }
                    }),
                  ),
              ],
            ),
        ],
        if (_who == DxWho.subsystem) ...[
          const SizedBox(height: 12),
          if (subs.isEmpty)
            DxHint(tr(context, 'No subsystems yet.', 'Aún no hay subsistemas.'))
          else
            PrismSelect<String>(
              value: _sub,
              labelText: tr(context, 'Subsystem', 'Subsistema'),
              items: [for (final s in subs) PrismSelectItem(value: s.id, label: s.title)],
              onChanged: (v) => setState(() => _sub = v),
            ),
        ],
        const SizedBox(height: 8),
        DxHint(
          es
              ? 'Esto solo anota quién lo vivió. Nunca cambia quién está al frente.'
              : 'This only notes who experienced it. It never changes fronting.',
        ),
      ],
    );
  }

  Widget _measuresPicker(DxTemplate t) {
    final es = dxEs(context);
    final keys = t.measures.isEmpty ? dxMeasures.map((m) => m.key).toList() : t.measures;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DxHint(
          tr(
            context,
            'Each one stands alone. Skip any you like.',
            'Cada una es independiente. Omite las que quieras.',
          ),
        ),
        for (final k in keys)
          if (dxMeasures.firstWhereOrNull((m) => m.key == k) case final m?)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(es ? m.es : m.en, style: theme.textTheme.labelLarge)),
                      Text(
                        _measures[k] == null
                            ? tr(context, 'Not set', 'Sin fijar')
                            : '${_measures[k]!.round()}/10',
                        style: theme.textTheme.labelMedium,
                      ),
                      if (_measures[k] != null)
                        PrismIconButton(
                          icon: Icons.close,
                          size: 30,
                          tooltip: tr(context, 'Clear', 'Quitar'),
                          onPressed: () => setState(() => _measures.remove(k)),
                        ),
                    ],
                  ),
                  Slider(
                    value: _measures[k] ?? 5,
                    min: 0,
                    max: 10,
                    divisions: 10,
                    onChanged: (v) => setState(() => _measures[k] = v),
                  ),
                  Row(
                    children: [
                      Text(m.lowEn, style: theme.textTheme.labelSmall),
                      const Spacer(),
                      Text(m.highEn, style: theme.textTheme.labelSmall),
                    ],
                  ),
                ],
              ),
            ),
      ],
    );
  }

  Widget _contextPicker() {
    final es = dxEs(context);
    final custom = _s.customContexts;
    final target = _contribMode ? _contrib : _ctx;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PrismSegmentedControl<bool>(
          segments: [
            PrismSegment(
              value: false,
              label: tr(context, 'Happened alongside', 'Ocurrió a la vez'),
              badgeCount: _ctx.isEmpty ? null : _ctx.length,
            ),
            PrismSegment(
              value: true,
              label: tr(context, 'I think contributed', 'Creo que influyó'),
              badgeCount: _contrib.isEmpty ? null : _contrib.length,
            ),
          ],
          selected: _contribMode,
          onChanged: (v) => setState(() => _contribMode = v),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final c in dxContexts)
              PrismChip(
                label: es ? c.es : c.en,
                avatar: Icon(c.icon, size: 16),
                selected: target.contains(c.key),
                onTap: () =>
                    setState(() => target.contains(c.key) ? target.remove(c.key) : target.add(c.key)),
              ),
            for (final c in custom)
              PrismChip(
                label: c,
                selected: target.contains('t:$c'),
                onTap: () =>
                    setState(() => target.contains('t:$c') ? target.remove('t:$c') : target.add('t:$c')),
              ),
            PrismChip(
              label: tr(context, 'Add tag', 'Añadir etiqueta'),
              avatar: const Icon(Icons.add, size: 16),
              selected: false,
              variant: PrismChipVariant.inline,
              onTap: _addTag,
            ),
          ],
        ),
        const SizedBox(height: 8),
        DxHint(
          es
              ? 'Solo lo que tú observas. Prism nunca decide qué lo causó.'
              : 'Only what you observe. Prism never decides what caused anything.',
        ),
      ],
    );
  }

  Future<void> _addTag() async {
    final c = TextEditingController();
    final name = await PrismDialog.show<String>(
      context: context,
      title: tr(context, 'New tag', 'Nueva etiqueta'),
      builder: (ctx) =>
          PrismTextField(controller: c, autofocus: true, onSubmitted: (v) => Navigator.of(ctx).pop(v)),
      actions: [
        Builder(
          builder: (ctx) => PrismButton(
            label: tr(ctx, 'Add', 'Añadir'),
            tone: PrismButtonTone.filled,
            onPressed: () => Navigator.of(ctx).pop(c.text),
          ),
        ),
      ],
    );
    final v = name?.trim() ?? '';
    if (v.isEmpty) return;
    final list = {..._s.customContexts, v}.toList();
    await _actions.saveSettings({'ctxCustom': list});
    setState(() => (_contribMode ? _contrib : _ctx).add('t:$v'));
  }

  Widget _notes(DxTemplate t) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PrismTextField(
        controller: _note,
        minLines: 3,
        maxLines: 8,
        hintText:
            t.placeholders['notes'] ??
            tr(context, 'Anything you want to remember', 'Lo que quieras recordar'),
        textCapitalization: TextCapitalization.sentences,
      ),
    ],
  );

  Widget _groundingPicker() {
    final es = dxEs(context);
    final acts = ref.watch(dxActivitiesProvider((es: es, all: false)));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final a in acts)
              PrismChip(
                label: a.title,
                selected: _grounding.any((g) => g.activity == a.key),
                onTap: () => setState(() {
                  final i = _grounding.indexWhere((g) => g.activity == a.key);
                  i >= 0 ? _grounding.removeAt(i) : _grounding.add(DxGroundingUse(a.key, a.title));
                }),
              ),
          ],
        ),
        for (final (i, g) in _grounding.indexed) ...[
          const SizedBox(height: 10),
          Text(g.label, style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final f in dxFeedback.entries)
                PrismChip(
                  label: es ? f.value.$2 : f.value.$1,
                  selected: g.feedback == f.key,
                  variant: PrismChipVariant.inline,
                  onTap: () => setState(
                    () => _grounding[i] = DxGroundingUse(
                      g.activity,
                      g.label,
                      feedback: g.feedback == f.key ? null : f.key,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _custom(DxTemplate t) {
    final fields = _mode == 'quick' ? t.fields.where((f) => f.inQuick).toList() : t.fields;
    if (fields.isEmpty) {
      return DxHint(
        tr(
          context,
          'No custom questions. Add some in the Log Builder.',
          'Sin preguntas propias. Añádelas en el Constructor.',
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final q in fields) ...[
          DxFieldInput(
            field: q,
            value: _answers[q.id],
            onChanged: (v) => setState(() => v == null ? _answers.remove(q.id) : _answers[q.id] = v),
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }

  Widget _section(String key, DxTemplate t) => switch (key) {
    'experience' => _group(key, t, _experience(t)),
    'intensity' => _group(key, t, _intensityPicker()),
    'time' => _group(key, t, _time()),
    'who' => _group(key, t, _whoPicker()),
    'measures' => _group(key, t, _measuresPicker(t)),
    'context' => _group(key, t, _contextPicker()),
    'notes' => _group(key, t, _notes(t)),
    'grounding' => _group(key, t, _groundingPicker()),
    'custom' => _group(key, t, _custom(t)),
    _ => const SizedBox.shrink(),
  };

  @override
  Widget build(BuildContext context) {
    final es = dxEs(context);
    final templates = ref.watch(dxTemplatesProvider(es));
    final t = dxTemplateById(templates, _templateId);
    _choicesCache = ref.watch(dxChoicesProvider(false));
    _tplCache = dxTemplateById(ref.watch(dxTemplatesProvider(false)), _templateId);
    final sections = _mode == 'quick'
        ? [
            for (final s in t.quickSections)
              if (t.sections.contains(s) || s == 'experience') s,
          ]
        : [
            if (!t.sections.contains('experience')) 'experience',
            ...t.sections.where((s) => s != 'links'),
            if (_mode == 'retro' && !t.sections.contains('time')) 'time',
          ];
    final title = _isEdit
        ? (widget.editing!.isDraft
              ? tr(context, 'Finish draft', 'Completar borrador')
              : tr(context, 'Edit entry', 'Editar entrada'))
        : switch (_mode) {
            'retro' => tr(context, 'Log a past experience', 'Registrar una experiencia pasada'),
            'detailed' => tr(context, 'Detailed log', 'Registro detallado'),
            _ => tr(context, 'Quick log', 'Registro rápido'),
          };
    return Column(
      children: [
        PrismSheetTopBar(
          title: title,
          trailing: PrismButton(
            label: tr(context, 'Save', 'Guardar'),
            tone: PrismButtonTone.filled,
            density: PrismControlDensity.compact,
            isLoading: _saving,
            onPressed: _save,
          ),
        ),
        Expanded(
          child: ListView(
            controller: widget.scroll,
            padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + MediaQuery.viewInsetsOf(context).bottom),
            children: [
              if (!_isEdit || widget.editing!.isDraft) ...[
                PrismSegmentedControl<String>(
                  segments: [
                    PrismSegment(value: 'quick', label: tr(context, 'Quick', 'Rápido')),
                    PrismSegment(value: 'detailed', label: tr(context, 'Detailed', 'Detallado')),
                    PrismSegment(value: 'retro', label: tr(context, 'Earlier', 'Anterior')),
                  ],
                  selected: _mode,
                  onChanged: (v) => setState(() {
                    _mode = v;
                    if (v == 'retro' && _startC == DxCertainty.exact && !_isEdit) {
                      _startC = DxCertainty.approx;
                    }
                  }),
                ),
                const SizedBox(height: 12),
              ],
              if (_mode != 'quick') ...[
                PrismSelect<String>(
                  value: t.id,
                  labelText: tr(context, 'Template', 'Plantilla'),
                  items: [
                    for (final x in templates)
                      PrismSelectItem(
                        value: x.id,
                        label: x.name,
                        subtitle: x.builtIn ? null : tr(context, 'Yours', 'Tuya'),
                      ),
                  ],
                  onChanged: (v) => setState(() => _templateId = v ?? _templateId),
                ),
                const SizedBox(height: 12),
              ],
              if (_mode == 'quick')
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: DxHint(
                    tr(
                      context,
                      'Only the experience is needed. Everything else can wait.',
                      'Solo hace falta la experiencia. Lo demás puede esperar.',
                    ),
                    icon: Icons.info_outline,
                  ),
                ),
              for (final s in sections) _section(s, t),
              DxPanel(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: PrismSwitchRow(
                  icon: Icons.lock_outline,
                  title: tr(context, 'Private entry', 'Entrada privada'),
                  subtitle: tr(
                    context,
                    'Hidden from shared views unless you choose to show private entries.',
                    'Oculta en vistas compartidas salvo que muestres las privadas.',
                  ),
                  value: _private,
                  onChanged: (v) => setState(() => _private = v),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  if (!_isEdit || widget.editing!.isDraft)
                    Expanded(
                      child: PrismButton(
                        label: tr(context, 'Save as draft', 'Guardar borrador'),
                        icon: Icons.drafts_outlined,
                        expanded: true,
                        onPressed: () => _save(asDraft: true),
                      ),
                    ),
                  if (!_isEdit || widget.editing!.isDraft) const SizedBox(width: 10),
                  Expanded(
                    child: PrismButton(
                      label: tr(context, 'Save', 'Guardar'),
                      icon: Icons.check,
                      tone: PrismButtonTone.filled,
                      expanded: true,
                      isLoading: _saving,
                      onPressed: _save,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Renders one Log Builder question.
class DxFieldInput extends StatelessWidget {
  const DxFieldInput({super.key, required this.field, required this.value, required this.onChanged});
  final DxField field;
  final Object? value;
  final ValueChanged<Object?> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = Text(
      field.label.isEmpty ? tr(context, 'Question', 'Pregunta') : field.label,
      style: theme.textTheme.labelLarge,
    );
    switch (field.type) {
      case 'single':
      case 'multi':
        final multi = field.type == 'multi';
        final sel = multi
            ? [for (final x in (value is List ? value as List : const [])) '$x']
            : [if (value is String) value as String];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            label,
            const SizedBox(height: 6),
            DxChoiceWrap<String>(
              options: field.options,
              label: (o) => o,
              selected: sel.contains,
              onTap: (o) {
                if (multi) {
                  final n = [...sel];
                  n.contains(o) ? n.remove(o) : n.add(o);
                  onChanged(n.isEmpty ? null : n);
                } else {
                  onChanged(sel.contains(o) ? null : o);
                }
              },
            ),
          ],
        );
      case 'slider':
        final v = value is num ? (value as num).toDouble().clamp(field.min, field.max) : null;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: label),
                Text(v == null ? tr(context, 'Not set', 'Sin fijar') : v.round().toString()),
                if (v != null)
                  PrismIconButton(
                    icon: Icons.close,
                    size: 30,
                    tooltip: tr(context, 'Clear', 'Quitar'),
                    onPressed: () => onChanged(null),
                  ),
              ],
            ),
            Slider(
              value: v ?? (field.min + field.max) / 2,
              min: field.min,
              max: field.max <= field.min ? field.min + 1 : field.max,
              divisions: (field.max - field.min).round().clamp(1, 100),
              onChanged: (x) => onChanged(x.round()),
            ),
          ],
        );
      case 'rating':
        final v = value is num ? (value as num).toInt() : 0;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            label,
            Row(
              children: [
                for (var i = 1; i <= 5; i++)
                  PrismIconButton(
                    icon: i <= v ? Icons.star_rounded : Icons.star_outline_rounded,
                    tooltip: '$i',
                    color: i <= v ? theme.colorScheme.primary : null,
                    onPressed: () => onChanged(v == i ? null : i),
                  ),
              ],
            ),
          ],
        );
      case 'check':
        return PrismSwitchRow(
          title: field.label,
          value: value == true,
          padding: const EdgeInsets.symmetric(vertical: 4),
          onChanged: (v) => onChanged(v ? true : null),
        );
      case 'ynu':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            label,
            const SizedBox(height: 6),
            DxChoiceWrap<String>(
              options: const ['yes', 'no', 'unsure'],
              label: (o) => switch (o) {
                'yes' => tr(context, 'Yes', 'Sí'),
                'no' => tr(context, 'No', 'No'),
                _ => tr(context, 'Unsure', 'No sé'),
              },
              selected: (o) => value == o,
              onTap: (o) => onChanged(value == o ? null : o),
            ),
          ],
        );
      case 'time':
        final t = value is String ? DateTime.tryParse(value as String)?.toLocal() : null;
        return DxInset(
          onTap: () async {
            final d = await showPrismDatePicker(context: context, initialDate: t ?? DateTime.now());
            if (d == null || !context.mounted) return;
            final tm = await showPrismTimePicker(
              context: context,
              initialTime: TimeOfDay.fromDateTime(t ?? DateTime.now()),
            );
            onChanged(
              DateTime(d.year, d.month, d.day, tm?.hour ?? 0, tm?.minute ?? 0).toUtc().toIso8601String(),
            );
          },
          child: Row(
            children: [
              Expanded(child: label),
              Text(
                t == null
                    ? tr(context, 'Not set', 'Sin fijar')
                    : '${dxDate(t, es: dxEs(context))} ${dxTime(t)}',
              ),
            ],
          ),
        );
      default:
        return _TextAnswer(field: field, value: value is String ? value as String : '', onChanged: onChanged);
    }
  }
}

class _TextAnswer extends StatefulWidget {
  const _TextAnswer({required this.field, required this.value, required this.onChanged});
  final DxField field;
  final String value;
  final ValueChanged<Object?> onChanged;
  @override
  State<_TextAnswer> createState() => _TextAnswerState();
}

class _TextAnswerState extends State<_TextAnswer> {
  late final _c = TextEditingController(text: widget.value);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PrismTextField(
    controller: _c,
    labelText: widget.field.label,
    hintText: widget.field.placeholder,
    maxLines: 4,
    minLines: 1,
    onChanged: (v) => widget.onChanged(v.trim().isEmpty ? null : v),
  );
}

// ── Custom descriptor editor ─────────────────────────────────────────────────

Future<void> showDxDescriptorEditor(
  BuildContext context, {
  DxCustomDescriptor? editing,
  String category = 'gen',
}) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _DescriptorEditor(editing: editing, category: category, scroll: scroll),
);

class _DescriptorEditor extends ConsumerStatefulWidget {
  const _DescriptorEditor({this.editing, required this.category, required this.scroll});
  final DxCustomDescriptor? editing;
  final String category;
  final ScrollController scroll;
  @override
  ConsumerState<_DescriptorEditor> createState() => _DescriptorEditorState();
}

class _DescriptorEditorState extends ConsumerState<_DescriptorEditor> {
  late final _e = widget.editing;
  late final _name = TextEditingController(text: _e?.name ?? '');
  late final _desc = TextEditingController(text: _e?.description ?? '');
  late final _emoji = TextEditingController(text: _e?.emoji ?? '');
  late final _sub = TextEditingController(text: _e?.subcategory ?? '');
  late final _pnote = TextEditingController(text: _e?.personalNote ?? '');
  late String _cat = _e?.category ?? widget.category;
  late int? _color = _e?.color;
  late int? _icon = _e?.iconCode;
  late bool _fav = _e?.favorite ?? false;
  late int _prio = _e?.priority ?? 0;

  @override
  void dispose() {
    for (final c in [_name, _desc, _emoji, _sub, _pnote]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      PrismToast.show(context, message: tr(context, 'Give it a name.', 'Ponle un nombre.'));
      return;
    }
    await ref
        .read(dxActionsProvider)
        .saveDescriptor(
          existing: _e,
          name: _name.text.trim(),
          description: _desc.text.trim().isEmpty ? null : _desc.text.trim(),
          emoji: _emoji.text.trim().isEmpty ? null : _emoji.text.trim(),
          icon: _icon,
          color: _color,
          category: _cat,
          subcategory: _sub.text.trim().isEmpty ? null : _sub.text.trim(),
          favorite: _fav,
          priority: _prio,
          personalNote: _pnote.text.trim().isEmpty ? null : _pnote.text.trim(),
        );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final es = dxEs(context);
    final theme = Theme.of(context);
    final palette = [
      theme.colorScheme.primary.toARGB32(),
      theme.colorScheme.secondary.toARGB32(),
      theme.colorScheme.tertiary.toARGB32(),
      ...dxColorSteps,
      0xFF7FB7A4,
      0xFFD9A15F,
      0xFFC97B8C,
    ];
    return Column(
      children: [
        PrismSheetTopBar(
          title: _e == null
              ? tr(context, 'New descriptor', 'Nuevo descriptor')
              : tr(context, 'Edit descriptor', 'Editar descriptor'),
          trailing: PrismButton(
            label: tr(context, 'Save', 'Guardar'),
            tone: PrismButtonTone.filled,
            density: PrismControlDensity.compact,
            onPressed: _save,
          ),
        ),
        Expanded(
          child: ListView(
            controller: widget.scroll,
            padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + MediaQuery.viewInsetsOf(context).bottom),
            children: [
              DxPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PrismTextField(
                      controller: _name,
                      labelText: tr(context, 'Name', 'Nombre'),
                      autofocus: _e == null,
                    ),
                    const SizedBox(height: 10),
                    PrismTextField(
                      controller: _desc,
                      labelText: tr(context, 'Description', 'Descripción'),
                      maxLines: 3,
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        SizedBox(
                          width: 100,
                          child: PrismTextField(controller: _emoji, labelText: 'Emoji', maxLength: 4),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: PrismTextField(
                            controller: _sub,
                            labelText: tr(context, 'Subcategory', 'Subcategoría'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              DxPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(tr(context, 'Category', 'Categoría'), style: theme.textTheme.titleSmall),
                    const SizedBox(height: 8),
                    DxChoiceWrap<DxCategory>(
                      options: dxCategories,
                      label: (c) => c.label(es),
                      selected: (c) => c.key == _cat,
                      onTap: (c) => setState(() => _cat = c.key),
                    ),
                    const SizedBox(height: 14),
                    Text(tr(context, 'Colour', 'Color'), style: theme.textTheme.titleSmall),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final v in palette)
                          InkWell(
                            onTap: () => setState(() => _color = _color == v ? null : v),
                            customBorder: const CircleBorder(),
                            child: Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: Color(v),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: _color == v ? theme.colorScheme.onSurface : Colors.transparent,
                                  width: 2.5,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(tr(context, 'Icon', 'Icono'), style: theme.textTheme.titleSmall),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 4,
                      children: [
                        for (final c in dxCategories)
                          PrismIconButton(
                            icon: c.icon,
                            tooltip: c.label(es),
                            color: _icon == c.icon.codePoint ? theme.colorScheme.primary : null,
                            onPressed: () =>
                                setState(() => _icon = _icon == c.icon.codePoint ? null : c.icon.codePoint),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              DxPanel(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: [
                    PrismSwitchRow(
                      icon: Icons.star_outline,
                      title: tr(context, 'Favourite', 'Favorito'),
                      subtitle: tr(
                        context,
                        'Shown first in Quick Log',
                        'Se muestra primero en el registro rápido',
                      ),
                      value: _fav,
                      onChanged: (v) => setState(() => _fav = v),
                    ),
                    PrismListRow(
                      leading: const Icon(Icons.low_priority),
                      title: Text(tr(context, 'Priority', 'Prioridad')),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PrismIconButton(
                            icon: Icons.remove,
                            tooltip: '−',
                            onPressed: () => setState(() => _prio--),
                          ),
                          Text('$_prio'),
                          PrismIconButton(
                            icon: Icons.add,
                            tooltip: '+',
                            onPressed: () => setState(() => _prio++),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              DxPanel(
                child: PrismTextField(
                  controller: _pnote,
                  labelText: tr(context, 'Personal notes', 'Notas personales'),
                  maxLines: 4,
                ),
              ),
              if (_e != null) ...[
                const SizedBox(height: 14),
                PrismButton(
                  label: tr(context, 'Delete descriptor', 'Eliminar descriptor'),
                  icon: Icons.delete_outline,
                  tone: PrismButtonTone.destructive,
                  onPressed: () async {
                    final ok = await PrismDialog.confirm(
                      context: context,
                      title: tr(context, 'Delete descriptor?', '¿Eliminar descriptor?'),
                      message: tr(
                        context,
                        'Past entries keep the name they were saved with.',
                        'Las entradas pasadas conservan el nombre con el que se guardaron.',
                      ),
                      confirmLabel: tr(context, 'Delete', 'Eliminar'),
                      destructive: true,
                    );
                    if (!ok) return;
                    await ref.read(dxActionsProvider).delete(_e.record.id);
                    if (context.mounted) Navigator.of(context).pop();
                  },
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

// ── Ongoing timer ────────────────────────────────────────────────────────────

/// Starts a timer and opens its controls.
Future<void> startDxTimer(BuildContext context, WidgetRef ref) async {
  final running = ref.read(dxOngoingProvider);
  if (running.isNotEmpty) return showDxTimer(context, running.first.id);
  final id = await ref.read(dxActionsProvider).startOngoing(choices: ref.read(dxChoicesProvider(false)));
  if (context.mounted) await showDxTimer(context, id);
}

Future<void> showDxTimer(BuildContext context, String id) => PrismSheet.show<void>(
  context: context,
  title: tr(context, 'Ongoing experience', 'Experiencia en curso'),
  builder: (ctx) => DxTimerPanel(id: id, inSheet: true),
);

/// The timer controls. Closing the sheet or the app never ends the timer.
class DxTimerPanel extends ConsumerStatefulWidget {
  const DxTimerPanel({super.key, required this.id, this.inSheet = false});
  final String id;
  final bool inSheet;
  @override
  ConsumerState<DxTimerPanel> createState() => _DxTimerPanelState();
}

class _DxTimerPanelState extends ConsumerState<DxTimerPanel> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _update(DxEntry e) async {
    final c = TextEditingController();
    final text = await PrismDialog.show<String>(
      context: context,
      title: tr(context, 'Add an update', 'Añadir una nota'),
      builder: (ctx) => PrismTextField(controller: c, autofocus: true, maxLines: 4, minLines: 2),
      actions: [
        Builder(
          builder: (ctx) => PrismButton(
            label: tr(ctx, 'Add', 'Añadir'),
            tone: PrismButtonTone.filled,
            onPressed: () => Navigator.of(ctx).pop(c.text),
          ),
        ),
      ],
    );
    if (text != null) await ref.read(dxActionsProvider).addUpdate(e, text);
  }

  Future<DateTime?> _pick(DateTime initial) async {
    final d = await showPrismDatePicker(context: context, initialDate: initial, lastDate: DateTime.now());
    if (d == null || !mounted) return null;
    final t = await showPrismTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(initial));
    if (t == null) return null;
    return DateTime(d.year, d.month, d.day, t.hour, t.minute);
  }

  Future<void> _stop(DxEntry e) async {
    final choice = await PrismSheet.show<String>(
      context: context,
      title: tr(context, 'End this experience', 'Terminar esta experiencia'),
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PrismListRow(
            leading: const Icon(Icons.stop_circle_outlined),
            title: Text(tr(ctx, 'It ended now', 'Terminó ahora')),
            onTap: () => Navigator.of(ctx).pop('now'),
          ),
          PrismListRow(
            leading: const Icon(Icons.edit_calendar_outlined),
            title: Text(tr(ctx, 'It ended at another time', 'Terminó en otro momento')),
            onTap: () => Navigator.of(ctx).pop('pick'),
          ),
          PrismListRow(
            leading: const Icon(Icons.help_outline),
            title: Text(tr(ctx, 'Save without an end time', 'Guardar sin hora de fin')),
            subtitle: Text(tr(ctx, "If you're not sure when it ended.", 'Si no sabes cuándo terminó.')),
            onTap: () => Navigator.of(ctx).pop('none'),
          ),
        ],
      ),
    );
    if (choice == null) return;
    final a = ref.read(dxActionsProvider);
    if (choice == 'now') await a.stop(e);
    if (choice == 'none') await a.stop(e, noEnd: true);
    if (choice == 'pick') {
      final t = await _pick(DateTime.now());
      if (t == null) return;
      if (t.isBefore(e.start ?? t)) {
        if (mounted) {
          PrismToast.show(
            context,
            message: tr(context, 'The end is before the start.', 'El final es anterior al inicio.'),
          );
        }
        return;
      }
      await a.stop(e, end: t);
    }
    if (!mounted) return;
    if (widget.inSheet) Navigator.of(context).pop();
    final saved = ref.read(dxAllEntriesProvider).firstWhereOrNull((x) => x.id == e.id);
    if (saved != null && saved.experiences.isEmpty && mounted) {
      PrismToast.show(
        context,
        message: tr(
          context,
          'Saved. You can add details from the timeline.',
          'Guardado. Puedes añadir detalles desde la línea de tiempo.',
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final es = dxEs(context);
    final e = ref.watch(dxAllEntriesProvider).firstWhereOrNull((x) => x.id == widget.id);
    if (e == null || !e.isOngoing) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: DxHint(tr(context, 'This timer has ended.', 'Este temporizador ha terminado.')),
      );
    }
    final a = ref.read(dxActionsProvider);
    final d = e.durationAt(DateTime.now()) ?? Duration.zero;
    final s = ref.watch(dxSettingsProvider);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        widget.inSheet ? 16 : 0,
        0,
        widget.inSheet ? 16 : 0,
        widget.inSheet ? 16 : 0,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            s.showNumbers
                ? dxClock(d)
                : (e.isPaused ? tr(context, 'Paused', 'En pausa') : tr(context, 'Running', 'En curso')),
            textAlign: TextAlign.center,
            style: theme.textTheme.displaySmall?.copyWith(
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${tr(context, 'Started', 'Empezó')} ${dxDate(e.start!, es: es)} · ${dxTime(e.start!, h24: s.h24)}${e.isPaused ? ' · ${tr(context, 'paused', 'en pausa')}' : ''}',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          if (e.experiences.isNotEmpty) ...[
            const SizedBox(height: 8),
            Center(child: DxTag(dxEntryTitle(ref, context, e))),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: PrismButton(
                  label: e.isPaused ? tr(context, 'Resume', 'Reanudar') : tr(context, 'Pause', 'Pausar'),
                  icon: e.isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                  expanded: true,
                  onPressed: () => e.isPaused ? a.resume(e) : a.pause(e),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PrismButton(
                  label: tr(context, 'End', 'Terminar'),
                  icon: Icons.stop_rounded,
                  tone: PrismButtonTone.filled,
                  expanded: true,
                  onPressed: () => _stop(e),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              PrismButton(
                label: tr(context, 'Add details', 'Añadir detalles'),
                icon: Icons.edit_note,
                density: PrismControlDensity.compact,
                onPressed: () => showDxLog(context, editing: e),
              ),
              PrismButton(
                label: tr(context, 'Add update', 'Añadir nota'),
                icon: Icons.add_comment_outlined,
                density: PrismControlDensity.compact,
                onPressed: () => _update(e),
              ),
              PrismButton(
                label: tr(context, 'Correct start', 'Corregir inicio'),
                icon: Icons.history,
                density: PrismControlDensity.compact,
                onPressed: () async {
                  final t = await _pick(e.start ?? DateTime.now());
                  if (t == null) return;
                  if (t.isAfter(DateTime.now())) {
                    if (context.mounted) {
                      PrismToast.error(
                        context,
                        message: tr(
                          context,
                          'The start can’t be in the future.',
                          'El inicio no puede ser futuro.',
                        ),
                      );
                    }
                    return;
                  }
                  await a.correctTimes(e, start: t);
                },
              ),
            ],
          ),
          if (e.updates.isNotEmpty) ...[
            const SizedBox(height: 12),
            for (final u in e.updates.reversed.take(5))
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: DxHint('${dxTime(u.at, h24: s.h24)} — ${u.text}'),
              ),
          ],
          const SizedBox(height: 8),
          DxHint(
            tr(
              context,
              'Closing this or the app keeps the timer running until you end it.',
              'Cerrar esto o la app no detiene el temporizador hasta que lo termines.',
            ),
            icon: Icons.info_outline,
          ),
        ],
      ),
    );
  }
}
