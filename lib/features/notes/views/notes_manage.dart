part of 'notes_workspace.dart';

// ─────────────────────────────── Quick capture ───────────────────────────────

/// Capture a thought, checklist, image, audio, link or handwriting into the
/// inbox (Quick Notes) without choosing where it goes.
Future<void> showQuickCapture(BuildContext context, WidgetRef ref, {ValueChanged<String>? onOpen, String kind = 'thought'}) async {
  final id = await PrismSheet.show<String>(
    context: context,
    title: tr(context, 'Quick capture', 'Captura rápida'),
    builder: (ctx) => _QuickCapture(kind: kind),
  );
  if (id == null || !context.mounted) return;
  PrismToast.success(context, message: tr(context, 'Saved to Quick Notes', 'Guardado en Notas rápidas'));
  if (onOpen != null && MediaQuery.sizeOf(context).width >= 720) onOpen(id);
}

class _QuickCapture extends ConsumerStatefulWidget {
  const _QuickCapture({this.kind = 'thought'});
  final String kind;

  @override
  ConsumerState<_QuickCapture> createState() => _QuickCaptureState();
}

class _QuickCaptureState extends ConsumerState<_QuickCapture> {
  late String _kind = widget.kind;
  final _text = TextEditingController();
  final _link = TextEditingController();
  String? _media;
  String? _sketch;
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    _link.dispose();
    super.dispose();
  }

  bool get _ready => switch (_kind) {
    'checklist' || 'thought' => _text.text.trim().isNotEmpty,
    'link' => _link.text.trim().isNotEmpty,
    'image' || 'audio' => _media != null,
    'handwriting' => _sketch != null,
    _ => false,
  };

  Future<void> _save() async {
    if (!_ready || _busy) return;
    setState(() => _busy = true);
    final blocks = <NoteBlock>[];
    var type = 'quick';
    final note = _text.text.trim();
    switch (_kind) {
      case 'checklist':
        type = 'checklist';
        for (final l in note.split('\n')) {
          if (l.trim().isNotEmpty) blocks.add(NoteBlock(type: BlockType.todo, text: l.trim().replaceFirst(RegExp(r'^[-*]\s*(\[[ x]\]\s*)?'), '')));
        }
      case 'link':
        var u = _link.text.trim();
        if (!RegExp(r'^[a-z]+:', caseSensitive: false).hasMatch(u)) u = 'https://$u';
        blocks.add(NoteBlock(type: BlockType.paragraph, text: '[$u]($u)'));
        if (note.isNotEmpty) blocks.add(NoteBlock(type: BlockType.paragraph, text: note));
      case 'image':
        blocks.add(NoteBlock(type: BlockType.image, src: _media!));
        if (note.isNotEmpty) blocks.add(NoteBlock(type: BlockType.paragraph, text: note));
      case 'audio':
        blocks.add(NoteBlock(type: BlockType.audio, src: _media!));
        if (note.isNotEmpty) blocks.add(NoteBlock(type: BlockType.paragraph, text: note));
      case 'handwriting':
        blocks.add(NoteBlock(type: BlockType.sketch, text: _sketch!));
        if (note.isNotEmpty) blocks.add(NoteBlock(type: BlockType.paragraph, text: note));
      default:
        for (final p in note.split(RegExp(r'\n\s*\n'))) {
          blocks.add(NoteBlock(type: BlockType.paragraph, text: p.trim()));
        }
    }
    final id = await ref.read(studioActionsProvider).create(body: blocksToMarkdown(blocks), type: type, meta: {NoteX.inbox: true});
    if (mounted) Navigator.pop(context, id);
  }

  @override
  Widget build(BuildContext context) {
    final kinds = [
      ('thought', tr(context, 'Thought', 'Idea'), PhosphorIcons.lightbulb()),
      ('checklist', tr(context, 'Checklist', 'Lista'), PhosphorIcons.checkSquare()),
      ('image', tr(context, 'Image', 'Imagen'), PhosphorIcons.image()),
      ('audio', tr(context, 'Audio', 'Audio'), PhosphorIcons.microphone()),
      ('link', tr(context, 'Link', 'Enlace'), PhosphorIcons.link()),
      ('handwriting', tr(context, 'Handwriting', 'A mano'), PhosphorIcons.scribbleLoop()),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final (id, label, _) in kinds) PrismChip(label: label, selected: _kind == id, onTap: () => setState(() => _kind = id)),
        ]),
        const SizedBox(height: 12),
        if (_kind == 'link') ...[
          PrismTextField(controller: _link, hintText: 'https://…', autofocus: true, onChanged: (_) => setState(() {})),
          const SizedBox(height: 8),
        ],
        if (_kind == 'image' || _kind == 'audio' || _kind == 'handwriting') ...[
          Row(children: [
            Expanded(
              child: PrismButton(
                icon: kinds.firstWhere((k) => k.$1 == _kind).$3,
                label: switch (_kind) {
                  'image' => _media == null ? tr(context, 'Choose or take a photo', 'Elegir o hacer una foto') : tr(context, 'Photo added · change', 'Foto añadida · cambiar'),
                  'audio' => _media == null ? tr(context, 'Record audio', 'Grabar audio') : tr(context, 'Recording added · redo', 'Grabación añadida · repetir'),
                  _ => _sketch == null ? tr(context, 'Draw', 'Dibujar') : tr(context, 'Drawing added · edit', 'Dibujo añadido · editar'),
                },
                onPressed: () async {
                  switch (_kind) {
                    case 'image':
                      final id = await PrismMedia.pickImage(ref);
                      if (id != null) setState(() => _media = id);
                    case 'audio':
                      final id = await PrismMedia.recordAudio(context);
                      if (id != null) setState(() => _media = id);
                    default:
                      final s = await editSketch(context, _sketch ?? '');
                      if (s != null && SketchData.decode(s).strokes.isNotEmpty) setState(() => _sketch = s);
                  }
                },
              ),
            ),
          ]),
          if (_kind == 'handwriting')
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(tr(context, 'Saved as a drawing. Prism doesn\'t convert handwriting to text.', 'Se guarda como dibujo. Prism no convierte la escritura a texto.'), style: Theme.of(context).textTheme.bodySmall),
            ),
          const SizedBox(height: 8),
        ],
        PrismTextField(
          controller: _text,
          autofocus: _kind == 'thought' || _kind == 'checklist',
          minLines: _kind == 'thought' || _kind == 'checklist' ? 4 : 1,
          maxLines: 10,
          hintText: switch (_kind) {
            'checklist' => tr(context, 'One item per line', 'Un elemento por línea'),
            'thought' => tr(context, 'What\'s on your mind?', '¿Qué tienes en mente?'),
            _ => tr(context, 'Add a note (optional)', 'Añade una nota (opcional)'),
          },
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerRight,
          child: PrismButton(label: tr(context, 'Save to inbox', 'Guardar en la bandeja'), icon: PhosphorIcons.tray(), tone: PrismButtonTone.filled, enabled: _ready && !_busy, onPressed: _save),
        ),
      ]),
    );
  }
}

// ─────────────────────────────── Filters ───────────────────────────────

Future<NoteFilter?> showFilterSheet(BuildContext context, WidgetRef ref, NoteFilter initial) => PrismSheet.showFullScreen<NoteFilter>(
  context: context,
  builder: (ctx, scroll) => _FilterBody(initial: initial, scroll: scroll),
);

class _FilterBody extends ConsumerStatefulWidget {
  const _FilterBody({required this.initial, required this.scroll});
  final NoteFilter initial;
  final ScrollController scroll;

  @override
  ConsumerState<_FilterBody> createState() => _FilterBodyState();
}

class _FilterBodyState extends ConsumerState<_FilterBody> {
  late NoteFilter f = widget.initial;

