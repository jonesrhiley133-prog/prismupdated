import 'dart:async';
import 'dart:convert';

import 'package:go_router/go_router.dart';

import 'package:prism_plurality/core/router/app_routes.dart';
import 'package:prism_plurality/features/fronting_roles/roles_data.dart';
import 'package:prism_plurality/features/members/providers/member_groups_providers.dart';
import 'package:prism_plurality/features/polls/hub/poll_card.dart';
import 'package:prism_plurality/features/polls/hub/poll_data.dart';
import 'package:prism_plurality/features/polls/hub/poll_model.dart';
import 'package:prism_plurality/features/polls/hub/poll_templates.dart';
import 'package:prism_plurality/features/polls/hub/poll_widgets.dart';
import 'package:prism_plurality/features/subsystems/hub/subsystem_data.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/widgets/prism_expandable_section.dart';
import 'package:prism_plurality/shared/utils/prism_image_picker.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

bool _es(BuildContext c) => Localizations.maybeLocaleOf(c)?.languageCode == 'es';

/// Opens the creation studio. Pass [editing] to edit a poll, [spec] to start
/// from a prepared spec (template, follow-up, shortcut) or [draftId] to
/// resume a draft. Returns the published poll id.
Future<String?> showPollStudio(BuildContext context, {PollView? editing, PollSpec? spec, String? draftId, String? format}) {
  return PrismSheet.showFullScreen<String>(
    context: context,
    builder: (ctx, scroll) => PollStudio(editing: editing, spec: spec, draftId: draftId, format: format, scroll: scroll),
  );
}

class PollStudio extends ConsumerStatefulWidget {
  const PollStudio({super.key, this.editing, this.spec, this.draftId, this.format, this.scroll});
  final PollView? editing;
  final PollSpec? spec;
  final String? draftId;
  final String? format;
  final ScrollController? scroll;

  @override
  ConsumerState<PollStudio> createState() => _PollStudioState();
}

class _PollStudioState extends ConsumerState<PollStudio> {
  late PollSpec s;
  String? _draftId;
  Timer? _autosave;
  bool _dirty = false;
  bool _busy = false;
  late final TextEditingController _title;
  late final TextEditingController _desc;

  bool get _editing => widget.editing != null;

  @override
  void initState() {
    super.initState();
    _draftId = widget.draftId;
    if (widget.editing != null) {
      s = PollSpec.fromPoll(widget.editing!);
    } else if (widget.spec != null) {
      s = widget.spec!;
    } else if (widget.draftId != null) {
      final rec = ref.read(pollDraftsProvider).where((r) => r.id == widget.draftId).firstOrNull;
      final raw = rec?.str('spec');
      s = raw == null ? PollSpec() : PollSpec.fromJson(Map<String, dynamic>.from(jsonDecode(raw) as Map));
    } else {
      s = PollSpec(format: widget.format ?? PollFormats.single);
    }
    if (!_editing) {
      s.creator ??= ref.read(pollIdentityProvider);
      if (s.options.isEmpty && _needsOptions(s.format)) s.options = [OptionSpec(''), OptionSpec('')];
    }
    _title = TextEditingController(text: s.title);
    _desc = TextEditingController(text: s.description);
  }

  @override
  void dispose() {
    _autosave?.cancel();
    _title.dispose();
    _desc.dispose();
    super.dispose();
  }

  static bool _needsOptions(String f) => !{
    PollFormats.quick,
    PollFormats.agreement,
    PollFormats.consensus,
    PollFormats.emoji,
    PollFormats.scale,
    PollFormats.open,
    PollFormats.feedback,
    PollFormats.slider,
    PollFormats.questionnaire,
    PollFormats.date,
    PollFormats.time,
    PollFormats.availability,
    PollFormats.suggestion,
  }.contains(f);

  /// Records a change and schedules an auto-saved draft (new polls only).
  void _changed([VoidCallback? f]) {
    setState(() {
      f?.call();
      _dirty = true;
    });
    if (_editing) return;
    _autosave?.cancel();
    _autosave = Timer(const Duration(milliseconds: 1500), _saveDraft);
  }

  bool get _blank => s.title.trim().isEmpty && s.description.trim().isEmpty && s.options.every((o) => o.text.trim().isEmpty);

  Future<void> _saveDraft() async {
    if (!mounted || _editing || _blank) return;
    _draftId = await ref.read(pollActionsProvider).saveDraft(s, draftId: _draftId);
  }

