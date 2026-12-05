part of 'notes_workspace.dart';

/// Opens the reader page for a note.
Future<void> openNotePage(BuildContext context, String noteId) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => NotePage(noteId: noteId)));

/// Opens the editor for [v]; the old text is kept as a version on save.
Future<void> editNote(BuildContext context, WidgetRef ref, NoteView v) async {
  final before = v.note;
  await PrismSheet.showFullScreen(
    context: context,
    builder: (ctx, scroll) => NoteSheet(
      note: before,
      scrollController: scroll,
      onSaved: (n) async {
        final a = ref.read(noteActionsProvider);
        await a.snapshot(before);
        final tags = inlineTags(n.body);
        final add = [for (final t in tags) if (!v.tags.contains(t)) t];
        if (add.isNotEmpty) await a.setMeta(n.id, {NoteField.tags: [...v.tags, ...add]});
        if (ctx.mounted) Navigator.of(ctx).pop();
      },
    ),
  );
}

Future<void> editNoteTags(BuildContext context, WidgetRef ref, NoteView v) async {
  final tags = [...v.tags];
  final input = TextEditingController();
  final known = {for (final x in ref.read(noteViewsProvider)) ...x.tags}.toList()..sort();
  final saved = await PrismSheet.show<bool>(
    context: context,
    title: tr(context, 'Tags', 'Etiquetas'),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        void add() {
          final t = input.text.trim().replaceAll('#', '').replaceAll(' ', '-').toLowerCase();
          if (t.isNotEmpty && !tags.contains(t)) set(() => tags.add(t));
          input.clear();
        }

        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            PrismTextField(controller: input, hintText: tr(ctx, 'Add a tag', 'Añadir etiqueta'), onSubmitted: (_) => add(), autofocus: true),
            const SizedBox(height: 10),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final t in {...tags, ...known})
                PrismChip(label: '#$t', selected: tags.contains(t), onTap: () => set(() => tags.contains(t) ? tags.remove(t) : tags.add(t))),
            ]),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: PrismButton(label: tr(ctx, 'Save', 'Guardar'), tone: PrismButtonTone.filled, onPressed: () {
                add();
                Navigator.of(ctx).pop(true);
              }),
            ),
          ]),
        );
      },
    ),
  );
  input.dispose();
  if (saved == true) await ref.read(noteActionsProvider).setMeta(v.id, {NoteField.tags: tags.isEmpty ? null : tags});
}

Future<void> editNoteReminder(BuildContext context, WidgetRef ref, NoteView v) async {
  final a = ref.read(noteActionsProvider);
  if (v.reminder != null) {
    final remove = await PrismDialog.confirm(
      context: context,
      title: tr(context, 'Reminder', 'Recordatorio'),
      message: DateFormat.yMMMd(context.dateLocale).add_jm().format(v.reminder!),
      confirmLabel: tr(context, 'Remove', 'Quitar'),
      cancelLabel: tr(context, 'Change', 'Cambiar'),
    );
    if (remove) {
      await a.setMeta(v.id, {NoteField.reminder: null, NoteField.reminderDone: null});
      return;
    }
  }
  if (!context.mounted) return;
  final start = v.reminder ?? DateTime.now().add(const Duration(hours: 1));
  final day = await showPrismDatePicker(
    context: context,
    initialDate: start,
    firstDate: DateTime.now().subtract(const Duration(days: 1)),
    lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
  );
  if (day == null || !context.mounted) return;
  final time = await showPrismTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(start));
  if (time == null) return;
  final at = DateTime(day.year, day.month, day.day, time.hour, time.minute);
  await a.setMeta(v.id, {NoteField.reminder: at.toIso8601String(), NoteField.reminderDone: null});
}