  Set<String> _flip(Set<String> s, String v) => s.contains(v) ? ({...s}..remove(v)) : {...s, v};

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final members = ref.watch(userVisibleMemberListProvider).value ?? const <Member>[];
    final tags = ref.watch(noteTagsProvider);
    final books = ref.watch(orderedNotebooksProvider);
    Widget chips(List<Widget> c) => Wrap(spacing: 6, runSpacing: 6, children: c);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
        child: Row(children: [
          Expanded(child: Text(tr(context, 'Filters', 'Filtros'), style: theme.textTheme.titleMedium)),
          PrismButton(label: tr(context, 'Clear', 'Borrar'), density: PrismControlDensity.compact, onPressed: () => setState(() => f = NoteFilter(query: f.query))),
          PrismIconButton(icon: PhosphorIcons.x(), tooltip: tr(context, 'Close', 'Cerrar'), onPressed: () => Navigator.pop(context)),
        ]),
      ),
      Expanded(
        child: ListView(controller: widget.scroll, padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
          StudioLabel(tr(context, 'Headmates', 'Headmates')),
          MemberDropdown.multi(
            selected: f.members,
            onChanged: (v) => setState(() => f = f.copyWith(members: v)),
            members: members,
            noneLabel: tr(context, 'Any headmate', 'Cualquier headmate'),
          ),
          const SizedBox(height: 8),
          chips([
            PrismChip(label: tr(context, 'Unassigned', 'Sin asignar'), selected: f.unassigned, onTap: () => setState(() => f = f.copyWith(unassigned: !f.unassigned))),
            PrismChip(label: tr(context, 'Shared with the system', 'Compartidas con el sistema'), selected: f.systemWide, onTap: () => setState(() => f = f.copyWith(systemWide: !f.systemWide))),
          ]),
          StudioLabel(tr(context, 'Note type', 'Tipo de nota')),
          chips([for (final t in noteTypes) PrismChip(label: isEs(context) ? t.es : t.en, selected: f.types.contains(t.id), onTap: () => setState(() => f = f.copyWith(types: _flip(f.types, t.id))))]),
          if (books.isNotEmpty) ...[
            StudioLabel(tr(context, 'Notebooks', 'Cuadernos')),
            chips([for (final b in books) PrismChip(label: b.name, selected: f.notebooks.contains(b.id), onTap: () => setState(() => f = f.copyWith(notebooks: _flip(f.notebooks, b.id))))]),
          ],
          if (tags.isNotEmpty) ...[
            StudioLabel(tr(context, 'Tags', 'Etiquetas')),
            chips([for (final t in tags) PrismChip(label: '#${t.name}', selected: f.tags.contains(t.name), onTap: () => setState(() => f = f.copyWith(tags: _flip(f.tags, t.name))))]),
          ],
          StudioLabel(tr(context, 'Only notes that are…', 'Solo notas que…')),
          chips([
            PrismChip(label: tr(context, 'Pinned', 'Fijadas'), selected: f.pinned, onTap: () => setState(() => f = f.copyWith(pinned: !f.pinned))),
            PrismChip(label: tr(context, 'Favourites', 'Favoritas'), selected: f.favorite, onTap: () => setState(() => f = f.copyWith(favorite: !f.favorite))),
            PrismChip(label: tr(context, 'Checklists', 'Listas'), selected: f.checklist, onTap: () => setState(() => f = f.copyWith(checklist: !f.checklist))),
            PrismChip(label: tr(context, 'With attachments', 'Con adjuntos'), selected: f.attachments, onTap: () => setState(() => f = f.copyWith(attachments: !f.attachments))),
            PrismChip(label: tr(context, 'With a reminder', 'Con recordatorio'), selected: f.reminder, onTap: () => setState(() => f = f.copyWith(reminder: !f.reminder))),
            PrismChip(label: tr(context, 'Hidden from previews', 'Ocultas en vistas previas'), selected: f.privateOnly, onTap: () => setState(() => f = f.copyWith(privateOnly: !f.privateOnly))),
          ]),
          StudioLabel(tr(context, 'Edited within', 'Editadas en'))
          ,
          chips([
            for (final (d, label) in [(null, tr(context, 'Any time', 'Cualquier momento')), (1, tr(context, 'A day', 'Un día')), (7, tr(context, 'A week', 'Una semana')), (30, tr(context, 'A month', 'Un mes')), (90, tr(context, '3 months', '3 meses'))])
              PrismChip(label: label, selected: f.modifiedDays == d, onTap: () => setState(() => f = f.copyWith(modifiedDays: () => d))),
          ]),
          StudioLabel(tr(context, 'Created', 'Creadas')),
          Row(children: [
            Expanded(
              child: PrismButton(
                label: f.createdAfter == null ? tr(context, 'From any date', 'Desde cualquier fecha') : DateFormat.yMMMd(context.dateLocale).format(f.createdAfter!),
                icon: PhosphorIcons.calendarBlank(),
                onPressed: () async {
                  final d = await showPrismDatePicker(context: context, initialDate: f.createdAfter ?? DateTime.now());
                  setState(() => f = f.copyWith(createdAfter: () => d));
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: PrismButton(
                label: f.createdBefore == null ? tr(context, 'To any date', 'Hasta cualquier fecha') : DateFormat.yMMMd(context.dateLocale).format(f.createdBefore!),
                icon: PhosphorIcons.calendarBlank(),
                onPressed: () async {
                  final d = await showPrismDatePicker(context: context, initialDate: f.createdBefore ?? DateTime.now());
                  setState(() => f = f.copyWith(createdBefore: () => d == null ? null : DateTime(d.year, d.month, d.day, 23, 59, 59)));
                },
              ),
            ),
          ]),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Align(alignment: Alignment.centerRight, child: PrismButton(label: tr(context, 'Show notes', 'Mostrar notas'), tone: PrismButtonTone.filled, onPressed: () => Navigator.pop(context, f))),
      ),
    ]);
  }
}

/// Creates or edits a smart collection (a saved filter).
Future<void> editSmartSheet(BuildContext context, WidgetRef ref, {SmartCollection? editing, NoteFilter? initial, ValueChanged<String>? onSaved}) async {
  var filter = editing?.filter ?? initial ?? const NoteFilter();
  final name = TextEditingController(text: editing?.name ?? '');
  String? icon = editing?.icon;
  final id = await PrismSheet.show<String>(
    context: context,
    title: editing == null ? tr(context, 'New smart collection', 'Nueva colección inteligente') : tr(context, 'Edit smart collection', 'Editar colección inteligente'),
    builder: (ctx) => StatefulBuilder(builder: (ctx, set) => Flexible(
      child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
        PrismTextField(controller: name, hintText: tr(ctx, 'Name, e.g. "This week\'s checklists"', 'Nombre'), autofocus: editing == null),
        const SizedBox(height: 10),
        StudioRow(
          title: filter.activeCount == 0 && filter.query.isEmpty ? tr(ctx, 'Choose filters', 'Elegir filtros') : tr(ctx, '${filter.activeCount} filters', '${filter.activeCount} filtros'),
          subtitle: tr(ctx, 'Notes that match show up automatically.', 'Las notas que coincidan aparecen solas.'),
          leading: Icon(PhosphorIcons.funnel()),
          trailing: Icon(PhosphorIcons.caretRight(), size: 16),
          onTap: () async {
            final f = await showFilterSheet(ctx, ref, filter);
            if (f != null) set(() => filter = f);
          },
        ),
        StudioLabel(tr(ctx, 'Icon', 'Icono')),
        IconChoiceGrid(value: icon, onChanged: (k) => set(() => icon = k)),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerRight,
          child: PrismButton(
            label: tr(ctx, 'Save', 'Guardar'),
            tone: PrismButtonTone.filled,
            onPressed: () async {
              if (name.text.trim().isEmpty) {
                PrismToast.error(ctx, message: tr(ctx, 'Give it a name first.', 'Ponle un nombre primero.'));
                return;
              }
              final id = await ref.read(studioActionsProvider).saveSmart(editing: editing?.record, name: name.text.trim(), filter: filter, icon: icon);
              if (ctx.mounted) Navigator.pop(ctx, id);
            },
          ),
        ),
      ]),
    )),
  );
  name.dispose();
  if (id != null) onSaved?.call(id);
}