  Future<void> _close() async {
    _autosave?.cancel();
    if (!_editing && _dirty && !_blank) {
      await _saveDraft();
      if (mounted) PrismToast.show(context, message: tr(context, 'Saved to drafts', 'Guardada en borradores'));
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _publish() async {
    final problem = s.problem(context);
    if (problem != null) {
      PrismToast.error(context, message: problem);
      return;
    }
    _autosave?.cancel();
    setState(() => _busy = true);
    final spanish = _es(context);
    try {
      if (_editing) {
        final p = widget.editing!;
        var newRound = false;
        if (p.voters.isNotEmpty && _optionsChanged(p)) {
          final choice = await _askVotesChoice();
          if (choice == null) {
            setState(() => _busy = false);
            return;
          }
          newRound = choice;
        }
        await ref.read(pollActionsProvider).edit(p, s, spanish: spanish, newRound: newRound);
        if (mounted) {
          PrismToast.success(context, message: tr(context, 'Poll updated', 'Encuesta actualizada'));
          Navigator.of(context).pop(p.id);
        }
      } else {
        final id = await ref.read(pollActionsProvider).publish(s, spanish: spanish, draftId: _draftId);
        if (mounted) {
          PrismToast.success(context, message: tr(context, 'Poll published', 'Encuesta publicada'));
          Navigator.of(context).pop(id);
        }
      }
    } catch (e) {
      if (mounted) PrismToast.error(context, message: '$e');
      if (mounted) setState(() => _busy = false);
    }
  }

  bool _optionsChanged(PollView p) {
    final before = PollSpec.fromPoll(p).options;
    final after = s.options.where((o) => o.text.trim().isNotEmpty).toList();
    if (before.length != after.length) return true;
    for (var i = 0; i < before.length; i++) {
      if (before[i].id != after[i].id || before[i].text.trim() != after[i].text.trim()) return true;
    }
    return false;
  }

  /// true = new voting round, false = keep votes, null = cancel.
  Future<bool?> _askVotesChoice() async {
    bool? out;
    await PrismSheet.show(
      context: context,
      title: tr(context, 'This poll already has votes', 'Esta encuesta ya tiene votos'),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tr(ctx, 'Changing options can change what people voted for. Votes on removed options are lost.', 'Cambiar opciones puede alterar lo que se votó. Los votos de opciones eliminadas se pierden.')),
          const SizedBox(height: 12),
          PrismListRow(
            leading: Icon(PhosphorIcons.checks()),
            title: Text(tr(ctx, 'Keep the votes', 'Mantener los votos')),
            subtitle: Text(tr(ctx, 'Votes on unchanged options stay.', 'Se conservan los votos de opciones sin cambios.')),
            onTap: () {
              out = false;
              Navigator.of(ctx).pop();
            },
          ),
          PrismListRow(
            leading: Icon(PhosphorIcons.arrowsClockwise()),
            title: Text(tr(ctx, 'Start a new voting round', 'Nueva ronda de votación')),
            subtitle: Text(tr(ctx, 'Clears every vote so everyone votes again.', 'Borra todos los votos para votar de nuevo.')),
            onTap: () {
              out = true;
              Navigator.of(ctx).pop();
            },
          ),
        ]),
      ),
    );
    return out;
  }

  void _setFormat(String f) => _changed(() {
    s.format = f;
    if (_needsOptions(f) && s.options.where((o) => o.text.trim().isNotEmpty).length < 2) {
      while (s.options.length < 2) {
        s.options.add(OptionSpec(''));
      }
    }
    if (f == PollFormats.thisOrThat && s.options.length > 2) s.options = s.options.take(2).toList();
    if (f == PollFormats.matrix) s.config['columns'] ??= [for (final a in agreementLevels) _es(context) ? a.$2 : a.$1];
    if (f == PollFormats.questionnaire) s.config['questions'] ??= <Object?>[];
  });

  Future<void> _applyTemplate() async {
    final t = await showTemplatePicker(context, ref);
    if (t == null) return;
    _changed(() {
      s = t..creator = s.creator;
      _title.text = s.title;
      _desc.text = s.description;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final f = s.spec;
    return Column(children: [
      PrismTopBar(
        title: _editing ? tr(context, 'Edit poll', 'Editar encuesta') : tr(context, 'New poll', 'Nueva encuesta'),
        showBackButton: false,
        leading: PrismIconButton(icon: PhosphorIcons.x(), tooltip: tr(context, 'Close', 'Cerrar'), onPressed: _close),
        actions: [
          if (!_editing)
            PrismIconButton(icon: PhosphorIcons.bookmarks(), tooltip: tr(context, 'Templates', 'Plantillas'), onPressed: _applyTemplate),
        ],
      ),
      Expanded(
        child: ListView(
          controller: widget.scroll,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
          children: [
            _section(
              icon: pollFormatIcon(s.format),
              title: tr(context, 'Poll type', 'Tipo'),
              subtitle: tr(context, f.en, f.es),
              expanded: !_editing,
              child: _editing ? Text(tr(context, 'The type can’t change after publishing.', 'El tipo no se puede cambiar tras publicar.')) : _typeGrid(),
            ),
            _section(
              icon: PhosphorIcons.textT(),
              title: tr(context, 'Question', 'Pregunta'),
              expanded: true,
              child: _questionSection(),
            ),
            if (s.format != PollFormats.open && s.format != PollFormats.feedback)
              _section(icon: PhosphorIcons.listBullets(), title: _optionsTitle(), expanded: true, child: _optionsSection()),
            _section(icon: PhosphorIcons.sliders(), title: tr(context, 'Voting rules', 'Reglas de votación'), child: _rulesSection()),
            _section(icon: PhosphorIcons.usersThree(), title: tr(context, 'Who can vote', 'Quién vota'), subtitle: _audienceSummary(), child: _audienceSection()),
            _section(icon: PhosphorIcons.calendarDots(), title: tr(context, 'Schedule', 'Programación'), subtitle: _scheduleSummary(), child: _scheduleSection()),
            _section(icon: PhosphorIcons.chatsCircle(), title: tr(context, 'Discussion', 'Debate'), child: _discussionSection()),
            _section(icon: PhosphorIcons.folders(), title: tr(context, 'Organise', 'Organizar'), child: _organiseSection()),
            _section(icon: PhosphorIcons.eye(), title: tr(context, 'Preview', 'Vista previa'), child: _preview()),
          ],
        ),
      ),
      SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4)))),
          child: Row(children: [
            if (!_editing)
              PrismButton(
                label: tr(context, 'Save as template', 'Guardar plantilla'),
                icon: PhosphorIcons.bookmarkSimple(),
                onPressed: () async {
                  if (s.title.trim().isEmpty) {
                    PrismToast.error(context, message: tr(context, 'Give the poll a question.', 'Escribe la pregunta.'));
                    return;
                  }
                  await ref.read(pollActionsProvider).saveTemplate(s);
                  if (context.mounted) PrismToast.success(context, message: tr(context, 'Template saved', 'Plantilla guardada'));
                },
              ),
            const Spacer(),
            PrismButton(
              label: _editing ? tr(context, 'Save changes', 'Guardar cambios') : (s.opensAt != null && s.opensAt!.isAfter(DateTime.now()) ? tr(context, 'Schedule', 'Programar') : tr(context, 'Publish', 'Publicar')),
              icon: PhosphorIcons.paperPlaneRight(),
              tone: PrismButtonTone.filled,
              enabled: !_busy,
              onPressed: _publish,
            ),
          ]),
        ),
      ),
    ]);
  }

  Widget _section({required IconData icon, required String title, String? subtitle, bool expanded = false, required Widget child}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: PrismExpandableSection(
        leading: Icon(icon, size: 20),
        title: Text(title, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
        subtitle: subtitle == null ? null : Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
        initiallyExpanded: expanded,
        children: [child],
      ),
    );
  }

  // ── Type ──

  Widget _typeGrid() {
    final theme = Theme.of(context);
    return LayoutBuilder(builder: (context, c) {
      final cols = (c.maxWidth / 150).floor().clamp(2, 6);
      return GridView.count(
        crossAxisCount: cols,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 1.25,
        children: [
          for (final f in PollFormats.list)
            PrismSurface(
              padding: const EdgeInsets.all(10),
              tone: f.id == s.format ? PrismSurfaceTone.accent : PrismSurfaceTone.subtle,
              semanticLabel: '${tr(context, f.en, f.es)}. ${tr(context, f.helpEn, f.helpEs)}',
              onTap: () => _setFormat(f.id),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(pollFormatIcon(f.id), size: 20, color: f.id == s.format ? theme.colorScheme.primary : null),
                const SizedBox(height: 6),
                Text(tr(context, f.en, f.es), maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Expanded(child: Text(tr(context, f.helpEn, f.helpEs), maxLines: 3, overflow: TextOverflow.fade, style: theme.textTheme.bodySmall)),
              ]),
            ),
        ],
      );
    });
  }

  // ── Question ──

  Widget _questionSection() {
    final cats = ref.watch(pollCategoryListProvider);
    final cat = categoryById(cats, s.category);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      PrismTextField(controller: _title, labelText: tr(context, 'Question', 'Pregunta'), maxLines: 3, minLines: 1, textCapitalization: TextCapitalization.sentences, onChanged: (v) => _changed(() => s.title = v)),
      const SizedBox(height: 10),
      PrismTextField(controller: _desc, labelText: tr(context, 'Description (optional)', 'Descripción (opcional)'), maxLines: 6, minLines: 2, textCapitalization: TextCapitalization.sentences, onChanged: (v) => _changed(() => s.description = v)),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [
        PrismChip(
          label: cat == null ? tr(context, 'Category', 'Categoría') : categoryName(context, cat),
          avatar: cat?.emoji != null ? Text(cat!.emoji!) : Icon(cat?.icon ?? PhosphorIcons.tag(), size: 16),
          selected: cat != null,
          onTap: () async {
            final picked = await pickPollCategory(context, ref, s.category);
            if (picked != null) _changed(() => s.category = picked.isEmpty ? null : picked);
          },
        ),
        PrismChip(
          label: s.cover == null ? tr(context, 'Cover image', 'Portada') : tr(context, 'Change cover', 'Cambiar portada'),
          avatar: Icon(PhosphorIcons.image(), size: 16),
          selected: s.cover != null,
          onTap: () async {
            final id = await PrismMedia.pickImage(ref, spec: PrismCropSpec.banner);
            if (id != null) _changed(() => s.cover = id);
          },
        ),
        if (s.cover != null)
          PrismChip(label: tr(context, 'Remove cover', 'Quitar portada'), avatar: Icon(PhosphorIcons.x(), size: 16), selected: false, onTap: () => _changed(() => s.cover = null)),
        PrismChip(
          label: s.attachments.isEmpty ? tr(context, 'Attach images', 'Adjuntar imágenes') : tr(context, '${s.attachments.length} attached', '${s.attachments.length} adjuntas'),
          avatar: Icon(PhosphorIcons.paperclip(), size: 16),
          selected: s.attachments.isNotEmpty,
          onTap: () async {
            final ids = await PrismMedia.pickImages(ref);
            if (ids.isNotEmpty) _changed(() => s.attachments = [...s.attachments, ...ids]);
          },
        ),
        PrismChip(
          label: s.creator == null ? tr(context, 'Created by', 'Creada por') : (ref.watch(pollNamesProvider)[s.creator] ?? '—'),
          avatar: Icon(PhosphorIcons.userCircle(), size: 16),
          selected: s.creator != null,
          onTap: _editing
              ? () => PrismToast.show(context, message: tr(context, 'The creator can’t change after publishing.', 'No se puede cambiar quién la creó.'))
              : () async {
                  final ids = await pickPollMembers(context, ref, title: tr(context, 'Created by', 'Creada por'), selected: [?s.creator], single: true);
                  if (ids != null) _changed(() => s.creator = ids.firstOrNull);
                },
        ),
      ]),
      if (s.cover != null) ...[
        const SizedBox(height: 10),
        ClipRRect(borderRadius: BorderRadius.circular(12), child: PrismMediaView(id: s.cover!, height: 120, width: double.infinity)),
      ],
      if (s.attachments.isNotEmpty) ...[
        const SizedBox(height: 10),
        SizedBox(
          height: 72,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (final a in s.attachments)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Stack(children: [
                  ClipRRect(borderRadius: BorderRadius.circular(10), child: PrismMediaView(id: a, width: 72, height: 72)),
                  Positioned(
                    right: 0,
                    top: 0,
                    child: PrismIconButton(icon: PhosphorIcons.x(), size: 28, tooltip: tr(context, 'Remove', 'Quitar'), onPressed: () => _changed(() => s.attachments.remove(a))),
                  ),
                ]),
              ),
          ]),
        ),
      ],
      const SizedBox(height: 12),
      _TagEditor(tags: s.tags, onChanged: (t) => _changed(() => s.tags = t)),
    ]);
  }

  // ── Options ──

  String _optionsTitle() => switch (s.format) {
    PollFormats.date => tr(context, 'Dates', 'Fechas'),
    PollFormats.time => tr(context, 'Times', 'Horas'),
    PollFormats.availability => tr(context, 'Time slots', 'Franjas'),
    PollFormats.matrix => tr(context, 'Statements and columns', 'Afirmaciones y columnas'),
    PollFormats.questionnaire => tr(context, 'Questions', 'Preguntas'),
    PollFormats.preference => tr(context, 'Categories and choices', 'Categorías y opciones'),
    PollFormats.slider => tr(context, 'Range', 'Rango'),
    PollFormats.scale => tr(context, 'Scale', 'Escala'),
    PollFormats.tournament => tr(context, 'Entrants', 'Participantes'),
    PollFormats.consensus => tr(context, 'Responses', 'Respuestas'),
    _ => tr(context, 'Options', 'Opciones'),
  };

  num _cfg(String k, num fallback) => (s.config[k] as num?) ?? fallback;

  Widget _numberField(String label, String key, num fallback, {bool decimal = false}) => PrismTextField(
    key: ValueKey('$key-${s.format}'),
    initialValue: '${_cfg(key, fallback)}',
    labelText: label,
    keyboardType: TextInputType.numberWithOptions(decimal: decimal, signed: true),
    onChanged: (v) {
      final n = decimal ? num.tryParse(v) : int.tryParse(v);
      if (n != null) _changed(() => s.config[key] = n);
    },
  );

  Widget _optionsSection() {
    final spanish = _es(context);
    switch (s.format) {
      case PollFormats.quick:
        final set = (s.config['quick'] as List?)?.map((e) => '$e').toSet() ?? {'yes', 'no', 'maybe'};
        return Wrap(spacing: 8, runSpacing: 8, children: [
          for (final q in quickLevels)
            PrismChip(
              label: spanish ? q.$3 : q.$2,
              selected: set.contains(q.$1),
              onTap: () => _changed(() {
                set.contains(q.$1) ? set.remove(q.$1) : set.add(q.$1);
                s.config['quick'] = [for (final x in quickLevels) if (set.contains(x.$1)) x.$1];
              }),
            ),
        ]);
      case PollFormats.consensus:
        return Text([for (final c in consensusLevels) spanish ? c.$2 : c.$1].join(' · '));
      case PollFormats.scale:
        return Row(children: [
          Expanded(child: _numberField(tr(context, 'From', 'Desde'), 'min', 1)),
          const SizedBox(width: 10),
          Expanded(child: _numberField(tr(context, 'To', 'Hasta'), 'max', 5)),
        ]);
      case PollFormats.slider:
        return Column(children: [
          Row(children: [
            Expanded(child: _numberField(tr(context, 'Minimum', 'Mínimo'), 'min', 0, decimal: true)),
            const SizedBox(width: 10),
            Expanded(child: _numberField(tr(context, 'Maximum', 'Máximo'), 'max', 10, decimal: true)),
          ]),
          const SizedBox(height: 10),
          PrismTextField(
            key: ValueKey('unit-${s.format}'),
            initialValue: s.config['unit'] as String? ?? '',
            labelText: tr(context, 'Unit (optional, e.g. h, %, €)', 'Unidad (opcional, p. ej. h, %, €)'),
            onChanged: (v) => _changed(() => v.trim().isEmpty ? s.config.remove('unit') : s.config['unit'] = v.trim()),
          ),
        ]);
      case PollFormats.questionnaire:
        return _QuestionsEditor(
          questions: [for (final q in (s.config['questions'] as List? ?? const [])) Question.fromJson(q)],
          onChanged: (qs) => _changed(() => s.config['questions'] = [for (final q in qs) q.toJson()]),
        );
      case PollFormats.date:
      case PollFormats.time:
      case PollFormats.availability:
        return _slotEditor();
      default:
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (s.format == PollFormats.stars) ...[_numberField(tr(context, 'Number of stars', 'Número de estrellas'), 'stars', 5), const SizedBox(height: 10)],
          if (s.format == PollFormats.budget) ...[_numberField(tr(context, 'Points each voter shares', 'Puntos que reparte cada votante'), 'budget', 100), const SizedBox(height: 10)],
          if (s.format == PollFormats.matrix) ...[
            Text(tr(context, 'Answer columns', 'Columnas de respuesta'), style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 6),
            _StringListEditor(
              items: [for (final c in (s.config['columns'] as List? ?? const [])) '$c'],
              hint: tr(context, 'Column', 'Columna'),
              onChanged: (l) => _changed(() => s.config['columns'] = l),
            ),
            const SizedBox(height: 12),
            Text(tr(context, 'Statements', 'Afirmaciones'), style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 6),
          ],
          if (s.format == PollFormats.suggestion)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(tr(context, 'Add a few to start (optional). Voters can suggest more.', 'Añade algunas para empezar (opcional). Se pueden sugerir más.'), style: Theme.of(context).textTheme.bodySmall),
            ),
          _optionList(),
        ]);
    }
  }

  Widget _optionList() {
    final theme = Theme.of(context);
    final image = s.format == PollFormats.image;
    final pref = s.format == PollFormats.preference;
    final fixedTwo = s.format == PollFormats.thisOrThat;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ReorderableListView(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        buildDefaultDragHandles: false,
        onReorderItem: (a, b) => _changed(() => s.options.insert(b, s.options.removeAt(a))),
        children: [
          for (final (i, o) in s.options.indexed)
            Padding(
              key: ObjectKey(o),
              padding: const EdgeInsets.only(bottom: 8),
              child: PrismSurface(
                padding: const EdgeInsets.fromLTRB(6, 6, 6, 6),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    ReorderableDragStartListener(
                      index: i,
                      child: Padding(padding: const EdgeInsets.all(6), child: Icon(PhosphorIcons.dotsSixVertical(), size: 18, semanticLabel: tr(context, 'Drag to reorder', 'Arrastra para ordenar'))),
                    ),
                    if (o.image != null) ...[ClipRRect(borderRadius: BorderRadius.circular(8), child: PrismMediaView(id: o.image!, width: 44, height: 36)), const SizedBox(width: 6)]
                    else if (o.emoji != null) ...[Text(o.emoji!, style: const TextStyle(fontSize: 20)), const SizedBox(width: 6)],
                    if (o.color != null) ...[Container(width: 10, height: 28, decoration: BoxDecoration(color: hexColor(o.color), borderRadius: BorderRadius.circular(4))), const SizedBox(width: 6)],
                    Expanded(
                      child: PrismTextField(
                        key: ValueKey('opt-${identityHashCode(o)}'),
                        initialValue: o.text,
                        hintText: pref ? tr(context, 'Category ${i + 1}', 'Categoría ${i + 1}') : tr(context, 'Option ${i + 1}', 'Opción ${i + 1}'),
                        isDense: true,
                        onChanged: (v) => _changed(() => o.text = v),
                      ),
                    ),
                    PrismIconButton(icon: PhosphorIcons.arrowUp(), size: 32, tooltip: tr(context, 'Move up', 'Subir'), enabled: i > 0, onPressed: () => _changed(() => s.options.insert(i - 1, s.options.removeAt(i)))),
                    PrismIconButton(icon: PhosphorIcons.arrowDown(), size: 32, tooltip: tr(context, 'Move down', 'Bajar'), enabled: i < s.options.length - 1, onPressed: () => _changed(() => s.options.insert(i + 1, s.options.removeAt(i)))),
                    PrismIconButton(icon: PhosphorIcons.slidersHorizontal(), size: 32, tooltip: tr(context, 'Option details', 'Detalles'), onPressed: () => _editOption(o)),
                    PrismIconButton(
                      icon: PhosphorIcons.trash(),
                      size: 32,
                      tooltip: tr(context, 'Remove', 'Quitar'),
                      enabled: !fixedTwo || s.options.length > 2,
                      onPressed: () => _changed(() => s.options.removeAt(i)),
                    ),
                  ]),
                  if (o.description != null && o.description!.isNotEmpty)
                    Padding(padding: const EdgeInsets.fromLTRB(36, 4, 8, 2), child: Text(o.description!, style: theme.textTheme.bodySmall)),
                  if (pref)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(36, 6, 6, 4),
                      child: _StringListEditor(items: o.choices, hint: tr(context, 'Choice', 'Opción'), onChanged: (l) => _changed(() => o.choices = l)),
                    ),
                ]),
              ),
            ),
        ],
      ),
      Wrap(spacing: 8, runSpacing: 8, children: [
        if (!fixedTwo || s.options.length < 2)
          PrismButton(
            label: pref ? tr(context, 'Add category', 'Añadir categoría') : tr(context, 'Add option', 'Añadir opción'),
            icon: PhosphorIcons.plus(),
            onPressed: () => _changed(() => s.options.add(OptionSpec(''))),
          ),
        if (image || s.format == PollFormats.single || s.format == PollFormats.multiple || s.format == PollFormats.tournament || s.format == PollFormats.thisOrThat)
          PrismButton(
            label: tr(context, 'Add from pictures', 'Añadir desde imágenes'),
            icon: PhosphorIcons.images(),
            onPressed: () async {
              final ids = await PrismMedia.pickImages(ref, spec: PrismCropSpec.square);
              if (ids.isEmpty) return;
              _changed(() {
                s.options.removeWhere((o) => o.text.trim().isEmpty && o.image == null);
                for (final (n, id) in ids.indexed) {
                  s.options.add(OptionSpec(tr(context, 'Picture ${s.options.length + 1}', 'Imagen ${s.options.length + 1}'), image: id));
                  if (n > 40) break;
                }
              });
            },
          ),
        PrismButton(
          label: tr(context, 'Add headmates', 'Añadir headmates'),
          icon: PhosphorIcons.usersThree(),
          onPressed: () async {
            final ids = await pickPollMembers(context, ref, title: tr(context, 'Add headmates as options', 'Añadir headmates como opciones'));
            if (ids == null || ids.isEmpty) return;
            final map = ref.read(pollMemberMapProvider);
            _changed(() {
              s.options.removeWhere((o) => o.text.trim().isEmpty && o.image == null);
              for (final id in ids) {
                final m = map[id];
                if (m != null) s.options.add(OptionSpec(pollMemberName(ref, m), member: id));
              }
            });
          },
        ),
      ]),
    ]);
  }

  Widget _slotEditor() {
    final sorted = [...s.options]..sort((a, b) => a.text.compareTo(b.text));
    String label(OptionSpec o) {
      if (s.format == PollFormats.time) {
        final p = o.text.split(':');
        final h = int.tryParse(p.first);
        final m = p.length > 1 ? int.tryParse(p[1]) : null;
        return h == null || m == null ? o.text : fmtTime(context, DateTime(2000, 1, 1, h, m));
      }
      final d = DateTime.tryParse(o.text);
      if (d == null) return o.text;
      return s.format == PollFormats.date ? fmtDate(context, d) : '${fmtDate(context, d)} · ${fmtTime(context, d)}';
    }

    String two(int n) => n.toString().padLeft(2, '0');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final o in sorted)
          if (o.text.trim().isNotEmpty)
            PrismChip(label: label(o), selected: true, avatar: Icon(PhosphorIcons.x(), size: 14), onTap: () => _changed(() => s.options.remove(o))),
      ]),
      if (sorted.every((o) => o.text.trim().isEmpty)) Text(tr(context, 'Nothing added yet.', 'Aún no hay nada.')),
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 8, children: [
        if (s.format != PollFormats.time)
          PrismButton(
            label: s.format == PollFormats.date ? tr(context, 'Add date', 'Añadir fecha') : tr(context, 'Add slot', 'Añadir franja'),
            icon: PhosphorIcons.calendarPlus(),
            onPressed: () async {
              final d = await showPrismDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime.now().subtract(const Duration(days: 1)), lastDate: DateTime.now().add(const Duration(days: 730)));
              if (d == null || !mounted) return;
              var text = '${d.year}-${two(d.month)}-${two(d.day)}';
              if (s.format == PollFormats.availability) {
                final t = await showPrismTimePicker(context: context, initialTime: const TimeOfDay(hour: 18, minute: 0));
                if (t == null) return;
                text = '${text}T${two(t.hour)}:${two(t.minute)}:00';
              }
              if (s.options.any((o) => o.text == text)) return;
              _changed(() {
                s.options.removeWhere((o) => o.text.trim().isEmpty);
                s.options.add(OptionSpec(text));
              });
            },
          ),
        if (s.format == PollFormats.time)
          PrismButton(
            label: tr(context, 'Add time', 'Añadir hora'),
            icon: PhosphorIcons.clock(),
            onPressed: () async {
              final t = await showPrismTimePicker(context: context, initialTime: const TimeOfDay(hour: 18, minute: 0));
              if (t == null) return;
              final text = '${two(t.hour)}:${two(t.minute)}';
              if (s.options.any((o) => o.text == text)) return;
              _changed(() {
                s.options.removeWhere((o) => o.text.trim().isEmpty);
                s.options.add(OptionSpec(text));
              });
            },
          ),
        if (s.format == PollFormats.date)
          PrismButton(
            label: tr(context, 'Next 7 days', 'Próximos 7 días'),
            icon: PhosphorIcons.calendarDots(),
            onPressed: () => _changed(() {
              s.options.removeWhere((o) => o.text.trim().isEmpty);
              final now = DateTime.now();
              for (var i = 0; i < 7; i++) {
                final d = DateTime(now.year, now.month, now.day + i);
                final t = '${d.year}-${two(d.month)}-${two(d.day)}';
                if (!s.options.any((o) => o.text == t)) s.options.add(OptionSpec(t));
              }
            }),
          ),
      ]),
    ]);
  }

  Future<void> _editOption(OptionSpec o) async {
    final emoji = TextEditingController(text: o.emoji ?? '');
    final desc = TextEditingController(text: o.description ?? '');
    await PrismSheet.show(
      context: context,
      title: o.text.isEmpty ? tr(context, 'Option details', 'Detalles de la opción') : o.text,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Flexible(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(ctx).bottom),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              PrismTextField(controller: emoji, labelText: tr(ctx, 'Emoji', 'Emoji'), maxLength: 8),
              const SizedBox(height: 8),
              PrismTextField(controller: desc, labelText: tr(ctx, 'Description', 'Descripción'), maxLines: 4, minLines: 2),
              const SizedBox(height: 12),
              Text(tr(ctx, 'Colour', 'Color'), style: Theme.of(ctx).textTheme.labelLarge),
              const SizedBox(height: 6),
              ColorChoiceRow(
                value: hexColor(o.color)?.toARGB32(),
                onChanged: (c) => set(() => o.color = colorHex(Color(c))),
              ),
              if (o.color != null)
                Align(alignment: Alignment.centerLeft, child: PrismButton(label: tr(ctx, 'No colour', 'Sin color'), density: PrismControlDensity.compact, onPressed: () => set(() => o.color = null))),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: [
                PrismButton(
                  label: o.image == null ? tr(ctx, 'Add picture', 'Añadir imagen') : tr(ctx, 'Change picture', 'Cambiar imagen'),
                  icon: PhosphorIcons.image(),
                  onPressed: () async {
                    final id = await PrismMedia.pickImage(ref, spec: PrismCropSpec.square);
                    if (id != null) set(() => o.image = id);
                  },
                ),
                if (o.image != null)
                  PrismButton(
                    label: tr(ctx, 'Re-crop', 'Recortar'),
                    icon: PhosphorIcons.crop(),
                    onPressed: () async {
                      final id = await PrismMedia.recropImage(ref, o.image!, spec: PrismCropSpec.square);
                      if (id != null) set(() => o.image = id);
                    },
                  ),
                if (o.image != null) PrismButton(label: tr(ctx, 'Remove picture', 'Quitar imagen'), icon: PhosphorIcons.x(), onPressed: () => set(() => o.image = null)),
                PrismButton(
                  label: o.member == null ? tr(ctx, 'Link a headmate', 'Vincular headmate') : (ref.read(pollNamesProvider)[o.member] ?? '—'),
                  icon: PhosphorIcons.userCircle(),
                  onPressed: () async {
                    final ids = await pickPollMembers(ctx, ref, title: tr(ctx, 'Headmate', 'Headmate'), selected: [?o.member], single: true);
                    if (ids != null) set(() => o.member = ids.firstOrNull);
                  },
                ),
                PrismButton(
                  label: o.attachment == null ? tr(ctx, 'Attach image', 'Adjuntar imagen') : tr(ctx, 'Replace attachment', 'Cambiar adjunto'),
                  icon: PhosphorIcons.paperclip(),
                  onPressed: () async {
                    final id = await PrismMedia.pickImage(ref, crop: false);
                    if (id != null) set(() => o.attachment = id);
                  },
                ),
                if (o.attachment != null) PrismButton(label: tr(ctx, 'Remove attachment', 'Quitar adjunto'), icon: PhosphorIcons.x(), onPressed: () => set(() => o.attachment = null)),
              ]),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: PrismButton(label: tr(ctx, 'Done', 'Listo'), tone: PrismButtonTone.filled, onPressed: () => Navigator.of(ctx).pop()),
              ),
            ]),
          ),
        ),
      ),
    );
    final e = emoji.text.trim();
    final d = desc.text.trim();
    _changed(() {
      o.emoji = e.isEmpty ? null : e;
      o.description = d.isEmpty ? null : d;
    });
    emoji.dispose();
    desc.dispose();
  }

  // ── Rules ──

  void _rule(String k, Object? v) => _changed(() => v == null ? s.rules.remove(k) : s.rules[k] = v);

  Widget _intRule(String label, String key, {String? help}) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: PrismTextField(
      key: ValueKey('rule-$key'),
      initialValue: s.rules[key] == null ? '' : '${s.rules[key]}',
      labelText: label,
      helperText: help,
      keyboardType: TextInputType.number,
      onChanged: (v) => _rule(key, int.tryParse(v)),
    ),
  );

  Widget _rulesSection() {
    final e = s.spec.engine;
    final choice = e == PollEngine.choice;
    final fixedSingle = {PollFormats.quick, PollFormats.agreement, PollFormats.consensus, PollFormats.scale, PollFormats.emoji, PollFormats.thisOrThat}.contains(s.format);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (!_editing)
        PrismSwitchRow(
          title: tr(context, 'Anonymous votes', 'Votos anónimos'),
          subtitle: s.format == PollFormats.feedback
              ? tr(context, 'Feedback polls are always anonymous.', 'Las encuestas de opinión siempre son anónimas.')
              : tr(context, 'No one can see who voted for what — not even the creator. Can’t be changed later.', 'Nadie puede ver quién votó qué, ni quien la creó. No se puede cambiar luego.'),
          icon: PhosphorIcons.eyeSlash(),
          value: s.anonymous,
          onChanged: s.format == PollFormats.feedback ? (_) {} : (v) => _rule('anonymous', v),
        )
      else
        PrismListRow(leading: Icon(PhosphorIcons.eyeSlash()), title: Text(s.anonymous ? tr(context, 'Anonymous', 'Anónima') : tr(context, 'Names visible', 'Con nombres')), subtitle: Text(tr(context, 'Anonymity can’t change after publishing.', 'La anonimidad no cambia tras publicar.'))),
      if (!s.anonymous)
        PrismSwitchRow(
          title: tr(context, 'Let voters choose to be anonymous', 'Permitir votar de forma anónima'),
          icon: PhosphorIcons.maskHappy(),
          value: s.rule('optionalAnon'),
          onChanged: (v) => _rule('optionalAnon', v ? true : null),
        ),
      if (choice && !fixedSingle && s.format != PollFormats.image) ...[
        PrismSwitchRow(title: tr(context, 'Allow several choices', 'Permitir varias opciones'), icon: PhosphorIcons.checks(), value: s.multiple, onChanged: (v) => _rule('multiple', v)),
        if (s.multiple)
          Row(children: [
            Expanded(child: _intRule(tr(context, 'Minimum picks', 'Mínimo'), 'minSelect')),
            const SizedBox(width: 10),
            Expanded(child: _intRule(tr(context, 'Maximum picks', 'Máximo'), 'maxSelect')),
          ]),
      ],
      if (choice && s.format != PollFormats.consensus) ...[
        PrismSwitchRow(title: tr(context, 'Add an “Other” answer', 'Añadir respuesta “Otra”'), icon: PhosphorIcons.pencilLine(), value: s.rule('allowOther'), onChanged: (v) => _rule('allowOther', v ? true : null)),
        PrismSwitchRow(title: tr(context, 'Add “Abstain”', 'Añadir “Abstención”'), icon: PhosphorIcons.handPalm(), value: s.rule('allowAbstain'), onChanged: (v) => _rule('allowAbstain', v ? true : null)),
        PrismSwitchRow(title: tr(context, 'Shuffle option order', 'Barajar opciones'), icon: PhosphorIcons.shuffle(), value: s.rule('randomize'), onChanged: (v) => _rule('randomize', v ? true : null)),
        if (s.format != PollFormats.suggestion)
          PrismSwitchRow(title: tr(context, 'Voters can suggest options', 'Se pueden sugerir opciones'), icon: PhosphorIcons.lightbulb(), value: s.rule('allowSuggest'), onChanged: (v) => _rule('allowSuggest', v ? true : null)),
      ],
      PrismSwitchRow(title: tr(context, 'Allow changing votes', 'Permitir cambiar el voto'), icon: PhosphorIcons.arrowsCounterClockwise(), value: s.rule('allowChange', true), onChanged: (v) => _rule('allowChange', v)),
      PrismSwitchRow(title: tr(context, 'Allow withdrawing votes', 'Permitir retirar el voto'), icon: PhosphorIcons.arrowUUpLeft(), value: s.rule('allowWithdraw', true), onChanged: (v) => _rule('allowWithdraw', v)),
      PrismSwitchRow(title: tr(context, 'Ask for a reason', 'Pedir un motivo'), icon: PhosphorIcons.chatText(), value: s.rule('reason'), onChanged: (v) => _rule('reason', v ? true : null)),
      const SizedBox(height: 8),
      Text(tr(context, 'Show results', 'Mostrar resultados'), style: Theme.of(context).textTheme.labelLarge),
      const SizedBox(height: 6),
      PrismSegmentedControl<String>(
        segments: [
          PrismSegment(value: ResultsVisibility.always, label: tr(context, 'Always', 'Siempre')),
          PrismSegment(value: ResultsVisibility.afterVote, label: tr(context, 'After voting', 'Tras votar')),
          PrismSegment(value: ResultsVisibility.afterClose, label: tr(context, 'After closing', 'Al cerrar')),
        ],
        selected: s.rules['results'] as String? ?? ResultsVisibility.always,
        onChanged: (v) => _rule('results', v),
      ),
      const SizedBox(height: 12),
      _intRule(tr(context, 'Minimum participation (voters)', 'Participación mínima (votantes)'), 'quorum', help: tr(context, 'Results count only once this many have voted.', 'Los resultados valen cuando voten al menos estos.')),
      if (choice)
        _intRule(tr(context, 'Passing threshold (%)', 'Umbral para aprobar (%)'), 'threshold', help: tr(context, 'The winning option needs at least this share of voters.', 'La ganadora necesita al menos este porcentaje de votantes.')),
      _intRule(tr(context, 'Close after this many votes', 'Cerrar tras estos votos'), 'closeAfter'),
      PrismSwitchRow(title: tr(context, 'Close when everyone has voted', 'Cerrar cuando todos voten'), icon: PhosphorIcons.usersFour(), value: s.rule('closeWhenAll'), onChanged: (v) => _rule('closeWhenAll', v ? true : null)),
      if (choice) ...[
        const SizedBox(height: 8),
        Text(tr(context, 'If there’s a tie', 'Si hay empate'), style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final (v, en, es) in [
            (TieRule.none, 'Show the tie', 'Mostrar empate'),
            (TieRule.firstListed, 'First listed wins', 'Gana la primera'),
            (TieRule.revote, 'Vote again', 'Votar de nuevo'),
            (TieRule.creator, 'Creator decides', 'Decide quien la creó'),
          ])
            PrismChip(label: tr(context, en, es), selected: (s.rules['tie'] ?? TieRule.none) == v, onTap: () => _rule('tie', v == TieRule.none ? null : v)),
        ]),
      ],
    ]);
  }

  // ── Audience ──

  String _audienceSummary() => switch (s.audience) {
    AudienceMode.members => tr(context, '${s.audienceIds.length} headmates', '${s.audienceIds.length} headmates'),
    AudienceMode.groups => tr(context, '${s.audienceIds.length} groups', '${s.audienceIds.length} grupos'),
    AudienceMode.subsystems => tr(context, '${s.audienceIds.length} subsystems', '${s.audienceIds.length} subsistemas'),
    AudienceMode.roles => tr(context, '${s.audienceIds.length} roles', '${s.audienceIds.length} roles'),
    _ => tr(context, 'Whole system', 'Todo el sistema'),
  };

  Widget _audienceSection() {
    final groups = ref.watch(allGroupsProvider).value ?? const [];
    final subs = ref.watch(subsystemsProvider);
    final statuses = ref.watch(frontStatusTypesProvider);
    final subRoles = {for (final m in ref.watch(subMembershipsProvider)) ...m.roles}.toList()..sort();
    final members = ref.watch(pollMembersProvider);
    final (List<(String, String)> items) = switch (s.audience) {
      AudienceMode.members => [for (final m in members) (m.id, pollMemberName(ref, m))],
      AudienceMode.groups => [for (final g in groups) (g.id, '${g.emoji ?? ''} ${g.name}'.trim())],
      AudienceMode.subsystems => [for (final r in subs) (r.id, r.title)],
      AudienceMode.roles => [
        for (final st in statuses) (st.id, '${st.emoji} ${st.name}'.trim()),
        for (final r in subRoles) ('sub:$r', r),
      ],
      _ => const <(String, String)>[],
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final (v, en, es) in [
          (AudienceMode.all, 'Whole system', 'Todo el sistema'),
          (AudienceMode.members, 'Specific headmates', 'Headmates concretos'),
          (AudienceMode.groups, 'Groups', 'Grupos'),
          (AudienceMode.subsystems, 'Subsystems', 'Subsistemas'),
          (AudienceMode.roles, 'Roles', 'Roles'),
        ])
          PrismChip(label: tr(context, en, es), selected: s.audience == v, onTap: () => _changed(() {
            if (s.audience != v) s.audienceIds = [];
            s.audience = v;
          })),
      ]),
      if (s.audience != AudienceMode.all) ...[
        const SizedBox(height: 10),
        if (items.isEmpty) Text(tr(context, 'Nothing to choose from yet.', 'Aún no hay nada que elegir.')),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final (id, name) in items)
            PrismChip(
              label: name,
              avatar: s.audience == AudienceMode.members && ref.watch(pollMemberMapProvider)[id] != null ? PollAvatar(member: ref.watch(pollMemberMapProvider)[id]!, size: 20) : null,
              selected: s.audienceIds.contains(id),
              onTap: () => _changed(() => s.audienceIds.contains(id) ? s.audienceIds.remove(id) : s.audienceIds.add(id)),
            ),
        ]),
        const SizedBox(height: 6),
        Text(
          s.audience == AudienceMode.roles
              ? tr(context, 'Role membership is checked when someone votes.', 'Los roles se comprueban al votar.')
              : tr(context, 'Only these can vote. Everyone can still see the poll.', 'Solo estos pueden votar. Todos pueden ver la encuesta.'),
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    ]);
  }

  // ── Schedule ──

  String _scheduleSummary() {
    final parts = <String>[
      if (s.opensAt != null) tr(context, 'Opens ${fmtDayTime(context, s.opensAt!)}', 'Abre ${fmtDayTime(context, s.opensAt!)}'),
      if (s.closesAt != null) tr(context, 'Closes ${fmtDayTime(context, s.closesAt!)}', 'Cierra ${fmtDayTime(context, s.closesAt!)}'),
      if (s.repeat != null) tr(context, repeatLabel(s.repeat).$1, repeatLabel(s.repeat).$2),
    ];
    return parts.isEmpty ? tr(context, 'Opens now, no end date', 'Abre ya, sin fecha de cierre') : parts.join(' · ');
  }

  Future<DateTime?> _pickDateTime(DateTime? initial) async {
    final base = initial ?? DateTime.now().add(const Duration(hours: 1));
    final d = await showPrismDatePicker(context: context, initialDate: base, firstDate: DateTime.now().subtract(const Duration(days: 1)), lastDate: DateTime.now().add(const Duration(days: 1500)));
    if (d == null || !mounted) return null;
    final t = await showPrismTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(base));
    if (t == null) return null;
    return DateTime(d.year, d.month, d.day, t.hour, t.minute);
  }

  Widget _scheduleSection() {
    Widget row(String label, DateTime? value, ValueChanged<DateTime?> set, IconData icon) => PrismListRow(
      leading: Icon(icon),
      title: Text(label),
      subtitle: Text(value == null ? tr(context, 'Not set', 'Sin fijar') : fmtDayTime(context, value)),
      trailing: value == null ? null : PrismIconButton(icon: PhosphorIcons.x(), tooltip: tr(context, 'Clear', 'Quitar'), onPressed: () => _changed(() => set(null))),
      onTap: () async {
        final v = await _pickDateTime(value);
        if (v != null) _changed(() => set(v));
      },
    );
    final now = DateTime.now();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (!_editing || widget.editing!.status(now) == PollStatus.scheduled) row(tr(context, 'Opens', 'Abre'), s.opensAt, (v) => s.opensAt = v, PhosphorIcons.calendarPlus()),
      row(tr(context, 'Closes', 'Cierra'), s.closesAt, (v) => s.closesAt = v, PhosphorIcons.calendarX()),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final (en, es, d) in [('In 1 hour', 'En 1 hora', const Duration(hours: 1)), ('Tonight', 'Esta noche', null), ('In 1 day', 'En 1 día', const Duration(days: 1)), ('In 3 days', 'En 3 días', const Duration(days: 3)), ('In 1 week', 'En 1 semana', const Duration(days: 7))])
          PrismChip(
            label: tr(context, en, es),
            selected: false,
            onTap: () => _changed(() {
              final start = s.opensAt ?? DateTime.now();
              s.closesAt = d == null ? DateTime(start.year, start.month, start.day, 22) : start.add(d);
            }),
          ),
      ]),
      const SizedBox(height: 12),
      Text(tr(context, 'Repeat', 'Repetir'), style: Theme.of(context).textTheme.labelLarge),
      const SizedBox(height: 6),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final r in [null, 'daily', 'weekly', 'every:14', 'monthly'])
          PrismChip(label: tr(context, repeatLabel(r).$1, repeatLabel(r).$2), selected: s.repeat == r, onTap: () => _changed(() => s.repeat = r)),
        PrismChip(
          label: s.repeat != null && s.repeat!.startsWith('every:') && s.repeat != 'every:14' ? tr(context, repeatLabel(s.repeat).$1, repeatLabel(s.repeat).$2) : tr(context, 'Every N days…', 'Cada N días…'),
          selected: s.repeat != null && s.repeat!.startsWith('every:') && s.repeat != 'every:14',
          onTap: () async {
            final v = await askPollText(context, tr(context, 'Repeat every how many days?', '¿Cada cuántos días?'));
            final n = int.tryParse(v ?? '');
            if (n != null && n > 0 && n <= 365) _changed(() => s.repeat = 'every:$n');
          },
        ),
      ]),
      if (s.repeat != null)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(tr(context, 'A fresh copy opens each period; the previous one closes.', 'Cada periodo se abre una copia nueva y se cierra la anterior.'), style: Theme.of(context).textTheme.bodySmall),
        ),
    ]);
  }

  // ── Discussion ──

  Widget _discussionSection() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    PrismSwitchRow(title: tr(context, 'Allow discussion', 'Permitir debate'), icon: PhosphorIcons.chatsCircle(), value: s.rule('discussion', true), onChanged: (v) => _rule('discussion', v)),
    if (s.rule('discussion', true)) ...[
      PrismSwitchRow(title: tr(context, 'Lock discussion when the poll closes', 'Bloquear el debate al cerrar'), icon: PhosphorIcons.lockSimple(), value: s.rule('lockOnClose'), onChanged: (v) => _rule('lockOnClose', v ? true : null)),
      if (!s.anonymous)
        PrismSwitchRow(title: tr(context, 'Allow anonymous comments', 'Permitir comentarios anónimos'), icon: PhosphorIcons.eyeSlash(), value: s.rule('anonComments'), onChanged: (v) => _rule('anonComments', v ? true : null)),
      const SizedBox(height: 6),
      Text(tr(context, 'Who can comment', 'Quién comenta'), style: Theme.of(context).textTheme.labelLarge),
      const SizedBox(height: 6),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final (v, en, es) in [('all', 'Everyone', 'Todos'), ('voters', 'Only voters', 'Solo quien votó'), ('eligible', 'Only those who can vote', 'Solo quien puede votar')])
          PrismChip(label: tr(context, en, es), selected: (s.rules['commentAccess'] ?? 'all') == v, onTap: () => _rule('commentAccess', v == 'all' ? null : v)),
      ]),
    ],
  ]);

  // ── Organise ──

  Widget _organiseSection() {
    final cols = ref.watch(pollCollectionsProvider);
    final polls = ref.watch(pollViewsProvider);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(tr(context, 'Collections', 'Colecciones'), style: Theme.of(context).textTheme.labelLarge),
      const SizedBox(height: 6),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final c in cols)
          PrismChip(label: collectionPath(cols, c), selected: s.collections.contains(c.id), onTap: () => _changed(() => s.collections.contains(c.id) ? s.collections.remove(c.id) : s.collections.add(c.id))),
        PrismChip(
          label: tr(context, 'New collection', 'Nueva colección'),
          avatar: Icon(PhosphorIcons.plus(), size: 14),
          selected: false,
          onTap: () async {
            final name = await askPollText(context, tr(context, 'Collection name', 'Nombre de la colección'));
            if (name == null || name.isEmpty) return;
            final r = await ref.read(pollActionsProvider).createCollection(name);
            _changed(() => s.collections.add(r.id));
          },
        ),
      ]),
      const SizedBox(height: 12),
      Text(tr(context, 'Related polls', 'Encuestas relacionadas'), style: Theme.of(context).textTheme.labelLarge),
      const SizedBox(height: 6),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final id in s.related)
          if (polls.where((p) => p.id == id).firstOrNull case final p?)
            PrismChip(label: p.title, selected: true, avatar: Icon(PhosphorIcons.x(), size: 14), onTap: () => _changed(() => s.related.remove(id))),
        PrismChip(
          label: tr(context, 'Link a poll', 'Vincular encuesta'),
          avatar: Icon(PhosphorIcons.link(), size: 14),
          selected: false,
          onTap: () async {
            final id = await pickPoll(context, ref, exclude: {...s.related, ?widget.editing?.id});
            if (id != null) _changed(() => s.related.add(id));
          },
        ),
      ]),
    ]);
  }

  // ── Preview ──

  Widget _preview() {
    final theme = Theme.of(context);
    final opts = s.resolvedOptions(spanish: _es(context));
    final cat = categoryById(ref.watch(pollCategoryListProvider), s.category);
    return PrismSurface(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(spacing: 6, runSpacing: 4, children: [
          PollChipLabel(label: tr(context, s.spec.en, s.spec.es), icon: pollFormatIcon(s.format)),
          if (cat != null) PollChipLabel(label: categoryName(context, cat), emoji: cat.emoji, icon: cat.icon, color: Color(cat.color)),
          if (s.anonymous) PollChipLabel(label: tr(context, 'Anonymous', 'Anónima'), icon: PhosphorIcons.eyeSlash()),
        ]),
        const SizedBox(height: 8),
        Text(s.title.isEmpty ? tr(context, 'Your question', 'Tu pregunta') : s.title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        if (s.description.isNotEmpty) ...[const SizedBox(height: 4), Text(s.description, style: theme.textTheme.bodySmall)],
        const SizedBox(height: 10),
        if (s.spec.engine == PollEngine.single)
          Text(switch (s.format) {
            PollFormats.slider => tr(context, 'Voters pick a value from ${_cfg('min', 0)} to ${_cfg('max', 10)}${s.config['unit'] ?? ''}.', 'Se elige un valor de ${_cfg('min', 0)} a ${_cfg('max', 10)}${s.config['unit'] ?? ''}.'),
            PollFormats.questionnaire => tr(context, '${(s.config['questions'] as List?)?.length ?? 0} questions.', '${(s.config['questions'] as List?)?.length ?? 0} preguntas.'),
            _ => tr(context, 'Voters write an answer.', 'Se escribe una respuesta.'),
          })
        else
          for (final o in opts.take(12))
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: (hexColor(o.color) ?? theme.colorScheme.outlineVariant).withValues(alpha: 0.7)),
                ),
                child: Row(children: [
                  if (o.image != null) ...[ClipRRect(borderRadius: BorderRadius.circular(6), child: PrismMediaView(id: o.image!, width: 36, height: 28)), const SizedBox(width: 8)]
                  else if (o.emoji != null) ...[Text(o.emoji!), const SizedBox(width: 8)],
                  Expanded(child: Text(_previewLabel(o))),
                ]),
              ),
            ),
      ]),
    );
  }

  String _previewLabel(OptionSpec o) {
    if (s.format == PollFormats.date) {
      final d = DateTime.tryParse(o.text);
      if (d != null) return fmtDate(context, d);
    }
    if (s.format == PollFormats.availability) {
      final d = DateTime.tryParse(o.text);
      if (d != null) return '${fmtDate(context, d)} · ${fmtTime(context, d)}';
    }
    return o.text;
  }
}

