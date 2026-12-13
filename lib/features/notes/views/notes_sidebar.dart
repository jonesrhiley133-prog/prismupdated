part of 'notes_workspace.dart';

class NotesSidebar extends ConsumerWidget {
  const NotesSidebar({super.key, required this.state, required this.place});
  final NotesWorkspaceState state;
  final String place;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final es = isEs(context);
    final settings = ref.watch(studioSettingsProvider);
    final prefs = settings.collections;
    final all = ref.watch(noteViewsProvider);
    final now = DateTime.now();
    final me = ref.watch(primaryFronterIdProvider);
    final folders = ref.watch(noteFoldersProvider);
    final smart = ref.watch(smartCollectionsProvider);
    final books = ref.watch(orderedNotebooksProvider);
    final members = ref.watch(userVisibleMemberListProvider).value ?? const <Member>[];
    final tags = ref.watch(noteTagsProvider).where((t) => t.count > 0 || t.record != null).toList()..sort((a, b) => b.count.compareTo(a.count));
    final studio = ref.read(studioActionsProvider);
    int count(String p) => p == NoteCollection.templates ? noteTemplates.length + ref.watch(customNoteTemplatesProvider).length : notesForPlace(p, all, now: now, me: me, folders: folders, smart: smart).length;
    bool collapsed(String k) => prefs.collapsed.contains(k);
    void toggle(String k) => studio.saveCollections(prefs.copyWith(collapsed: collapsed(k) ? ({...prefs.collapsed}..remove(k)) : {...prefs.collapsed, k}));