// ─────────────────────────────── Notebooks ───────────────────────────────

/// Creates or edits a notebook.
Future<void> editNotebookSheet(BuildContext context, WidgetRef ref, {NoteNotebook? editing}) async {
  final name = TextEditingController(text: editing?.name ?? '');
  final desc = TextEditingController(text: editing?.description ?? '');
  final group = TextEditingController(text: editing?.group ?? '');
  String? icon = editing?.icon;
  int? color = editing?.color;
  String? cover = editing?.cover;
  var members = [...?editing?.members];
  var collab = editing?.collaborative ?? false;
  String? template = editing?.defaultTemplate;
  await PrismSheet.showFullScreen<void>(
    context: context,
    builder: (ctx, scroll) => StatefulBuilder(builder: (ctx, set) {
      final names = ref.read(memberNameMapProvider);
      final theme = Theme.of(ctx);
      return Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
          child: Row(children: [
            Expanded(child: Text(editing == null ? tr(ctx, 'New notebook', 'Cuaderno nuevo') : tr(ctx, 'Edit notebook', 'Editar cuaderno'), style: theme.textTheme.titleMedium)),
            PrismIconButton(icon: PhosphorIcons.x(), tooltip: tr(ctx, 'Close', 'Cerrar'), onPressed: () => Navigator.pop(ctx)),
          ]),
        ),
        Expanded(
          child: ListView(controller: scroll, padding: const EdgeInsets.fromLTRB(16, 8, 16, 16), children: [
            if (cover != null)
              ClipRRect(borderRadius: BorderRadius.circular(10), child: SizedBox(height: 110, child: NoteMedia(src: cover!, fit: BoxFit.cover))),
            Row(children: [
              PrismButton(
                label: cover == null ? tr(ctx, 'Add cover', 'Añadir portada') : tr(ctx, 'Change cover', 'Cambiar portada'),
                icon: PhosphorIcons.image(),
                density: PrismControlDensity.compact,
                onPressed: () async {
                  final id = await PrismMedia.pickImage(ref, spec: PrismCropSpec.banner);
                  if (id != null) set(() => cover = id);
                },
              ),
              if (cover != null) ...[
                const SizedBox(width: 6),
                PrismButton(label: tr(ctx, 'Remove cover', 'Quitar portada'), density: PrismControlDensity.compact, onPressed: () => set(() => cover = null)),
              ],
            ]),
            const SizedBox(height: 10),
            PrismTextField(controller: name, hintText: tr(ctx, 'Name', 'Nombre'), autofocus: editing == null),
            const SizedBox(height: 8),
            PrismTextField(controller: desc, hintText: tr(ctx, 'Description (optional)', 'Descripción (opcional)'), maxLines: 3),
            StudioLabel(tr(ctx, 'Colour', 'Color')),
            ColorChoiceRow(value: color, onChanged: (c) => set(() => color = c)),
            StudioLabel(tr(ctx, 'Icon', 'Icono')),
            IconChoiceGrid(value: icon, color: color == null ? null : Color(color!), onChanged: (k) => set(() => icon = k)),
            StudioLabel(tr(ctx, 'Belongs to', 'Pertenece a')),
            StudioRow(
              title: members.isEmpty ? tr(ctx, 'The whole system', 'Todo el sistema') : members.map((m) => names[m] ?? '?').join(', '),
              leading: Icon(PhosphorIcons.usersThree()),
              trailing: Icon(PhosphorIcons.pencilSimple(), size: 16),
              onTap: () async {
                final ids = await pickMembers(ctx, ref, title: tr(ctx, 'Headmates', 'Headmates'), initial: members);
                if (ids != null) set(() => members = ids);
              },
            ),
            const SizedBox(height: 6),
            PrismTextField(controller: group, hintText: tr(ctx, 'Group (optional), e.g. Littles', 'Grupo (opcional)')),
            PrismSwitchRow(
              title: tr(ctx, 'Collaborative', 'Colaborativo'),
              subtitle: tr(ctx, 'New notes here show who wrote each block.', 'Las notas nuevas muestran quién escribió cada bloque.'),
              value: collab,
              onChanged: (v) => set(() => collab = v),
            ),
            StudioLabel(tr(ctx, 'Default template for new notes', 'Plantilla para notas nuevas')),
            StudioRow(
              title: template == null ? tr(ctx, 'None (blank note)', 'Ninguna (nota en blanco)') : _templateName(ref, template!),
              leading: Icon(PhosphorIcons.squaresFour()),
              trailing: template == null ? Icon(PhosphorIcons.caretRight(), size: 16) : PrismIconButton(icon: PhosphorIcons.x(), size: 30, tooltip: tr(ctx, 'No template', 'Sin plantilla'), onPressed: () => set(() => template = null)),
              onTap: () async {
                final t = await _pickTemplateId(ctx, ref);
                if (t != null) set(() => template = t);
              },
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Align(
            alignment: Alignment.centerRight,
            child: PrismButton(
              label: tr(ctx, 'Save notebook', 'Guardar cuaderno'),
              tone: PrismButtonTone.filled,
              onPressed: () async {
                if (name.text.trim().isEmpty) {
                  PrismToast.error(ctx, message: tr(ctx, 'Give it a name first.', 'Ponle un nombre primero.'));
                  return;
                }
                await ref.read(studioActionsProvider).saveNotebook(
                  editing: editing?.record,
                  name: name.text.trim(),
                  description: desc.text.trim().isEmpty ? null : desc.text.trim(),
                  icon: icon,
                  color: color,
                  cover: cover,
                  members: members,
                  group: group.text.trim().isEmpty ? null : group.text.trim(),
                  collaborative: collab,
                  defaultTemplate: template,
                );
                if (ctx.mounted) Navigator.pop(ctx);
              },
            ),
          ),
        ),
      ]);
    }),
  );
  name.dispose();
  desc.dispose();
  group.dispose();
}

String _templateName(WidgetRef ref, String id) {
  if (id.startsWith('builtin:')) return noteTemplates.where((t) => t.id == id.substring(8)).firstOrNull?.title ?? id;
  return ref.read(customNoteTemplatesProvider).where((r) => r.id == id).firstOrNull?.title ?? id;
}

Future<String?> _pickTemplateId(BuildContext context, WidgetRef ref) {
  final custom = ref.read(customNoteTemplatesProvider);
  final es = isEs(context);
  return PrismSheet.showFullScreen<String>(
    context: context,
    builder: (ctx, scroll) => ListView(controller: scroll, padding: const EdgeInsets.fromLTRB(12, 12, 12, 24), children: [
      Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 8), child: Text(tr(ctx, 'Default template', 'Plantilla predeterminada'), style: Theme.of(ctx).textTheme.titleMedium)),
      if (custom.isNotEmpty) ...[
        StudioLabel(NoteTemplateCategory.label(NoteTemplateCategory.custom, es: es)),
        for (final r in custom) StudioRow(dense: true, title: r.title, onTap: () => Navigator.pop(ctx, r.id)),
      ],
      for (final c in NoteTemplateCategory.all) ...[
        StudioLabel(NoteTemplateCategory.label(c, es: es)),
        for (final t in noteTemplates.where((t) => t.category == c))
          StudioRow(dense: true, title: t.title, leading: Icon(iconFor(t.icon), size: 18), onTap: () => Navigator.pop(ctx, 'builtin:${t.id}')),
      ],
    ]),
  );
}