Future<void> editNoteAppearance(BuildContext context, WidgetRef ref, NoteView v) async {
  var cover = v.cover;
  var icon = v.icon;
  var color = v.color;
  var paper = v.paper;
  final saved = await PrismSheet.show<bool>(
    context: context,
    title: tr(context, 'Appearance', 'Apariencia'),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (cover != null)
            ClipRRect(borderRadius: BorderRadius.circular(16), child: SizedBox(height: 120, child: PrismMediaView(id: cover!))),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            PrismButton(
              label: cover == null ? tr(ctx, 'Add cover', 'Añadir portada') : tr(ctx, 'New cover', 'Nueva portada'),
              icon: PhosphorIcons.image(),
              density: PrismControlDensity.compact,
              onPressed: () async {
                final id = await PrismMedia.pickImage(ref, spec: PrismCropSpec.banner);
                if (id != null) set(() => cover = id);
              },
            ),
            if (cover != null) ...[
              PrismButton(
                label: tr(ctx, 'Crop again', 'Recortar'),
                icon: PhosphorIcons.crop(),
                density: PrismControlDensity.compact,
                onPressed: () async {
                  final id = await PrismMedia.recropImage(ref, cover!, spec: PrismCropSpec.banner);
                  if (id != null) set(() => cover = id);
                },
              ),
              PrismButton(label: tr(ctx, 'Remove', 'Quitar'), density: PrismControlDensity.compact, onPressed: () => set(() => cover = null)),
            ],
          ]),
          TrackerLabel(tr(ctx, 'Icon', 'Icono')),
          IconChoiceGrid(value: icon ?? '', onChanged: (x) => set(() => icon = x)),
          TrackerLabel(tr(ctx, 'Colour', 'Color')),
          ColorChoiceRow(value: color, onChanged: (x) => set(() => color = x)),
          TrackerLabel(tr(ctx, 'Paper', 'Papel')),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final (k, label) in [
              (NotePaper.plain, tr(ctx, 'Plain', 'Liso')),
              (NotePaper.lined, tr(ctx, 'Lined', 'Rayado')),
              (NotePaper.grid, tr(ctx, 'Grid', 'Cuadriculado')),
              (NotePaper.dots, tr(ctx, 'Dots', 'Puntos')),
            ])
              PrismChip(label: label, selected: paper == k, onTap: () => set(() => paper = k)),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            PrismButton(label: tr(ctx, 'Reset', 'Restablecer'), onPressed: () => set(() {
              cover = null;
              icon = null;
              color = null;
              paper = NotePaper.plain;
            })),
            const Spacer(),
            PrismButton(label: tr(ctx, 'Save', 'Guardar'), tone: PrismButtonTone.filled, onPressed: () => Navigator.of(ctx).pop(true)),
          ]),
        ]),
      ),
    ),
  );
  if (saved == true) {
    await ref.read(noteActionsProvider).setMeta(v.id, {
      NoteField.cover: cover,
      NoteField.icon: (icon ?? '').isEmpty ? null : icon,
      NoteField.color: color,
      NoteField.paper: paper == NotePaper.plain ? null : paper,
    });
  }
}

Future<void> editNoteAuthors(BuildContext context, WidgetRef ref, NoteView v) async {
  final members = ref.read(userVisibleMembersProvider).value ?? const <Member>[];
  final prefer = ref.read(memberNamePreferDisplayProvider);
  var main = v.note.memberId;
  final extra = {...v.authors}..remove(main);
  var shared = v.shared;
  var personal = v.personalFor;
  final saved = await PrismSheet.show<bool>(
    context: context,
    title: tr(context, 'Who wrote this', 'Quién la escribió'),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TrackerLabel(tr(ctx, 'Written by', 'Escrita por')),
          Wrap(spacing: 6, runSpacing: 6, children: [
            PrismChip(label: tr(ctx, 'Not set', 'Sin indicar'), selected: main == null, onTap: () => set(() => main = null)),
            for (final m in members)
              PrismChip(label: m.effectiveName(preferDisplayName: prefer), selected: main == m.id, onTap: () => set(() {
                main = m.id;
                extra.remove(m.id);
              })),
          ]),
          TrackerLabel(tr(ctx, 'Also written by', 'También escrita por')),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final m in members)
              if (m.id != main)
                PrismChip(
                  label: m.effectiveName(preferDisplayName: prefer),
                  selected: extra.contains(m.id),
                  onTap: () => set(() => extra.contains(m.id) ? extra.remove(m.id) : extra.add(m.id)),
                ),
          ]),
          const SizedBox(height: 8),
          PrismSwitchRow(
            title: tr(ctx, 'Shared with the system', 'Compartida con el sistema'),
            subtitle: tr(ctx, 'Off keeps it as one member\'s personal note.', 'Apagado la deja como nota personal de un miembro.'),
            value: shared,
            onChanged: (x) => set(() {
              shared = x;
              if (x) personal = null;
            }),
          ),
          if (!shared) ...[
            TrackerLabel(tr(ctx, 'Personal note of', 'Nota personal de')),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final m in members)
                PrismChip(label: m.effectiveName(preferDisplayName: prefer), selected: personal == m.id, onTap: () => set(() => personal = m.id)),
            ]),
          ],
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: PrismButton(label: tr(ctx, 'Save', 'Guardar'), tone: PrismButtonTone.filled, onPressed: () => Navigator.of(ctx).pop(true)),
          ),
        ]),
      ),
    ),
  );
  if (saved != true) return;
  if (main != v.note.memberId) {
    await ref.read(noteNotifierProvider.notifier).updateNote(v.note.copyWith(memberId: main));
  }
  await ref.read(noteActionsProvider).setMeta(v.id, {
    NoteField.authors: extra.isEmpty ? null : extra.toList(),
    NoteField.shared: shared,
    NoteField.personalFor: shared ? null : (personal ?? main),
  });
}