/// Free-form tags (comma or enter to add).
class _TagEditor extends StatefulWidget {
  const _TagEditor({required this.tags, required this.onChanged});
  final List<String> tags;
  final ValueChanged<List<String>> onChanged;
  @override
  State<_TagEditor> createState() => _TagEditorState();
}

class _TagEditorState extends State<_TagEditor> {
  final _c = TextEditingController();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _add() {
    final parts = _c.text.split(',').map((e) => e.trim().replaceAll('#', '')).where((e) => e.isNotEmpty);
    final out = [...widget.tags];
    for (final p in parts) {
      if (!out.contains(p)) out.add(p);
    }
    _c.clear();
    widget.onChanged(out);
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    PrismTextField(
      controller: _c,
      labelText: tr(context, 'Tags', 'Etiquetas'),
      hintText: tr(context, 'Type and press enter', 'Escribe y pulsa intro'),
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => _add(),
      onChanged: (v) {
        if (v.endsWith(',')) _add();
      },
    ),
    if (widget.tags.isNotEmpty) ...[
      const SizedBox(height: 6),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final t in widget.tags) PrismChip(label: '#$t', selected: true, avatar: Icon(PhosphorIcons.x(), size: 14), onTap: () => widget.onChanged([...widget.tags]..remove(t))),
      ]),
    ],
  ]);
}