Future<void> notebookMenu(BuildContext context, WidgetRef ref, NoteNotebook b, NotesWorkspaceState state) {
  final studio = ref.read(studioActionsProvider);
  return showHubActions(context, title: b.name, actions: [
    HubAction(PhosphorIcons.pencilSimple(), tr(context, 'Edit notebook', 'Editar cuaderno'), () => editNotebookSheet(context, ref, editing: b)),
    HubAction(PhosphorIcons.folderPlus(), tr(context, 'New folder', 'Carpeta nueva'), () async {
      final n = await askText(context, title: tr(context, 'Folder name', 'Nombre de la carpeta'));
      if (n != null && n.trim().isNotEmpty) await studio.createFolder(name: n.trim(), notebook: b.id);
    }),
    HubAction(PhosphorIcons.copy(), tr(context, 'Duplicate notebook', 'Duplicar cuaderno'), () async {
      await studio.duplicateNotebook(b);
      if (context.mounted) PrismToast.success(context, message: tr(context, 'Notebook duplicated with its notes', 'Cuaderno duplicado con sus notas'));
    }),
    HubAction(PhosphorIcons.arrowsMerge(), tr(context, 'Merge into another notebook', 'Fusionar con otro cuaderno'), () async {
      final others = ref.read(orderedNotebooksProvider).where((x) => x.id != b.id).toList();
      if (others.isEmpty) {
        PrismToast.show(context, message: tr(context, 'There\'s no other notebook yet.', 'Aún no hay otro cuaderno.'));
        return;
      }
      final into = await PrismSheet.show<NoteNotebook>(
        context: context,
        title: tr(context, 'Merge "${b.name}" into…', 'Fusionar "${b.name}" con…'),
        builder: (ctx) => Flexible(child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(8, 0, 8, 16), children: [for (final o in others) StudioRow(title: o.name, onTap: () => Navigator.pop(ctx, o))])),
      );
      if (into == null || !context.mounted) return;
      final ok = await PrismDialog.confirm(context: context, title: tr(context, 'Merge notebooks?', '¿Fusionar cuadernos?'), message: tr(context, 'All notes and folders move into "${into.name}" and "${b.name}" is removed. No notes are deleted.', 'Todas las notas y carpetas pasan a "${into.name}" y se quita "${b.name}". No se elimina ninguna nota.'), confirmLabel: tr(context, 'Merge', 'Fusionar'), cancelLabel: tr(context, 'Cancel', 'Cancelar'));
      if (!ok) return;
      await studio.mergeNotebooks(b, into);
      state.goPlace(NoteCollection.notebook(into.id));
    }),
    HubAction(PhosphorIcons.export(), tr(context, 'Export notebook', 'Exportar cuaderno'), () => exportNotesBackup(context, ref, ref.read(noteViewsProvider).where((v) => v.notebook == b.id && !v.inTrash).toList())),
    HubAction(PhosphorIcons.downloadSimple(), tr(context, 'Import into this notebook', 'Importar a este cuaderno'), () => importNotesFlow(context, ref, notebook: b.id)),
    HubAction(PhosphorIcons.archive(), b.archived ? tr(context, 'Unarchive', 'Desarchivar') : tr(context, 'Archive notebook', 'Archivar cuaderno'), () => studio.setNotebookFields(b, {'archived': b.archived ? null : true})),
    HubAction(PhosphorIcons.trash(), tr(context, 'Delete notebook', 'Eliminar cuaderno'), destructive: true, () async {
      final ok = await PrismDialog.confirm(context: context, title: tr(context, 'Delete "${b.name}"?', '¿Eliminar "${b.name}"?'), message: tr(context, 'Its notes are kept and stay in All Notes. Only the notebook goes.', 'Sus notas se conservan en Todas las notas. Solo se quita el cuaderno.'), destructive: true, confirmLabel: tr(context, 'Delete notebook', 'Eliminar cuaderno'), cancelLabel: tr(context, 'Cancel', 'Cancelar'));
      if (!ok) return;
      await studio.deleteNotebook(b);
      state.goPlace(NoteCollection.all);
    }),
  ]);
}

Future<void> folderMenu(BuildContext context, WidgetRef ref, NoteFolder f, NotesWorkspaceState state) {
  final studio = ref.read(studioActionsProvider);
  return showHubActions(context, title: f.name, actions: [
    HubAction(PhosphorIcons.pencilSimple(), tr(context, 'Rename', 'Renombrar'), () async {
      final n = await askText(context, title: tr(context, 'Folder name', 'Nombre de la carpeta'), initial: f.name);
      if (n != null && n.trim().isNotEmpty) await studio.renameFolder(f, n.trim());
    }),
    HubAction(PhosphorIcons.folderPlus(), tr(context, 'New folder inside', 'Carpeta dentro'), () async {
      final n = await askText(context, title: tr(context, 'Folder name', 'Nombre de la carpeta'));
      if (n != null && n.trim().isNotEmpty) await studio.createFolder(name: n.trim(), parent: f.id, notebook: f.notebook);
    }),
    HubAction(PhosphorIcons.arrowBendUpRight(), tr(context, 'Move folder', 'Mover carpeta'), () async {
      final folders = ref.read(noteFoldersProvider).where((x) => !x.isSmart && x.id != f.id && !folderSubtree(ref.read(noteFoldersProvider), f.id).contains(x.id)).toList();
      final books = ref.read(orderedNotebooksProvider);
      final pick = await PrismSheet.show<(String?, String?)>(
        context: context,
        title: tr(context, 'Move "${f.name}" to…', 'Mover "${f.name}" a…'),
        builder: (ctx) => Flexible(child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(8, 0, 8, 16), children: [
          for (final b in books) ...[
            StudioRow(title: b.name, leading: Icon(PhosphorIcons.notebook()), onTap: () => Navigator.pop(ctx, (b.id, null))),
            for (final x in folders.where((x) => x.notebook == b.id))
              Padding(padding: const EdgeInsets.only(left: 24), child: StudioRow(dense: true, title: x.name, leading: Icon(PhosphorIcons.folder(), size: 18), onTap: () => Navigator.pop(ctx, (b.id, x.id)))),
          ],
        ])),
      );
      if (pick != null) await studio.moveFolder(f, notebook: pick.$1, parent: pick.$2);
    }),
    HubAction(PhosphorIcons.trash(), tr(context, 'Delete folder', 'Eliminar carpeta'), destructive: true, () async {
      final ok = await PrismDialog.confirm(context: context, title: tr(context, 'Delete "${f.name}"?', '¿Eliminar "${f.name}"?'), message: tr(context, 'Notes and folders inside move up a level. No notes are deleted.', 'Las notas y carpetas de dentro suben un nivel. No se elimina ninguna nota.'), destructive: true, confirmLabel: tr(context, 'Delete folder', 'Eliminar carpeta'), cancelLabel: tr(context, 'Cancel', 'Cancelar'));
      if (!ok) return;
      await ref.read(noteActionsProvider).deleteFolder(f);
      state.goPlace(f.notebook == null ? NoteCollection.all : NoteCollection.notebook(f.notebook!));
    }),
  ]);
}

Future<void> showArchivedNotebooks(BuildContext context, WidgetRef ref, List<NoteNotebook> books) => PrismSheet.show<void>(
  context: context,
  title: tr(context, 'Archived notebooks', 'Cuadernos archivados'),
  builder: (ctx) => Flexible(child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(8, 0, 8, 16), children: [
    for (final b in books)
      StudioRow(
        title: b.name,
        leading: Icon(PhosphorIcons.notebook()),
        trailing: PrismButton(label: tr(ctx, 'Unarchive', 'Desarchivar'), density: PrismControlDensity.compact, onPressed: () async {
          await ref.read(studioActionsProvider).setNotebookFields(b, {'archived': null});
          if (ctx.mounted) Navigator.pop(ctx);
        }),
      ),
  ])),
);

