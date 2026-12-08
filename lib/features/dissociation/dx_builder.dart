import 'package:collection/collection.dart';
import 'package:uuid/uuid.dart';

import 'package:prism_plurality/features/dissociation/dx_data.dart';
import 'package:prism_plurality/features/dissociation/dx_log.dart';
import 'package:prism_plurality/features/dissociation/dx_widgets.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

// ── Template list ────────────────────────────────────────────────────────────

Future<void> showDxBuilder(BuildContext context) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _TemplateList(scroll: scroll),
);

class _TemplateList extends ConsumerWidget {
  const _TemplateList({required this.scroll});
  final ScrollController scroll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final es = dxEs(context);
    final theme = Theme.of(context);
    final s = ref.watch(dxSettingsProvider);
    final all = ref.watch(dxTemplatesProvider(es));
    final mine = all.where((t) => !t.builtIn).toList();
    final presets = all.where((t) => t.builtIn).toList();
    final names = ref.watch(dxMemberNamesProvider);
    Widget tile(DxTemplate t) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: DxInset(
        onTap: () => showDxTemplateEditor(context, t),
        child: Row(
          children: [
            Icon(t.builtIn ? Icons.article_outlined : Icons.dashboard_customize_outlined, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.name, style: theme.textTheme.titleSmall),
                  Text(
                    [
                      tr(context, '${t.sections.length} sections', '${t.sections.length} secciones'),
                      if (t.fields.isNotEmpty)
                        tr(context, '${t.fields.length} questions', '${t.fields.length} preguntas'),
                      if (t.memberId != null) names[t.memberId] ?? '',
                      if (s.defaultTemplate == t.id) tr(context, 'default', 'predeterminada'),
                    ].join(' · '),
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
    return Column(
      children: [
        PrismSheetTopBar(
          title: tr(context, 'Log Builder', 'Constructor de registros'),
          trailing: PrismButton(
            label: tr(context, 'New', 'Nueva'),
            icon: Icons.add,
            tone: PrismButtonTone.filled,
            density: PrismControlDensity.compact,
            onPressed: () => showDxTemplateEditor(
              context,
              DxTemplate.fromPreset(
                dxPresets.firstWhere((p) => p.key == 'blank'),
                es: es,
              ).copyWith(name: tr(context, 'My template', 'Mi plantilla')),
              asNew: true,
            ),
          ),
        ),
        Expanded(
          child: ListView(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              DxHint(
                tr(
                  context,
                  'Choose which sections appear, in what order and what they’re called. Changing a template never alters entries already saved.',
                  'Elige qué secciones aparecen, en qué orden y cómo se llaman. Cambiar una plantilla nunca altera las entradas guardadas.',
                ),
              ),
              const SizedBox(height: 14),
              if (mine.isNotEmpty) ...[
                Text(tr(context, 'Your templates', 'Tus plantillas'), style: theme.textTheme.titleSmall),
                const SizedBox(height: 8),
                ...mine.map(tile),
                const SizedBox(height: 10),
              ],
              Text(tr(context, 'Starting points', 'Puntos de partida'), style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              ...presets.map(tile),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Template editor ──────────────────────────────────────────────────────────

Future<void> showDxTemplateEditor(BuildContext context, DxTemplate t, {bool asNew = false}) =>
    PrismSheet.showFullScreen<void>(
      context: context,
      builder: (ctx, scroll) => _TemplateEditor(initial: t, asNew: asNew || t.builtIn, scroll: scroll),
    );

class _TemplateEditor extends ConsumerStatefulWidget {
  const _TemplateEditor({required this.initial, required this.asNew, required this.scroll});
  final DxTemplate initial;
  final bool asNew;
  final ScrollController scroll;
  @override
  ConsumerState<_TemplateEditor> createState() => _TemplateEditorState();
}

class _TemplateEditorState extends ConsumerState<_TemplateEditor> {
  late DxTemplate _t = widget.initial;
  late final _name = TextEditingController(text: widget.initial.name);

  /// Every section, enabled ones first in their order.
  late List<String> _order = [
    ..._t.sections,
    for (final s in dxSections)
      if (!_t.sections.contains(s.key)) s.key,
  ];

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  DxTemplate get _current => _t.copyWith(
    name: _name.text.trim().isEmpty ? widget.initial.name : _name.text.trim(),
    sections: [
      for (final k in _order)
        if (_t.sections.contains(k)) k,
    ],
  );

  Future<void> _save({bool duplicate = false}) async {
    await ref.read(dxActionsProvider).saveTemplate(_current, asNew: widget.asNew || duplicate);
    if (!mounted) return;
    Navigator.of(context).pop();
    PrismToast.show(
      context,
      message: duplicate
          ? tr(context, 'Copy saved', 'Copia guardada')
          : tr(context, 'Template saved', 'Plantilla guardada'),
    );
  }

  Future<String?> _ask(String title, {String initial = ''}) async {
    final c = TextEditingController(text: initial);
    return PrismDialog.show<String>(
      context: context,
      title: title,
      builder: (ctx) =>
          PrismTextField(controller: c, autofocus: true, onSubmitted: (v) => Navigator.of(ctx).pop(v)),
      actions: [
        Builder(
          builder: (ctx) => PrismButton(
            label: tr(ctx, 'OK', 'OK'),
            tone: PrismButtonTone.filled,
            onPressed: () => Navigator.of(ctx).pop(c.text),
          ),
        ),
      ],
    );
  }

  void _toggleSection(String k, bool on) {
    final list = [..._t.sections];
    on ? list.add(k) : list.remove(k);
    setState(() => _t = _t.copyWith(sections: list));
  }

  void _toggleQuick(String k) {
    final list = [..._t.quickSections];
    if (!list.remove(k)) list.add(k);
    setState(() => _t = _t.copyWith(quickSections: list));
  }

  @override
  Widget build(BuildContext context) {
    final es = dxEs(context);
    final theme = Theme.of(context);
    final s = ref.watch(dxSettingsProvider);
    final members = ref.watch(dxMembersProvider);
    final names = ref.watch(dxMemberNamesProvider);
    final preset = dxPresets.firstWhereOrNull((p) => p.key == _t.preset);
    return Column(
      children: [
        PrismSheetTopBar(
          title: widget.initial.builtIn
              ? tr(context, 'Customize template', 'Personalizar plantilla')
              : tr(context, 'Edit template', 'Editar plantilla'),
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
              if (widget.initial.builtIn)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: DxHint(
                    tr(
                      context,
                      'Saving makes your own copy; the starting point stays as it is.',
                      'Al guardar se crea tu propia copia; el punto de partida no cambia.',
                    ),
                    icon: Icons.info_outline,
                  ),
                ),
              DxPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PrismTextField(
                      controller: _name,
                      labelText: tr(context, 'Template name', 'Nombre de la plantilla'),
                    ),
                    const SizedBox(height: 10),
                    PrismSelect<String>(
                      value: _t.memberId ?? '',
                      labelText: tr(context, 'For a headmate (optional)', 'Para un headmate (opcional)'),
                      items: [
                        PrismSelectItem(value: '', label: tr(context, 'Anyone', 'Cualquiera')),
                        for (final m in members) PrismSelectItem(value: m.id, label: names[m.id] ?? m.name),
                      ],
                      onChanged: (v) => setState(
                        () => _t = (v ?? '').isEmpty
                            ? _t.copyWith(clearMember: true)
                            : _t.copyWith(memberId: v),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              DxPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(tr(context, 'Sections', 'Secciones'), style: theme.textTheme.titleSmall),
                    DxHint(
                      tr(
                        context,
                        'Drag to reorder. Tap the pencil to rename or add a placeholder.',
                        'Arrastra para ordenar. Toca el lápiz para renombrar o añadir una pista.',
                      ),
                    ),
                    const SizedBox(height: 8),
                    ReorderableListView(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      buildDefaultDragHandles: false,
                      onReorder: (from, to) => setState(() {
                        final x = _order.removeAt(from);
                        _order.insert(to > from ? to - 1 : to, x);
                      }),
                      children: [
                        for (final (i, k) in _order.indexed)
                          Padding(
                            key: ValueKey(k),
                            padding: const EdgeInsets.only(bottom: 6),
                            child: DxInset(
                              padding: const EdgeInsets.fromLTRB(2, 2, 4, 2),
                              child: Row(
                                children: [
                                  ReorderableDragStartListener(
                                    index: i,
                                    child: const Padding(
                                      padding: EdgeInsets.all(10),
                                      child: Icon(Icons.drag_indicator),
                                    ),
                                  ),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(_t.sectionName(k, es), style: theme.textTheme.titleSmall),
                                        if (_t.sections.contains(k))
                                          InkWell(
                                            onTap: k == 'experience' ? null : () => _toggleQuick(k),
                                            child: Text(
                                              _t.quickSections.contains(k) || k == 'experience'
                                                  ? tr(context, 'In Quick Log', 'En registro rápido')
                                                  : tr(context, 'Detailed only', 'Solo detallado'),
                                              style: theme.textTheme.labelSmall?.copyWith(
                                                color: theme.colorScheme.primary,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  PrismIconButton(
                                    icon: Icons.edit_outlined,
                                    size: 36,
                                    tooltip: tr(context, 'Rename', 'Renombrar'),
                                    onPressed: () async {
                                      final n = await _ask(
                                        tr(context, 'Section name', 'Nombre de la sección'),
                                        initial: _t.renames[k] ?? '',
                                      );
                                      if (n == null || !context.mounted) return;
                                      final ph = await _ask(
                                        tr(context, 'Placeholder or hint (optional)', 'Pista (opcional)'),
                                        initial: _t.placeholders[k] ?? '',
                                      );
                                      setState(() {
                                        _t = _t.copyWith(
                                          renames: {..._t.renames, k: n.trim()}
                                            ..removeWhere((_, v) => v.isEmpty),
                                          placeholders: {..._t.placeholders, k: (ph ?? '').trim()}
                                            ..removeWhere((_, v) => v.isEmpty),
                                        );
                                      });
                                    },
                                  ),
                                  Switch(
                                    value: _t.sections.contains(k),
                                    onChanged: k == 'experience' ? null : (v) => _toggleSection(k, v),
                                  ),
                                ],
                              ),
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
                    Text(
                      tr(context, 'Descriptor categories offered', 'Categorías ofrecidas'),
                      style: theme.textTheme.titleSmall,
                    ),
                    DxHint(tr(context, 'None selected shows all.', 'Sin selección se muestran todas.')),
                    const SizedBox(height: 8),
                    DxChoiceWrap<DxCategory>(
                      options: dxCategories.where((c) => c.key != 'gen').toList(),
                      label: (c) => c.label(es),
                      selected: (c) => _t.categories.contains(c.key),
                      onTap: (c) {
                        final l = [..._t.categories];
                        if (!l.remove(c.key)) l.add(c.key);
                        setState(() => _t = _t.copyWith(categories: l));
                      },
                    ),
                    if (_t.sections.contains('measures')) ...[
                      const SizedBox(height: 14),
                      Text(
                        tr(context, 'Measures asked', 'Medidas preguntadas'),
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(height: 8),
                      DxChoiceWrap<DxMeasure>(
                        options: dxMeasures,
                        label: (m) => es ? m.es : m.en,
                        selected: (m) => _t.measures.contains(m.key),
                        onTap: (m) {
                          final l = [..._t.measures];
                          if (!l.remove(m.key)) l.add(m.key);
                          setState(() => _t = _t.copyWith(measures: l));
                        },
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              DxPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            tr(context, 'Your questions', 'Tus preguntas'),
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                        PrismButton(
                          label: tr(context, 'Add', 'Añadir'),
                          icon: Icons.add,
                          density: PrismControlDensity.compact,
                          enabled: _t.fields.length < dxMaxFields,
                          onPressed: () async {
                            final f = await showDxFieldEditor(context);
                            if (f == null) return;
                            setState(() {
                              _t = _t.copyWith(fields: [..._t.fields, f]);
                              if (!_t.sections.contains('custom')) {
                                _t = _t.copyWith(sections: [..._t.sections, 'custom']);
                              }
                            });
                          },
                        ),
                      ],
                    ),
                    if (_t.fields.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: DxHint(
                          tr(
                            context,
                            'Add your own questions: choices, sliders, ratings, yes/no/unsure, text or a time.',
                            'Añade tus preguntas: opciones, deslizadores, valoraciones, sí/no/no sé, texto u hora.',
                          ),
                        ),
                      )
                    else
                      ReorderableListView(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        buildDefaultDragHandles: false,
                        onReorder: (from, to) => setState(() {
                          final l = [..._t.fields];
                          final x = l.removeAt(from);
                          l.insert(to > from ? to - 1 : to, x);
                          _t = _t.copyWith(fields: l);
                        }),
                        children: [
                          for (final (i, f) in _t.fields.indexed)
                            Padding(
                              key: ValueKey(f.id),
                              padding: const EdgeInsets.only(top: 6),
                              child: DxInset(
                                padding: const EdgeInsets.fromLTRB(2, 2, 4, 2),
                                onTap: () async {
                                  final n = await showDxFieldEditor(context, editing: f);
                                  if (n == null) return;
                                  final l = [..._t.fields];
                                  l[i] = n;
                                  setState(() => _t = _t.copyWith(fields: l));
                                },
                                child: Row(
                                  children: [
                                    ReorderableDragStartListener(
                                      index: i,
                                      child: const Padding(
                                        padding: EdgeInsets.all(10),
                                        child: Icon(Icons.drag_indicator),
                                      ),
                                    ),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            f.label.isEmpty ? '—' : f.label,
                                            style: theme.textTheme.titleSmall,
                                          ),
                                          Text(
                                            '${es ? dxFieldTypes[f.type]?.$2 : dxFieldTypes[f.type]?.$1}${f.inQuick ? ' · ${tr(context, 'Quick Log', 'Rápido')}' : ''}',
                                            style: theme.textTheme.labelSmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                    PrismIconButton(
                                      icon: Icons.delete_outline,
                                      size: 36,
                                      tooltip: tr(context, 'Remove', 'Quitar'),
                                      onPressed: () => setState(
                                        () => _t = _t.copyWith(fields: [..._t.fields]..removeAt(i)),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    const SizedBox(height: 6),
                    DxHint(
                      tr(
                        context,
                        'Removing a question keeps past answers with the wording they had.',
                        'Quitar una pregunta conserva las respuestas pasadas con su texto original.',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              DxPanel(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: [
                    PrismListRow(
                      leading: const Icon(Icons.visibility_outlined),
                      title: Text(tr(context, 'Preview', 'Vista previa')),
                      showChevron: true,
                      onTap: () => _preview(context, _current),
                    ),
                    if (!widget.asNew)
                      PrismListRow(
                        leading: const Icon(Icons.copy_outlined),
                        title: Text(tr(context, 'Save as a copy', 'Guardar como copia')),
                        onTap: () => _save(duplicate: true),
                      ),
                    if (!widget.asNew && s.defaultTemplate != _t.id)
                      PrismListRow(
                        leading: const Icon(Icons.check_circle_outline),
                        title: Text(tr(context, 'Use as default', 'Usar como predeterminada')),
                        onTap: () async {
                          await ref.read(dxActionsProvider).saveSettings({'tpl': _t.id});
                          if (context.mounted) {
                            PrismToast.show(context, message: tr(context, 'Default set', 'Predeterminada'));
                          }
                        },
                      ),
                    if (widget.initial.builtIn && s.defaultTemplate != _t.id)
                      PrismListRow(
                        leading: const Icon(Icons.check_circle_outline),
                        title: Text(
                          tr(
                            context,
                            'Use this starting point as default',
                            'Usar este punto de partida por defecto',
                          ),
                        ),
                        onTap: () async {
                          await ref.read(dxActionsProvider).saveSettings({'tpl': widget.initial.id});
                          if (context.mounted) Navigator.of(context).pop();
                        },
                      ),
                    if (preset != null)
                      PrismListRow(
                        leading: const Icon(Icons.restart_alt),
                        title: Text(
                          tr(
                            context,
                            'Restore “${es ? preset.es : preset.en}” sections',
                            'Restaurar secciones de «${es ? preset.es : preset.en}»',
                          ),
                        ),
                        onTap: () => setState(() {
                          final base = DxTemplate.fromPreset(preset, es: es);
                          _t = _t.copyWith(
                            sections: base.sections,
                            categories: base.categories,
                            measures: base.measures,
                            renames: const {},
                            placeholders: const {},
                          );
                          _order = [
                            ...base.sections,
                            for (final x in dxSections)
                              if (!base.sections.contains(x.key)) x.key,
                          ];
                        }),
                      ),
                    if (!widget.asNew)
                      PrismListRow(
                        leading: const Icon(Icons.delete_outline),
                        title: Text(tr(context, 'Delete template', 'Eliminar plantilla')),
                        destructive: true,
                        onTap: () async {
                          final ok = await PrismDialog.confirm(
                            context: context,
                            title: tr(context, 'Delete this template?', '¿Eliminar esta plantilla?'),
                            message: tr(
                              context,
                              'Entries made with it stay exactly as they are.',
                              'Las entradas hechas con ella quedan igual.',
                            ),
                            confirmLabel: tr(context, 'Delete', 'Eliminar'),
                            destructive: true,
                          );
                          if (!ok) return;
                          await ref.read(dxActionsProvider).delete(_t.id);
                          if (s.defaultTemplate == _t.id) {
                            await ref.read(dxActionsProvider).saveSettings({'tpl': null});
                          }
                          if (context.mounted) Navigator.of(context).pop();
                        },
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _preview(BuildContext context, DxTemplate t) {
    final es = dxEs(context);
    PrismSheet.show<void>(
      context: context,
      title: t.name,
      subtitle: tr(context, 'Preview — nothing is saved', 'Vista previa — no se guarda nada'),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final k in t.sections)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: DxInset(
                  child: Row(
                    children: [
                      Icon(dxSections.firstWhereOrNull((x) => x.key == k)?.icon ?? Icons.tune, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(t.sectionName(k, es), style: Theme.of(ctx).textTheme.titleSmall),
                            if (t.placeholders[k] != null) DxHint(t.placeholders[k]!),
                            if (k == 'custom')
                              for (final f in t.fields) DxHint('• ${f.label}'),
                          ],
                        ),
                      ),
                      if (t.quickSections.contains(k) || k == 'experience') DxTag(tr(ctx, 'Quick', 'Rápido')),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ── Field editor ─────────────────────────────────────────────────────────────

Future<DxField?> showDxFieldEditor(BuildContext context, {DxField? editing}) => PrismSheet.show<DxField>(
  context: context,
  title: editing == null
      ? tr(context, 'New question', 'Nueva pregunta')
      : tr(context, 'Edit question', 'Editar pregunta'),
  builder: (ctx) => _FieldEditor(editing: editing),
);

class _FieldEditor extends StatefulWidget {
  const _FieldEditor({this.editing});
  final DxField? editing;
  @override
  State<_FieldEditor> createState() => _FieldEditorState();
}

class _FieldEditorState extends State<_FieldEditor> {
  late String _type = widget.editing?.type ?? 'single';
  late final _label = TextEditingController(text: widget.editing?.label ?? '');
  late final _opts = TextEditingController(text: widget.editing?.options.join('\n') ?? '');
  late final _ph = TextEditingController(text: widget.editing?.placeholder ?? '');
  late final _min = TextEditingController(text: (widget.editing?.min ?? 0).round().toString());
  late final _max = TextEditingController(text: (widget.editing?.max ?? 10).round().toString());
  late final _def = TextEditingController(text: widget.editing?.defaultValue?.toString() ?? '');
  late bool _quick = widget.editing?.inQuick ?? false;

  @override
  void dispose() {
    for (final c in [_label, _opts, _ph, _min, _max, _def]) {
      c.dispose();
    }
    super.dispose();
  }

  void _done() {
    if (_label.text.trim().isEmpty) {
      PrismToast.show(context, message: tr(context, 'Write the question.', 'Escribe la pregunta.'));
      return;
    }
    final opts = [
      for (final l in _opts.text.split('\n'))
        if (l.trim().isNotEmpty) l.trim(),
    ];
    if ((_type == 'single' || _type == 'multi') && opts.length < 2) {
      PrismToast.show(
        context,
        message: tr(context, 'Add at least two options.', 'Añade al menos dos opciones.'),
      );
      return;
    }
    final min = double.tryParse(_min.text) ?? 0;
    final max = double.tryParse(_max.text) ?? 10;
    Object? def;
    final d = _def.text.trim();
    if (d.isNotEmpty) {
      def = switch (_type) {
        'slider' || 'rating' => num.tryParse(d),
        'check' => d == 'true' || d == 'yes' ? true : null,
        'single' => opts.contains(d) ? d : null,
        'ynu' => const ['yes', 'no', 'unsure'].contains(d) ? d : null,
        'text' => d,
        _ => null,
      };
    }
    Navigator.of(context).pop(
      DxField(
        id: widget.editing?.id ?? const Uuid().v4(),
        type: _type,
        label: _label.text.trim(),
        options: opts,
        placeholder: _ph.text.trim().isEmpty ? null : _ph.text.trim(),
        min: min,
        max: max > min ? max : min + 1,
        defaultValue: def,
        inQuick: _quick,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final es = dxEs(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.editing == null) ...[
            DxChoiceWrap<String>(
              options: dxFieldTypes.keys.toList(),
              label: (k) => es ? dxFieldTypes[k]!.$2 : dxFieldTypes[k]!.$1,
              selected: (k) => k == _type,
              onTap: (k) => setState(() => _type = k),
            ),
            const SizedBox(height: 12),
          ],
          PrismTextField(controller: _label, labelText: tr(context, 'Question', 'Pregunta'), autofocus: true),
          if (_type == 'single' || _type == 'multi') ...[
            const SizedBox(height: 10),
            PrismTextField(
              controller: _opts,
              labelText: tr(context, 'Options, one per line', 'Opciones, una por línea'),
              minLines: 3,
              maxLines: 8,
            ),
          ],
          if (_type == 'slider') ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: PrismTextField(
                    controller: _min,
                    labelText: tr(context, 'Min', 'Mín'),
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: PrismTextField(
                    controller: _max,
                    labelText: tr(context, 'Max', 'Máx'),
                    keyboardType: TextInputType.number,
                  ),
                ),
              ],
            ),
          ],
          if (_type == 'text') ...[
            const SizedBox(height: 10),
            PrismTextField(controller: _ph, labelText: tr(context, 'Placeholder', 'Texto de ayuda')),
          ],
          if (_type != 'time' && _type != 'multi') ...[
            const SizedBox(height: 10),
            PrismTextField(
              controller: _def,
              labelText: tr(context, 'Default answer (optional)', 'Respuesta por defecto (opcional)'),
              helperText: switch (_type) {
                'ynu' => 'yes / no / unsure',
                'check' => 'true',
                _ => null,
              },
            ),
          ],
          PrismSwitchRow(
            title: tr(context, 'Also ask in Quick Log', 'Preguntar también en el registro rápido'),
            value: _quick,
            padding: const EdgeInsets.symmetric(vertical: 8),
            onChanged: (v) => setState(() => _quick = v),
          ),
          const SizedBox(height: 6),
          PrismButton(
            label: tr(context, 'Done', 'Listo'),
            tone: PrismButtonTone.filled,
            expanded: true,
            onPressed: _done,
          ),
        ],
      ),
    );
  }
}

// ── Descriptor library ───────────────────────────────────────────────────────

Future<void> showDxLibrary(BuildContext context) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _Library(scroll: scroll),
);

class _Library extends ConsumerStatefulWidget {
  const _Library({required this.scroll});
  final ScrollController scroll;
  @override
  ConsumerState<_Library> createState() => _LibraryState();
}

class _LibraryState extends ConsumerState<_Library> {
  String _cat = 'dp';

  @override
  Widget build(BuildContext context) {
    final es = dxEs(context);
    final theme = Theme.of(context);
    final s = ref.watch(dxSettingsProvider);
    final a = ref.read(dxActionsProvider);
    final prefs = s.descriptorPrefs;
    final custom = ref.watch(dxCustomDescriptorsProvider).where((d) => d.category == _cat).toList();
    final builtIn = dxBuiltInDescriptors.where((d) => d.cat == _cat).toList();
    final catHidden = s.hiddenCategories.contains(_cat);
    return Column(
      children: [
        PrismSheetTopBar(
          title: tr(context, 'Descriptor library', 'Biblioteca de descriptores'),
          trailing: PrismButton(
            label: tr(context, 'New', 'Nuevo'),
            icon: Icons.add,
            tone: PrismButtonTone.filled,
            density: PrismControlDensity.compact,
            onPressed: () => showDxDescriptorEditor(context, category: _cat),
          ),
        ),
        Expanded(
          child: ListView(
            controller: widget.scroll,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                child: Row(
                  children: [
                    for (final c in dxCategories) ...[
                      PrismChip(
                        label: c.label(es),
                        avatar: Icon(c.icon, size: 16),
                        selected: _cat == c.key,
                        onTap: () => setState(() => _cat = c.key),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              DxPanel(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: PrismSwitchRow(
                  title: tr(context, 'Show this category in pickers', 'Mostrar esta categoría'),
                  value: !catHidden,
                  onChanged: (v) {
                    final h = {...s.hiddenCategories};
                    v ? h.remove(_cat) : h.add(_cat);
                    a.saveSettings({'hideCats': h.toList()});
                  },
                ),
              ),
              const SizedBox(height: 12),
              if (custom.isNotEmpty) ...[
                Text(tr(context, 'Your descriptors', 'Tus descriptores'), style: theme.textTheme.titleSmall),
                const SizedBox(height: 8),
                for (final d in custom)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: DxInset(
                      onTap: () => showDxDescriptorEditor(context, editing: d),
                      child: Row(
                        children: [
                          if (d.color != null)
                            Container(
                              width: 12,
                              height: 12,
                              margin: const EdgeInsets.only(right: 10),
                              decoration: BoxDecoration(color: Color(d.color!), shape: BoxShape.circle),
                            ),
                          Expanded(
                            child: Text(
                              '${d.emoji == null ? '' : '${d.emoji} '}${d.name}${d.subcategory == null ? '' : ' · ${d.subcategory}'}',
                              style: theme.textTheme.titleSmall,
                            ),
                          ),
                          if (d.favorite) const Icon(Icons.star_rounded, size: 18),
                          const Icon(Icons.chevron_right),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 10),
              ],
              Text(tr(context, 'Built in', 'Incluidos'), style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              for (final d in builtIn)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: DxInset(
                    padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                (prefs[d.key]?['name'] as String?) ?? (es ? d.es : d.en),
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: prefs[d.key]?['hidden'] == true
                                      ? theme.colorScheme.onSurfaceVariant
                                      : null,
                                  decoration: prefs[d.key]?['hidden'] == true
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                              if (prefs[d.key]?['name'] != null) DxHint(es ? d.es : d.en),
                            ],
                          ),
                        ),
                        PrismIconButton(
                          icon: prefs[d.key]?['fav'] == true
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          size: 36,
                          tooltip: tr(context, 'Favourite', 'Favorito'),
                          onPressed: () =>
                              a.setDescriptorPref(d.key, {'fav': prefs[d.key]?['fav'] == true ? null : true}),
                        ),
                        PrismIconButton(
                          icon: Icons.edit_outlined,
                          size: 36,
                          tooltip: tr(context, 'Rename', 'Renombrar'),
                          onPressed: () async {
                            final c = TextEditingController(text: (prefs[d.key]?['name'] as String?) ?? '');
                            final v = await PrismDialog.show<String>(
                              context: context,
                              title: tr(context, 'Your word for it', 'Tu palabra para esto'),
                              builder: (ctx) =>
                                  PrismTextField(controller: c, autofocus: true, hintText: es ? d.es : d.en),
                              actions: [
                                Builder(
                                  builder: (ctx) => PrismButton(
                                    label: tr(ctx, 'Save', 'Guardar'),
                                    tone: PrismButtonTone.filled,
                                    onPressed: () => Navigator.of(ctx).pop(c.text),
                                  ),
                                ),
                              ],
                            );
                            if (v != null) {
                              await a.setDescriptorPref(d.key, {'name': v.trim().isEmpty ? null : v.trim()});
                            }
                          },
                        ),
                        PrismIconButton(
                          icon: prefs[d.key]?['hidden'] == true
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          size: 36,
                          tooltip: prefs[d.key]?['hidden'] == true
                              ? tr(context, 'Show', 'Mostrar')
                              : tr(context, 'Hide', 'Ocultar'),
                          onPressed: () => a.setDescriptorPref(d.key, {
                            'hidden': prefs[d.key]?['hidden'] == true ? null : true,
                          }),
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              DxHint(
                tr(
                  context,
                  'Renaming changes the word shown going forward. Past entries keep their saved wording when the original is unavailable.',
                  'Renombrar cambia la palabra que se muestra a partir de ahora.',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
