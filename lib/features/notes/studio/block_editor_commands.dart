part of 'block_editor.dart';

/// One entry of the "/" menu and the Insert menu.
class _SlashItem {
  const _SlashItem(this.id, this.icon, this.label, this.keys, this.run, {this.hint});
  final String id;
  final IconData icon;
  final String Function(BuildContext) label;
  final String Function(BuildContext)? hint;

  /// Extra words that match when typing after "/".
  final String keys;

  /// Runs on the target block (empty paragraph or the block to insert after).
  final Future<void> Function(NoteBlock target) run;
}

extension _EditorCommands on NoteEditorPaneState {
  NoteView? get _view => ref.read(noteViewsProvider).where((x) => x.id == widget.noteId).firstOrNull;

  /// Places [b] at [target]: replaces it when it is an empty paragraph,
  /// otherwise goes right after it. A text line follows non-text blocks so
  /// writing can carry on.
  void _place(NoteBlock target, NoteBlock b) {
    var i = _indexOf(target.id);
    if (i < 0) i = _blocks.length - 1;
    _stampAuthor(b);
    // ignore: invalid_use_of_protected_member
    setState(() {
      if (target.type == BlockType.paragraph && target.text.trim().isEmpty) {
        _blocks[i] = b;
        _ctls.remove(target.id)?.dispose();
      } else {
        i++;
        _blocks.insert(i, b);
      }
      if (!b.isTextual && (i == _blocks.length - 1 || !_blocks[i + 1].isTextual)) {
        _blocks.insert(i + 1, NoteBlock(type: BlockType.paragraph));
      }
    });
    _changed(structural: true);
    if (b.isTextual) {
      _focusBlock(b.id, end: true);
    } else if (i + 1 < _blocks.length && _blocks[i + 1].isTextual) {
      _focusBlock(_blocks[i + 1].id, offset: 0);
    }
  }

  void _transform(NoteBlock target, BlockType t, {int level = 1}) {
    if (target.isTextual) {
      setBlockType(target, t, level: level);
      _focusBlock(target.id, end: true);
    } else {
      _place(target, NoteBlock(type: t, level: level));
    }
  }

  List<_SlashItem> _allItems() {
    String t(BuildContext c, String en, String es) => tr(c, en, es);
    return [
      _SlashItem('text', PhosphorIcons.textT(), (c) => t(c, 'Text', 'Texto'), 'paragraph plain', (b) async => _transform(b, BlockType.paragraph)),
      for (var l = 1; l <= 6; l++)
        _SlashItem('h$l', l <= 3 ? [PhosphorIcons.textHOne(), PhosphorIcons.textHTwo(), PhosphorIcons.textHThree()][l - 1] : PhosphorIcons.textH(), (c) => t(c, 'Heading $l', 'Título $l'), 'heading title h$l', (b) async => _transform(b, BlockType.heading, level: l)),
      _SlashItem('bullet', PhosphorIcons.listBullets(), (c) => t(c, 'Bulleted list', 'Lista con viñetas'), 'bullet list ul', (b) async => _transform(b, BlockType.bullet)),
      _SlashItem('numbered', PhosphorIcons.listNumbers(), (c) => t(c, 'Numbered list', 'Lista numerada'), 'number ordered ol', (b) async => _transform(b, BlockType.numbered)),
      _SlashItem('todo', PhosphorIcons.checkSquare(), (c) => t(c, 'Checkbox', 'Casilla'), 'todo task check checklist', (b) async => _transform(b, BlockType.todo)),
      _SlashItem('quote', PhosphorIcons.quotes(), (c) => t(c, 'Quote', 'Cita'), 'blockquote', (b) async => _transform(b, BlockType.quote)),
      _SlashItem('callout', PhosphorIcons.info(), (c) => t(c, 'Callout', 'Aviso'), 'note tip warning box', (b) async => _place(b, NoteBlock(type: BlockType.callout, kind: 'note', text: b.isTextual ? b.text : ''))),
      _SlashItem('toggle', PhosphorIcons.caretCircleRight(), (c) => t(c, 'Collapsible section', 'Sección plegable'), 'toggle details collapse fold', (b) async => _place(b, NoteBlock(type: BlockType.toggle, title: t(context, 'Details', 'Detalles'), attrs: {'open': '1'}))),
      _SlashItem('divider', PhosphorIcons.minus(), (c) => t(c, 'Divider', 'Separador'), 'line hr rule', (b) async => _place(b, NoteBlock(type: BlockType.divider))),
      _SlashItem('code', PhosphorIcons.code(), (c) => t(c, 'Code', 'Código'), 'snippet program', (b) async => _place(b, NoteBlock(type: BlockType.code))),
      _SlashItem('math', PhosphorIcons.mathOperations(), (c) => t(c, 'Math', 'Matemáticas'), 'equation formula latex tex', (b) async => _place(b, NoteBlock(type: BlockType.math))),
      _SlashItem('table', PhosphorIcons.table(), (c) => t(c, 'Table', 'Tabla'), 'grid rows columns', (b) async => _place(b, NoteBlock(type: BlockType.table, rows: [['', '', ''], ['', '', ''], ['', '', '']]))),
      _SlashItem('image', PhosphorIcons.image(), (c) => t(c, 'Image', 'Imagen'), 'photo picture library', _insertImage, hint: (c) => t(c, 'From the media library or a new photo', 'De la biblioteca o una foto nueva')),
      _SlashItem('video', PhosphorIcons.videoCamera(), (c) => t(c, 'Video', 'Vídeo'), 'movie clip', _insertVideo),
      _SlashItem('audio', PhosphorIcons.musicNotes(), (c) => t(c, 'Audio file', 'Archivo de audio'), 'sound music', _insertAudio),
      _SlashItem('record', PhosphorIcons.microphone(), (c) => t(c, 'Voice recording', 'Grabación de voz'), 'record mic voice memo', _recordAudio),
      _SlashItem('file', PhosphorIcons.paperclip(), (c) => t(c, 'File attachment', 'Archivo adjunto'), 'attach pdf document upload', _insertFile),
      _SlashItem('sketch', PhosphorIcons.scribbleLoop(), (c) => t(c, 'Sketch', 'Dibujo'), 'draw handwriting pen doodle', _insertSketch),
      _SlashItem('date', PhosphorIcons.calendarBlank(), (c) => t(c, 'Date', 'Fecha'), 'today day', (b) async => _insertDate(b, time: false)),
      _SlashItem('time', PhosphorIcons.clock(), (c) => t(c, 'Date and time', 'Fecha y hora'), 'now timestamp', (b) async => _insertDate(b, time: true)),
      _SlashItem('link', PhosphorIcons.link(), (c) => t(c, 'Web link', 'Enlace web'), 'url href', (b) async => _insertWebLink()),
      _SlashItem('note', PhosphorIcons.arrowSquareOut(), (c) => t(c, 'Link to a note', 'Enlace a una nota'), 'wiki backlink [[', (b) async => _insertNoteLink()),
      _SlashItem('mention', PhosphorIcons.at(), (c) => t(c, 'Mention a headmate', 'Mencionar a un headmate'), 'member alter @', (b) async => _insertMention()),
      _SlashItem('emoji', PhosphorIcons.smiley(), (c) => t(c, 'Emoji', 'Emoji'), 'emoji custom sticker', (b) async => _insertEmoji()),
      _SlashItem('template', PhosphorIcons.squaresFour(), (c) => t(c, 'Insert a template', 'Insertar plantilla'), 'template layout', _insertTemplate),
      _SlashItem('toc', PhosphorIcons.listDashes(), (c) => t(c, 'Table of contents', 'Índice'), 'outline toc headings', _insertToc),
    ];
  }