// ─────────────────────────────── Sidebar & tags ───────────────────────────────

/// Show, hide, rename, re-icon and reorder the built-in collections.
Future<void> showCollectionsEditor(BuildContext context, WidgetRef ref) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => Consumer(builder: (ctx, ref, _) {
    final prefs = ref.watch(studioSettingsProvider).collections;
    final studio = ref.read(studioActionsProvider);
    final es = isEs(ctx);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
        child: Row(children: [
          Expanded(child: Text(tr(ctx, 'Customize sidebar', 'Personalizar barra lateral'), style: Theme.of(ctx).textTheme.titleMedium)),
          PrismButton(label: tr(ctx, 'Reset', 'Restablecer'), density: PrismControlDensity.compact, onPressed: () => studio.saveCollections(CollectionPrefs(collapsed: prefs.collapsed))),
          PrismIconButton(icon: PhosphorIcons.x(), tooltip: tr(ctx, 'Close', 'Cerrar'), onPressed: () => Navigator.pop(ctx)),
        ]),
      ),
      Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 4), child: Text(tr(ctx, 'Drag to reorder. Tap a name to rename it.', 'Arrastra para reordenar. Toca un nombre para cambiarlo.'), style: Theme.of(ctx).textTheme.bodySmall)),
      Expanded(
        child: ReorderableListView.builder(
          scrollController: scroll,
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 24),
          itemCount: prefs.order.length,
          onReorderItem: (o, n) {
            final list = [...prefs.order];
            final x = list.removeAt(o);
            list.insert(n, x);
            unawaited(studio.saveCollections(prefs.copyWith(order: list)));
          },
          itemBuilder: (ctx, i) {
            final id = prefs.order[i];
            final hidden = prefs.hidden.contains(id);
            return Row(key: ValueKey(id), children: [
              PrismIconButton(
                icon: prefs.icons[id] != null ? iconFor(prefs.icons[id]) : collectionIcon(id),
                tooltip: tr(ctx, 'Change icon', 'Cambiar icono'),
                onPressed: () async {
                  final k = await PrismSheet.show<String>(context: ctx, title: tr(ctx, 'Icon', 'Icono'), builder: (c2) => Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), child: IconChoiceGrid(value: prefs.icons[id], onChanged: (k) => Navigator.pop(c2, k))));
                  if (k != null) await studio.saveCollections(prefs.copyWith(icons: {...prefs.icons, id: k}));
                },
              ),
              Expanded(
                child: StudioRow(
                  dense: true,
                  title: prefs.nameOf(id, es: es),
                  subtitle: prefs.names[id] != null ? collectionDefaultName(id, es: es) : null,
                  onTap: () async {
                    final n = await askText(ctx, title: tr(ctx, 'Name', 'Nombre'), initial: prefs.nameOf(id, es: es), hint: collectionDefaultName(id, es: es));
                    if (n == null) return;
                    final names = {...prefs.names};
                    n.trim().isEmpty ? names.remove(id) : names[id] = n.trim();
                    await studio.saveCollections(prefs.copyWith(names: names));
                  },
                ),
              ),
              Switch(
                value: !hidden,
                onChanged: id == NoteCollection.all ? null : (on) => studio.saveCollections(prefs.copyWith(hidden: on ? ({...prefs.hidden}..remove(id)) : {...prefs.hidden, id})),
              ),
              const SizedBox(width: 28),
            ]);
          },
        ),
      ),
    ]);
  }),
);

Future<void> showTagManager(BuildContext context, WidgetRef ref) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => Consumer(builder: (ctx, ref, _) {
    final tags = ref.watch(noteTagsProvider);
    final studio = ref.read(studioActionsProvider);
    final theme = Theme.of(ctx);
    final cats = <String, List<NoteTagInfo>>{};
    for (final t in tags) {
      (cats[t.category ?? ''] ??= []).add(t);
    }
    final keys = cats.keys.toList()..sort((a, b) => a.isEmpty ? 1 : b.isEmpty ? -1 : a.compareTo(b));
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
        child: Row(children: [
          Expanded(child: Text(tr(ctx, 'Tags', 'Etiquetas'), style: theme.textTheme.titleMedium)),
          PrismButton(
            label: tr(ctx, 'New tag', 'Etiqueta nueva'),
            icon: PhosphorIcons.plus(),
            density: PrismControlDensity.compact,
            onPressed: () async {
              final n = await askText(ctx, title: tr(ctx, 'Tag name', 'Nombre de la etiqueta'));
              final t = n?.trim().replaceFirst(RegExp('^#'), '').toLowerCase().replaceAll(RegExp(r'\s+'), '-');
              if (t != null && t.isNotEmpty) await studio.saveTag(t);
            },
          ),
          PrismIconButton(icon: PhosphorIcons.x(), tooltip: tr(ctx, 'Close', 'Cerrar'), onPressed: () => Navigator.pop(ctx)),
        ]),
      ),
      Expanded(
        child: tags.isEmpty
            ? Center(child: Text(tr(ctx, 'No tags yet.', 'Aún no hay etiquetas.')))
            : ListView(controller: scroll, padding: const EdgeInsets.fromLTRB(8, 0, 8, 24), children: [
                for (final k in keys) ...[
                  StudioLabel(k.isEmpty ? tr(ctx, 'No category', 'Sin categoría') : k),
                  for (final t in cats[k]!)
                    StudioRow(
                      dense: true,
                      title: '#${t.name}',
                      subtitle: tr(ctx, '${t.count} notes', '${t.count} notas'),
                      leading: Icon(PhosphorIcons.hash(), color: t.color == null ? null : Color(t.color!)),
                      onTap: () => _editTag(ctx, ref, t),
                    ),
                ],
              ]),
      ),
    ]);
  }),
);

Future<void> _editTag(BuildContext context, WidgetRef ref, NoteTagInfo t) {
  final studio = ref.read(studioActionsProvider);
  return showHubActions(context, title: '#${t.name}', actions: [
    HubAction(PhosphorIcons.pencilSimple(), tr(context, 'Rename or merge', 'Renombrar o fusionar'), subtitle: tr(context, 'Use an existing name to merge the two tags', 'Usa un nombre existente para fusionarlas'), () async {
      final n = await askText(context, title: tr(context, 'New name', 'Nuevo nombre'), initial: t.name);
      final to = n?.trim().replaceFirst(RegExp('^#'), '').toLowerCase().replaceAll(RegExp(r'\s+'), '-');
      if (to == null || to.isEmpty || to == t.name) return;
      final count = await studio.renameTag(t.name, to);
      if (context.mounted) PrismToast.success(context, message: tr(context, 'Updated $count notes', '$count notas actualizadas'));
    }),
    HubAction(PhosphorIcons.palette(), tr(context, 'Colour', 'Color'), () async {
      final c = await PrismSheet.show<int>(context: context, title: tr(context, 'Tag colour', 'Color de la etiqueta'), builder: (ctx) => Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 20), child: ColorChoiceRow(value: t.color, onChanged: (c) => Navigator.pop(ctx, c))));
      if (c != null) await studio.saveTag(t.name, color: c, category: t.category);
    }),
    HubAction(PhosphorIcons.folders(), tr(context, 'Category', 'Categoría'), () async {
      final c = await askText(context, title: tr(context, 'Category', 'Categoría'), initial: t.category ?? '', hint: tr(context, 'e.g. School, Feelings', 'p. ej. Escuela, Emociones'));
      if (c != null) await studio.saveTag(t.name, color: t.color, category: c);
    }),
    HubAction(PhosphorIcons.trash(), tr(context, 'Remove tag', 'Quitar etiqueta'), destructive: true, () async {
      final ok = await PrismDialog.confirm(context: context, title: tr(context, 'Remove #${t.name}?', '¿Quitar #${t.name}?'), message: tr(context, 'It\'s taken off every note. Notes themselves are kept. #tags typed in the text stay as text.', 'Se quita de todas las notas. Las notas se conservan. Las #etiquetas escritas en el texto se quedan.'), destructive: true, confirmLabel: tr(context, 'Remove', 'Quitar'), cancelLabel: tr(context, 'Cancel', 'Cancelar'));
      if (ok) await studio.deleteTag(t.name);
    }),
  ]);
}