/// A simple editable list of short strings.
class _StringListEditor extends StatelessWidget {
  const _StringListEditor({required this.items, required this.hint, required this.onChanged});
  final List<String> items;
  final String hint;
  final ValueChanged<List<String>> onChanged;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    for (final (i, it) in items.indexed)
      Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(children: [
          Expanded(
            child: PrismTextField(
              key: ValueKey('$hint-$i-${items.length}'),
              initialValue: it,
              hintText: '$hint ${i + 1}',
              isDense: true,
              onChanged: (v) => onChanged([...items]..[i] = v),
            ),
          ),
          PrismIconButton(icon: PhosphorIcons.x(), size: 30, tooltip: tr(context, 'Remove', 'Quitar'), onPressed: () => onChanged([...items]..removeAt(i))),
        ]),
      ),
    Align(
      alignment: Alignment.centerLeft,
      child: PrismButton(label: tr(context, 'Add', 'Añadir'), icon: PhosphorIcons.plus(), density: PrismControlDensity.compact, onPressed: () => onChanged([...items, ''])),
    ),
  ]);
}

/// Questionnaire question editor.
class _QuestionsEditor extends StatelessWidget {
  const _QuestionsEditor({required this.questions, required this.onChanged});
  final List<Question> questions;
  final ValueChanged<List<Question>> onChanged;