  List<_SlashItem> _slashItems() {
    final q = _slashQuery.trim().toLowerCase();
    final all = _allItems();
    if (q.isEmpty) return all;
    return all.where((i) => i.label(context).toLowerCase().contains(q) || i.keys.contains(q) || i.id.startsWith(q)).toList();
  }

  void _runSlash() {
    final items = _slashItems();
    final id = _slashBlock;
    // ignore: invalid_use_of_protected_member
    setState(() => _slashBlock = null);
    if (id == null || items.isEmpty) return;
    final b = _blocks.where((x) => x.id == id).firstOrNull;
    if (b == null) return;
    // Clear the "/query" text.
    b.text = '';
    _ctls[b.id]?.value = const TextEditingValue(text: '');
    unawaited(items[_slashSel.clamp(0, items.length - 1)].run(b));
  }

  /// The block new things go after: the active one, or the last.
  NoteBlock get _target => _activeBlock ?? _blocks.last;

  Future<void> showInsertMenu() async {
    final target = _target;
    final items = _allItems().where((i) => !const {'text', 'h4', 'h5', 'h6'}.contains(i.id)).toList();
    await PrismSheet.show<void>(
      context: context,
      title: tr(context, 'Insert', 'Insertar'),
      builder: (ctx) => Flexible(
        child: GridView.extent(
          shrinkWrap: true,
          maxCrossAxisExtent: 170,
          childAspectRatio: 2.8,
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
          mainAxisSpacing: 6,
          crossAxisSpacing: 6,
          children: [
            for (final it in items)
              Material(
                color: lookFillOf(context, Theme.of(ctx).colorScheme.surfaceContainerHigh),
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () {
                    Navigator.pop(ctx);
                    unawaited(it.run(target));
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Row(children: [
                      Icon(it.icon, size: 18),
                      const SizedBox(width: 8),
                      Expanded(child: Text(it.label(ctx), maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(ctx).textTheme.bodyMedium)),
                    ]),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ── Insert actions ──

  Future<void> _insertImage(NoteBlock target) async {
    String? choice = 'library';
    if (!kIsWeb) {
      choice = await PrismSheet.show<String>(
        context: context,
        title: tr(context, 'Add an image', 'Añadir una imagen'),
        builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, children: [
          StudioRow(title: tr(ctx, 'From the media library', 'De la biblioteca'), leading: Icon(PhosphorIcons.images()), onTap: () => Navigator.pop(ctx, 'library')),
          StudioRow(title: tr(ctx, 'Choose a photo and crop it', 'Elegir una foto y recortarla'), leading: Icon(PhosphorIcons.crop()), onTap: () => Navigator.pop(ctx, 'crop')),
          StudioRow(title: tr(ctx, 'Take a photo', 'Hacer una foto'), leading: Icon(PhosphorIcons.camera()), onTap: () => Navigator.pop(ctx, 'camera')),
          const SizedBox(height: 12),
        ]),
      );
    }
    if (choice == null || !mounted) return;
    if (choice == 'library') {
      final srcs = await showMediaPicker(context, ref, title: tr(context, 'Add images', 'Añadir imágenes'), multiple: true, groups: {MediaGroup.images});
      if (srcs == null || srcs.isEmpty) return;
      var at = target;
      for (final s in srcs) {
        final nb = NoteBlock(type: BlockType.image, src: s);
        _place(at, nb);
        at = nb;
      }
      return;
    }
    final id = await PrismMedia.pickImage(ref, camera: choice == 'camera');
    if (id != null) _place(target, NoteBlock(type: BlockType.image, src: id));
  }

  Future<void> _insertVideo(NoteBlock target) async {
    final srcs = await showMediaPicker(context, ref, title: tr(context, 'Add a video', 'Añadir un vídeo'), groups: {MediaGroup.videos});
    if (srcs != null && srcs.isNotEmpty) {
      _place(target, NoteBlock(type: BlockType.video, src: srcs.first));
      return;
    }
    if (srcs == null) return;
    final id = await PrismMedia.pickVideo(ref);
    if (id != null) _place(target, NoteBlock(type: BlockType.video, src: id));
  }

  Future<void> _insertAudio(NoteBlock target) async {
    final srcs = await showMediaPicker(context, ref, title: tr(context, 'Add audio', 'Añadir audio'), groups: {MediaGroup.audio});
    if (srcs != null && srcs.isNotEmpty) _place(target, NoteBlock(type: BlockType.audio, src: srcs.first));
  }

  Future<void> _recordAudio(NoteBlock target) async {
    final id = await PrismMedia.recordAudio(context);
    if (id != null) _place(target, NoteBlock(type: BlockType.audio, src: id));
  }

  Future<void> _insertFile(NoteBlock target) async {
    if (kIsWeb) {
      final srcs = await showMediaPicker(context, ref, title: tr(context, 'Attach from the library', 'Adjuntar de la biblioteca'));
      if (srcs == null || srcs.isEmpty || !mounted) return;
      final e = ref.read(mediaEntryProvider(srcs.first));
      _place(target, NoteBlock(type: BlockType.file, src: srcs.first, text: e?.name ?? tr(context, 'Attachment', 'Adjunto')));
      return;
    }
    final res = await FilePicker.pickFiles(allowMultiple: true);
    if (res == null || !mounted) return;
    var at = target;
    for (final f in res.files) {
      final path = f.path;
      if (path == null) continue;
      final src = await ref.read(mediaHubActionsProvider).importFile(path, originalName: f.name);
      if (src == null || !mounted) continue;
      final nb = NoteBlock(type: BlockType.file, src: src, text: f.name);
      _place(at, nb);
      at = nb;
    }
  }

  Future<void> _insertSketch(NoteBlock target) async {
    final out = await editSketch(context, '');
    if (out != null && SketchData.decode(out).strokes.isNotEmpty) _place(target, NoteBlock(type: BlockType.sketch, text: out));
  }

  Future<void> _insertDate(NoteBlock target, {required bool time}) async {
    final now = DateTime.now();
    var d = await showPrismDatePicker(context: context, initialDate: now);
    if (d == null || !mounted) return;
    if (time) {
      final t = await showPrismTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(now));
      if (t == null || !mounted) return;
      d = DateTime(d.year, d.month, d.day, t.hour, t.minute);
    }
    final loc = context.dateLocale;
    final s = time ? DateFormat.yMMMEd(loc).add_jm().format(d) : DateFormat.yMMMEd(loc).format(d);
    _insertInline(target, s);
  }

  /// Inserts text at the caret of [target] (or of the active block).
  void _insertInline(NoteBlock target, String s) {
    if (_activeCtl != null && _activeBlock != null) {
      insertText(s);
    } else if (target.isTextual) {
      target.text = target.text.isEmpty ? s : '${target.text} $s';
      _ctls[target.id]?.text = target.text;
      // ignore: invalid_use_of_protected_member
      setState(() {});
      _changed();
    } else {
      _place(target, NoteBlock(type: BlockType.paragraph, text: s));
    }
  }

  Future<void> _insertWebLink() async {
    final c = _activeCtl;
    final selText = c != null && c.selection.isValid && !c.selection.isCollapsed ? c.selection.textInside(c.text) : '';
    final url = await askText(context, title: tr(context, 'Link address', 'Dirección del enlace'), hint: 'https://…');
    if (url == null || url.trim().isEmpty || !mounted) return;
    var u = url.trim();
    if (!RegExp(r'^[a-z]+:', caseSensitive: false).hasMatch(u)) u = 'https://$u';
    if (selText.isNotEmpty) {
      wrapSelection('[', ']($u)');
    } else {
      insertText('[$u]($u)');
    }
  }

  Future<void> _insertNoteLink() async {
    final v = await pickNote(context, ref, title: tr(context, 'Link to a note', 'Enlazar una nota'), excludeId: widget.noteId);
    if (v == null || !mounted) return;
    insertText('[[${v.title.isEmpty ? tr(context, 'Untitled', 'Sin título') : v.title}]]');
  }

  Future<void> _insertMention() async {
    final id = await pickMember(context, ref, title: tr(context, 'Mention', 'Mencionar'));
    if (id == null || id.isEmpty || !mounted) return;
    final m = watchMembersRead(ref)[id];
    insertText('[@${m?.name ?? '?'}](member:$id)');
  }

  Future<void> _insertEmoji() async {
    final pick = await showChatEmojiPicker(context, allowStickers: true);
    if (pick == null || pick.text.isEmpty) return;
    insertText(pick.text);
  }

  Future<void> _insertTemplate(NoteBlock target) async {
    final t = await showTemplateGallery(context, ref);
    if (t == null || !mounted) return;
    final blocks = parseBlocks(t.body);
    if (blocks.isEmpty) return;
    var i = _indexOf(target.id);
    // ignore: invalid_use_of_protected_member
    setState(() {
      if (target.type == BlockType.paragraph && target.text.trim().isEmpty) {
        _blocks.removeAt(i);
      } else {
        i++;
      }
      _blocks.insertAll(i, blocks);
      for (final b in blocks) {
        _stampAuthor(b);
      }
    });
    if (_title.text.trim().isEmpty && t.title.isNotEmpty) _title.text = t.title;
    _changed(structural: true);
  }

  Future<void> _insertToc(NoteBlock target) async {
    final heads = outlineOf(_blocks);
    if (heads.isEmpty) {
      PrismToast.show(context, message: tr(context, 'Add some headings first.', 'Añade primero algunos títulos.'));
      return;
    }
    final minLevel = heads.map((h) => h.$1).reduce((a, b) => a < b ? a : b);
    var at = target;
    final first = NoteBlock(type: BlockType.heading, level: 3, text: tr(context, 'Contents', 'Contenido'));
    _place(at, first);
    at = first;
    for (final (level, text, _) in heads) {
      final nb = NoteBlock(type: BlockType.bullet, indent: (level - minLevel).clamp(0, 6), text: inlinePlain(text));
      // ignore: invalid_use_of_protected_member
      setState(() => _blocks.insert(_indexOf(at.id) + 1, nb));
      at = nb;
    }
    _changed(structural: true);
  }

  /// Opens (or offers to create) the note a `[[link]]` points to.
  Future<void> openWikiLink(String title) async {
    final t = title.trim().toLowerCase();
    final all = ref.read(noteViewsProvider);
    final hit = all.where((v) => !v.inTrash && v.title.trim().toLowerCase() == t).firstOrNull;
    if (hit != null) {
      _openOther(hit.id);
      return;
    }
    final ok = await PrismDialog.confirm(
      context: context,
      title: tr(context, 'Create "$title"?', '¿Crear "$title"?'),
      message: tr(context, 'There is no note with this title yet.', 'Aún no hay ninguna nota con este título.'),
      confirmLabel: tr(context, 'Create note', 'Crear nota'),
      cancelLabel: tr(context, 'Cancel', 'Cancelar'),
    );
    if (!ok) return;
    final v = _view;
    final id = await _studio.create(title: title.trim(), memberId: _writingAs, useFronter: false, meta: {if (v?.notebook != null) NoteField.notebook: v!.notebook});
    if (id != null) _openOther(id);
  }

  void _openOther(String id) {
    final cb = widget.onOpenNote;
    if (cb != null) {
      cb(id);
    } else {
      unawaited(openNoteEditor(context, id));
    }
  }

  // ── Draft ──

  void _restoreDraft() {
    final d = _draft;
    if (d == null) return;
    _pushUndo();
    // ignore: invalid_use_of_protected_member
    setState(() {
      _title.text = d.title;
      for (final c in _ctls.values) {
        c.dispose();
      }
      _ctls.clear();
      _blocks = parseBlocks(d.body);
      if (_blocks.isEmpty) _blocks.add(NoteBlock(type: BlockType.paragraph));
      _draft = null;
    });
    _changed(structural: true);
  }

  Future<void> _discardDraft() async {
    final b = _base;
    // ignore: invalid_use_of_protected_member
    setState(() => _draft = null);
    if (b != null) await _clearDraft(b.id);
  }

  // ── Block menu ──

  Future<void> _copyBlockTo(NoteBlock b, {required bool move}) async {
    final target = await pickNote(context, ref, title: move ? tr(context, 'Move block to…', 'Mover bloque a…') : tr(context, 'Copy block to…', 'Copiar bloque a…'), excludeId: widget.noteId);
    if (target == null || !mounted) return;
    await _studio.appendToNote(target, blockToMarkdown(b));
    if (move) _removeBlock(b.id);
    if (mounted) PrismToast.success(context, message: move ? tr(context, 'Moved to "${target.title}"', 'Movido a "${target.title}"') : tr(context, 'Copied to "${target.title}"', 'Copiado a "${target.title}"'));
  }

  void _duplicateBlock(NoteBlock b) {
    final copy = parseBlocks(blockToMarkdown(b));
    if (copy.isEmpty) return;
    insertBlock(_indexOf(b.id) + 1, copy.first, focus: false);
  }

  void _setAttr(NoteBlock b, String k, String? v) {
    // ignore: invalid_use_of_protected_member
    setState(() => v == null ? b.attrs.remove(k) : b.attrs[k] = v);
    _changed(structural: true);
  }
}

/// Members without watching (for callbacks).
Map<String, Member> watchMembersRead(WidgetRef ref) => {
  for (final m in ref.read(userVisibleMemberListProvider).value ?? const <Member>[]) m.id: m,
};

/// The "…" menu on a block.
Future<void> blockMenu(BuildContext context, NoteEditorPaneState state, NoteBlock b) {
  final i = state._indexOf(b.id);
  final textual = b.isTextual;
  return showHubActions(context, title: tr(context, 'Block', 'Bloque'), actions: [
    if (textual)
      HubAction(PhosphorIcons.arrowsClockwise(), tr(context, 'Turn into…', 'Convertir en…'), () async {
        final t = await PrismSheet.show<(BlockType, int)>(
          context: context,
          title: tr(context, 'Turn into', 'Convertir en'),
          builder: (ctx) => Flexible(
            child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(8, 0, 8, 16), children: [
              for (final (t, l, label) in [
                (BlockType.paragraph, 1, tr(ctx, 'Text', 'Texto')),
                for (var l = 1; l <= 6; l++) (BlockType.heading, l, tr(ctx, 'Heading $l', 'Título $l')),
                (BlockType.bullet, 1, tr(ctx, 'Bulleted list', 'Lista con viñetas')),
                (BlockType.numbered, 1, tr(ctx, 'Numbered list', 'Lista numerada')),
                (BlockType.todo, 1, tr(ctx, 'Checkbox', 'Casilla')),
                (BlockType.quote, 1, tr(ctx, 'Quote', 'Cita')),
                (BlockType.callout, 1, tr(ctx, 'Callout', 'Aviso')),
                (BlockType.toggle, 1, tr(ctx, 'Collapsible section', 'Sección plegable')),
                (BlockType.code, 1, tr(ctx, 'Code', 'Código')),
              ])
                StudioRow(dense: true, title: label, selected: b.type == t && (t != BlockType.heading || b.level == l), onTap: () => Navigator.pop(ctx, (t, l))),
            ]),
          ),
        );
        if (t != null) state.setBlockType(b, t.$1, level: t.$2);
      }),
    if (b.type == BlockType.todo) ...[
      HubAction(PhosphorIcons.calendarBlank(), b.due == null ? tr(context, 'Add due date', 'Añadir fecha límite') : tr(context, 'Change due date', 'Cambiar fecha límite'), () async {
        final d = await showPrismDatePicker(context: context, initialDate: b.due ?? DateTime.now());
        if (d != null) state._setAttr(b, 'due', DateFormat('yyyy-MM-dd').format(d));
      }),
      if (b.due != null) HubAction(PhosphorIcons.calendarX(), tr(context, 'Remove due date', 'Quitar fecha límite'), () => state._setAttr(b, 'due', null)),
      HubAction(PhosphorIcons.userCircle(), b.assignee == null ? tr(context, 'Assign to a headmate', 'Asignar a un headmate') : tr(context, 'Change who it\'s for', 'Cambiar para quién es'), () async {
        final id = await pickMember(context, state.ref, title: tr(context, 'Assign to', 'Asignar a'), allowNone: true, current: b.assignee);
        if (id != null) state._setAttr(b, 'for', id.isEmpty ? null : id);
      }),
      HubAction(PhosphorIcons.textAlignLeft(), (b.description ?? '').isEmpty ? tr(context, 'Add description', 'Añadir descripción') : tr(context, 'Edit description', 'Editar descripción'), () async {
        final d = await askText(context, title: tr(context, 'Description', 'Descripción'), initial: b.description ?? '', maxLines: 4);
        if (d != null) state._setAttr(b, 'desc', d.trim().isEmpty ? null : d.trim().replaceAll('\n', ' '));
      }),
    ],
    if (textual || b.type == BlockType.image || b.type == BlockType.video)
      HubAction(PhosphorIcons.textAlignCenter(), tr(context, 'Alignment', 'Alineación'), () async {
        final a = await PrismSheet.show<String>(
          context: context,
          title: tr(context, 'Alignment', 'Alineación'),
          builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, children: [
            for (final (id, label, icon) in [
              ('left', tr(ctx, 'Left', 'Izquierda'), PhosphorIcons.textAlignLeft()),
              ('center', tr(ctx, 'Centre', 'Centro'), PhosphorIcons.textAlignCenter()),
              ('right', tr(ctx, 'Right', 'Derecha'), PhosphorIcons.textAlignRight()),
              if (textual) ('justify', tr(ctx, 'Justified', 'Justificado'), PhosphorIcons.textAlignJustify()),
            ])
              StudioRow(dense: true, title: label, leading: Icon(icon), selected: (b.align ?? 'left') == id, onTap: () => Navigator.pop(ctx, id)),
            const SizedBox(height: 12),
          ]),
        );
        if (a != null) state._setAttr(b, 'align', a == 'left' ? null : a);
      }),
    if (b.type == BlockType.image)
      HubAction(PhosphorIcons.crop(), tr(context, 'Crop again', 'Recortar de nuevo'), () async {
        if (!NoteMedia._uuid.hasMatch(b.src)) {
          PrismToast.show(context, message: tr(context, 'Library images are edited in the Media Library.', 'Las imágenes de la biblioteca se editan en la Biblioteca.'));
          return;
        }
        final id = await PrismMedia.recropImage(state.ref, b.src);
        if (id != null) {
          // ignore: invalid_use_of_protected_member
          state.setState(() => b.src = id);
          state._changed(structural: true);
        }
      }),
    if (b.type == BlockType.image || b.type == BlockType.video || b.type == BlockType.audio || b.type == BlockType.file)
      HubAction(PhosphorIcons.arrowSquareOut(), tr(context, 'Open', 'Abrir'), () => openMediaItem(context, b.src)),
    HubAction(PhosphorIcons.copy(), tr(context, 'Duplicate', 'Duplicar'), () => state._duplicateBlock(b)),
    if (i > 0) HubAction(PhosphorIcons.arrowUp(), tr(context, 'Move up', 'Subir'), () => state.moveBlock(i, i - 1)),
    if (i < state._blocks.length - 1) HubAction(PhosphorIcons.arrowDown(), tr(context, 'Move down', 'Bajar'), () => state.moveBlock(i, i + 2)),
    HubAction(PhosphorIcons.copySimple(), tr(context, 'Copy to another note', 'Copiar a otra nota'), () => state._copyBlockTo(b, move: false)),
    HubAction(PhosphorIcons.arrowBendUpRight(), tr(context, 'Move to another note', 'Mover a otra nota'), () => state._copyBlockTo(b, move: true)),
    HubAction(PhosphorIcons.trash(), tr(context, 'Delete block', 'Eliminar bloque'), () => state._removeBlock(b.id), destructive: true),
  ]);
}

// ─────────────────────────────── Toolbar ───────────────────────────────

class _Toolbar extends StatelessWidget {
  const _Toolbar({required this.state});
  final NoteEditorPaneState state;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final s = state;
    final b = s._activeBlock;
    Widget btn(IconData icon, String tip, VoidCallback onTap, {bool enabled = true}) =>
        PrismIconButton(icon: icon, tooltip: tip, size: 34, iconSize: 18, enabled: enabled, onPressed: onTap);
    Widget sep() => Container(width: 1, height: 20, margin: const EdgeInsets.symmetric(horizontal: 4), color: cs.outlineVariant);
    final blockLabel = b == null
        ? tr(context, 'Text', 'Texto')
        : switch (b.type) {
            BlockType.heading => tr(context, 'Heading ${b.level}', 'Título ${b.level}'),
            BlockType.bullet => tr(context, 'Bullets', 'Viñetas'),
            BlockType.numbered => tr(context, 'Numbers', 'Números'),
            BlockType.todo => tr(context, 'Checkbox', 'Casilla'),
            BlockType.quote => tr(context, 'Quote', 'Cita'),
            _ => tr(context, 'Text', 'Texto'),
          };
    return Container(
      height: 44,
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: cs.outlineVariant))),
      child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 6), children: [
        btn(PhosphorIcons.arrowCounterClockwise(), tr(context, 'Undo (Ctrl+Z)', 'Deshacer (Ctrl+Z)'), s.undo, enabled: s._undo.isNotEmpty || s._dirty),
        btn(PhosphorIcons.arrowClockwise(), tr(context, 'Redo (Ctrl+Y)', 'Rehacer (Ctrl+Y)'), s.redo, enabled: s._redo.isNotEmpty),
        sep(),
        Center(
          child: PrismPopupMenu<(BlockType, int)>(
            icon: PhosphorIcons.paragraph(),
            tooltip: tr(context, 'Block style: $blockLabel', 'Estilo del bloque: $blockLabel'),
            onSelected: (v) {
              final ab = s._activeBlock;
              if (ab != null) s.setBlockType(ab, v.$1, level: v.$2);
            },
            items: [
              PrismMenuItem(value: (BlockType.paragraph, 1), label: tr(context, 'Text', 'Texto'), icon: PhosphorIcons.textT()),
              for (var l = 1; l <= 6; l++) PrismMenuItem(value: (BlockType.heading, l), label: tr(context, 'Heading $l', 'Título $l'), icon: PhosphorIcons.textH()),
              PrismMenuItem(value: (BlockType.bullet, 1), label: tr(context, 'Bulleted list', 'Lista con viñetas'), icon: PhosphorIcons.listBullets()),
              PrismMenuItem(value: (BlockType.numbered, 1), label: tr(context, 'Numbered list', 'Lista numerada'), icon: PhosphorIcons.listNumbers()),
              PrismMenuItem(value: (BlockType.todo, 1), label: tr(context, 'Checkbox', 'Casilla'), icon: PhosphorIcons.checkSquare()),
              PrismMenuItem(value: (BlockType.quote, 1), label: tr(context, 'Quote', 'Cita'), icon: PhosphorIcons.quotes()),
            ],
          ),
        ),
        sep(),
        btn(PhosphorIcons.textB(), tr(context, 'Bold (Ctrl+B)', 'Negrita (Ctrl+B)'), () => s.wrapSelection('**', '**')),
        btn(PhosphorIcons.textItalic(), tr(context, 'Italic (Ctrl+I)', 'Cursiva (Ctrl+I)'), () => s.wrapSelection('*', '*')),
        btn(PhosphorIcons.textUnderline(), tr(context, 'Underline (Ctrl+U)', 'Subrayado (Ctrl+U)'), () => s.wrapSelection('<u>', '</u>')),
        btn(PhosphorIcons.textStrikethrough(), tr(context, 'Strikethrough', 'Tachado'), () => s.wrapSelection('~~', '~~')),
        btn(PhosphorIcons.highlighterCircle(), tr(context, 'Highlight', 'Resaltar'), () => s.wrapSelection('==', '==')),
        btn(PhosphorIcons.code(), tr(context, 'Inline code', 'Código en línea'), () => s.wrapSelection('`', '`')),
        btn(PhosphorIcons.textSuperscript(), tr(context, 'Superscript', 'Superíndice'), () => s.wrapSelection('^', '^')),
        btn(PhosphorIcons.textSubscript(), tr(context, 'Subscript', 'Subíndice'), () => s.wrapSelection('~', '~')),
        btn(PhosphorIcons.palette(), tr(context, 'Text colour', 'Color del texto'), () async {
          final c = await PrismSheet.show<int>(
            context: context,
            title: tr(context, 'Text colour', 'Color del texto'),
            builder: (ctx) => Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 20), child: ColorChoiceRow(value: null, onChanged: (c) => Navigator.pop(ctx, c))),
          );
          if (c == null) return;
          final hex = (c & 0xFFFFFF).toRadixString(16).padLeft(6, '0');
          s.wrapSelection('<span style="color:#$hex">', '</span>');
        }),
        Center(
          child: PrismPopupMenu<double>(
            icon: PhosphorIcons.textAa(),
            tooltip: tr(context, 'Text size for this block', 'Tamaño del texto de este bloque'),
            onSelected: (v) {
              final ab = s._activeBlock;
              if (ab != null) s._setAttr(ab, 'size', v == 1 ? null : v.toString());
            },
            items: [
              PrismMenuItem(value: 0.85, label: tr(context, 'Small', 'Pequeño'), icon: PhosphorIcons.textAa()),
              PrismMenuItem(value: 1.0, label: tr(context, 'Normal', 'Normal'), icon: PhosphorIcons.textAa()),
              PrismMenuItem(value: 1.25, label: tr(context, 'Large', 'Grande'), icon: PhosphorIcons.textAa()),
              PrismMenuItem(value: 1.6, label: tr(context, 'Huge', 'Enorme'), icon: PhosphorIcons.textAa()),
            ],
          ),
        ),
        Center(
          child: PrismPopupMenu<String>(
            icon: PhosphorIcons.textAlignLeft(),
            tooltip: tr(context, 'Alignment', 'Alineación'),
            onSelected: (a) {
              final ab = s._activeBlock;
              if (ab != null) s._setAttr(ab, 'align', a == 'left' ? null : a);
            },
            items: [
              PrismMenuItem(value: 'left', label: tr(context, 'Left', 'Izquierda'), icon: PhosphorIcons.textAlignLeft()),
              PrismMenuItem(value: 'center', label: tr(context, 'Centre', 'Centro'), icon: PhosphorIcons.textAlignCenter()),
              PrismMenuItem(value: 'right', label: tr(context, 'Right', 'Derecha'), icon: PhosphorIcons.textAlignRight()),
              PrismMenuItem(value: 'justify', label: tr(context, 'Justified', 'Justificado'), icon: PhosphorIcons.textAlignJustify()),
            ],
          ),
        ),
        btn(PhosphorIcons.textOutdent(), tr(context, 'Outdent (Shift+Tab)', 'Reducir sangría (Mayús+Tab)'), () {
          final ab = s._activeBlock;
          if (ab != null && listBlockTypes.contains(ab.type) && ab.indent > 0) s._setAttrIndent(ab, -1);
        }, enabled: b != null && listBlockTypes.contains(b.type)),
        btn(PhosphorIcons.textIndent(), tr(context, 'Indent (Tab)', 'Aumentar sangría (Tab)'), () {
          final ab = s._activeBlock;
          if (ab != null && listBlockTypes.contains(ab.type)) s._setAttrIndent(ab, 1);
        }, enabled: b != null && listBlockTypes.contains(b.type)),
        sep(),
        btn(PhosphorIcons.link(), tr(context, 'Web link', 'Enlace web'), () => unawaited(s._insertWebLink())),
        btn(PhosphorIcons.arrowSquareOut(), tr(context, 'Link to a note', 'Enlace a una nota'), () => unawaited(s._insertNoteLink())),
        btn(PhosphorIcons.at(), tr(context, 'Mention a headmate', 'Mencionar a un headmate'), () => unawaited(s._insertMention())),
        btn(PhosphorIcons.smiley(), tr(context, 'Emoji', 'Emoji'), () => unawaited(s._insertEmoji())),
        btn(PhosphorIcons.image(), tr(context, 'Image', 'Imagen'), () => unawaited(s._insertImage(s._target))),
        btn(PhosphorIcons.scribbleLoop(), tr(context, 'Sketch', 'Dibujo'), () => unawaited(s._insertSketch(s._target))),
        btn(PhosphorIcons.plusCircle(), tr(context, 'Insert…', 'Insertar…'), () => unawaited(s.showInsertMenu())),
      ]),
    );
  }
}