// ─────────────────────────────── Import ───────────────────────────────

Future<void> importNotesFlow(BuildContext context, WidgetRef ref, {String? notebook}) async {
  final res = await FilePicker.pickFiles(allowMultiple: true, withData: true, type: FileType.custom, allowedExtensions: importableExtensions);
  if (res == null || res.files.isEmpty || !context.mounted) return;
  final items = <ImportedNote>[];
  final records = <TrackerRecord>[];
  final failed = <String>[];
  for (final f in res.files) {
    final bytes = f.bytes;
    if (bytes == null) {
      failed.add(f.name);
      continue;
    }
    try {
      final ext = f.name.toLowerCase().split('.').last;
      if (ext == 'prismnotes' || ext == 'json') {
        final b = readNotesBackup(utf8.decode(bytes, allowMalformed: true));
        items.addAll(b.notes);
        records.addAll(b.records);
      } else {
        items.addAll(importNotesFromFile(f.name, bytes));
      }
    } catch (_) {
      failed.add(f.name);
    }
  }
  if (items.isEmpty) {
    if (context.mounted) PrismToast.error(context, message: tr(context, 'Nothing could be read from those files.', 'No se pudo leer nada de esos archivos.'));
    return;
  }
  final n = await ref.read(studioActionsProvider).importNotes(items, records: records, notebook: notebook, editor: ref.read(primaryFronterIdProvider));
  if (!context.mounted) return;
  PrismToast.success(
    context,
    message: failed.isEmpty
        ? tr(context, 'Imported $n notes', '$n notas importadas')
        : tr(context, 'Imported $n notes. Couldn\'t read: ${failed.join(', ')}', '$n notas importadas. No se pudo leer: ${failed.join(', ')}'),
  );
}

// ─────────────────────────────── Storage ───────────────────────────────

Future<void> showStorageSheet(BuildContext context, WidgetRef ref) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => Consumer(builder: (ctx, ref, _) {
    final all = ref.watch(noteViewsProvider);
    final versions = ref.watch(trackerKindProvider(TrackerKind.noteVersion)).value ?? const <TrackerRecord>[];
    final s = notesStorage(all, versions);
    final dups = findDuplicates(all);
    final studio = ref.read(studioActionsProvider);
    final theme = Theme.of(ctx);
    String kb(int b) => b < 1024 ? '$b B' : b < 1024 * 1024 ? '${(b / 1024).toStringAsFixed(1)} KB' : '${(b / 1024 / 1024).toStringAsFixed(1)} MB';
    Widget row(String k, String v) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
      child: Row(children: [Expanded(child: Text(k)), Text(v, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600))]),
    );
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
        child: Row(children: [
          Expanded(child: Text(tr(ctx, 'Storage and clean-up', 'Almacenamiento y limpieza'), style: theme.textTheme.titleMedium)),
          PrismIconButton(icon: PhosphorIcons.x(), tooltip: tr(ctx, 'Close', 'Cerrar'), onPressed: () => Navigator.pop(ctx)),
        ]),
      ),
      Expanded(
        child: ListView(controller: scroll, padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
          row(tr(ctx, 'Notes', 'Notas'), '${s.notes}'),
          row(tr(ctx, 'Text size', 'Tamaño del texto'), kb(s.bytes)),
          row(tr(ctx, 'Saved versions', 'Versiones guardadas'), '${s.versions} · ${kb(s.versionBytes)}'),
          row(tr(ctx, 'Archived', 'Archivadas'), '${s.archived}'),
          row(tr(ctx, 'Recently deleted', 'Eliminadas'), '${s.trashed}'),
          row(tr(ctx, 'Attachments referenced', 'Adjuntos'), '${s.attachments}'),
          Padding(padding: const EdgeInsets.only(top: 4), child: Text(tr(ctx, 'Images and files live in the Media Library, which has its own storage page.', 'Las imágenes y archivos están en la Biblioteca multimedia, con su propia página de almacenamiento.'), style: theme.textTheme.bodySmall)),
          StudioLabel(tr(ctx, 'Duplicates (${dups.length})', 'Duplicadas (${dups.length})')),
          if (dups.isEmpty) Text(tr(ctx, 'No duplicate notes found.', 'No hay notas duplicadas.'), style: theme.textTheme.bodySmall),
          for (final g in dups.take(30))
            StudioRow(dense: true, title: g.first.title.isEmpty ? tr(ctx, 'Untitled', 'Sin título') : g.first.title, subtitle: tr(ctx, '${g.length} identical copies', '${g.length} copias idénticas'), leading: Icon(PhosphorIcons.copy(), size: 18)),
          if (dups.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: PrismButton(
                label: tr(ctx, 'Move extra copies to Recently Deleted', 'Mover copias extra a Eliminadas'),
                onPressed: () async {
                  final ok = await PrismDialog.confirm(context: ctx, title: tr(ctx, 'Move duplicates?', '¿Mover duplicadas?'), message: tr(ctx, 'The oldest copy of each is kept. The others go to Recently Deleted, where you can restore them.', 'Se conserva la copia más antigua. Las demás van a Eliminadas y se pueden restaurar.'), confirmLabel: tr(ctx, 'Move', 'Mover'), cancelLabel: tr(ctx, 'Cancel', 'Cancelar'));
                  if (!ok) return;
                  final n = await studio.trashDuplicates(dups);
                  if (ctx.mounted) PrismToast.success(ctx, message: tr(ctx, 'Moved $n notes', '$n notas movidas'));
                },
              ),
            ),
          StudioLabel(tr(ctx, 'Old versions', 'Versiones antiguas')),
          Text(tr(ctx, 'The newest version of each note is always kept.', 'Siempre se conserva la versión más reciente de cada nota.'), style: theme.textTheme.bodySmall),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final d in [30, 90, 365])
              PrismButton(
                label: tr(ctx, 'Remove older than $d days', 'Quitar de más de $d días'),
                density: PrismControlDensity.compact,
                onPressed: () async {
                  final ok = await PrismDialog.confirm(context: ctx, title: tr(ctx, 'Remove old versions?', '¿Quitar versiones antiguas?'), message: tr(ctx, 'Versions older than $d days are removed for good. Notes are not affected.', 'Se eliminan las versiones de más de $d días. Las notas no cambian.'), destructive: true, confirmLabel: tr(ctx, 'Remove', 'Quitar'), cancelLabel: tr(ctx, 'Cancel', 'Cancelar'));
                  if (!ok) return;
                  final n = await studio.pruneVersions(d);
                  if (ctx.mounted) PrismToast.success(ctx, message: tr(ctx, 'Removed $n versions', '$n versiones quitadas'));
                },
              ),
          ]),
          if (s.trashed > 0) ...[
            StudioLabel(tr(ctx, 'Recently deleted', 'Eliminadas')),
            PrismButton(
              label: tr(ctx, 'Empty Recently Deleted (${s.trashed})', 'Vaciar Eliminadas (${s.trashed})'),
              onPressed: () async {
                final ok = await PrismDialog.confirm(context: ctx, title: tr(ctx, 'Empty Recently Deleted?', '¿Vaciar Eliminadas?'), message: tr(ctx, 'These notes are removed for good.', 'Estas notas se eliminan definitivamente.'), destructive: true, confirmLabel: tr(ctx, 'Empty', 'Vaciar'), cancelLabel: tr(ctx, 'Cancel', 'Cancelar'));
                if (ok) await studio.emptyTrash();
              },
            ),
          ],
        ]),
      ),
    ]);
  }),
);