  Question _copy(Question q, {String? text, String? kind, List<String>? choices, int? min, int? max, bool? required}) => Question(
    text: text ?? q.text,
    kind: kind ?? q.kind,
    choices: choices ?? q.choices,
    min: min ?? q.min,
    max: max ?? q.max,
    required: required ?? q.required,
  );

  void _set(int i, Question q) => onChanged([...questions]..[i] = q);

  @override
  Widget build(BuildContext context) {
    final kinds = [
      ('single', tr(context, 'One choice', 'Una opción')),
      ('multi', tr(context, 'Several choices', 'Varias')),
      ('yesno', tr(context, 'Yes / no', 'Sí / no')),
      ('scale', tr(context, 'Scale', 'Escala')),
      ('text', tr(context, 'Written', 'Escrita')),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final (i, q) in questions.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: PrismSurface(
            padding: const EdgeInsets.all(10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(
                  child: PrismTextField(
                    key: ValueKey('q-$i-${questions.length}'),
                    initialValue: q.text,
                    labelText: tr(context, 'Question ${i + 1}', 'Pregunta ${i + 1}'),
                    onChanged: (v) => _set(i, _copy(q, text: v)),
                  ),
                ),
                PrismIconButton(icon: PhosphorIcons.arrowUp(), size: 30, tooltip: tr(context, 'Move up', 'Subir'), enabled: i > 0, onPressed: () => onChanged([...questions]..insert(i - 1, questions[i])..removeAt(i + 1))),
                PrismIconButton(icon: PhosphorIcons.trash(), size: 30, tooltip: tr(context, 'Remove', 'Quitar'), onPressed: () => onChanged([...questions]..removeAt(i))),
              ]),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final (k, label) in kinds) PrismChip(label: label, selected: q.kind == k, onTap: () => _set(i, _copy(q, kind: k))),
                PrismChip(label: tr(context, 'Required', 'Obligatoria'), selected: q.required, onTap: () => _set(i, _copy(q, required: !q.required))),
              ]),
              if (q.kind == 'single' || q.kind == 'multi') ...[
                const SizedBox(height: 6),
                _StringListEditor(items: q.choices, hint: tr(context, 'Choice', 'Opción'), onChanged: (l) => _set(i, _copy(q, choices: l))),
              ],
              if (q.kind == 'scale') ...[
                const SizedBox(height: 6),
                Row(children: [
                  Expanded(child: PrismTextField(key: ValueKey('qmin-$i'), initialValue: '${q.min}', labelText: tr(context, 'From', 'Desde'), keyboardType: TextInputType.number, onChanged: (v) => _set(i, _copy(q, min: int.tryParse(v) ?? q.min)))),
                  const SizedBox(width: 8),
                  Expanded(child: PrismTextField(key: ValueKey('qmax-$i'), initialValue: '${q.max}', labelText: tr(context, 'To', 'Hasta'), keyboardType: TextInputType.number, onChanged: (v) => _set(i, _copy(q, max: int.tryParse(v) ?? q.max)))),
                ]),
              ],
            ]),
          ),
        ),
      Align(
        alignment: Alignment.centerLeft,
        child: PrismButton(label: tr(context, 'Add question', 'Añadir pregunta'), icon: PhosphorIcons.plus(), onPressed: () => onChanged([...questions, const Question(text: '')])),
      ),
    ]);
  }
}