Future<void> showNoteHistory(BuildContext context, WidgetRef ref, NoteView v) => PrismSheet.show<void>(
  context: context,
  title: tr(context, 'Version history', 'Historial de versiones'),
  builder: (ctx) => Consumer(builder: (ctx, ref, _) {
    final versions = ref.watch(noteVersionsProvider(v.id));
    final theme = Theme.of(ctx);
    if (versions.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Text(tr(ctx, 'No earlier versions yet. One is kept each time you edit.', 'Aún no hay versiones anteriores. Se guarda una cada vez que editas.')),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        for (final r in versions)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: HubInset(
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(DateFormat.yMMMd(ctx.dateLocale).add_jm().format(r.occurredAt ?? r.createdAt), style: theme.textTheme.titleSmall),
                    Text(notePreview(r.body ?? '', max: 120), maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
                  ]),
                ),
                HubPill(tr(ctx, 'Restore', 'Restaurar'), icon: PhosphorIcons.arrowCounterClockwise(), onTap: () async {
                  final ok = await PrismDialog.confirm(
                    context: ctx,
                    title: tr(ctx, 'Restore this version?', '¿Restaurar esta versión?'),
                    message: tr(ctx, 'The current text is kept as a version too.', 'El texto actual también se guarda como versión.'),
                    confirmLabel: tr(ctx, 'Restore', 'Restaurar'),
                    cancelLabel: tr(ctx, 'Cancel', 'Cancelar'),
                  );
                  if (!ok) return;
                  final current = ref.read(noteViewsProvider).where((x) => x.id == v.id).firstOrNull;
                  if (current == null) return;
                  await ref.read(noteActionsProvider).restoreVersion(current.note, r);
                  if (ctx.mounted) Navigator.of(ctx).pop();
                }),
              ]),
            ),
          ),
      ]),
    );
  }),
);

Future<void> exportNote(BuildContext context, WidgetRef ref, NoteView v, String format) async {
  final names = ref.read(memberNameMapProvider);
  final author = v.note.memberId == null ? null : names[v.note.memberId];
  final dir = await getTemporaryDirectory();
  final safe = (v.title.isEmpty ? 'note' : v.title).replaceAll(RegExp(r'[^\w\- ]'), '').trim();
  final base = p.join(dir.path, safe.isEmpty ? 'note' : safe);
  final File f;
  switch (format) {
    case 'md':
      f = File('$base.md');
      await f.writeAsString(noteToMarkdown(v, author: author));
    case 'txt':
      f = File('$base.txt');
      await f.writeAsString(noteToText(v));
    case 'json':
      f = File('$base.json');
      await f.writeAsString(const JsonEncoder.withIndent('  ').convert(noteToJson(v)));
    default:
      final doc = pw.Document();
      doc.addPage(pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (_) => [
          pw.Header(level: 0, text: v.title.isEmpty ? 'Note' : v.title),
          if (author != null) pw.Paragraph(text: author),
          for (final line in noteToText(v).split('\n').skip(2)) pw.Paragraph(text: line),
        ],
      ));
      f = File('$base.pdf');
      await f.writeAsBytes(await doc.save());
  }
  await SharePlus.instance.share(ShareParams(files: [XFile(f.path)]));
}