extension on NoteEditorPaneState {
  void _setAttrIndent(NoteBlock b, int d) {
    // ignore: invalid_use_of_protected_member
    setState(() => b.indent = (b.indent + d).clamp(0, 6));
    _changed(structural: true);
  }
}

// ─────────────────────────────── Top bar ───────────────────────────────

class _TopBar extends ConsumerWidget {
  const _TopBar({required this.state, required this.view});
  final NoteEditorPaneState state;
  final NoteView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final v = view;
    final s = state;
    final notes = ref.read(noteActionsProvider);
    final book = ref.watch(noteNotebooksProvider).where((b) => b.id == v.notebook).firstOrNull;
    final narrow = MediaQuery.sizeOf(context).width < 600;
    final mode = s._mode ?? NoteViewMode.standard;
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.6)))),
      child: Row(children: [
        if (s.widget.standalone)
          PrismIconButton(icon: PhosphorIcons.arrowLeft(), tooltip: tr(context, 'Back', 'Volver'), onPressed: () => Navigator.of(context).maybePop())
        else if (s.widget.onClose != null)
          PrismIconButton(icon: narrow ? PhosphorIcons.arrowLeft() : PhosphorIcons.x(), tooltip: tr(context, 'Close note', 'Cerrar nota'), onPressed: s.widget.onClose!),
        const SizedBox(width: 4),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            if (book != null)
              Text(book.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
            Row(mainAxisSize: MainAxisSize.min, children: [
              Flexible(child: _StatusText(state: s._state, savedAt: s._savedAt)),
              if (ref.watch(studioSettingsProvider.select((st) => st.wordCount)))
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Text(
                    () {
                      final n = RegExp(r'\S+').allMatches([s._title.text, for (final b in s._blocks) b.text].join(' ')).length;
                      return tr(context, '$n ${n == 1 ? 'word' : 'words'}', '$n ${n == 1 ? 'palabra' : 'palabras'}');
                    }(),
                    style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ),
            ]),
          ]),
        ),
        if (!narrow) ...[
          PrismIconButton(
            icon: v.pinned ? PhosphorIcons.pushPin(PhosphorIconsStyle.fill) : PhosphorIcons.pushPin(),
            tooltip: v.pinned ? tr(context, 'Unpin', 'Desfijar') : tr(context, 'Pin', 'Fijar'),
            color: v.pinned ? cs.primary : null,
            onPressed: () => notes.setMeta(v.id, {NoteField.pinned: v.pinned ? null : true}),
          ),
          PrismIconButton(
            icon: v.favorite ? PhosphorIcons.star(PhosphorIconsStyle.fill) : PhosphorIcons.star(),
            tooltip: v.favorite ? tr(context, 'Remove from favourites', 'Quitar de favoritos') : tr(context, 'Add to favourites', 'Añadir a favoritos'),
            color: v.favorite ? cs.primary : null,
            onPressed: () => notes.setMeta(v.id, {NoteField.favorite: v.favorite ? null : true}),
          ),
        ],
        // On phones the view, appearance and outline buttons live in the
        // ⋮ menu so the top of the note stays clear.
        if (!narrow) ...[
        PrismPopupMenu<String>(
          icon: switch (mode) {
            NoteViewMode.reading => PhosphorIcons.bookOpen(),
            NoteViewMode.split => PhosphorIcons.columns(),
            NoteViewMode.wide => PhosphorIcons.arrowsOutLineHorizontal(),
            NoteViewMode.compact => PhosphorIcons.rows(),
            _ => PhosphorIcons.eye(),
          },
          tooltip: tr(context, 'View', 'Vista'),
          onSelected: s.setMode,
          items: [
            PrismMenuItem(value: NoteViewMode.standard, label: tr(context, 'Standard', 'Estándar'), icon: PhosphorIcons.article()),
            PrismMenuItem(value: NoteViewMode.wide, label: tr(context, 'Wide', 'Ancha'), icon: PhosphorIcons.arrowsOutLineHorizontal()),
            PrismMenuItem(value: NoteViewMode.compact, label: tr(context, 'Compact', 'Compacta'), icon: PhosphorIcons.rows()),
            PrismMenuItem(value: NoteViewMode.focus, label: tr(context, 'Distraction-free', 'Sin distracciones'), icon: PhosphorIcons.target()),
            PrismMenuItem(value: NoteViewMode.fullscreen, label: tr(context, 'Full screen', 'Pantalla completa'), icon: PhosphorIcons.cornersOut()),
            PrismMenuItem(value: NoteViewMode.reading, label: tr(context, 'Reading (Ctrl+Shift+E)', 'Lectura (Ctrl+Mayús+E)'), icon: PhosphorIcons.bookOpen()),
            if (MediaQuery.sizeOf(context).width >= 900) PrismMenuItem(value: NoteViewMode.split, label: tr(context, 'Split: edit and read', 'Dividida: editar y leer'), icon: PhosphorIcons.columns()),
          ],
        ),
        PrismIconButton(icon: PhosphorIcons.paintBrush(), tooltip: tr(context, 'Page appearance', 'Aspecto de la página'), onPressed: () => editNoteAppearance(context, ref, v)),
        PrismIconButton(
          icon: PhosphorIcons.sidebarSimple(),
          tooltip: tr(context, 'Outline, links and history', 'Índice, enlaces e historial'),
          color: s._panel ? cs.primary : null,
          onPressed: s.togglePanel,
        ),
        ],
        PrismIconButton(icon: PhosphorIcons.dotsThreeVertical(), tooltip: tr(context, 'More', 'Más'), onPressed: () => noteActionsMenu(context, ref, v, editor: s)),
      ]),
    );
  }
}

