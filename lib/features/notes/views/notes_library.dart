part of 'notes_workspace.dart';

String noteLayoutLabel(BuildContext context, String l) => switch (l) {
  NoteLayout.list => tr(context, 'List', 'Lista'),
  NoteLayout.compact => tr(context, 'Compact', 'Compacta'),
  NoteLayout.grid => tr(context, 'Grid', 'Cuadrícula'),
  NoteLayout.cards => tr(context, 'Cards', 'Tarjetas'),
  NoteLayout.gallery => tr(context, 'Gallery', 'Galería'),
  NoteLayout.masonry => tr(context, 'Masonry', 'Mosaico'),
  NoteLayout.timeline => tr(context, 'Timeline', 'Cronología'),
  NoteLayout.table => tr(context, 'Table', 'Tabla'),
  NoteLayout.board => tr(context, 'Board by tag', 'Tablero por etiqueta'),
  _ => tr(context, 'Checklists', 'Listas de tareas'),
};

IconData noteLayoutIcon(String l) => switch (l) {
  NoteLayout.list => PhosphorIcons.list(),
  NoteLayout.compact => PhosphorIcons.rows(),
  NoteLayout.grid => PhosphorIcons.gridFour(),
  NoteLayout.cards => PhosphorIcons.cards(),
  NoteLayout.gallery => PhosphorIcons.image(),
  NoteLayout.masonry => PhosphorIcons.squaresFour(),
  NoteLayout.timeline => PhosphorIcons.clockCounterClockwise(),
  NoteLayout.table => PhosphorIcons.table(),
  NoteLayout.board => PhosphorIcons.kanban(),
  _ => PhosphorIcons.checkSquare(),
};

String noteSortLabel(BuildContext context, String s) => switch (s) {
  NoteSort.created => tr(context, 'Date created', 'Fecha de creación'),
  NoteSort.title => tr(context, 'Title', 'Título'),
  NoteSort.date => tr(context, 'Note date', 'Fecha de la nota'),
  _ => tr(context, 'Last updated', 'Última edición'),
};

String noteTemplateCategoryLabel(BuildContext context, String c) => switch (c) {
  NoteTemplateCategory.daily => tr(context, 'Daily', 'Diario'),
  NoteTemplateCategory.planning => tr(context, 'Planning', 'Planificación'),
  NoteTemplateCategory.system => tr(context, 'System', 'Sistema'),
  NoteTemplateCategory.wellbeing => tr(context, 'Wellbeing', 'Bienestar'),
  NoteTemplateCategory.study => tr(context, 'School & work', 'Escuela y trabajo'),
  NoteTemplateCategory.creative => tr(context, 'Creative', 'Creativo'),
  NoteTemplateCategory.lists => tr(context, 'Lists', 'Listas'),
  _ => tr(context, 'Yours', 'Tuyas'),
};

extension _NotesLibrary on _NotesWorkspaceState {
  // ─────────────────────────── Overview ───────────────────────────

  List<Widget> _overview(BuildContext context, List<NoteView> all, List<NoteFolder> folders) {
    final theme = Theme.of(context);
    final counts = _placeCounts(all);
    final tags = {
      for (final v in all)
        if (!v.inTrash) ...v.tags,
    };
    final pinned = [
      for (final v in all)
        if (v.pinned && !v.inTrash && !v.archived) v,
    ];
    final recent = [
      for (final v in all)
        if (!v.inTrash && !v.archived) v,
    ];
    final topFolders = [
      for (final f in folders)
        if (f.parent == null) f,
    ];
    final wide = MediaQuery.sizeOf(context).width >= 1000;
    Widget pad(Widget w) => SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      sliver: SliverToBoxAdapter(child: w),
    );