/// The reader for one note: cover, details, the rendered text with
/// tickable checklists, links and backlinks.
class NotePage extends ConsumerWidget {
  const NotePage({super.key, required this.noteId});
  final String noteId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final views = ref.watch(noteViewsProvider);
    final v = views.where((x) => x.id == noteId).firstOrNull;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    if (v == null) {
      return Scaffold(
        body: SafeArea(
          child: Column(children: [
            HubHeader(title: tr(context, 'Note', 'Nota'), onBack: () => Navigator.of(context).maybePop()),
            Padding(padding: const EdgeInsets.all(24), child: Text(tr(context, 'This note no longer exists.', 'Esta nota ya no existe.'))),
          ]),
        ),
      );
    }
    final names = ref.watch(memberNameMapProvider);
    final folders = ref.watch(noteFoldersProvider);
    final books = ref.watch(noteNotebooksProvider);
    final backlinks = backlinksTo(views, v);
    final links = [for (final l in v.links) (l, resolveLink(views, l))];
    final items = checklistItems(v.note.body);
    final color = v.color == null ? null : Color(v.color!);
    final wide = MediaQuery.sizeOf(context).width >= 1000;

    final details = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      HubCard(
        title: tr(context, 'Details', 'Detalles'),
        icon: PhosphorIcons.info(),
        child: Wrap(spacing: 6, runSpacing: 6, children: [
          for (final a in v.authors) if (names[a] != null) HubPill(names[a]!, icon: PhosphorIcons.pencilSimple()),
          HubPill(v.shared ? tr(context, 'Shared', 'Compartida') : tr(context, 'Personal', 'Personal'),
              icon: v.shared ? PhosphorIcons.usersThree() : PhosphorIcons.lock()),
          if (v.folder != null) HubPill(folderPath(folders, v.folder).join(' › '), icon: PhosphorIcons.folder()),
          if (v.notebook != null)
            HubPill(books.where((b) => b.id == v.notebook).firstOrNull?.name ?? '', icon: PhosphorIcons.notebook()),
          for (final t in v.tags) HubPill('#$t'),
          if (v.reminder != null)
            HubPill(DateFormat.MMMd(context.dateLocale).add_jm().format(v.reminder!), icon: PhosphorIcons.bell(), onTap: () => editNoteReminder(context, ref, v)),
          HubPill(tr(context, 'Edited ${relTime(context, v.updated)}', 'Editada ${relTime(context, v.updated)}'), icon: PhosphorIcons.clock()),
        ]),
      ),
      if (links.isNotEmpty) ...[
        const SizedBox(height: 12),
        HubCard(
          title: tr(context, 'Links', 'Enlaces'),
          icon: PhosphorIcons.linkSimple(),
          child: Wrap(spacing: 6, runSpacing: 6, children: [
            for (final (title, target) in links)
              HubPill(title, icon: target == null ? PhosphorIcons.plus() : PhosphorIcons.notepad(), onTap: () async {
                if (target != null) {
                  await openNotePage(context, target.id);
                } else {
                  await ref.read(noteActionsProvider).createNote(title: title, body: '', memberId: ref.read(primaryFronterIdProvider));
                }
              }),
          ]),
        ),
      ],
      const SizedBox(height: 12),
      HubCard(
        title: tr(context, 'Backlinks', 'Referencias'),
        icon: PhosphorIcons.arrowBendUpLeft(),
        child: backlinks.isEmpty
            ? Text(tr(context, 'No other note links here yet. Write [[${v.title}]] in a note to link it.', 'Ninguna nota enlaza aquí. Escribe [[${v.title}]] en una nota para enlazarla.'),
                style: theme.textTheme.bodySmall)
            : Wrap(spacing: 6, runSpacing: 6, children: [
                for (final b in backlinks) HubPill(b.title, icon: PhosphorIcons.notepad(), onTap: () => openNotePage(context, b.id)),
              ]),
      ),
    ]);

    final reader = Container(
      decoration: BoxDecoration(
        color: color?.withValues(alpha: 0.10) ?? cs.surfaceContainer.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(24),
      ),
      clipBehavior: Clip.antiAlias,
      child: CustomPaint(
        painter: _PaperPainter(v.paper, cs.outlineVariant.withValues(alpha: 0.35)),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              if (v.icon != null) ...[Icon(iconFor(v.icon), color: color ?? cs.primary, size: 28), const SizedBox(width: 10)],
              Expanded(
                child: Text(v.title.isEmpty ? tr(context, 'Untitled', 'Sin título') : v.title,
                    style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
              ),
            ]),
            if (items.isNotEmpty) ...[
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(value: v.checklist.total == 0 ? 0 : v.checklist.done / v.checklist.total, minHeight: 6),
              ),
              const SizedBox(height: 6),
              for (final (i, (text, done)) in items.indexed)
                CheckboxListTileLite(value: done, label: text, onChanged: () => ref.read(noteActionsProvider).toggleChecklist(v.note, i)),
            ],
            const SizedBox(height: 12),
            PrismMarkdownText(
              data: items.isEmpty ? v.note.body : v.note.body.split('\n').where((l) => !RegExp(r'^\s*[-*] \[( |x|X)\] ').hasMatch(l)).join('\n'),
              selectable: true,
              memberId: v.note.memberId,
            ),
          ]),
        ),
      ),
    );

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(slivers: [
          SliverToBoxAdapter(
            child: HubHeader(
              title: notePlaceLabel(context, v.inTrash ? NotePlace.trash : (v.archived ? NotePlace.archive : NotePlace.all)),
              onBack: () => Navigator.of(context).maybePop(),
              actions: [
                if (!v.inTrash) ...[
                  HubRoundButton(
                    icon: v.pinned ? PhosphorIcons.pushPin(PhosphorIconsStyle.fill) : PhosphorIcons.pushPin(),
                    tooltip: v.pinned ? tr(context, 'Unpin', 'Desfijar') : tr(context, 'Pin', 'Fijar'),
                    onTap: () => ref.read(noteActionsProvider).setMeta(v.id, {NoteField.pinned: !v.pinned}),
                  ),
                  HubRoundButton(icon: AppIcons.edit, tooltip: tr(context, 'Edit', 'Editar'), filled: true, onTap: () => editNote(context, ref, v)),
                ],
                HubRoundButton(icon: PhosphorIcons.dotsThreeVertical(), tooltip: tr(context, 'More', 'Más'), onTap: () => _noteOverflow(context, ref, v)),
              ],
            ),
          ),
          if (v.inTrash)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              sliver: SliverToBoxAdapter(
                child: HubCard(
                  child: Row(children: [
                    Expanded(child: Text(tr(context, 'This note is in the trash.', 'Esta nota está en la papelera.'))),
                    PrismButton(
                      label: tr(context, 'Restore', 'Restaurar'),
                      density: PrismControlDensity.compact,
                      onPressed: () => ref.read(noteActionsProvider).restore(v.id),
                    ),
                  ]),
                ),
              ),
            ),
          if (v.cover != null)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              sliver: SliverToBoxAdapter(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: AspectRatio(aspectRatio: wide ? 4 : 2.4, child: PrismMediaView(id: v.cover!)),
                ),
              ),
            ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            sliver: SliverToBoxAdapter(
              child: wide
                  ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(flex: 3, child: reader),
                      const SizedBox(width: 16),
                      SizedBox(width: 320, child: details),
                    ])
                  : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [reader, const SizedBox(height: 12), details]),
            ),
          ),
        ]),
      ),
    );
  }
}