/// Actions for a note (editor overflow menu and library long-press).
Future<void> noteActionsMenu(BuildContext context, WidgetRef ref, NoteView v, {NoteEditorPaneState? editor, ValueChanged<String>? onOpen, VoidCallback? onAppearance}) {
  final notes = ref.read(noteActionsProvider);
  final studio = ref.read(studioActionsProvider);
  if (v.inTrash) {
    return showHubActions(context, title: v.title.isEmpty ? tr(context, 'Untitled', 'Sin título') : v.title, actions: [
      HubAction(PhosphorIcons.arrowCounterClockwise(), tr(context, 'Restore', 'Restaurar'), () => notes.restore(v.id)),
      HubAction(PhosphorIcons.trash(), tr(context, 'Delete for good', 'Borrar definitivamente'), destructive: true, () async {
        final ok = await PrismDialog.confirm(
          context: context,
          title: tr(context, 'Delete for good?', '¿Borrar definitivamente?'),
          message: tr(context, 'The note and its versions are removed. This can\'t be undone.', 'Se eliminan la nota y sus versiones. No se puede deshacer.'),
          destructive: true,
          confirmLabel: tr(context, 'Delete', 'Borrar'),
          cancelLabel: tr(context, 'Cancel', 'Cancelar'),
        );
        if (ok) await notes.deleteForever(v.id);
      }),
    ]);
  }
  final phoneEditor = editor != null && MediaQuery.sizeOf(context).width < 600;
  return showHubActions(context, title: v.title.isEmpty ? tr(context, 'Untitled', 'Sin título') : v.title, actions: [
    if (phoneEditor) ...[
      HubAction(
        editor._reading ? PhosphorIcons.pencilSimple() : PhosphorIcons.bookOpen(),
        editor._reading ? tr(context, 'Back to editing', 'Volver a editar') : tr(context, 'Reading view', 'Vista de lectura'),
        () => editor.setMode(editor._reading ? NoteViewMode.standard : NoteViewMode.reading),
      ),
      HubAction(PhosphorIcons.target(), tr(context, 'Distraction-free', 'Sin distracciones'), () => editor.setMode(NoteViewMode.focus)),
      if (!editor._reading)
        HubAction(PhosphorIcons.userSwitch(), tr(context, 'Writing as…', 'Escribiendo como…'), () async {
          final id = await pickMember(context, ref, title: tr(context, 'Writing as', 'Escribiendo como'), allowNone: true, current: editor._writingAs);
          if (id == null) return;
          // ignore: invalid_use_of_protected_member
          editor.setState(() => editor._writingAs = id.isEmpty ? null : id);
        }),
      HubAction(PhosphorIcons.paintBrush(), tr(context, 'Page appearance', 'Aspecto de la página'), () => editNoteAppearance(context, ref, v)),
      HubAction(PhosphorIcons.sidebarSimple(), tr(context, 'Outline, links and history', 'Índice, enlaces e historial'), editor.togglePanel),
    ],
    if (editor == null && onOpen != null) HubAction(PhosphorIcons.arrowSquareOut(), tr(context, 'Open', 'Abrir'), () => onOpen(v.id)),
    if (editor == null && onOpen != null) HubAction(PhosphorIcons.pencilSimple(), tr(context, 'Edit', 'Editar'), () => onOpen(v.id)),
    HubAction(v.pinned ? PhosphorIcons.pushPinSlash() : PhosphorIcons.pushPin(), v.pinned ? tr(context, 'Unpin', 'Desfijar') : tr(context, 'Pin', 'Fijar'), () => notes.setMeta(v.id, {NoteField.pinned: v.pinned ? null : true})),
    HubAction(PhosphorIcons.star(), v.favorite ? tr(context, 'Remove from favourites', 'Quitar de favoritos') : tr(context, 'Add to favourites', 'Añadir a favoritos'), () => notes.setMeta(v.id, {NoteField.favorite: v.favorite ? null : true})),
    if (onAppearance != null) HubAction(PhosphorIcons.palette(), tr(context, 'Customize appearance', 'Personalizar apariencia'), onAppearance),
    HubAction(PhosphorIcons.bell(), v.reminder == null ? tr(context, 'Remind me…', 'Recordármelo…') : tr(context, 'Change reminder', 'Cambiar recordatorio'), () => editNoteReminderSheet(context, ref, v)),
    HubAction(PhosphorIcons.usersThree(), tr(context, 'Author, headmates & visibility', 'Autor, headmates y visibilidad'), () => editNoteAuthorsSheet(context, ref, v)),
    HubAction(PhosphorIcons.tag(), tr(context, 'Tags', 'Etiquetas'), () => editNoteTagsSheet(context, ref, v)),
    HubAction(PhosphorIcons.folderSimple(), tr(context, 'Move to notebook or folder', 'Mover a cuaderno o carpeta'), () => moveNoteToNotebook(context, ref, [v])),
    HubAction(PhosphorIcons.swap(), tr(context, 'Convert type', 'Convertir tipo'), () => changeNoteType(context, ref, v)),
    HubAction(PhosphorIcons.copy(), tr(context, 'Duplicate', 'Duplicar'), () async {
      final id = await studio.duplicate(v, notebook: v.notebook);
      if (id != null) onOpen?.call(id);
    }),
    if (editor != null) HubAction(PhosphorIcons.squaresFour(), tr(context, 'Insert a template', 'Insertar plantilla'), () => editor._insertTemplate(editor._target)),
    HubAction(PhosphorIcons.bookmarkSimple(), tr(context, 'Save as template', 'Guardar como plantilla'), () => saveNoteAsTemplate(context, ref, v)),
    HubAction(PhosphorIcons.export(), tr(context, 'Export…', 'Exportar…'), () => showExportMenu(context, ref, v)),
    HubAction(PhosphorIcons.chatCircle(), tr(context, 'Share internally (Chat)', 'Compartir internamente (Chat)'), () => shareNoteToChat(context, ref, v)),
    HubAction(PhosphorIcons.linkSimple(), tr(context, 'Copy note link', 'Copiar enlace de la nota'), () async {
      await Clipboard.setData(ClipboardData(text: '[[${v.title}]]'));
      if (context.mounted) PrismToast.success(context, message: tr(context, 'Copied. Paste it in another note to link them.', 'Copiado. Pégalo en otra nota para enlazarlas.'));
    }),
    HubAction(PhosphorIcons.archive(), v.archived ? tr(context, 'Unarchive', 'Desarchivar') : tr(context, 'Archive', 'Archivar'), () => notes.setMeta(v.id, {NoteField.archived: v.archived ? null : true})),
    HubAction(PhosphorIcons.trash(), tr(context, 'Move to Recently Deleted', 'Mover a Eliminadas'), destructive: true, () async {
      await notes.trash(v.id);
      if (context.mounted) {
        PrismToast.show(context, message: tr(context, 'Moved to Recently Deleted', 'Movida a Eliminadas'));
        editor?.widget.onClose?.call();
      }
    }),
  ]);
}