    Widget section(String key, String label, {List<Widget> actions = const [], required List<Widget> children}) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(6, 14, 4, 2),
        child: Row(children: [
          Expanded(
            child: Semantics(
              button: true,
              expanded: !collapsed(key),
              child: InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: () => toggle(key),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  child: Row(children: [
                    Icon(collapsed(key) ? PhosphorIcons.caretRight() : PhosphorIcons.caretDown(), size: 12, color: cs.onSurfaceVariant),
                    const SizedBox(width: 6),
                    Text(label.toUpperCase(), style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant, letterSpacing: 0.8, fontWeight: FontWeight.w600)),
                  ]),
                ),
              ),
            ),
          ),
          ...actions,
        ]),
      ),
      if (!collapsed(key)) ...children,
    ]);

    final visible = prefs.order.where((c) => !prefs.hidden.contains(c)).toList();
    final topBooks = books.where((b) => !b.archived).toList();
    final archivedBooks = books.where((b) => b.archived).toList();
    final plainFolders = folders.where((f) => !f.isSmart).toList();

    return ColoredBox(
      color: Color.alphaBlend(cs.surfaceContainerLow.withValues(alpha: 0.6), cs.surface),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 4, 4),
          child: Row(children: [
            if (!state.wide && state.widget.showBackButton) PrismIconButton(icon: PhosphorIcons.arrowLeft(), tooltip: tr(context, 'Back', 'Volver'), onPressed: () => Navigator.of(context).maybePop()),
            Expanded(child: Text(tr(context, 'Notes', 'Notas'), style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700))),
            PrismIconButton(icon: PhosphorIcons.lightning(), tooltip: tr(context, 'Quick capture (Ctrl+Shift+N)', 'Captura rápida (Ctrl+Mayús+N)'), onPressed: () => showQuickCapture(context, ref, onOpen: state.openNote)),
            PrismPopupMenu<String>(
              icon: PhosphorIcons.gearSix(),
              tooltip: tr(context, 'Notes settings and tools', 'Ajustes y herramientas'),
              items: [
                PrismMenuItem(value: 'customize', label: tr(context, 'Customize sidebar', 'Personalizar barra lateral'), icon: PhosphorIcons.slidersHorizontal()),
                PrismMenuItem(value: 'tags', label: tr(context, 'Manage tags', 'Gestionar etiquetas'), icon: PhosphorIcons.tag()),
                PrismMenuItem(value: 'import', label: tr(context, 'Import notes', 'Importar notas'), icon: PhosphorIcons.downloadSimple()),
                PrismMenuItem(value: 'export', label: tr(context, 'Export all notes', 'Exportar todas las notas'), icon: PhosphorIcons.export()),
                PrismMenuItem(value: 'storage', label: tr(context, 'Storage and clean-up', 'Almacenamiento y limpieza'), icon: PhosphorIcons.hardDrives()),
                PrismMenuItem(value: 'settings', label: tr(context, 'Notes settings', 'Ajustes de notas'), icon: PhosphorIcons.gear()),
              ],
              onSelected: (a) => switch (a) {
                'customize' => showCollectionsEditor(context, ref),
                'tags' => showTagManager(context, ref),
                'import' => importNotesFlow(context, ref, notebook: place.startsWith('notebook:') ? place.substring(9) : null),
                'export' => exportNotesBackup(context, ref, all.where((v) => !v.inTrash).toList()),
                'storage' => showStorageSheet(context, ref),
                _ => showNotesSettings(context, ref),
              },
            ),
          ]),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(12, 4, 12, 6), child: _NewNoteButton(state: state)),
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(6, 0, 6, 32), children: [
            for (final c in visible)
              _NavRow(
                icon: prefs.icons[c] != null ? iconFor(prefs.icons[c]) : collectionIcon(c),
                label: prefs.nameOf(c, es: es),
                count: count(c),
                selected: place == c,
                onTap: () => state.goPlace(c),
              ),
            section(
              'notebooks',
              tr(context, 'Notebooks', 'Cuadernos'),
              actions: [PrismIconButton(icon: PhosphorIcons.plus(), size: 30, iconSize: 15, tooltip: tr(context, 'New notebook', 'Cuaderno nuevo'), onPressed: () => editNotebookSheet(context, ref))],
              children: [
                if (topBooks.isEmpty)
                  Padding(padding: const EdgeInsets.fromLTRB(14, 2, 8, 6), child: Text(tr(context, 'Group notes into notebooks with folders inside.', 'Agrupa notas en cuadernos con carpetas.'), style: theme.textTheme.bodySmall)),
                ReorderableListView(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  buildDefaultDragHandles: false,
                  onReorderItem: (o, n) {
                    final list = [...topBooks];
                    final b = list.removeAt(o);
                    list.insert(n, b);
                    unawaited(studio.reorderNotebooks([...list, ...archivedBooks]));
                  },
                  children: [
                    for (final (i, b) in topBooks.indexed)
                      _NotebookTree(
                        key: ValueKey(b.id),
                        index: i,
                        book: b,
                        folders: plainFolders,
                        state: state,
                        place: place,
                        expanded: !collapsed('nb:${b.id}'),
                        onToggle: () => toggle('nb:${b.id}'),
                        count: count,
                      ),
                  ],
                ),
                if (archivedBooks.isNotEmpty)
                  _NavRow(
                    icon: PhosphorIcons.archive(),
                    label: tr(context, 'Archived notebooks (${archivedBooks.length})', 'Cuadernos archivados (${archivedBooks.length})'),
                    dense: true,
                    onTap: () => showArchivedNotebooks(context, ref, archivedBooks),
                  ),
              ],
            ),
            section('members', tr(context, 'Headmates', 'Headmates'), children: [
              for (final m in members)
                if (count(NoteCollection.member(m.id)) > 0 || m.id == me)
                  _NavRow(
                    leading: MemberDot(m, size: 20),
                    label: m.name,
                    count: count(NoteCollection.member(m.id)),
                    selected: place == NoteCollection.member(m.id),
                    onTap: () => state.goPlace(NoteCollection.member(m.id)),
                  ),
              _NavRow(
                icon: PhosphorIcons.userCircleDashed(),
                label: tr(context, 'Unassigned', 'Sin asignar'),
                count: count(NoteCollection.unassigned),
                selected: place == NoteCollection.unassigned,
                onTap: () => state.goPlace(NoteCollection.unassigned),
              ),
              _NavRow(
                icon: PhosphorIcons.usersThree(),
                label: tr(context, 'All headmates…', 'Todos los headmates…'),
                dense: true,
                onTap: () async {
                  final id = await pickMember(context, ref, title: tr(context, 'Notes by…', 'Notas de…'));
                  if (id != null && id.isNotEmpty) state.goPlace(NoteCollection.member(id));
                },
              ),
            ]),
            section(
              'smart',
              tr(context, 'Smart collections', 'Colecciones inteligentes'),
              actions: [PrismIconButton(icon: PhosphorIcons.plus(), size: 30, iconSize: 15, tooltip: tr(context, 'New smart collection', 'Nueva colección inteligente'), onPressed: () => editSmartSheet(context, ref, onSaved: (id) => state.goPlace(NoteCollection.smart(id))))],
              children: [
                if (smart.isEmpty)
                  Padding(padding: const EdgeInsets.fromLTRB(14, 2, 8, 6), child: Text(tr(context, 'Saved searches that fill themselves, e.g. "Checklists by Sam this week".', 'Búsquedas guardadas que se llenan solas.'), style: theme.textTheme.bodySmall)),
                for (final s in smart)
                  _NavRow(
                    icon: s.icon != null ? iconFor(s.icon) : PhosphorIcons.funnel(),
                    label: s.name,
                    count: count(NoteCollection.smart(s.id)),
                    selected: place == NoteCollection.smart(s.id),
                    onTap: () => state.goPlace(NoteCollection.smart(s.id)),
                    onMenu: () => showHubActions(context, title: s.name, actions: [
                      if (!s.legacy) HubAction(PhosphorIcons.pencilSimple(), tr(context, 'Edit', 'Editar'), () => editSmartSheet(context, ref, editing: s)),
                      HubAction(PhosphorIcons.trash(), tr(context, 'Delete collection', 'Eliminar colección'), destructive: true, () async {
                        final ok = await PrismDialog.confirm(context: context, title: tr(context, 'Delete "${s.name}"?', '¿Eliminar "${s.name}"?'), message: tr(context, 'Only the saved search is removed. Notes stay where they are.', 'Solo se elimina la búsqueda guardada. Las notas no cambian.'), destructive: true, confirmLabel: tr(context, 'Delete', 'Eliminar'), cancelLabel: tr(context, 'Cancel', 'Cancelar'));
                        if (ok) {
                          await studio.deleteSmart(s);
                          if (place == NoteCollection.smart(s.id)) state.goPlace(NoteCollection.all);
                        }
                      }),
                    ]),
                  ),
              ],
            ),
            section(
              'tags',
              tr(context, 'Tags', 'Etiquetas'),
              actions: [PrismIconButton(icon: PhosphorIcons.slidersHorizontal(), size: 30, iconSize: 15, tooltip: tr(context, 'Manage tags', 'Gestionar etiquetas'), onPressed: () => showTagManager(context, ref))],
              children: [
                if (tags.isEmpty) Padding(padding: const EdgeInsets.fromLTRB(14, 2, 8, 6), child: Text(tr(context, 'Type #tag in a note, or add tags from its header.', 'Escribe #etiqueta en una nota o añádelas desde su cabecera.'), style: theme.textTheme.bodySmall)),
                for (final t in tags.take(30))
                  _NavRow(
                    leading: Icon(PhosphorIcons.hash(), size: 18, color: t.color == null ? cs.onSurfaceVariant : Color(t.color!)),
                    label: t.name,
                    count: t.count,
                    dense: true,
                    selected: place == NoteCollection.tag(t.name),
                    onTap: () => state.goPlace(NoteCollection.tag(t.name)),
                  ),
              ],
            ),
          ]),
        ),
      ]),
    );
  }
}