// ─────────────────────────────── Settings ───────────────────────────────

Future<void> showNotesSettings(BuildContext context, WidgetRef ref, {NotesWorkspaceState? state}) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => Consumer(builder: (ctx, ref, _) {
    final s = ref.watch(studioSettingsProvider);
    final studio = ref.read(studioActionsProvider);
    final theme = Theme.of(ctx);
    final es = isEs(ctx);
    void set(Map<String, Object?> m) => unawaited(studio.updateSettings(m));
    Widget choices<T>(List<(T, String)> items, T value, void Function(T) on) => Wrap(spacing: 6, runSpacing: 6, children: [
      for (final (v, l) in items) PrismChip(label: l, selected: v == value, onTap: () => on(v)),
    ]);
    final books = ref.watch(orderedNotebooksProvider).where((b) => !b.archived).toList();
    final defBook = books.where((b) => b.id == s.defaultNotebook).firstOrNull;
    final defLook = noteArtPreset(s.defaultLook);
    Widget section(String t) => Padding(padding: const EdgeInsets.only(top: 18, bottom: 2), child: Text(t, style: theme.textTheme.titleSmall?.copyWith(color: theme.colorScheme.primary, fontWeight: FontWeight.w700)));
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
        child: Row(children: [
          Expanded(child: Text(tr(ctx, 'Notes settings', 'Ajustes de notas'), style: theme.textTheme.titleMedium)),
          PrismIconButton(icon: PhosphorIcons.x(), tooltip: tr(ctx, 'Close', 'Cerrar'), onPressed: () => Navigator.pop(ctx)),
        ]),
      ),
      Expanded(
        child: ListView(controller: scroll, padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
          // ── Appearance ──
          section(tr(ctx, 'Appearance', 'Apariencia')),
          StudioRow(dense: true, title: tr(ctx, 'Default layout', 'Diseño predeterminado'), subtitle: layoutName(ctx, s.defaultLayout), leading: Icon(layoutIcon(s.defaultLayout)), onTap: () async {
            final l = await chooseOne<String>(ctx, title: tr(ctx, 'Default layout', 'Diseño predeterminado'), options: [for (final l in StudioLayout.values) (l, layoutName(ctx, l), layoutIcon(l))], current: s.defaultLayout);
            if (l != null) set({'defaultLayout': l});
          }),
          StudioRow(dense: true, title: tr(ctx, 'Cards and layout options', 'Tarjetas y diseño'), subtitle: tr(ctx, 'Columns, spacing, density, what cards show', 'Columnas, espaciado, densidad, qué muestran'), leading: Icon(PhosphorIcons.squaresFour()), onTap: () => showLayoutSheet(ctx, ref, NoteCollection.all)),
          StudioLabel(tr(ctx, 'Card density', 'Densidad de tarjetas')),
          choices<String>([('compact', tr(ctx, 'Compact', 'Compacta')), ('comfortable', tr(ctx, 'Comfortable', 'Cómoda')), ('cozy', tr(ctx, 'Roomy', 'Amplia'))], s.cards.density, (v) => set({'cards': s.cards.copyWith(density: v).toJson()})),
          PrismSwitchRow(title: tr(ctx, 'Background illustrations', 'Ilustraciones de fondo'), subtitle: tr(ctx, 'Off keeps the same layout with plain, theme-coloured cards', 'Desactivado: mismo diseño con tarjetas lisas del tema'), value: s.decorations, onChanged: (v) => set({'decorations': v})),
          StudioRow(dense: true, title: tr(ctx, 'Background for new notes', 'Fondo para notas nuevas'), subtitle: defLook?.name(es: es) ?? tr(ctx, 'None (plain card)', 'Ninguno (tarjeta lisa)'), leading: Icon(PhosphorIcons.palette()), onTap: () async {
            final id = await pickArtPreset(ctx, current: s.defaultLook);
            if (id != null) set({'defaultLook': id.isEmpty ? null : id});
          }),
          StudioRow(
            dense: true,
            title: tr(ctx, 'Font for new notes', 'Fuente para notas nuevas'),
            subtitle: s.defaultFont == null ? tr(ctx, 'App font', 'Fuente de la app') : PrismFonts.isCatalog(s.defaultFont) ? PrismFonts.familyOf(s.defaultFont!) : tr(ctx, 'Imported font', 'Fuente importada'),
            leading: Icon(PhosphorIcons.textAa()),
            trailing: s.defaultFont == null ? null : PrismIconButton(icon: PhosphorIcons.x(), size: 32, tooltip: tr(ctx, 'Use app font', 'Usar fuente de la app'), onPressed: () => set({'defaultFont': null})),
            onTap: () async {
              final f = await showPrismFontBrowser(ctx, current: s.defaultFont);
              if (f != null) set({'defaultFont': f.key});
            },
          ),
          StudioLabel(tr(ctx, 'Paper for new notes', 'Papel para notas nuevas')),
          choices<String?>([(null, tr(ctx, 'Theme', 'Tema')), (NotePaper.plain, tr(ctx, 'Blank', 'En blanco')), (NotePaper.lined, tr(ctx, 'Lined', 'Rayado')), (NotePaper.dots, tr(ctx, 'Dotted', 'Punteado')), (NotePaper.grid, tr(ctx, 'Grid', 'Cuadrícula')), (NotePaper.graph, tr(ctx, 'Graph', 'Milimetrado'))], s.defaultPaper, (v) => set({'defaultPaper': v})),
          PrismSwitchRow(title: tr(ctx, 'Cards take their author\'s colour', 'Las tarjetas usan el color de su autor'), subtitle: tr(ctx, 'For notes without their own accent', 'Para notas sin acento propio'), value: s.inheritAccent, onChanged: (v) => set({'inheritAccent': v})),
          // ── Organization ──
          section(tr(ctx, 'Organization', 'Organización')),
          StudioRow(dense: true, title: tr(ctx, 'Default notebook', 'Cuaderno predeterminado'), subtitle: defBook?.name ?? tr(ctx, 'None', 'Ninguno'), leading: Icon(PhosphorIcons.notebook()), onTap: () async {
            final id = await chooseOne<String>(ctx, title: tr(ctx, 'Default notebook', 'Cuaderno predeterminado'), options: [('', tr(ctx, 'None', 'Ninguno'), PhosphorIcons.tray()), for (final b in books) (b.id, b.name, iconFor(b.icon, fallback: PhosphorIcons.notebook()))], current: s.defaultNotebook ?? '');
            if (id != null) set({'defaultNotebook': id.isEmpty ? null : id});
          }),
          StudioLabel(tr(ctx, 'Default sorting', 'Orden predeterminado')),
          choices<String>([for (final x in StudioSort.values) (x, sortName(ctx, x))], s.defaultSort, (v) => set({'defaultSort': v})),
          StudioLabel(tr(ctx, 'Opens on', 'Se abre en')),
          choices<String>([for (final c in s.categories) (c, NoteCategory.label(c, es: es))], s.defaultCategory, (v) => set({'defaultCategory': v})),
          PrismSwitchRow(title: tr(ctx, 'Pinned section', 'Sección de fijadas'), subtitle: tr(ctx, 'Pinned notes in a row above Recent Notes', 'Notas fijadas en una fila sobre las recientes'), value: s.showPinned, onChanged: (v) => set({'showPinned': v})),
          StudioRow(dense: true, title: tr(ctx, 'Category pills', 'Categorías'), subtitle: [for (final c in s.categories) NoteCategory.label(c, es: es)].join(', '), leading: Icon(PhosphorIcons.listChecks()), onTap: () => showCategoriesEditor(ctx, ref)),
          StudioLabel(tr(ctx, 'Dates on cards', 'Fechas en tarjetas')),
          choices<String>([('relative', tr(ctx, '2 h ago', 'hace 2 h')), ('short', tr(ctx, 'Mar 4', '4 mar')), ('long', tr(ctx, 'Mar 4, 2026, 9:30', '4 mar 2026, 9:30'))], s.dateStyle, (v) => set({'dateStyle': v})),
          StudioLabel(tr(ctx, 'The + button makes', 'El botón + crea')),
          choices<String>([('menu', tr(ctx, 'Ask each time', 'Preguntar')), for (final (id, _, en, esL) in createKinds()) (id, es ? esL : en)], s.fabAction, (v) => set({'fabAction': v})),
          // ── Editing ──
          section(tr(ctx, 'Editing', 'Edición')),
          StudioLabel(tr(ctx, 'Default note type', 'Tipo de nota predeterminado')),
          choices<String>([for (final t in noteTypes.take(8)) (t.id, es ? t.es : t.en)], s.defaultType, (v) => set({'defaultType': v})),
          StudioRow(
            dense: true,
            title: tr(ctx, 'Default template', 'Plantilla predeterminada'),
            subtitle: s.defaultTemplate == null ? tr(ctx, 'None (blank note)', 'Ninguna (nota en blanco)') : _templateName(ref, s.defaultTemplate!),
            leading: Icon(PhosphorIcons.squaresFour()),
            trailing: s.defaultTemplate == null ? null : PrismIconButton(icon: PhosphorIcons.x(), size: 32, tooltip: tr(ctx, 'No template', 'Sin plantilla'), onPressed: () => set({'defaultTemplate': null})),
            onTap: () async {
              final id = await _pickTemplateId(ctx, ref);
              if (id != null) set({'defaultTemplate': id});
            },
          ),
          PrismSwitchRow(title: tr(ctx, 'Spellcheck', 'Corrector ortográfico'), subtitle: tr(ctx, 'Where your device offers it', 'Donde tu dispositivo lo ofrezca'), value: s.spellcheck, onChanged: (v) => set({'spellcheck': v})),
          PrismSwitchRow(title: tr(ctx, 'Word count while writing', 'Contador de palabras al escribir'), value: s.wordCount, onChanged: (v) => set({'wordCount': v})),
          PrismSwitchRow(
            title: tr(ctx, 'Suggest who\'s fronting as the author', 'Sugerir a quien está al frente como autor'),
            subtitle: tr(ctx, 'Only a suggestion for new notes. You can always change it, and Prism never changes it later.', 'Solo una sugerencia para notas nuevas. Siempre puedes cambiarlo y Prism nunca lo cambia después.'),
            value: s.suggestFronter,
            onChanged: (v) => set({'suggestFronter': v}),
          ),
          PrismSwitchRow(title: tr(ctx, 'Show who wrote each block', 'Mostrar quién escribió cada bloque'), subtitle: tr(ctx, 'Default for notes that haven\'t chosen.', 'Predeterminado para notas que no lo han elegido.'), value: s.blockAuthorsDefault, onChanged: (v) => set({'blockAuthors': v})),
          PrismSwitchRow(title: tr(ctx, 'Relationship map', 'Mapa de relaciones'), subtitle: tr(ctx, 'A small map of linked notes in the side panel.', 'Un pequeño mapa de notas enlazadas en el panel lateral.'), value: s.relationshipMap, onChanged: (v) => set({'showMap': v})),
          StudioLabel(tr(ctx, 'Autosave delay', 'Retraso del autoguardado')),
          choices<double>([(0.5, '0.5 s'), (1.2, '1.2 s'), (3, '3 s'), (5, '5 s')], s.autosaveSeconds, (v) => set({'autosave': v})),
          Padding(padding: const EdgeInsets.only(top: 6), child: Text(tr(ctx, 'Text is also kept as a draft on this device while you type, so nothing is lost if the app closes.', 'El texto también se guarda como borrador en este dispositivo mientras escribes.'), style: theme.textTheme.bodySmall)),
          // ── Privacy ──
          section(tr(ctx, 'Privacy', 'Privacidad')),
          PrismSwitchRow(title: tr(ctx, 'Show text of private notes on cards', 'Mostrar el texto de notas privadas en tarjetas'), subtitle: tr(ctx, 'Off: private notes show only their title', 'Desactivado: solo se ve el título'), value: s.privatePreviews, onChanged: (v) => set({'privatePreviews': v})),
          PrismSwitchRow(title: tr(ctx, 'Note text in reminder notifications', 'Texto de la nota en recordatorios'), subtitle: tr(ctx, 'Private notes never show their text', 'Las notas privadas nunca muestran su texto'), value: s.notifyText, onChanged: (v) => set({'notifyText': v})),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              tr(
                ctx,
                '"Hide from previews" keeps a note\'s text out of previews, Home widgets and notifications. It organises where notes appear; it is not encryption. To protect your notes, use Prism\'s app lock and encrypted backups.',
                '"Ocultar en vistas previas" mantiene el texto fuera de vistas previas, widgets de Inicio y notificaciones. Organiza dónde aparecen las notas; no es cifrado. Para proteger tus notas usa el bloqueo de la app y las copias cifradas.',
              ),
              style: theme.textTheme.bodySmall,
            ),
          ),
          // ── Data ──
          section(tr(ctx, 'Data management', 'Gestión de datos')),
          StudioRow(dense: true, title: tr(ctx, 'Import notes', 'Importar notas'), leading: Icon(PhosphorIcons.downloadSimple()), onTap: () => importNotesFlow(ctx, ref)),
          StudioRow(dense: true, title: tr(ctx, 'Export all notes (Prism backup)', 'Exportar todas (copia de Prism)'), leading: Icon(PhosphorIcons.export()), onTap: () => exportNotesBackup(ctx, ref, [for (final v in ref.read(noteViewsProvider)) if (!v.inTrash) v])),
          StudioRow(dense: true, title: tr(ctx, 'Storage, versions and duplicates', 'Almacenamiento, versiones y duplicados'), leading: Icon(PhosphorIcons.hardDrives()), onTap: () => showStorageSheet(ctx, ref)),
          if (state != null)
            StudioRow(dense: true, title: tr(ctx, 'Recently Deleted', 'Eliminadas'), leading: Icon(PhosphorIcons.trash()), onTap: () {
              Navigator.pop(ctx);
              state.goPlace(NoteCollection.deleted);
            }),
          StudioLabel(tr(ctx, 'Recently Deleted keeps notes for', 'Eliminadas guarda las notas')),
          choices<int>([(7, tr(ctx, '7 days', '7 días')), (30, tr(ctx, '30 days', '30 días')), (90, tr(ctx, '90 days', '90 días')), (365, tr(ctx, '1 year', '1 año')), (0, tr(ctx, 'Until I empty it', 'Hasta que la vacíe'))], s.trashDays, (v) => set({'trashDays': v})),
          StudioLabel(tr(ctx, 'Versions kept per note', 'Versiones por nota')),
          choices<int>([(10, '10'), (30, '30'), (100, '100')], s.keepVersions, (v) => set({'keepVersions': v})),
        ]),
      ),
    ]);
  }),
);