// ─────────────────────────────── Status ───────────────────────────────

class _StatusText extends StatelessWidget {
  const _StatusText({required this.state, required this.savedAt});
  final SaveState state;
  final DateTime? savedAt;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final (icon, text, color) = switch (state) {
      SaveState.saved => (PhosphorIcons.checkCircle(), savedAt == null ? tr(context, 'Saved', 'Guardado') : tr(context, 'Saved · ${DateFormat.jm(context.dateLocale).format(savedAt!)}', 'Guardado · ${DateFormat.jm(context.dateLocale).format(savedAt!)}'), cs.onSurfaceVariant),
      SaveState.pending => (PhosphorIcons.circleDashed(), tr(context, 'Unsaved changes', 'Cambios sin guardar'), cs.onSurfaceVariant),
      SaveState.saving => (PhosphorIcons.cloudArrowUp(), tr(context, 'Saving…', 'Guardando…'), cs.onSurfaceVariant),
      SaveState.failed => (PhosphorIcons.warningCircle(), tr(context, 'Not saved', 'Sin guardar'), cs.error),
      SaveState.conflict => (PhosphorIcons.gitFork(), tr(context, 'Edited elsewhere', 'Editada en otro lugar'), cs.error),
      SaveState.deleted => (PhosphorIcons.warning(), tr(context, 'Deleted elsewhere', 'Eliminada en otro lugar'), cs.error),
    };
    return Semantics(
      liveRegion: true,
      label: text,
      child: ExcludeSemantics(
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color))),
        ]),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.icon, required this.text, this.actions = const []});
  final IconData icon;
  final String text;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
      decoration: BoxDecoration(color: cs.surfaceContainerHigh, border: Border(bottom: BorderSide(color: cs.outlineVariant))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 18, color: cs.onSurfaceVariant),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: Theme.of(context).textTheme.bodyMedium)),
        ]),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: actions),
      ]),
    );
  }
}