class _NewNoteButton extends ConsumerWidget {
  const _NewNoteButton({required this.state});
  final NotesWorkspaceState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    return Row(children: [
      Expanded(child: PrismButton(label: tr(context, 'New note', 'Nota nueva'), icon: PhosphorIcons.plus(), tone: PrismButtonTone.filled, onPressed: state.newNote)),
      const SizedBox(width: 6),
      Container(
        decoration: BoxDecoration(color: cs.primary.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
        child: PrismPopupMenu<String>(
          icon: PhosphorIcons.caretDown(),
          tooltip: tr(context, 'Choose a note type', 'Elegir tipo de nota'),
          maxHeight: 460,
          items: [
            PrismMenuItem(value: '#template', label: tr(context, 'From a template…', 'Desde una plantilla…'), icon: PhosphorIcons.squaresFour()),
            for (final t in noteTypes) PrismMenuItem(value: t.id, label: isEs(context) ? t.es : t.en, icon: noteTypeIcon(t.id)),
          ],
          onSelected: (id) => id == '#template' ? state.newFromTemplate() : state.newNote(type: id),
        ),
      ),
    ]);
  }
}

class _NavRow extends StatelessWidget {
  const _NavRow({this.icon, this.leading, required this.label, this.count, this.selected = false, required this.onTap, this.onMenu, this.dense = false, this.indent = 0, this.trailing});
  final IconData? icon;
  final Widget? leading;
  final String label;
  final int? count;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onMenu;
  final bool dense;
  final double indent;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Padding(
      padding: EdgeInsets.only(left: indent),
      child: Semantics(
        button: true,
        selected: selected,
        label: count == null ? label : '$label, $count',
        child: Material(
          color: selected ? cs.primary.withValues(alpha: 0.12) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onTap,
            onLongPress: onMenu,
            onSecondaryTap: onMenu,
            child: ExcludeSemantics(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: dense ? 5 : 7),
                child: Row(children: [
                  ?trailing,
                  SizedBox(width: 22, child: leading ?? Icon(icon, size: 18, color: selected ? cs.primary : cs.onSurfaceVariant)),
                  const SizedBox(width: 10),
                  Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: selected ? FontWeight.w600 : null, color: selected ? cs.primary : null))),
                  if (count != null && count! > 0) Text('$count', style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
                  if (onMenu != null)
                    InkWell(
                      borderRadius: BorderRadius.circular(6),
                      onTap: onMenu,
                      child: Padding(padding: const EdgeInsets.only(left: 4), child: Icon(PhosphorIcons.dotsThree(), size: 16, color: cs.onSurfaceVariant)),
                    ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A notebook with its nested folders.
class _NotebookTree extends ConsumerWidget {
  const _NotebookTree({super.key, required this.index, required this.book, required this.folders, required this.state, required this.place, required this.expanded, required this.onToggle, required this.count});
  final int index;
  final NoteNotebook book;
  final List<NoteFolder> folders;
  final NotesWorkspaceState state;
  final String place;
  final bool expanded;
  final VoidCallback onToggle;
  final int Function(String) count;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final mine = folders.where((f) => f.notebook == book.id).toList();
    final roots = mine.where((f) => f.parent == null || !mine.any((x) => x.id == f.parent)).toList()..sort((a, b) => a.sort.compareTo(b.sort));
    final color = book.color == null ? cs.primary : Color(book.color!);
    List<Widget> branch(NoteFolder f, int depth) => [
      _NavRow(
        icon: f.icon != null ? iconFor(f.icon) : PhosphorIcons.folder(),
        label: f.name,
        count: count(NoteCollection.folder(f.id)),
        dense: true,
        indent: 18.0 + depth * 14,
        selected: place == NoteCollection.folder(f.id),
        onTap: () => state.goPlace(NoteCollection.folder(f.id)),
        onMenu: () => folderMenu(context, ref, f, state),
      ),
      for (final c in mine.where((x) => x.parent == f.id).toList()..sort((a, b) => a.sort.compareTo(b.sort))) ...branch(c, depth + 1),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ReorderableDelayedDragStartListener(
        index: index,
        child: _NavRow(
          leading: Icon(book.icon != null ? iconFor(book.icon) : PhosphorIcons.notebook(), size: 18, color: color),
          label: book.name,
          count: count(NoteCollection.notebook(book.id)),
          selected: place == NoteCollection.notebook(book.id),
          onTap: () => state.goPlace(NoteCollection.notebook(book.id)),
          onMenu: () => notebookMenu(context, ref, book, state),
          trailing: mine.isEmpty
              ? const SizedBox(width: 16)
              : Semantics(
                  button: true,
                  expanded: expanded,
                  label: expanded ? tr(context, 'Collapse folders', 'Contraer carpetas') : tr(context, 'Expand folders', 'Expandir carpetas'),
                  child: InkWell(onTap: onToggle, child: SizedBox(width: 16, child: Icon(expanded ? PhosphorIcons.caretDown() : PhosphorIcons.caretRight(), size: 11, color: cs.onSurfaceVariant))),
                ),
        ),
      ),
      PrismReveal(
        open: expanded,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final f in roots) ...branch(f, 0)]),
      ),
    ]);
  }
}