Future<void> _noteOverflow(BuildContext context, WidgetRef ref, NoteView v) {
  final a = ref.read(noteActionsProvider);
  Future<void> export() => showHubActions(context, title: tr(context, 'Export', 'Exportar'), actions: [
    HubAction(PhosphorIcons.fileText(), 'Markdown (.md)', () => exportNote(context, ref, v, 'md')),
    HubAction(PhosphorIcons.textT(), tr(context, 'Plain text (.txt)', 'Texto (.txt)'), () => exportNote(context, ref, v, 'txt')),
    HubAction(PhosphorIcons.filePdf(), 'PDF', () => exportNote(context, ref, v, 'pdf')),
    HubAction(PhosphorIcons.bracketsCurly(), 'JSON', () => exportNote(context, ref, v, 'json')),
  ]);
  if (v.inTrash) {
    return showHubActions(context, title: v.title, actions: [
      HubAction(PhosphorIcons.arrowCounterClockwise(), tr(context, 'Restore', 'Restaurar'), () => a.restore(v.id)),
      HubAction(AppIcons.delete, tr(context, 'Delete for good', 'Borrar definitivamente'), destructive: true, () async {
        final ok = await PrismDialog.confirm(
          context: context,
          title: tr(context, 'Delete for good?', '¿Borrar definitivamente?'),
          message: tr(context, 'This can\'t be undone.', 'No se puede deshacer.'),
          destructive: true,
          confirmLabel: tr(context, 'Delete', 'Borrar'),
          cancelLabel: tr(context, 'Cancel', 'Cancelar'),
        );
        if (!ok) return;
        await a.deleteForever(v.id);
        if (context.mounted) unawaited(Navigator.of(context).maybePop());
      }),
    ]);
  }
  return showHubActions(context, title: v.title, actions: [
    HubAction(PhosphorIcons.star(), v.favorite ? tr(context, 'Remove favorite', 'Quitar favorita') : tr(context, 'Favorite', 'Favorita'),
        () => a.setMeta(v.id, {NoteField.favorite: !v.favorite})),
    HubAction(PhosphorIcons.folder(), tr(context, 'Move to folder', 'Mover a carpeta'), () async {
      final folders = [for (final f in ref.read(noteFoldersProvider)) if (!f.isSmart) f];
      await showHubActions(context, title: tr(context, 'Move to folder', 'Mover a carpeta'), actions: [
        HubAction(PhosphorIcons.notepad(), tr(context, 'No folder', 'Sin carpeta'), () => a.setMeta(v.id, {NoteField.folder: null})),
        for (final f in folders)
          HubAction(iconFor(f.icon, fallback: PhosphorIcons.folder()), folderPath(folders, f.id).join(' › '), () => a.setMeta(v.id, {NoteField.folder: f.id})),
      ]);
    }),
    HubAction(PhosphorIcons.notebook(), tr(context, 'Notebook', 'Cuaderno'), () async {
      final books = ref.read(noteNotebooksProvider);
      await showHubActions(context, title: tr(context, 'Notebook', 'Cuaderno'), actions: [
        HubAction(PhosphorIcons.x(), tr(context, 'No notebook', 'Sin cuaderno'), () => a.setMeta(v.id, {NoteField.notebook: null})),
        for (final b in books) HubAction(iconFor(b.icon, fallback: PhosphorIcons.notebook()), b.name, () => a.setMeta(v.id, {NoteField.notebook: b.id})),
      ]);
    }),
    HubAction(PhosphorIcons.tag(), tr(context, 'Tags', 'Etiquetas'), () => editNoteTags(context, ref, v)),
    HubAction(PhosphorIcons.bell(), tr(context, 'Reminder', 'Recordatorio'), () => editNoteReminder(context, ref, v)),
    HubAction(PhosphorIcons.palette(), tr(context, 'Appearance', 'Apariencia'), () => editNoteAppearance(context, ref, v)),
    HubAction(PhosphorIcons.users(), tr(context, 'Authors & sharing', 'Autoría y privacidad'), () => editNoteAuthors(context, ref, v)),
    HubAction(PhosphorIcons.clockCounterClockwise(), tr(context, 'Version history', 'Historial'), () => showNoteHistory(context, ref, v)),
    HubAction(PhosphorIcons.copy(), tr(context, 'Save as template', 'Guardar como plantilla'), () async {
      await a.saveTemplate(title: v.title, body: v.note.body);
      if (context.mounted) PrismToast.success(context, message: tr(context, 'Template saved', 'Plantilla guardada'));
    }),
    HubAction(PhosphorIcons.export(), tr(context, 'Export', 'Exportar'), export),
    HubAction(PhosphorIcons.archive(), v.archived ? tr(context, 'Unarchive', 'Desarchivar') : tr(context, 'Archive', 'Archivar'),
        () => a.setMeta(v.id, {NoteField.archived: !v.archived})),
    HubAction(AppIcons.delete, tr(context, 'Move to trash', 'Mover a la papelera'), destructive: true, () async {
      await a.trash(v.id);
      if (context.mounted) unawaited(Navigator.of(context).maybePop());
    }),
  ]);
}

class _PaperPainter extends CustomPainter {
  _PaperPainter(this.paper, this.color);
  final String paper;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (paper == NotePaper.plain) return;
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    const step = 26.0;
    switch (paper) {
      case NotePaper.lined:
        for (var y = step * 2; y < size.height; y += step) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
        }
      case NotePaper.grid:
        for (var y = step; y < size.height; y += step) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
        }
        for (var x = step; x < size.width; x += step) {
          canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
        }
      case NotePaper.dots:
        for (var y = step; y < size.height; y += step) {
          for (var x = step; x < size.width; x += step) {
            canvas.drawCircle(Offset(x, y), 1.3, paint);
          }
        }
    }
  }

  @override
  bool shouldRepaint(_PaperPainter old) => old.paper != paper || old.color != color;
}