class _ConflictBar extends StatelessWidget {
  const _ConflictBar({required this.onResolve});
  final Future<void> Function(String) onResolve;

  @override
  Widget build(BuildContext context) => _Banner(
    icon: PhosphorIcons.gitFork(),
    text: tr(
      context,
      'This note changed somewhere else while you were writing. Nothing has been overwritten. Choose what to keep:',
      'Esta nota cambió en otro lugar mientras escribías. No se ha sobrescrito nada. Elige qué conservar:',
    ),
    actions: [
      PrismButton(label: tr(context, 'Keep mine', 'Conservar la mía'), density: PrismControlDensity.compact, tone: PrismButtonTone.filled, onPressed: () => onResolve('mine')),
      PrismButton(label: tr(context, 'Use the other version', 'Usar la otra versión'), density: PrismControlDensity.compact, onPressed: () => onResolve('theirs')),
      PrismButton(label: tr(context, 'Keep both', 'Conservar ambas'), density: PrismControlDensity.compact, onPressed: () => onResolve('both')),
    ],
  );
}

class _DraftBar extends StatelessWidget {
  const _DraftBar({required this.state});
  final NoteEditorPaneState state;

  @override
  Widget build(BuildContext context) {
    final d = state._draft!;
    return _Banner(
      icon: PhosphorIcons.clockCounterClockwise(),
      text: tr(context, 'Unsaved text from ${relTime(context, d.at)} was found on this device.', 'Se encontró texto sin guardar de ${relTime(context, d.at)} en este dispositivo.'),
      actions: [
        PrismButton(label: tr(context, 'Restore it', 'Recuperarlo'), density: PrismControlDensity.compact, tone: PrismButtonTone.filled, onPressed: state._restoreDraft),
        PrismButton(label: tr(context, 'Discard', 'Descartar'), density: PrismControlDensity.compact, onPressed: () => unawaited(state._discardDraft())),
      ],
    );
  }
}