    return [
      pad(
        HubTileGrid(
          columns: wide ? 6 : 3,
          tiles: [
            HubTile(
              icon: notePlaceIcon(NotePlace.all),
              label: notePlaceLabel(context, NotePlace.all),
              count: '${counts[NotePlace.all]}',
              onTap: () => _go(NotePlace.all),
            ),
            HubTile(
              icon: notePlaceIcon(NotePlace.pinned),
              label: notePlaceLabel(context, NotePlace.pinned),
              count: '${counts[NotePlace.pinned]}',
              onTap: () => _go(NotePlace.pinned),
            ),
            HubTile(
              icon: notePlaceIcon(NotePlace.reminders),
              label: notePlaceLabel(context, NotePlace.reminders),
              count: '${counts[NotePlace.reminders]}',
              onTap: () => _go(NotePlace.reminders),
            ),
            HubTile(
              icon: notePlaceIcon(NotePlace.tags),
              label: notePlaceLabel(context, NotePlace.tags),
              count: '${tags.length}',
              onTap: () => _go(NotePlace.tags),
            ),
            HubTile(
              icon: notePlaceIcon(NotePlace.folders),
              label: notePlaceLabel(context, NotePlace.folders),
              count: '${folders.length}',
              onTap: () => _go(NotePlace.folders),
            ),
            HubTile(
              icon: notePlaceIcon(NotePlace.archive),
              label: notePlaceLabel(context, NotePlace.archive),
              count: '${counts[NotePlace.archive]}',
              onTap: () => _go(NotePlace.archive),
            ),
            if (!wide) ...[
              HubTile(
                icon: notePlaceIcon(NotePlace.favorites),
                label: notePlaceLabel(context, NotePlace.favorites),
                count: '${counts[NotePlace.favorites]}',
                onTap: () => _go(NotePlace.favorites),
              ),
              HubTile(
                icon: notePlaceIcon(NotePlace.notebooks),
                label: notePlaceLabel(context, NotePlace.notebooks),
                count: '${ref.watch(noteNotebooksProvider).length}',
                onTap: () => _go(NotePlace.notebooks),
              ),
              HubTile(icon: notePlaceIcon(NotePlace.templates), label: notePlaceLabel(context, NotePlace.templates), onTap: () => _go(NotePlace.templates)),
              HubTile(
                icon: notePlaceIcon(NotePlace.shared),
                label: notePlaceLabel(context, NotePlace.shared),
                count: '${counts[NotePlace.shared]}',
                onTap: () => _go(NotePlace.shared),
              ),
              HubTile(
                icon: notePlaceIcon(NotePlace.personal),
                label: notePlaceLabel(context, NotePlace.personal),
                count: '${counts[NotePlace.personal]}',
                onTap: () => _go(NotePlace.personal),
              ),
              HubTile(
                icon: notePlaceIcon(NotePlace.trash),
                label: notePlaceLabel(context, NotePlace.trash),
                count: '${counts[NotePlace.trash]}',
                onTap: () => _go(NotePlace.trash),
              ),
            ],
          ],
        ),
      ),
      pad(const _QuickNoteBanner()),
      if (pinned.isNotEmpty) ...[
        pad(_sectionHeader(context, tr(context, 'Pinned notes', 'Notas fijadas'), onAll: () => _go(NotePlace.pinned))),
        SliverToBoxAdapter(
          child: SizedBox(
            height: 210,
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              scrollDirection: Axis.horizontal,
              itemCount: pinned.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, i) => SizedBox(
                width: 240,
                child: _NoteCard(view: pinned[i], onMenu: () => _noteMenu(context, pinned[i])),
              ),
            ),
          ),
        ),
      ],
      pad(_sectionHeader(context, tr(context, 'Folders', 'Carpetas'), onAll: () => _go(NotePlace.folders))),
      SliverToBoxAdapter(
        child: SizedBox(
          height: 128,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            scrollDirection: Axis.horizontal,
            children: [
              for (final f in topFolders) ...[
                SizedBox(
                  width: 150,
                  child: _FolderTile(folder: f, count: _folderCount(all, folders, f), onTap: () => _go(NotePlace.folder(f.id))),
                ),
                const SizedBox(width: 10),
              ],
              SizedBox(
                width: 130,
                child: HubDashedButton(
                  label: tr(context, 'New folder', 'Nueva carpeta'),
                  icon: PhosphorIcons.folderPlus(),
                  vertical: true,
                  onTap: () => _editFolder(context, null),
                ),
              ),
            ],
          ),
        ),
      ),
      pad(
        Row(
          children: [
            Expanded(
              child: Text(tr(context, 'Recent notes', 'Notas recientes'), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            ),
            _sortButton(context),
            const SizedBox(width: 6),
            _layoutButton(context, NotePlace.all),
          ],
        ),
      ),
      if (recent.isEmpty)
        pad(
          Text(
            tr(context, 'No notes yet. Write one with the button below.', 'Aún no hay notas. Escribe una con el botón de abajo.'),
            style: theme.textTheme.bodyMedium,
          ),
        )
      else
        ..._library(context, recent.take(12).toList(), ref.watch(notesSettingsProvider).layoutFor(NotePlace.all), paginate: false),
    ];
  }

  int _folderCount(List<NoteView> all, List<NoteFolder> folders, NoteFolder f) {
    if (f.isSmart) return all.where((v) => !v.inTrash && !v.archived && matchesSmart(v, f.smart!, DateTime.now())).length;
    final ids = folderSubtree(folders, f.id);
    return all.where((v) => !v.inTrash && v.folder != null && ids.contains(v.folder)).length;
  }

  Widget _sectionHeader(BuildContext context, String title, {VoidCallback? onAll}) => Row(
    children: [
      Expanded(
        child: Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
      ),
      if (onAll != null) HubPill(tr(context, 'View all', 'Ver todo'), onTap: onAll),
    ],
  );

  Widget _sortButton(BuildContext context) {
    final s = ref.watch(notesSettingsProvider).sort;
    return HubPill(
      noteSortLabel(context, s),
      icon: PhosphorIcons.sortDescending(),
      onTap: () => showHubActions(
        context,
        title: tr(context, 'Sort by', 'Ordenar por'),
        actions: [
          for (final x in NoteSort.values)
            HubAction(
              x == s ? PhosphorIcons.check() : PhosphorIcons.sortDescending(),
              noteSortLabel(context, x),
              () => ref.read(noteActionsProvider).updateSettings({'sort': x}),
            ),
        ],
      ),
    );
  }

  Widget _layoutButton(BuildContext context, String place) {
    final l = ref.watch(notesSettingsProvider).layoutFor(place);
    return HubRoundButton(
      icon: noteLayoutIcon(l),
      tooltip: tr(context, 'Layout: ${noteLayoutLabel(context, l)}', 'Diseño: ${noteLayoutLabel(context, l)}'),
      onTap: () => showHubActions(
        context,
        title: tr(context, 'Layout', 'Diseño'),
        actions: [
          for (final x in NoteLayout.values)
            HubAction(
              noteLayoutIcon(x),
              noteLayoutLabel(context, x),
              () => ref.read(noteActionsProvider).rememberLayout(place, x),
              subtitle: x == l ? tr(context, 'Current', 'Actual') : null,
            ),
        ],
      ),
    );
  }

  Widget _listToolbar(BuildContext context, String place, List<NoteView> notes) => Wrap(
    alignment: WrapAlignment.end,
    crossAxisAlignment: WrapCrossAlignment.center,
    runSpacing: 6,
    children: [
      Padding(
        padding: const EdgeInsets.only(right: 12),
        child: Text(tr(context, '${notes.length} notes', '${notes.length} notas'), style: Theme.of(context).textTheme.labelLarge),
      ),
      if (place.startsWith('folder:'))
        Padding(
          padding: const EdgeInsets.only(right: 6),
          child: HubRoundButton(
            icon: AppIcons.edit,
            tooltip: tr(context, 'Edit folder', 'Editar carpeta'),
            onTap: () => _editFolder(context, ref.read(noteFoldersProvider).where((f) => f.id == place.substring(7)).firstOrNull),
          ),
        ),
      if (place == NotePlace.trash && notes.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(right: 6),
          child: HubPill(
            tr(context, 'Empty trash', 'Vaciar papelera'),
            icon: AppIcons.delete,
            onTap: () async {
              final ok = await PrismDialog.confirm(
                context: context,
                title: tr(context, 'Empty trash?', '¿Vaciar papelera?'),
                message: tr(context, '${notes.length} notes will be deleted for good.', 'Se borrarán ${notes.length} notas definitivamente.'),
                destructive: true,
                confirmLabel: tr(context, 'Delete', 'Borrar'),
                cancelLabel: tr(context, 'Cancel', 'Cancelar'),
              );
              if (!ok) return;
              for (final v in notes) {
                await ref.read(noteActionsProvider).deleteForever(v.id);
              }
            },
          ),
        ),
      _sortButton(context),
      const SizedBox(width: 6),
      _layoutButton(context, place),
    ],
  );

  Widget _personalPicker(BuildContext context) {
    final members = ref.watch(userVisibleMembersProvider).value ?? const <Member>[];
    final prefer = ref.watch(memberNamePreferDisplayProvider);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          PrismChip(label: tr(context, 'Everyone', 'Todos'), selected: _personalMember == null, onTap: () => _set(() => _personalMember = null)),
          for (final m in members) ...[
            const SizedBox(width: 6),
            PrismChip(
              label: m.effectiveName(preferDisplayName: prefer),
              selected: _personalMember == m.id,
              onTap: () => _set(() => _personalMember = m.id),
            ),
          ],
        ],
      ),
    );
  }

  Widget _subfolders(BuildContext context, List<NoteView> all, List<NoteFolder> folders, String parent) {
    final subs = [
      for (final f in folders)
        if (f.parent == parent) f,
    ];
    final isSmart = folders.where((f) => f.id == parent).firstOrNull?.isSmart ?? false;
    if (isSmart) return const SizedBox.shrink();
    return SizedBox(
      height: 112,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final f in subs) ...[
            SizedBox(
              width: 140,
              child: _FolderTile(folder: f, count: _folderCount(all, folders, f), onTap: () => _go(NotePlace.folder(f.id))),
            ),
            const SizedBox(width: 8),
          ],
          SizedBox(
            width: 120,
            child: HubDashedButton(
              label: tr(context, 'Subfolder', 'Subcarpeta'),
              icon: PhosphorIcons.folderPlus(),
              vertical: true,
              onTap: () => _editFolder(context, null, parent: parent),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bulkBar(BuildContext context, List<NoteView> notes) {
    final a = ref.read(noteActionsProvider);
    final ids = _selected.toList();
    return HubCard(
      padding: const EdgeInsets.all(10),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(tr(context, '${ids.length} selected', '${ids.length} seleccionadas')),
          HubPill(
            tr(context, 'Pin', 'Fijar'),
            icon: PhosphorIcons.pushPin(),
            onTap: () async {
              for (final id in ids) {
                await a.setMeta(id, {NoteField.pinned: true});
              }
            },
          ),
          HubPill(
            tr(context, 'Move', 'Mover'),
            icon: PhosphorIcons.folder(),
            onTap: () async {
              final f = await _pickFolder(context);
              if (f == null) return;
              for (final id in ids) {
                await a.setMeta(id, {NoteField.folder: f.isEmpty ? null : f});
              }
            },
          ),
          HubPill(
            tr(context, 'Archive', 'Archivar'),
            icon: PhosphorIcons.archive(),
            onTap: () async {
              for (final id in ids) {
                await a.setMeta(id, {NoteField.archived: true});
              }
              _set(_selected.clear);
            },
          ),
          HubPill(
            tr(context, 'Trash', 'Papelera'),
            icon: AppIcons.delete,
            onTap: () async {
              for (final id in ids) {
                await a.trash(id);
              }
              _set(_selected.clear);
            },
          ),
          HubPill(tr(context, 'Clear', 'Quitar selección'), icon: AppIcons.close, onTap: () => _set(_selected.clear)),
        ],
      ),
    );
  }

  // ─────────────────────────── Library layouts ───────────────────────────

  List<Widget> _library(BuildContext context, List<NoteView> notes, String layout, {bool paginate = true}) {
    final shown = paginate ? notes.take(_limit).toList() : notes;
    final width = MediaQuery.sizeOf(context).width - (MediaQuery.sizeOf(context).width >= 1000 ? 248 : 0) - 32;
    void open(NoteView v) {
      if (_selected.isNotEmpty) {
        _set(() => _selected.contains(v.id) ? _selected.remove(v.id) : _selected.add(v.id));
        return;
      }
      openNotePage(context, v.id);
    }

    void select(NoteView v) => _set(() => _selected.contains(v.id) ? _selected.remove(v.id) : _selected.add(v.id));
    Widget row(NoteView v, {bool compact = false}) => _NoteRow(
      view: v,
      compact: compact,
      selected: _selected.contains(v.id),
      onTap: () => open(v),
      onLongPress: () => select(v),
      onMenu: () => _noteMenu(context, v),
    );
    Widget card(NoteView v) => GestureDetector(
      onLongPress: () => select(v),
      child: _NoteCard(view: v, selected: _selected.contains(v.id), onTap: () => open(v), onMenu: () => _noteMenu(context, v)),
    );
    final cols = (width / 260).floor().clamp(1, 5);
    final more = paginate && notes.length > shown.length
        ? SliverPadding(
            padding: const EdgeInsets.all(12),
            sliver: SliverToBoxAdapter(
              child: Center(
                child: PrismButton(
                  label: tr(context, 'Show more (${notes.length - shown.length})', 'Ver más (${notes.length - shown.length})'),
                  onPressed: () => _set(() => _limit += 60),
                ),
              ),
            ),
          )
        : null;
    SliverPadding padded(Widget sliver) => SliverPadding(padding: const EdgeInsets.symmetric(horizontal: 16), sliver: sliver);

    final List<Widget> slivers;
    switch (layout) {
      case NoteLayout.compact:
        slivers = [padded(SliverList.builder(itemCount: shown.length, itemBuilder: (_, i) => row(shown[i], compact: true)))];
      case NoteLayout.grid:
        slivers = [
          padded(
            SliverGrid.builder(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: math.max(2, cols),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                mainAxisExtent: 190,
              ),
              itemCount: shown.length,
              itemBuilder: (_, i) => card(shown[i]),
            ),
          ),
        ];
      case NoteLayout.cards:
        slivers = [
          padded(
            SliverList.builder(
              itemCount: shown.length,
              itemBuilder: (_, i) => Padding(padding: const EdgeInsets.only(bottom: 10), child: card(shown[i])),
            ),
          ),
        ];
      case NoteLayout.gallery:
        slivers = [
          padded(
            SliverGrid.builder(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: math.max(2, cols),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 0.82,
              ),
              itemCount: shown.length,
              itemBuilder: (_, i) => GestureDetector(
                onLongPress: () => select(shown[i]),
                child: _GalleryTile(view: shown[i], selected: _selected.contains(shown[i].id), onTap: () => open(shown[i])),
              ),
            ),
          ),
        ];
      case NoteLayout.masonry:
        final n = math.max(2, cols);
        final columns = List.generate(n, (_) => <NoteView>[]);
        final heights = List.filled(n, 0.0);
        for (final v in shown) {
          var k = 0;
          for (var c = 1; c < n; c++) {
            if (heights[c] < heights[k]) k = c;
          }
          columns[k].add(v);
          heights[k] += 120 + math.min(notePreview(v.note.body, max: 400).length, 400) / 3;
        }
        slivers = [
          padded(
            SliverToBoxAdapter(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (i, c) in columns.indexed) ...[
                    if (i > 0) const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        children: [for (final v in c) Padding(padding: const EdgeInsets.only(bottom: 10), child: card(v))],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ];
      case NoteLayout.timeline:
        final items = <Object>[];
        DateTime? day;
        for (final v in shown) {
          final d = DateTime(v.updated.year, v.updated.month, v.updated.day);
          if (d != day) items.add(d);
          day = d;
          items.add(v);
        }
        slivers = [
          padded(
            SliverList.builder(
              itemCount: items.length,
              itemBuilder: (context, i) {
                final it = items[i];
                if (it is DateTime) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
                    child: Text(DateFormat.yMMMMEEEEd(context.dateLocale).format(it), style: Theme.of(context).textTheme.labelLarge),
                  );
                }
                return row(it as NoteView);
              },
            ),
          ),
        ];
      case NoteLayout.table:
        slivers = [
          padded(
            SliverToBoxAdapter(
              child: _NoteTable(notes: shown, onOpen: open),
            ),
          ),
        ];
      case NoteLayout.board:
        final groups = <String, List<NoteView>>{};
        for (final v in shown) {
          groups.putIfAbsent(v.tags.isEmpty ? '' : v.tags.first, () => []).add(v);
        }
        final keys = groups.keys.toList()..sort((a, b) => a.isEmpty ? 1 : (b.isEmpty ? -1 : a.compareTo(b)));
        slivers = [
          SliverToBoxAdapter(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final k in keys)
                    Container(
                      width: 260,
                      margin: const EdgeInsets.only(right: 10),
                      child: HubCard(
                        title: k.isEmpty ? tr(context, 'No tag', 'Sin etiqueta') : '#$k',
                        trailing: Text('${groups[k]!.length}'),
                        child: Column(
                          children: [for (final v in groups[k]!) Padding(padding: const EdgeInsets.only(bottom: 8), child: card(v))],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ];
      case NoteLayout.checklist:
        final withLists = [
          for (final v in shown)
            if (v.checklist.any) v,
        ];
        slivers = [
          if (withLists.isEmpty)
            padded(
              SliverToBoxAdapter(
                child: Text(
                  tr(
                    context,
                    'No checklists here. Use the checklist button in the editor to add one.',
                    'No hay listas aquí. Usa el botón de lista en el editor para añadir una.',
                  ),
                ),
              ),
            )
          else
            padded(
              SliverList.builder(
                itemCount: withLists.length,
                itemBuilder: (_, i) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _ChecklistCard(view: withLists[i], onOpen: () => open(withLists[i])),
                ),
              ),
            ),
        ];
      default:
        slivers = [padded(SliverList.builder(itemCount: shown.length, itemBuilder: (_, i) => row(shown[i])))];
    }
    return [...slivers, ?more];
  }

  // ─────────────────────────── Folder & notebook pages ───────────────────────────

  Widget _foldersPage(BuildContext context, List<NoteView> all, List<NoteFolder> folders) {
    final view = ref.watch(notesSettingsProvider).layouts['__folders'] as String? ?? 'grid';
    final theme = Theme.of(context);
    Widget tile(NoteFolder f) => _FolderTile(folder: f, count: _folderCount(all, folders, f), onTap: () => _go(NotePlace.folder(f.id)));
    List<Widget> tree(String? parent, int depth) => [
      for (final f in folders.where((f) => f.parent == parent)) ...[
        Padding(
          padding: EdgeInsets.only(left: depth * 18.0, bottom: 4),
          child: HubInset(
            onTap: () => _go(NotePlace.folder(f.id)),
            child: Row(
              children: [
                Icon(
                  f.isSmart ? PhosphorIcons.funnel() : iconFor(f.icon, fallback: PhosphorIcons.folder()),
                  color: f.color == null ? theme.colorScheme.primary : Color(f.color!),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(f.name, style: theme.textTheme.titleSmall)),
                Text('${_folderCount(all, folders, f)}', style: theme.textTheme.labelMedium),
              ],
            ),
          ),
        ),
        if (depth < 6) ...tree(f.id, depth + 1),
      ],
    ];
    final top = [
      for (final f in folders)
        if (f.parent == null) f,
    ];
    final body = switch (view) {
      'tree' => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: tree(null, 0)),
      'list' => Column(
        children: [
          for (final f in folders)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: HubInset(
                onTap: () => _go(NotePlace.folder(f.id)),
                child: Row(
                  children: [
                    Icon(f.isSmart ? PhosphorIcons.funnel() : iconFor(f.icon, fallback: PhosphorIcons.folder())),
                    const SizedBox(width: 10),
                    Expanded(child: Text(folderPath(folders, f.id).join(' › '), style: theme.textTheme.titleSmall)),
                    Text('${_folderCount(all, folders, f)}'),
                  ],
                ),
              ),
            ),
        ],
      ),
      'chips' => Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final f in folders)
            PrismChip(
              label: '${f.name} · ${_folderCount(all, folders, f)}',
              selected: false,
              avatar: Icon(iconFor(f.icon, fallback: PhosphorIcons.folder()), size: 14),
              onTap: () => _go(NotePlace.folder(f.id)),
            ),
        ],
      ),
      _ => LayoutBuilder(
        builder: (context, c) {
          final n = (c.maxWidth / 170).floor().clamp(2, 6);
          final w = (c.maxWidth - (n - 1) * 10) / n;
          return Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [for (final f in top) SizedBox(width: w, height: 120, child: tile(f))],
          );
        },
      ),
    };
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final (k, label) in [
                  ('grid', tr(context, 'Covers', 'Portadas')),
                  ('tree', tr(context, 'Tree', 'Árbol')),
                  ('list', tr(context, 'Paths', 'Rutas')),
                  ('chips', tr(context, 'Chips', 'Etiquetas')),
                ])
                  PrismChip(label: label, selected: view == k, onTap: () => ref.read(noteActionsProvider).rememberLayout('__folders', k)),
                HubPill(tr(context, 'New folder', 'Nueva carpeta'), icon: PhosphorIcons.folderPlus(), onTap: () => _editFolder(context, null)),
                HubPill(tr(context, 'Smart folder', 'Carpeta inteligente'), icon: PhosphorIcons.funnel(), onTap: () => _editFolder(context, null, smart: true)),
              ],
            ),
            const SizedBox(height: 12),
            if (folders.isEmpty) Text(tr(context, 'No folders yet.', 'Aún no hay carpetas.')) else body,
          ],
        ),
      ),
    );
  }

  Widget _notebooksPage(BuildContext context, List<NoteView> all) {
    final books = ref.watch(noteNotebooksProvider);
    final theme = Theme.of(context);
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverToBoxAdapter(
        child: LayoutBuilder(
          builder: (context, c) {
            final n = (c.maxWidth / 200).floor().clamp(2, 6);
            final w = (c.maxWidth - (n - 1) * 10) / n;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final b in books)
                  SizedBox(
                    width: w,
                    height: 180,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(22),
                      onTap: () => _go(NotePlace.notebook(b.id)),
                      onLongPress: () => _editNotebook(context, b),
                      child: HubCard(
                        background: b.cover,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              iconFor(b.icon, fallback: PhosphorIcons.notebook()),
                              size: 30,
                              color: b.color == null ? theme.colorScheme.primary : Color(b.color!),
                            ),
                            const SizedBox(height: 28),
                            Text(
                              b.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            Text(
                              tr(
                                context,
                                '${all.where((v) => v.notebook == b.id && !v.inTrash).length} notes',
                                '${all.where((v) => v.notebook == b.id && !v.inTrash).length} notas',
                              ),
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                SizedBox(
                  width: w,
                  height: 180,
                  child: HubDashedButton(
                    label: tr(context, 'New notebook', 'Nuevo cuaderno'),
                    icon: AppIcons.add,
                    vertical: true,
                    onTap: () => _editNotebook(context, null),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _tagsPage(BuildContext context, List<NoteView> all) {
    final counts = <String, int>{};
    for (final v in all) {
      if (v.inTrash) continue;
      for (final t in v.tags) {
        counts[t] = (counts[t] ?? 0) + 1;
      }
    }
    final keys = counts.keys.toList()..sort();
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverToBoxAdapter(
        child: keys.isEmpty
            ? Text(
                tr(
                  context,
                  'No tags yet. Add them from a note\'s menu, or write #tag in a note.',
                  'Aún no hay etiquetas. Añádelas desde el menú de una nota o escribe #etiqueta.',
                ),
              )
            : Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [for (final t in keys) PrismChip(label: '#$t · ${counts[t]}', selected: false, onTap: () => _go(NotePlace.tag(t)))],
              ),
      ),
    );
  }

  Widget _templatesPage(BuildContext context) {
    final custom = ref.watch(customNoteTemplatesProvider);
    final theme = Theme.of(context);
    Widget tile(String title, IconData icon, VoidCallback onTap, {VoidCallback? onLong}) =>
        HubTile(icon: icon, label: title, onTap: onTap, onLongPress: onLong);
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverToBoxAdapter(
        child: LayoutBuilder(
          builder: (context, c) {
            final n = (c.maxWidth / 130).floor().clamp(3, 8);
            final w = (c.maxWidth - (n - 1) * 8) / n;
            Widget grid(List<Widget> tiles) => Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [for (final t in tiles) SizedBox(width: w, child: t)],
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (custom.isNotEmpty) ...[
                  Text(noteTemplateCategoryLabel(context, NoteTemplateCategory.custom), style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  grid([
                    for (final r in custom)
                      tile(
                        r.title,
                        PhosphorIcons.copy(),
                        () => _create(context, template: NoteTemplate(r.id, NoteTemplateCategory.custom, r.title, 'copy', r.body ?? '')),
                        onLong: () async {
                          final ok = await PrismDialog.confirm(
                            context: context,
                            title: tr(context, 'Delete template?', '¿Eliminar plantilla?'),
                            destructive: true,
                            confirmLabel: tr(context, 'Delete', 'Eliminar'),
                            cancelLabel: tr(context, 'Cancel', 'Cancelar'),
                          );
                          if (ok) await ref.read(trackerNotifierProvider.notifier).delete(r.id);
                        },
                      ),
                  ]),
                  const SizedBox(height: 16),
                ],
                for (final cat in NoteTemplateCategory.all) ...[
                  Text(noteTemplateCategoryLabel(context, cat), style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  grid([
                    for (final t in noteTemplates.where((t) => t.category == cat))
                      tile(t.title, iconFor(t.icon, fallback: PhosphorIcons.fileText()), () => _create(context, template: t)),
                  ]),
                  const SizedBox(height: 16),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _mapPage(BuildContext context, List<NoteView> all) {
    final live = [
      for (final v in all)
        if (!v.inTrash && !v.archived) v,
    ];
    final edges = <(int, int)>[];
    final index = {for (final (i, v) in live.indexed) v.title.toLowerCase().trim(): i};
    for (final (i, v) in live.indexed) {
      for (final l in v.links) {
        final j = index[l.toLowerCase().trim()];
        if (j != null && j != i) edges.add((i, j));
      }
    }
    final linked = {
      for (final e in edges) ...[e.$1, e.$2],
    }.toList();
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverToBoxAdapter(
        child: linked.isEmpty
            ? Text(tr(context, 'Link notes with [[Note title]] to see them connected here.', 'Enlaza notas con [[Título]] para verlas conectadas aquí.'))
            : HubCard(
                child: _NoteMap(
                  notes: [for (final i in linked) live[i]],
                  edges: [for (final e in edges) (linked.indexOf(e.$1), linked.indexOf(e.$2))],
                  onOpen: (v) => openNotePage(context, v.id),
                ),
              ),
      ),
    );
  }

  // ─────────────────────────── Menus & editors ───────────────────────────

  Future<void> _moreMenu(BuildContext context, List<NoteView> all) => showHubActions(
    context,
    title: tr(context, 'Notes', 'Notas'),
    actions: [
      HubAction(PhosphorIcons.folderPlus(), tr(context, 'New folder', 'Nueva carpeta'), () => _editFolder(context, null)),
      HubAction(PhosphorIcons.notebook(), tr(context, 'New notebook', 'Nuevo cuaderno'), () => _editNotebook(context, null)),
      HubAction(PhosphorIcons.copy(), tr(context, 'Templates', 'Plantillas'), () => _go(NotePlace.templates)),
      HubAction(
        PhosphorIcons.graph(),
        ref.read(notesSettingsProvider).showMap ? tr(context, 'Hide note map', 'Ocultar mapa') : tr(context, 'Show note map', 'Mostrar mapa'),
        () => ref.read(noteActionsProvider).updateSettings({'showMap': !ref.read(notesSettingsProvider).showMap}),
      ),
      if (ref.read(notesSettingsProvider).showMap) HubAction(PhosphorIcons.graph(), tr(context, 'Open note map', 'Abrir mapa'), () => _go(NotePlace.map)),
      HubAction(PhosphorIcons.export(), tr(context, 'Export all notes (JSON)', 'Exportar todas (JSON)'), () => _exportAll(context, all)),
    ],
  );

  Future<void> _exportAll(BuildContext context, List<NoteView> all) async {
    final data = const JsonEncoder.withIndent('  ').convert({
      'prismNotes': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'notes': [for (final v in all) noteToJson(v)],
      'folders': [
        for (final f in ref.read(noteFoldersProvider)) {'id': f.id, 'name': f.name, ...f.record.fields},
      ],
      'notebooks': [
        for (final b in ref.read(noteNotebooksProvider)) {'id': b.id, 'name': b.name, 'description': b.description, ...b.record.fields},
      ],
    });
    final dir = await getTemporaryDirectory();
    final f = File(p.join(dir.path, 'prism-notes.json'));
    await f.writeAsString(data);
    await SharePlus.instance.share(ShareParams(files: [XFile(f.path)]));
  }

  Future<String?> _pickFolder(BuildContext context) async {
    final folders = [
      for (final f in ref.read(noteFoldersProvider))
        if (!f.isSmart) f,
    ];
    String? picked;
    await showHubActions(
      context,
      title: tr(context, 'Move to folder', 'Mover a carpeta'),
      actions: [
        HubAction(PhosphorIcons.notepad(), tr(context, 'No folder', 'Sin carpeta'), () => picked = ''),
        for (final f in folders) HubAction(iconFor(f.icon, fallback: PhosphorIcons.folder()), folderPath(folders, f.id).join(' › '), () => picked = f.id),
      ],
    );
    return picked;
  }

  Future<void> _noteMenu(BuildContext context, NoteView v) {
    final a = ref.read(noteActionsProvider);
    if (v.inTrash) {
      return showHubActions(
        context,
        title: v.title,
        actions: [
          HubAction(PhosphorIcons.arrowCounterClockwise(), tr(context, 'Restore', 'Restaurar'), () => a.restore(v.id)),
          HubAction(AppIcons.delete, tr(context, 'Delete for good', 'Borrar definitivamente'), () async {
            final ok = await PrismDialog.confirm(
              context: context,
              title: tr(context, 'Delete for good?', '¿Borrar definitivamente?'),
              message: tr(context, 'This can\'t be undone.', 'No se puede deshacer.'),
              destructive: true,
              confirmLabel: tr(context, 'Delete', 'Borrar'),
              cancelLabel: tr(context, 'Cancel', 'Cancelar'),
            );
            if (ok) await a.deleteForever(v.id);
          }),
        ],
      );
    }
    return showHubActions(
      context,
      title: v.title,
      actions: [
        HubAction(
          PhosphorIcons.pushPin(),
          v.pinned ? tr(context, 'Unpin', 'Desfijar') : tr(context, 'Pin', 'Fijar'),
          () => a.setMeta(v.id, {NoteField.pinned: !v.pinned}),
        ),
        HubAction(
          PhosphorIcons.star(),
          v.favorite ? tr(context, 'Remove favorite', 'Quitar favorita') : tr(context, 'Favorite', 'Favorita'),
          () => a.setMeta(v.id, {NoteField.favorite: !v.favorite}),
        ),
        HubAction(PhosphorIcons.folder(), tr(context, 'Move to folder', 'Mover a carpeta'), () async {
          final f = await _pickFolder(context);
          if (f != null) await a.setMeta(v.id, {NoteField.folder: f.isEmpty ? null : f});
        }),
        HubAction(PhosphorIcons.tag(), tr(context, 'Tags', 'Etiquetas'), () => editNoteTags(context, ref, v)),
        HubAction(PhosphorIcons.bell(), tr(context, 'Reminder', 'Recordatorio'), () => editNoteReminder(context, ref, v)),
        HubAction(PhosphorIcons.palette(), tr(context, 'Appearance', 'Apariencia'), () => editNoteAppearance(context, ref, v)),
        HubAction(PhosphorIcons.selection(), tr(context, 'Select', 'Seleccionar'), () => _set(() => _selected.add(v.id))),
        HubAction(
          PhosphorIcons.archive(),
          v.archived ? tr(context, 'Unarchive', 'Desarchivar') : tr(context, 'Archive', 'Archivar'),
          () => a.setMeta(v.id, {NoteField.archived: !v.archived}),
        ),
        HubAction(AppIcons.delete, tr(context, 'Move to trash', 'Mover a la papelera'), () async {
          await a.trash(v.id);
          if (context.mounted) {
            PrismToast.show(context, message: tr(context, 'Moved to trash', 'Movida a la papelera'));
          }
        }),
      ],
    );
  }

  Future<void> _editFolder(BuildContext context, NoteFolder? editing, {String? parent, bool smart = false}) async {
    final name = TextEditingController(text: editing?.name ?? '');
    var icon = editing?.icon ?? 'folder';
    var color = editing?.color;
    var cover = editing?.cover;
    var par = editing?.parent ?? parent;
    final isSmart = editing?.isSmart ?? smart;
    final rule = <String, Object?>{...?editing?.smart};
    final folders = ref.read(noteFoldersProvider);
    final banned = editing == null ? <String>{} : folderSubtree(folders, editing.id);
    final allTags = {for (final v in ref.read(noteViewsProvider)) ...v.tags}.toList()..sort();
    final saved = await PrismSheet.show<bool>(
      context: context,
      title: editing == null
          ? (isSmart ? tr(context, 'New smart folder', 'Nueva carpeta inteligente') : tr(context, 'New folder', 'Nueva carpeta'))
          : tr(context, 'Edit folder', 'Editar carpeta'),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PrismTextField(controller: name, labelText: tr(ctx, 'Name', 'Nombre'), autofocus: editing == null),
              if (!isSmart) ...[
                TrackerLabel(tr(ctx, 'Inside', 'Dentro de')),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    PrismChip(label: tr(ctx, 'Top level', 'Nivel superior'), selected: par == null, onTap: () => set(() => par = null)),
                    for (final f in folders)
                      if (!banned.contains(f.id) && !f.isSmart)
                        PrismChip(label: folderPath(folders, f.id).join(' › '), selected: par == f.id, onTap: () => set(() => par = f.id)),
                  ],
                ),
              ] else ...[
                TrackerLabel(tr(ctx, 'Show notes that…', 'Mostrar notas que…')),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    PrismChip(
                      label: tr(ctx, 'Have a reminder', 'Tienen recordatorio'),
                      selected: rule['reminder'] == true,
                      onTap: () => set(() => rule['reminder'] = rule['reminder'] == true ? null : true),
                    ),
                    PrismChip(
                      label: tr(ctx, 'Are pinned', 'Están fijadas'),
                      selected: rule['pinned'] == true,
                      onTap: () => set(() => rule['pinned'] = rule['pinned'] == true ? null : true),
                    ),
                    PrismChip(
                      label: tr(ctx, 'Have a checklist', 'Tienen lista'),
                      selected: rule['checklist'] == true,
                      onTap: () => set(() => rule['checklist'] = rule['checklist'] == true ? null : true),
                    ),
                    PrismChip(
                      label: tr(ctx, 'Changed this week', 'Cambiadas esta semana'),
                      selected: rule['days'] == 7,
                      onTap: () => set(() => rule['days'] = rule['days'] == 7 ? null : 7),
                    ),
                  ],
                ),
                if (allTags.isNotEmpty) ...[
                  TrackerLabel(tr(ctx, 'Tagged', 'Con etiqueta')),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final t in allTags)
                        PrismChip(label: '#$t', selected: rule['tag'] == t, onTap: () => set(() => rule['tag'] = rule['tag'] == t ? null : t)),
                    ],
                  ),
                ],
              ],
              TrackerLabel(tr(ctx, 'Icon', 'Icono')),
              IconChoiceGrid(value: icon, onChanged: (v) => set(() => icon = v)),
              TrackerLabel(tr(ctx, 'Colour', 'Color')),
              ColorChoiceRow(value: color, onChanged: (v) => set(() => color = v)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  PrismButton(
                    label: cover == null ? tr(ctx, 'Add cover', 'Añadir portada') : tr(ctx, 'Change cover', 'Cambiar portada'),
                    icon: PhosphorIcons.image(),
                    density: PrismControlDensity.compact,
                    onPressed: () async {
                      final id = await PrismMedia.pickImage(ref, spec: PrismCropSpec.banner);
                      if (id != null) set(() => cover = id);
                    },
                  ),
                  if (cover != null)
                    PrismButton(
                      label: tr(ctx, 'Remove cover', 'Quitar portada'),
                      density: PrismControlDensity.compact,
                      onPressed: () => set(() => cover = null),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  if (editing != null)
                    PrismButton(
                      label: tr(ctx, 'Delete', 'Eliminar'),
                      tone: PrismButtonTone.destructive,
                      onPressed: () async {
                        final ok = await PrismDialog.confirm(
                          context: ctx,
                          title: tr(ctx, 'Delete folder?', '¿Eliminar carpeta?'),
                          message: isSmart
                              ? tr(ctx, 'The notes stay where they are.', 'Las notas se quedan donde están.')
                              : tr(
                                  ctx,
                                  'Its notes and folders move up a level. No notes are deleted.',
                                  'Sus notas y carpetas suben un nivel. No se borra ninguna nota.',
                                ),
                          destructive: true,
                          confirmLabel: tr(ctx, 'Delete', 'Eliminar'),
                          cancelLabel: tr(ctx, 'Cancel', 'Cancelar'),
                        );
                        if (!ok) return;
                        await ref.read(noteActionsProvider).deleteFolder(editing);
                        if (ctx.mounted) Navigator.of(ctx).pop(false);
                        _go(NotePlace.folders);
                      },
                    ),
                  const Spacer(),
                  PrismButton(label: tr(ctx, 'Save', 'Guardar'), tone: PrismButtonTone.filled, onPressed: () => Navigator.of(ctx).pop(true)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (saved == true && name.text.trim().isNotEmpty) {
      await ref
          .read(noteActionsProvider)
          .saveFolder(
            editing: editing?.record,
            name: name.text.trim(),
            parent: isSmart ? null : par,
            icon: icon,
            color: color,
            cover: cover,
            smart: isSmart
                ? {
                    for (final e in rule.entries)
                      if (e.value != null) e.key: e.value,
                  }
                : null,
          );
    }
    name.dispose();
  }

  Future<void> _editNotebook(BuildContext context, NoteNotebook? editing) async {
    final name = TextEditingController(text: editing?.name ?? '');
    final desc = TextEditingController(text: editing?.description ?? '');
    var icon = editing?.icon ?? 'book';
    var color = editing?.color;
    var cover = editing?.cover;
    final saved = await PrismSheet.show<bool>(
      context: context,
      title: editing == null ? tr(context, 'New notebook', 'Nuevo cuaderno') : tr(context, 'Edit notebook', 'Editar cuaderno'),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PrismTextField(controller: name, labelText: tr(ctx, 'Name', 'Nombre'), autofocus: editing == null),
              const SizedBox(height: 8),
              PrismTextField(controller: desc, labelText: tr(ctx, 'Description', 'Descripción'), maxLines: 3),
              TrackerLabel(tr(ctx, 'Icon', 'Icono')),
              IconChoiceGrid(value: icon, onChanged: (v) => set(() => icon = v)),
              TrackerLabel(tr(ctx, 'Colour', 'Color')),
              ColorChoiceRow(value: color, onChanged: (v) => set(() => color = v)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  PrismButton(
                    label: cover == null ? tr(ctx, 'Add cover', 'Añadir portada') : tr(ctx, 'Change cover', 'Cambiar portada'),
                    icon: PhosphorIcons.image(),
                    density: PrismControlDensity.compact,
                    onPressed: () async {
                      final id = await PrismMedia.pickImage(ref, spec: PrismCropSpec.banner);
                      if (id != null) set(() => cover = id);
                    },
                  ),
                  if (cover != null)
                    PrismButton(
                      label: tr(ctx, 'Remove cover', 'Quitar portada'),
                      density: PrismControlDensity.compact,
                      onPressed: () => set(() => cover = null),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  if (editing != null)
                    PrismButton(
                      label: tr(ctx, 'Delete', 'Eliminar'),
                      tone: PrismButtonTone.destructive,
                      onPressed: () async {
                        await ref.read(noteActionsProvider).deleteNotebook(editing);
                        if (ctx.mounted) Navigator.of(ctx).pop(false);
                        _go(NotePlace.notebooks);
                      },
                    ),
                  const Spacer(),
                  PrismButton(label: tr(ctx, 'Save', 'Guardar'), tone: PrismButtonTone.filled, onPressed: () => Navigator.of(ctx).pop(true)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (saved == true && name.text.trim().isNotEmpty) {
      await ref
          .read(noteActionsProvider)
          .saveNotebook(editing: editing?.record, name: name.text.trim(), description: desc.text.trim(), icon: icon, color: color, cover: cover);
    }
    name.dispose();
    desc.dispose();
  }
}

// ─────────────────────────── Tiles ───────────────────────────

class _QuickNoteBanner extends ConsumerStatefulWidget {
  const _QuickNoteBanner();

  @override
  ConsumerState<_QuickNoteBanner> createState() => _QuickNoteBannerState();
}

class _QuickNoteBannerState extends ConsumerState<_QuickNoteBanner> {
  final _c = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final text = _c.text.trim();
    if (text.isEmpty || _busy) return;
    setState(() => _busy = true);
    final lines = text.split('\n');
    final title = lines.first.length > 80 ? '' : lines.first;
    final body = title.isEmpty ? text : lines.skip(1).join('\n').trim();
    final tags = inlineTags(text);
    await ref
        .read(noteActionsProvider)
        .createNote(title: title, body: body, memberId: ref.read(primaryFronterIdProvider), meta: {if (tags.isNotEmpty) NoteField.tags: tags});
    if (!mounted) return;
    _c.clear();
    setState(() => _busy = false);
    PrismToast.success(context, message: tr(context, 'Note saved', 'Nota guardada'));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return HubCard(
      title: tr(context, 'Quick note', 'Nota rápida'),
      icon: PhosphorIcons.lightning(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            tr(
              context,
              'Jot it down before it slips away. The first line becomes the title.',
              'Anótalo antes de que se escape. La primera línea será el título.',
            ),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          PrismTextField(controller: _c, hintText: tr(context, 'Write something…', 'Escribe algo…'), minLines: 1, maxLines: 4, onSubmitted: (_) => _save()),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: PrismButton(
              label: tr(context, 'New note', 'Nueva nota'),
              icon: AppIcons.add,
              tone: PrismButtonTone.filled,
              density: PrismControlDensity.compact,
              enabled: !_busy,
              onPressed: _save,
            ),
          ),
        ],
      ),
    );
  }
}

class _FolderTile extends StatelessWidget {
  const _FolderTile({required this.folder, required this.count, required this.onTap});
  final NoteFolder folder;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = folder.color == null ? theme.colorScheme.primary : Color(folder.color!);
    return Semantics(
      button: true,
      label: '${folder.name}, $count',
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainer,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: folder.cover != null
                    ? PrismMediaView(id: folder.cover!)
                    : ColoredBox(
                        color: color.withValues(alpha: 0.14),
                        child: Icon(folder.isSmart ? PhosphorIcons.funnel() : iconFor(folder.icon, fallback: PhosphorIcons.folder()), color: color, size: 30),
                      ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
                child: ExcludeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(folder.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleSmall),
                      Text(tr(context, '$count notes', '$count notas'), style: theme.textTheme.labelSmall),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Widget _noteThumb(BuildContext context, NoteView v, double size) {
  final cs = Theme.of(context).colorScheme;
  final color = v.color == null ? cs.primary : Color(v.color!);
  if (v.cover != null) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: size,
        height: size,
        child: PrismMediaView(id: v.cover!),
      ),
    );
  }
  return Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(12)),
    child: Icon(v.icon != null ? iconFor(v.icon) : (v.checklist.any ? PhosphorIcons.checkSquare() : PhosphorIcons.notepad()), color: color, size: size * 0.45),
  );
}

class _NoteRow extends StatelessWidget {
  const _NoteRow({required this.view, required this.onTap, required this.onLongPress, required this.onMenu, this.compact = false, this.selected = false});
  final NoteView view;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onMenu;
  final bool compact;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final v = view;
    final preview = notePreview(v.note.body);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: selected ? cs.primaryContainer : cs.surfaceContainer.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          onLongPress: onLongPress,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: compact ? 8 : 10),
            child: Row(
              children: [
                if (!compact) ...[_noteThumb(context, v, 48), const SizedBox(width: 12)],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (v.pinned)
                            Padding(
                              padding: const EdgeInsets.only(right: 4),
                              child: Icon(PhosphorIcons.pushPin(PhosphorIconsStyle.fill), size: 13, color: cs.primary),
                            ),
                          Expanded(
                            child: Text(
                              v.title.isEmpty ? tr(context, 'Untitled', 'Sin título') : v.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                      if (!compact && preview.isNotEmpty)
                        Text(
                          preview,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                        ),
                      if (!compact && (v.tags.isNotEmpty || v.reminder != null || v.checklist.any))
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              for (final t in v.tags.take(3)) HubPill('#$t'),
                              if (v.reminder != null)
                                HubPill(
                                  DateFormat.MMMd(context.dateLocale).add_jm().format(v.reminder!),
                                  icon: PhosphorIcons.bell(),
                                  color: v.reminderDone ? null : cs.primary,
                                ),
                              if (v.checklist.any) HubPill('${v.checklist.done}/${v.checklist.total}', icon: PhosphorIcons.checkSquare()),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(relTime(context, v.updated), style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
                IconButton(
                  tooltip: tr(context, 'More for ${v.title}', 'Más para ${v.title}'),
                  icon: Icon(PhosphorIcons.dotsThreeVertical(), size: 18),
                  onPressed: onMenu,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NoteCard extends ConsumerWidget {
  const _NoteCard({required this.view, this.onTap, required this.onMenu, this.selected = false});
  final NoteView view;
  final VoidCallback? onTap;
  final VoidCallback onMenu;
  final bool selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final v = view;
    final items = checklistItems(v.note.body);
    final color = v.color == null ? null : Color(v.color!);
    return Material(
      color: selected ? cs.primaryContainer : (color?.withValues(alpha: 0.16) ?? cs.surfaceContainer.withValues(alpha: 0.92)),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap ?? () => openNotePage(context, v.id),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 4, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      v.title.isEmpty ? tr(context, 'Untitled', 'Sin título') : v.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton(tooltip: tr(context, 'More', 'Más'), icon: Icon(PhosphorIcons.dotsThreeVertical(), size: 18), onPressed: onMenu),
                ],
              ),
              if (items.isNotEmpty)
                for (final (i, (text, done)) in items.take(4).indexed)
                  InkWell(
                    onTap: () => ref.read(noteActionsProvider).toggleChecklist(v.note, i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: [
                          Icon(
                            done ? PhosphorIcons.checkSquare(PhosphorIconsStyle.fill) : PhosphorIcons.square(),
                            size: 18,
                            color: done ? cs.primary : cs.onSurfaceVariant,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              text,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(decoration: done ? TextDecoration.lineThrough : null),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
              else
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: Text(notePreview(v.note.body, max: 220), maxLines: 5, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
                  ),
                ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Row(
                  children: [
                    if (v.tags.isNotEmpty) Flexible(child: HubPill('#${v.tags.first}')),
                    const Spacer(),
                    Text(relTime(context, v.updated), style: theme.textTheme.labelSmall),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GalleryTile extends StatelessWidget {
  const _GalleryTile({required this.view, required this.onTap, this.selected = false});
  final NoteView view;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Material(
      color: selected ? cs.primaryContainer : cs.surfaceContainer,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: view.cover != null
                  ? PrismMediaView(id: view.cover!)
                  : ColoredBox(
                      color: (view.color == null ? cs.primary : Color(view.color!)).withValues(alpha: 0.14),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(notePreview(view.note.body, max: 160), maxLines: 6, overflow: TextOverflow.fade, style: theme.textTheme.bodySmall),
                      ),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    view.title.isEmpty ? tr(context, 'Untitled', 'Sin título') : view.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall,
                  ),
                  Text(relTime(context, view.updated), style: theme.textTheme.labelSmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChecklistCard extends ConsumerWidget {
  const _ChecklistCard({required this.view, required this.onOpen});
  final NoteView view;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final items = checklistItems(view.note.body);
    final c = view.checklist;
    return HubCard(
      title: view.title.isEmpty ? tr(context, 'Untitled', 'Sin título') : view.title,
      icon: PhosphorIcons.checkSquare(),
      trailing: Text('${c.done}/${c.total}', style: theme.textTheme.labelLarge),
      onOpen: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(value: c.total == 0 ? 0 : c.done / c.total, minHeight: 6),
          ),
          const SizedBox(height: 8),
          for (final (i, (text, done)) in items.indexed)
            CheckboxListTileLite(value: done, label: text, onChanged: () => ref.read(noteActionsProvider).toggleChecklist(view.note, i)),
        ],
      ),
    );
  }
}

/// A light checkbox row (keeps to the allowed Material pieces).
class CheckboxListTileLite extends StatelessWidget {
  const CheckboxListTileLite({super.key, required this.value, required this.label, required this.onChanged});
  final bool value;
  final String label;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onChanged,
    borderRadius: BorderRadius.circular(10),
    child: Row(
      children: [
        Checkbox(value: value, onChanged: (_) => onChanged()),
        Expanded(
          child: Text(label, style: Theme.of(context).textTheme.bodyMedium?.copyWith(decoration: value ? TextDecoration.lineThrough : null)),
        ),
      ],
    ),
  );
}

class _NoteTable extends ConsumerWidget {
  const _NoteTable({required this.notes, required this.onOpen});
  final List<NoteView> notes;
  final ValueChanged<NoteView> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final folders = ref.watch(noteFoldersProvider);
    final names = ref.watch(memberNameMapProvider);
    TableRow row(List<Widget> cells, {VoidCallback? onTap, bool head = false}) => TableRow(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5))),
      ),
      children: [
        for (final c in cells)
          InkWell(
            onTap: onTap,
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10), child: c),
          ),
      ],
    );
    final h = theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700);
    return HubCard(
      padding: const EdgeInsets.all(6),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 640),
          child: Table(
            columnWidths: const {0: FlexColumnWidth(3), 1: FlexColumnWidth(2), 2: FlexColumnWidth(2), 3: FlexColumnWidth(2), 4: FlexColumnWidth(1.4)},
            children: [
              row([
                Text(tr(context, 'Title', 'Título'), style: h),
                Text(tr(context, 'Folder', 'Carpeta'), style: h),
                Text(tr(context, 'Tags', 'Etiquetas'), style: h),
                Text(tr(context, 'Author', 'Autor'), style: h),
                Text(tr(context, 'Updated', 'Editada'), style: h),
              ], head: true),
              for (final v in notes)
                row([
                  Text(v.title.isEmpty ? tr(context, 'Untitled', 'Sin título') : v.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(folderPath(folders, v.folder).join(' › '), maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(v.tags.map((t) => '#$t').join(' '), maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(v.note.memberId == null ? '' : (names[v.note.memberId] ?? ''), maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(relTime(context, v.updated)),
                ], onTap: () => onOpen(v)),
            ],
          ),
        ),
      ),
    );
  }
}

/// A simple map of linked notes laid out on a circle.
class _NoteMap extends StatelessWidget {
  const _NoteMap({required this.notes, required this.edges, required this.onOpen});
  final List<NoteView> notes;
  final List<(int, int)> edges;
  final ValueChanged<NoteView> onOpen;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, c) {
        final size = math.min(c.maxWidth, 560.0);
        final r = size / 2 - 44;
        final center = Offset(size / 2, size / 2);
        final pts = [
          for (var i = 0; i < notes.length; i++)
            center + Offset(math.cos(2 * math.pi * i / notes.length - math.pi / 2), math.sin(2 * math.pi * i / notes.length - math.pi / 2)) * r,
        ];
        return Center(
          child: SizedBox(
            width: size,
            height: size,
            child: Stack(
              children: [
                Positioned.fill(child: CustomPaint(painter: _EdgePainter(pts, edges, cs.outline))),
                for (final (i, v) in notes.indexed)
                  Positioned(
                    left: pts[i].dx - 44,
                    top: pts[i].dy - 16,
                    width: 88,
                    child: Center(child: HubPill(v.title.isEmpty ? '…' : v.title, onTap: () => onOpen(v))),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _EdgePainter extends CustomPainter {
  _EdgePainter(this.pts, this.edges, this.color);
  final List<Offset> pts;
  final List<(int, int)> edges;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.6)
      ..strokeWidth = 1.4;
    for (final (a, b) in edges) {
      canvas.drawLine(pts[a], pts[b], paint);
    }
  }

  @override
  bool shouldRepaint(_EdgePainter old) => old.pts != pts || old.edges != edges;
}