/// Picks a category; returns '' to clear, null when dismissed.
Future<String?> pickPollCategory(BuildContext context, WidgetRef ref, String? current) async {
  final cats = ref.read(pollCategoryListProvider);
  String? out;
  await PrismSheet.show(
    context: context,
    title: tr(context, 'Category', 'Categoría'),
    builder: (ctx) => Flexible(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Wrap(spacing: 6, runSpacing: 6, children: [
          PrismChip(label: tr(ctx, 'None', 'Ninguna'), selected: current == null, onTap: () {
            out = '';
            Navigator.of(ctx).pop();
          }),
          for (final c in cats)
            PrismChip(
              label: categoryName(ctx, c),
              avatar: c.emoji != null ? Text(c.emoji!) : Icon(c.icon ?? PhosphorIcons.tag(), size: 16, color: Color(c.color)),
              selected: current == c.id,
              onTap: () {
                out = c.id;
                Navigator.of(ctx).pop();
              },
            ),
        ]),
      ),
    ),
  );
  return out;
}

/// Picks another poll by title.
Future<String?> pickPoll(BuildContext context, WidgetRef ref, {Set<String> exclude = const {}}) async {
  final polls = [for (final p in ref.read(pollViewsProvider)) if (!exclude.contains(p.id)) p]..sort((a, b) => b.poll.createdAt.compareTo(a.poll.createdAt));
  String? out;
  await PrismSheet.show(
    context: context,
    title: tr(context, 'Choose a poll', 'Elige una encuesta'),
    builder: (ctx) => Flexible(
      child: polls.isEmpty
          ? Padding(padding: const EdgeInsets.all(16), child: Text(tr(ctx, 'No other polls yet.', 'No hay otras encuestas.')))
          : ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(8, 0, 8, 16), children: [
              for (final p in polls)
                PrismListRow(
                  leading: Icon(pollFormatIcon(p.format)),
                  title: Text(p.title),
                  subtitle: Text(fmtDate(ctx, p.poll.createdAt)),
                  onTap: () {
                    out = p.id;
                    Navigator.of(ctx).pop();
                  },
                ),
            ]),
    ),
  );
  return out;
}

/// Built-in and saved templates. Returns a ready spec.
Future<PollSpec?> showTemplatePicker(BuildContext context, WidgetRef ref) async {
  PollSpec? out;
  await PrismSheet.showFullScreen(
    context: context,
    builder: (ctx, scroll) => _TemplateLibrary(
      scroll: scroll,
      onPick: (spec) {
        out = spec;
        Navigator.of(ctx).pop();
      },
    ),
  );
  return out;
}

/// The template library (also used as the hub's Templates tab content).
class PollTemplateList extends ConsumerStatefulWidget {
  const PollTemplateList({super.key, required this.onPick, this.scroll, this.shrinkWrap = false});
  final ValueChanged<PollSpec> onPick;
  final ScrollController? scroll;
  final bool shrinkWrap;
  @override
  ConsumerState<PollTemplateList> createState() => _PollTemplateListState();
}

class _PollTemplateListState extends ConsumerState<PollTemplateList> {
  String _group = 'all';
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final spanish = _es(context);
    final mine = ref.watch(pollUserTemplatesProvider);
    final q = _q.toLowerCase();
    final builtins = [
      for (final t in pollTemplates)
        if ((_group == 'all' || _group == t.group) && (q.isEmpty || t.en.toLowerCase().contains(q) || t.es.toLowerCase().contains(q))) t,
    ];
    final saved = [
      for (final r in mine)
        if ((_group == 'all' || _group == 'mine') && (q.isEmpty || r.title.toLowerCase().contains(q))) r,
    ];
    final theme = Theme.of(context);
    return ListView(
      controller: widget.scroll,
      shrinkWrap: widget.shrinkWrap,
      physics: widget.shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        PrismTextField(labelText: tr(context, 'Search templates', 'Buscar plantillas'), prefixIcon: Icon(PhosphorIcons.magnifyingGlass()), onChanged: (v) => setState(() => _q = v)),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final (id, en, es) in [('all', 'All', 'Todas'), ('mine', 'Mine', 'Mías'), for (final g in templateGroups) (g.$1, g.$2, g.$3)])
              Padding(padding: const EdgeInsets.only(right: 6), child: PrismChip(label: tr(context, en, es), selected: _group == id, onTap: () => setState(() => _group = id))),
          ]),
        ),
        const SizedBox(height: 12),
        if (saved.isNotEmpty) ...[
          PollSectionTitle(tr(context, 'Saved templates', 'Plantillas guardadas'), icon: PhosphorIcons.bookmarkSimple()),
          for (final r in saved)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: PrismSurface(
                padding: const EdgeInsets.all(12),
                onTap: () {
                  final raw = r.str('spec');
                  if (raw == null) return;
                  final s = PollSpec.fromJson(Map<String, dynamic>.from(jsonDecode(raw) as Map));
                  for (final o in s.options) {
                    o.id = null;
                  }
                  s.creator = ref.read(pollIdentityProvider);
                  widget.onPick(s);
                },
                child: Row(children: [
                  Icon(PhosphorIcons.bookmarkSimple(), size: 20),
                  const SizedBox(width: 10),
                  Expanded(child: Text(r.title, style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600))),
                  PrismIconButton(
                    icon: PhosphorIcons.trash(),
                    tooltip: tr(context, 'Delete template', 'Eliminar plantilla'),
                    onPressed: () async {
                      if (await PrismDialog.confirm(context: context, title: tr(context, 'Delete this template?', '¿Eliminar la plantilla?'), confirmLabel: tr(context, 'Delete', 'Eliminar'), destructive: true)) {
                        await ref.read(pollActionsProvider).deleteRecord(r.id);
                      }
                    },
                  ),
                ]),
              ),
            ),
          const SizedBox(height: 8),
        ],
        if (_group != 'mine') ...[
          PollSectionTitle(tr(context, 'Built-in templates (${builtins.length})', 'Plantillas incluidas (${builtins.length})'), icon: PhosphorIcons.sparkle()),
          for (final t in builtins)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: PrismSurface(
                padding: const EdgeInsets.all(12),
                onTap: () => widget.onPick(PollSpec.fromTemplate(t, spanish: spanish)..creator = ref.read(pollIdentityProvider)),
                child: Row(children: [
                  Icon(pollFormatIcon(t.format), size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(spanish ? t.es : t.en, style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
                      Text(
                        [tr(context, PollFormats.of(t.format).en, PollFormats.of(t.format).es), if (t.options.isNotEmpty) t.options.take(4).map((o) => spanish ? o.$2 : o.$1).join(' · ')].join(' — '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall,
                      ),
                    ]),
                  ),
                ]),
              ),
            ),
        ],
      ],
    );
  }
}

class _TemplateLibrary extends StatelessWidget {
  const _TemplateLibrary({required this.onPick, this.scroll});
  final ValueChanged<PollSpec> onPick;
  final ScrollController? scroll;
  @override
  Widget build(BuildContext context) => Column(children: [
    PrismTopBar(title: tr(context, 'Templates', 'Plantillas'), showBackButton: false, leading: PrismIconButton(icon: PhosphorIcons.x(), tooltip: tr(context, 'Close', 'Cerrar'), onPressed: () => Navigator.of(context).pop())),
    Expanded(child: PollTemplateList(onPick: onPick, scroll: scroll)),
  ]);
}

/// Opens a poll after publishing (used by the hub's create buttons).
Future<void> createPollFlow(BuildContext context, {String? format, PollSpec? spec, String? draftId}) async {
  final id = await showPollStudio(context, format: format, spec: spec, draftId: draftId);
  if (id != null && context.mounted) unawaited(context.push(AppRoutePaths.poll(id)));
}
