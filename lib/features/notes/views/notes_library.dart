part of 'notes_workspace.dart';

String placeTitle(BuildContext context, WidgetRef ref, String place) {
  final es = isEs(context);
  if (place.startsWith('notebook:')) return ref.watch(noteNotebooksProvider).where((b) => b.id == place.substring(9)).firstOrNull?.name ?? tr(context, 'Notebook', 'Cuaderno');
  if (place.startsWith('folder:')) return ref.watch(noteFoldersProvider).where((f) => f.id == place.substring(7)).firstOrNull?.name ?? tr(context, 'Folder', 'Carpeta');
  if (place == NoteCollection.unassigned) return tr(context, 'Unassigned', 'Sin asignar');
  if (place.startsWith('member:')) return ref.watch(memberNameMapProvider)[place.substring(7)] ?? tr(context, 'Headmate', 'Headmate');
  if (place.startsWith('tag:')) return '#${place.substring(4)}';
  if (place.startsWith('smart:')) return ref.watch(smartCollectionsProvider).where((s) => s.id == place.substring(6)).firstOrNull?.name ?? tr(context, 'Smart collection', 'Colección inteligente');
  return ref.watch(studioSettingsProvider).collections.nameOf(place, es: es);
}

String layoutName(BuildContext context, String l) => switch (l) {
  StudioLayout.notebook => tr(context, 'Notebook', 'Cuaderno'),
  StudioLayout.grid => tr(context, 'Grid', 'Cuadrícula'),
  StudioLayout.masonry => tr(context, 'Masonry', 'Mosaico'),
  StudioLayout.timeline => tr(context, 'Timeline', 'Cronología'),
  StudioLayout.board => tr(context, 'Board', 'Tablero'),
  StudioLayout.minimal => tr(context, 'Minimal', 'Mínima'),
  _ => tr(context, 'List', 'Lista'),
};

IconData layoutIcon(String l) => switch (l) {
  StudioLayout.notebook => PhosphorIcons.notebook(),
  StudioLayout.grid => PhosphorIcons.squaresFour(),
  StudioLayout.masonry => PhosphorIcons.layout(),
  StudioLayout.timeline => PhosphorIcons.clockCounterClockwise(),
  StudioLayout.board => PhosphorIcons.kanban(),
  StudioLayout.minimal => PhosphorIcons.list(),
  _ => PhosphorIcons.rows(),
};

String sortName(BuildContext context, String s) => switch (s) {
  StudioSort.created => tr(context, 'Date created', 'Fecha de creación'),
  StudioSort.title => tr(context, 'Title', 'Título'),
  StudioSort.author => tr(context, 'Author', 'Autor'),
  StudioSort.manual => tr(context, 'Manual (drag)', 'Manual (arrastrar)'),
  StudioSort.type => tr(context, 'Note type', 'Tipo de nota'),
  _ => tr(context, 'Last edited', 'Última edición'),
};

class NotesLibrary extends ConsumerWidget {
  const NotesLibrary({super.key, required this.state, required this.place, required this.filter, required this.selected, required this.selecting, required this.openId, required this.compactHeader});
  final NotesWorkspaceState state;
  final String place;
  final NoteFilter filter;
  final Set<String> selected;
  final bool selecting;
  final String? openId;
  final bool compactHeader;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final settings = ref.watch(studioSettingsProvider);
    final all = ref.watch(noteViewsProvider);
    final now = DateTime.now();
    final books = ref.watch(noteNotebooksProvider);
    final bookNames = {for (final b in books) b.id: b.name};
    final names = ref.watch(memberNameMapProvider);
    final base = notesForPlace(place, all, now: now, me: ref.watch(primaryFronterIdProvider), folders: ref.watch(noteFoldersProvider), smart: ref.watch(smartCollectionsProvider), notebookNames: bookNames);
    final q = filter.query.trim();
    final rest = filter.copyWith(query: '');
    var notes = rest.isEmpty ? base : base.where((v) => rest.matches(v, now: now, notebookNames: bookNames)).toList();
    final sort = settings.sortFor(place);
    if (q.isNotEmpty) {
      final scored = [for (final v in notes) (v, searchScore(v, q, notebookNames: bookNames))].where((x) => x.$2 > 0).toList()..sort((a, b) => b.$2.compareTo(a.$2));
      notes = [for (final x in scored) x.$1];
    } else {
      notes = sortNotes(notes, sort, names: names);
    }
    final layout = settings.layoutFor(place);
    final title = placeTitle(context, ref, place);
    final studio = ref.read(studioActionsProvider);

    final header = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(6, 8, 4, 2),
        child: Row(children: [
          if (!state.wide || ref.watch(studioSettingsProvider).sidebarCollapsed || MediaQuery.sizeOf(context).width < 1080)
            PrismIconButton(icon: PhosphorIcons.sidebar(), tooltip: tr(context, 'Notebooks and collections', 'Cuadernos y colecciones'), onPressed: state.showSidebar)
          else
            PrismIconButton(icon: PhosphorIcons.sidebar(), tooltip: tr(context, 'Hide sidebar (Ctrl+\\)', 'Ocultar barra lateral (Ctrl+\\)'), onPressed: state.showSidebar),
          const SizedBox(width: 4),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              Text(tr(context, '${notes.length} notes', '${notes.length} notas'), style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
            ]),
          ),
          PrismPopupMenu<String>(
            icon: layoutIcon(layout),
            tooltip: tr(context, 'Layout: ${layoutName(context, layout)}', 'Diseño: ${layoutName(context, layout)}'),
            items: [for (final l in StudioLayout.values) PrismMenuItem(value: l, label: layoutName(context, l), icon: layoutIcon(l))],
            onSelected: (l) => ref.read(noteActionsProvider).rememberLayout(place, l),
          ),
          PrismPopupMenu<String>(
            icon: PhosphorIcons.sortAscending(),
            tooltip: tr(context, 'Sort: ${sortName(context, sort)}', 'Orden: ${sortName(context, sort)}'),
            items: [for (final s in StudioSort.values) PrismMenuItem(value: s, label: sortName(context, s), icon: s == sort ? PhosphorIcons.check() : PhosphorIcons.circle())],
            onSelected: (s) => studio.setSort(place, s),
          ),
          PrismIconButton(
            icon: selecting ? PhosphorIcons.xSquare() : PhosphorIcons.checkSquareOffset(),
            tooltip: selecting ? tr(context, 'Stop selecting', 'Dejar de seleccionar') : tr(context, 'Select notes', 'Seleccionar notas'),
            onPressed: () => state.setSelecting(!selecting),
          ),
          if (compactHeader) PrismIconButton(icon: PhosphorIcons.plus(), tooltip: tr(context, 'New note', 'Nota nueva'), onPressed: state.newNote),
          if (state.wide && openId != null)
            PrismIconButton(icon: PhosphorIcons.arrowLineLeft(), tooltip: tr(context, 'Hide note list', 'Ocultar lista'), onPressed: state.toggleLibrary),
          if (place.startsWith('notebook:') || place.startsWith('folder:'))
            PrismIconButton(icon: PhosphorIcons.dotsThreeVertical(), tooltip: tr(context, 'Notebook options', 'Opciones del cuaderno'), onPressed: () {
              if (place.startsWith('notebook:')) {
                final b = books.where((x) => x.id == place.substring(9)).firstOrNull;
                if (b != null) unawaited(notebookMenu(context, ref, b, state));
              } else {
                final f = ref.read(noteFoldersProvider).where((x) => x.id == place.substring(7)).firstOrNull;
                if (f != null) unawaited(folderMenu(context, ref, f, state));
              }
            }),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(10, 4, 10, 6),
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: state._search,
              focusNode: state._searchFocus,
              onChanged: state.setQuery,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                isDense: true,
                hintText: tr(context, 'Search notes', 'Buscar notas'),
                prefixIcon: Icon(PhosphorIcons.magnifyingGlass(), size: 18),
                suffixIcon: state._search.text.isEmpty
                    ? null
                    : PrismIconButton(icon: PhosphorIcons.x(), size: 30, iconSize: 14, tooltip: tr(context, 'Clear search', 'Borrar búsqueda'), onPressed: () {
                        state._search.clear();
                        state.setFilter(filter.copyWith(query: ''));
                      }),
                filled: true,
                fillColor: cs.surfaceContainerHigh,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Badge(
            isLabelVisible: rest.activeCount > 0,
            label: Text('${rest.activeCount}'),
            child: PrismIconButton(
              icon: PhosphorIcons.funnel(),
              tooltip: tr(context, 'Filters', 'Filtros'),
              color: rest.activeCount > 0 ? cs.primary : null,
              onPressed: () async {
                final f = await showFilterSheet(context, ref, filter);
                if (f != null) state.setFilter(f);
              },
            ),
          ),
        ]),
      ),
      if (q.isNotEmpty && place != NoteCollection.all)
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
          child: Align(alignment: Alignment.centerLeft, child: PrismChip(label: tr(context, 'Search all notes instead', 'Buscar en todas las notas'), selected: false, onTap: () => state.goPlace(NoteCollection.all))),
        ),
      if (rest.activeCount > 0)
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
          child: Wrap(spacing: 6, runSpacing: 6, children: [
            PrismChip(label: tr(context, '${rest.activeCount} filters on · Clear', '${rest.activeCount} filtros · Borrar'), selected: true, onTap: () => state.setFilter(NoteFilter(query: filter.query))),
            PrismChip(label: tr(context, 'Save as smart collection', 'Guardar como colección'), selected: false, onTap: () => editSmartSheet(context, ref, initial: rest, onSaved: (id) => state.goPlace(NoteCollection.smart(id)))),
          ]),
        ),
      if (selecting) _BulkBar(state: state, place: place, notes: notes, selected: selected),
      if (place == NoteCollection.deleted) _TrashBanner(count: notes.length),
      if (place == NoteCollection.quick && notes.isNotEmpty && !selecting)
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
          child: Text(tr(context, 'Your inbox. Quick captures land here until you move them to a notebook.', 'Tu bandeja. Las capturas rápidas quedan aquí hasta que las muevas a un cuaderno.'), style: theme.textTheme.bodySmall),
        ),
    ]);

    Widget body;
    if (place == NoteCollection.templates) {
      body = _TemplatesPane(state: state);
    } else if (notes.isEmpty) {
      body = _EmptyLibrary(place: place, searching: q.isNotEmpty || rest.activeCount > 0, onNew: state.newNote);
    } else {
      body = _LibraryBody(state: state, place: place, notes: notes, layout: layout, manual: sort == StudioSort.manual && q.isEmpty, selected: selected, selecting: selecting, openId: openId);
    }
    return ColoredBox(
      color: cs.surface,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [header, Expanded(child: body)]),
    );
  }
}

class _BulkBar extends ConsumerWidget {
  const _BulkBar({required this.state, required this.place, required this.notes, required this.selected});
  final NotesWorkspaceState state;
  final String place;
  final List<NoteView> notes;
  final Set<String> selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final picked = notes.where((v) => selected.contains(v.id)).toList();
    final ids = picked.map((v) => v.id).toList();
    final studio = ref.read(studioActionsProvider);
    final notesA = ref.read(noteActionsProvider);
    final none = picked.isEmpty;
    Widget btn(IconData i, String tip, Future<void> Function() f) => PrismIconButton(icon: i, size: 34, iconSize: 18, tooltip: tip, enabled: !none, onPressed: () async {
      await f();
    });
    final trash = place == NoteCollection.deleted;
    return Container(
      margin: const EdgeInsets.fromLTRB(10, 0, 10, 6),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(color: cs.primary.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        Text(tr(context, '${picked.length} selected', '${picked.length} seleccionadas'), style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(width: 4),
        PrismIconButton(icon: PhosphorIcons.checks(), size: 34, iconSize: 18, tooltip: tr(context, 'Select all', 'Seleccionar todo'), onPressed: () => state.selectAll(notes.map((v) => v.id))),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            reverse: true,
            child: Row(children: trash
                ? [
                    btn(PhosphorIcons.arrowCounterClockwise(), tr(context, 'Restore', 'Restaurar'), () async {
                      for (final id in ids) {
                        await notesA.restore(id);
                      }
                      state.setSelecting(false);
                    }),
                    btn(PhosphorIcons.trash(), tr(context, 'Delete for good', 'Borrar definitivamente'), () async {
                      final ok = await PrismDialog.confirm(context: context, title: tr(context, 'Delete ${ids.length} notes for good?', '¿Borrar ${ids.length} notas definitivamente?'), message: tr(context, 'This can\'t be undone.', 'No se puede deshacer.'), destructive: true, confirmLabel: tr(context, 'Delete', 'Borrar'), cancelLabel: tr(context, 'Cancel', 'Cancelar'));
                      if (!ok) return;
                      for (final id in ids) {
                        await notesA.deleteForever(id);
                      }
                      state.setSelecting(false);
                    }),
                  ]
                : [
                    btn(PhosphorIcons.pushPin(), tr(context, 'Pin', 'Fijar'), () => studio.bulkMeta(ids, {NoteField.pinned: picked.every((v) => v.pinned) ? null : true})),
                    btn(PhosphorIcons.star(), tr(context, 'Favourite', 'Favorita'), () => studio.bulkMeta(ids, {NoteField.favorite: picked.every((v) => v.favorite) ? null : true})),
                    btn(PhosphorIcons.tag(), tr(context, 'Add tag', 'Añadir etiqueta'), () async {
                      final tags = await pickTags(context, ref, title: tr(context, 'Add tags to ${ids.length} notes', 'Añadir etiquetas a ${ids.length} notas'));
                      if (tags == null) return;
                      for (final t in tags) {
                        await studio.bulkAddTag(picked, t);
                      }
                    }),
                    btn(PhosphorIcons.notebook(), tr(context, 'Move to notebook', 'Mover a cuaderno'), () => moveNoteToNotebook(context, ref, picked)),
                    btn(PhosphorIcons.userCircle(), tr(context, 'Set author', 'Elegir autor'), () async {
                      final id = await pickMember(context, ref, title: tr(context, 'Author for ${ids.length} notes', 'Autor de ${ids.length} notas'), allowNone: true);
                      if (id == null) return;
                      for (final v in picked) {
                        await ref.read(noteNotifierProvider.notifier).updateNote(v.note.copyWith(memberId: id.isEmpty ? null : id));
                      }
                    }),
                    btn(PhosphorIcons.archive(), tr(context, 'Archive', 'Archivar'), () async {
                      await studio.bulkMeta(ids, {NoteField.archived: place == NoteCollection.archived ? null : true});
                      state.setSelecting(false);
                    }),
                    btn(PhosphorIcons.export(), tr(context, 'Export (Prism backup)', 'Exportar (copia de Prism)'), () => exportNotesBackup(context, ref, picked, withSetup: false)),
                    btn(PhosphorIcons.trash(), tr(context, 'Move to Recently Deleted', 'Mover a Eliminadas'), () async {
                      await studio.bulkTrash(ids);
                      state.setSelecting(false);
                      if (context.mounted) PrismToast.show(context, message: tr(context, '${ids.length} notes moved to Recently Deleted', '${ids.length} notas movidas a Eliminadas'));
                    }),
                  ]),
          ),
        ),
      ]),
    );
  }
}

class _TrashBanner extends ConsumerWidget {
  const _TrashBanner({required this.count});
  final int count;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final days = ref.watch(studioSettingsProvider).trashDays;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 10, 6),
      child: Row(children: [
        Expanded(
          child: Text(
            days <= 0
                ? tr(context, 'Deleted notes are kept until you empty this.', 'Las notas eliminadas se guardan hasta que vacíes esto.')
                : tr(context, 'Notes here are removed for good after $days days.', 'Las notas aquí se eliminan definitivamente tras $days días.'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        if (count > 0)
          PrismButton(
            label: tr(context, 'Empty', 'Vaciar'),
            density: PrismControlDensity.compact,
            onPressed: () async {
              final ok = await PrismDialog.confirm(context: context, title: tr(context, 'Empty Recently Deleted?', '¿Vaciar Eliminadas?'), message: tr(context, '$count notes and their versions are removed for good.', '$count notas y sus versiones se eliminan definitivamente.'), destructive: true, confirmLabel: tr(context, 'Empty', 'Vaciar'), cancelLabel: tr(context, 'Cancel', 'Cancelar'));
              if (ok) await ref.read(studioActionsProvider).emptyTrash();
            },
          ),
      ]),
    );
  }
}

class _EmptyLibrary extends StatelessWidget {
  const _EmptyLibrary({required this.place, required this.searching, required this.onNew});
  final String place;
  final bool searching;
  final VoidCallback onNew;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (msg, canCreate) = searching
        ? (tr(context, 'No notes match.', 'Ninguna nota coincide.'), false)
        : switch (place) {
            NoteCollection.deleted => (tr(context, 'Nothing here. Deleted notes wait here before they go for good.', 'Nada aquí. Las notas eliminadas esperan aquí.'), false),
            NoteCollection.archived => (tr(context, 'No archived notes.', 'No hay notas archivadas.'), false),
            NoteCollection.pinned => (tr(context, 'Pin notes to keep them at the top.', 'Fija notas para tenerlas arriba.'), true),
            NoteCollection.favorites => (tr(context, 'Star notes to find them here.', 'Marca notas con estrella para verlas aquí.'), true),
            _ => (tr(context, 'No notes here yet.', 'Aún no hay notas aquí.'), true),
          };
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(searching ? PhosphorIcons.magnifyingGlass() : PhosphorIcons.notepad(), size: 36, color: theme.colorScheme.outline),
          const SizedBox(height: 10),
          Text(msg, textAlign: TextAlign.center, style: theme.textTheme.bodyMedium),
          if (canCreate) ...[
            const SizedBox(height: 12),
            PrismButton(label: tr(context, 'New note', 'Nota nueva'), icon: PhosphorIcons.plus(), onPressed: onNew),
          ],
        ]),
      ),
    );
  }
}

// ─────────────────────────────── Layouts ───────────────────────────────

class _LibraryBody extends ConsumerWidget {
  const _LibraryBody({required this.state, required this.place, required this.notes, required this.layout, required this.manual, required this.selected, required this.selecting, required this.openId});
  final NotesWorkspaceState state;
  final String place;
  final List<NoteView> notes;
  final String layout;
  final bool manual;
  final Set<String> selected;
  final bool selecting;
  final String? openId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final members = watchMembers(ref);
    Widget tile(NoteView v, _TileStyle s) => _NoteTile(
      view: v,
      style: s,
      members: members,
      selected: selected.contains(v.id),
      open: openId == v.id,
      selecting: selecting,
      onTap: () => selecting ? state.toggleSelect(v.id) : state.openNote(v.id),
      onSelect: () => state.toggleSelect(v.id),
      onMenu: () => noteActionsMenu(context, ref, v, onOpen: state.openNote),
    );
    const pad = EdgeInsets.fromLTRB(8, 0, 8, 96);
    if (manual && (layout == StudioLayout.list || layout == StudioLayout.minimal)) {
      return ReorderableListView.builder(
        padding: pad,
        buildDefaultDragHandles: true,
        itemCount: notes.length,
        onReorderItem: (o, n) {
          final list = [...notes];
          final v = list.removeAt(o);
          list.insert(n, v);
          unawaited(ref.read(studioActionsProvider).setManualOrder(list));
        },
        itemBuilder: (context, i) => KeyedSubtree(key: ValueKey(notes[i].id), child: tile(notes[i], layout == StudioLayout.minimal ? _TileStyle.minimal : _TileStyle.list)),
      );
    }
    switch (layout) {
      case StudioLayout.grid:
        return GridView.builder(
          padding: pad,
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 240, mainAxisExtent: 180, mainAxisSpacing: 8, crossAxisSpacing: 8),
          itemCount: notes.length,
          itemBuilder: (context, i) => tile(notes[i], _TileStyle.card),
        );
      case StudioLayout.masonry:
        return _Masonry(notes: notes, builder: (v) => tile(v, _TileStyle.masonry));
      case StudioLayout.timeline:
        final rows = <Object>[];
        DateTime? day;
        for (final v in notes) {
          final d = DateTime(v.updated.year, v.updated.month, v.updated.day);
          if (day != d) {
            rows.add(d);
            day = d;
          }
          rows.add(v);
        }
        return ListView.builder(
          padding: pad,
          itemCount: rows.length,
          itemBuilder: (context, i) {
            final r = rows[i];
            if (r is DateTime) return _DayHeader(day: r);
            return _TimelineRow(child: tile(r as NoteView, _TileStyle.list));
          },
        );
      case StudioLayout.notebook:
        final books = {for (final b in ref.watch(noteNotebooksProvider)) b.id: b};
        final groups = <String?, List<NoteView>>{};
        for (final v in notes) {
          (groups[books.containsKey(v.notebook) ? v.notebook : null] ??= []).add(v);
        }
        final keys = groups.keys.toList()..sort((a, b) => a == null ? 1 : b == null ? -1 : books[a]!.name.toLowerCase().compareTo(books[b]!.name.toLowerCase()));
        final rows = <Object>[for (final k in keys) ...[(k ?? '', books[k]?.name ?? tr(context, 'No notebook', 'Sin cuaderno'), groups[k]!.length), ...groups[k]!]];
        return ListView.builder(
          padding: pad,
          itemCount: rows.length,
          itemBuilder: (context, i) {
            final r = rows[i];
            if (r is (String, String, int)) {
              final b = books[r.$1];
              return Padding(
                padding: const EdgeInsets.fromLTRB(8, 14, 8, 4),
                child: Row(children: [
                  Icon(b?.icon != null ? iconFor(b!.icon) : PhosphorIcons.notebook(), size: 16, color: b?.color == null ? null : Color(b!.color!)),
                  const SizedBox(width: 8),
                  Expanded(child: Text(r.$2, style: Theme.of(context).textTheme.titleSmall)),
                  Text('${r.$3}', style: Theme.of(context).textTheme.labelSmall),
                ]),
              );
            }
            return tile(r as NoteView, _TileStyle.list);
          },
        );
      case StudioLayout.board:
        return _Board(notes: notes, builder: (v) => tile(v, _TileStyle.board));
      case StudioLayout.minimal:
        return ListView.builder(padding: pad, itemCount: notes.length, itemBuilder: (context, i) => tile(notes[i], _TileStyle.minimal));
      default:
        return ListView.builder(padding: pad, itemCount: notes.length, itemBuilder: (context, i) => tile(notes[i], _TileStyle.list));
    }
  }
}

class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.day});
  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final label = day == today
        ? tr(context, 'Today', 'Hoy')
        : day == today.subtract(const Duration(days: 1))
        ? tr(context, 'Yesterday', 'Ayer')
        : DateFormat.yMMMMEEEEd(context.dateLocale).format(day);
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 14, 8, 4),
      child: Text(label, style: Theme.of(context).textTheme.labelLarge?.copyWith(color: Theme.of(context).colorScheme.primary)),
    );
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: 22,
          child: Stack(alignment: Alignment.topCenter, children: [
            Positioned.fill(child: Center(child: Container(width: 2, color: cs.outlineVariant))),
            Padding(padding: const EdgeInsets.only(top: 18), child: Container(width: 9, height: 9, decoration: BoxDecoration(color: cs.primary, shape: BoxShape.circle))),
          ]),
        ),
        Expanded(child: child),
      ]),
    );
  }
}

class _Masonry extends StatefulWidget {
  const _Masonry({required this.notes, required this.builder});
  final List<NoteView> notes;
  final Widget Function(NoteView) builder;

  @override
  State<_Masonry> createState() => _MasonryState();
}

class _MasonryState extends State<_Masonry> {
  int _limit = 120;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
    final cols = (c.maxWidth / 220).floor().clamp(1, 6);
    final shown = widget.notes.take(_limit).toList();
    final columns = List.generate(cols, (_) => <NoteView>[]);
    final heights = List.filled(cols, 0.0);
    for (final v in shown) {
      var k = 0;
      for (var i = 1; i < cols; i++) {
        if (heights[i] < heights[k]) k = i;
      }
      columns[k].add(v);
      heights[k] += 80 + (v.isPrivate ? 20 : (notePreview(v.note.body, max: 260).length / 3)) + (v.cover != null ? 90 : 0);
    }
    return ListView(padding: const EdgeInsets.fromLTRB(8, 0, 8, 96), children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final col in columns)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(children: [for (final v in col) Padding(padding: const EdgeInsets.only(bottom: 8), child: widget.builder(v))]),
            ),
          ),
      ]),
      if (widget.notes.length > _limit)
        Center(child: PrismButton(label: tr(context, 'Show more', 'Mostrar más'), onPressed: () => setState(() => _limit += 120))),
    ]);
  });
}

/// Columns by notebook; drag a card to another column to move it.
class _Board extends ConsumerWidget {
  const _Board({required this.notes, required this.builder});
  final List<NoteView> notes;
  final Widget Function(NoteView) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final books = ref.watch(orderedNotebooksProvider).where((b) => !b.archived).toList();
    final cols = <(String?, String)>[(null, tr(context, 'No notebook', 'Sin cuaderno')), for (final b in books) (b.id, b.name)];
    return ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
      children: [
        for (final (id, name) in cols)
          DragTarget<NoteView>(
            onWillAcceptWithDetails: (d) => d.data.notebook != id,
            onAcceptWithDetails: (d) => ref.read(noteActionsProvider).setMeta(d.data.id, {NoteField.notebook: id, NoteField.folder: null, NoteX.inbox: null}),
            builder: (context, cand, _) {
              final list = notes.where((v) => id == null ? !books.any((b) => b.id == v.notebook) : v.notebook == id).toList();
              return Container(
                width: 260,
                margin: const EdgeInsets.only(right: 8),
                decoration: BoxDecoration(
                  color: cand.isNotEmpty ? cs.primary.withValues(alpha: 0.08) : cs.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                    child: Row(children: [
                      Expanded(child: Text(name, style: theme.textTheme.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis)),
                      Text('${list.length}', style: theme.textTheme.labelSmall),
                    ]),
                  ),
                  Expanded(
                    child: ListView.builder(
                      padding: const EdgeInsets.fromLTRB(6, 0, 6, 12),
                      itemCount: list.length,
                      itemBuilder: (context, i) => LongPressDraggable<NoteView>(
                        data: list[i],
                        feedback: Material(elevation: 4, borderRadius: BorderRadius.circular(10), child: SizedBox(width: 240, child: builder(list[i]))),
                        childWhenDragging: Opacity(opacity: 0.4, child: builder(list[i])),
                        child: Padding(padding: const EdgeInsets.only(bottom: 6), child: builder(list[i])),
                      ),
                    ),
                  ),
                ]),
              );
            },
          ),
      ],
    );
  }
}

// ─────────────────────────────── Tile ───────────────────────────────

enum _TileStyle { list, card, masonry, board, minimal }

class _NoteTile extends StatelessWidget {
  const _NoteTile({required this.view, required this.style, required this.members, required this.selected, required this.open, required this.selecting, required this.onTap, required this.onSelect, required this.onMenu});
  final NoteView view;
  final _TileStyle style;
  final Map<String, Member> members;
  final bool selected;
  final bool open;
  final bool selecting;
  final VoidCallback onTap;
  final VoidCallback onSelect;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final v = view;
    final title = v.title.isEmpty ? tr(context, 'Untitled', 'Sin título') : v.title;
    final preview = v.isPrivate ? null : notePreview(v.note.body, max: style == _TileStyle.masonry ? 260 : 140);
    final accent = v.color == null ? null : Color(v.color!);
    final authors = v.authors;
    final card = style != _TileStyle.list && style != _TileStyle.minimal;
    final bg = selected
        ? cs.primary.withValues(alpha: 0.14)
        : open
        ? cs.primary.withValues(alpha: 0.08)
        : (card ? cs.surfaceContainerHigh : Colors.transparent);

    final meta = Wrap(spacing: 6, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: [
      Text(relTime(context, v.updated), style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
      if (authors.isNotEmpty) MemberStack([for (final a in authors) members[a]], size: 16),
      if (v.pinned) Icon(PhosphorIcons.pushPin(PhosphorIconsStyle.fill), size: 12, color: cs.primary),
      if (v.favorite) Icon(PhosphorIcons.star(PhosphorIconsStyle.fill), size: 12, color: cs.primary),
      if (v.reminder != null && !v.reminderDone) Icon(PhosphorIcons.bell(), size: 12, color: cs.onSurfaceVariant),
      if (v.hasAttachments) Icon(PhosphorIcons.paperclip(), size: 12, color: cs.onSurfaceVariant),
      if (v.isPrivate) Icon(PhosphorIcons.eyeSlash(), size: 12, color: cs.onSurfaceVariant),
      if (v.checklist.any) Text('☑ ${v.checklist.done}/${v.checklist.total}', style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
      for (final t in v.tags.take(2)) Text('#$t', style: theme.textTheme.labelSmall?.copyWith(color: cs.primary)),
    ]);

    Widget content;
    if (style == _TileStyle.minimal) {
      content = Row(children: [
        Icon(noteTypeIcon(v.type), size: 15, color: accent ?? cs.onSurfaceVariant),
        const SizedBox(width: 10),
        Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium)),
        Text(relTime(context, v.updated), style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
      ]);
    } else {
      content = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        if (v.cover != null && (style == _TileStyle.card || style == _TileStyle.masonry))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ClipRRect(borderRadius: BorderRadius.circular(8), child: SizedBox(height: style == _TileStyle.card ? 54 : 90, width: double.infinity, child: NoteMedia(src: v.cover!, fit: BoxFit.cover))),
          ),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 2), child: Icon(v.icon != null ? iconFor(v.icon) : noteTypeIcon(v.type), size: 16, color: accent ?? cs.onSurfaceVariant)),
          const SizedBox(width: 8),
          Expanded(child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600))),
        ]),
        const SizedBox(height: 4),
        if (preview == null)
          Text(tr(context, 'Hidden from previews', 'Oculta en vistas previas'), style: theme.textTheme.bodySmall?.copyWith(fontStyle: FontStyle.italic, color: cs.onSurfaceVariant))
        else if (preview.isNotEmpty)
          style == _TileStyle.card
              ? Expanded(child: Text(preview, overflow: TextOverflow.fade, style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)))
              : Text(preview, maxLines: style == _TileStyle.masonry ? 10 : 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
        if (style == _TileStyle.card) const SizedBox(height: 4) else const SizedBox(height: 6),
        meta,
      ]);
    }

    return Semantics(
      button: true,
      selected: selected || open,
      label: '$title. ${v.isPrivate ? '' : (preview ?? '')}',
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: card ? 0 : 1),
        child: Material(
          color: bg,
          borderRadius: BorderRadius.circular(card ? 12 : 10),
          child: InkWell(
            borderRadius: BorderRadius.circular(card ? 12 : 10),
            onTap: onTap,
            onLongPress: onSelect,
            onSecondaryTap: onMenu,
            child: Container(
              decoration: accent == null || card ? null : BoxDecoration(border: Border(left: BorderSide(color: accent, width: 3))),
              padding: EdgeInsets.fromLTRB(style == _TileStyle.minimal ? 10 : 12, style == _TileStyle.minimal ? 8 : 10, 4, style == _TileStyle.minimal ? 8 : 10),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (selecting)
                  Padding(
                    padding: const EdgeInsets.only(right: 8, top: 1),
                    child: Icon(selected ? PhosphorIcons.checkSquare(PhosphorIconsStyle.fill) : PhosphorIcons.square(), size: 18, color: selected ? cs.primary : cs.onSurfaceVariant),
                  ),
                Expanded(child: content),
                if (!selecting && style != _TileStyle.board)
                  InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: onMenu,
                    child: Padding(padding: const EdgeInsets.all(4), child: Icon(PhosphorIcons.dotsThreeVertical(), size: 16, color: cs.onSurfaceVariant, semanticLabel: tr(context, 'Note actions', 'Acciones de la nota'))),
                  ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────── Templates ───────────────────────────────

class _TemplatesPane extends ConsumerWidget {
  const _TemplatesPane({required this.state});
  final NotesWorkspaceState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final custom = ref.watch(customNoteTemplatesProvider);
    final es = isEs(context);
    final byCat = <String, int>{for (final c in NoteTemplateCategory.all) c: noteTemplates.where((t) => t.category == c).length};
    return ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 96), children: [
      Text(tr(context, '${noteTemplates.length} ready-made templates, plus your own. Preview and edit one before it becomes a note.', '${noteTemplates.length} plantillas listas, más las tuyas. Revísalas y edítalas antes de crear la nota.'), style: theme.textTheme.bodyMedium),
      const SizedBox(height: 12),
      PrismButton(label: tr(context, 'Browse templates', 'Explorar plantillas'), icon: PhosphorIcons.squaresFour(), tone: PrismButtonTone.filled, onPressed: state.newFromTemplate),
      const SizedBox(height: 8),
      for (final e in byCat.entries)
        StudioRow(dense: true, title: NoteTemplateCategory.label(e.key, es: es), trailing: Text('${e.value}', style: theme.textTheme.labelSmall), onTap: state.newFromTemplate),
      StudioLabel(tr(context, 'My templates (${custom.length})', 'Mis plantillas (${custom.length})')),
      if (custom.isEmpty)
        Text(tr(context, 'Save any note as a template from its ⋮ menu.', 'Guarda cualquier nota como plantilla desde su menú ⋮.'), style: theme.textTheme.bodySmall),
      for (final r in custom)
        StudioRow(
          title: r.title,
          subtitle: [if (r.str(NoteX.templateCollection) != null) r.str(NoteX.templateCollection)!, notePreview(r.body ?? '', max: 80)].join(' · '),
          leading: Icon(iconFor(r.str('icon'), fallback: PhosphorIcons.bookmarkSimple())),
          onTap: () => state.newNote(template: (title: '', body: (r.body ?? '').replaceAll('{date}', DateFormat('yyyy-MM-dd').format(DateTime.now())), type: r.str(NoteX.type) ?? 'standard')),
          trailing: PrismIconButton(
            icon: PhosphorIcons.trash(),
            size: 32,
            tooltip: tr(context, 'Delete template', 'Eliminar plantilla'),
            onPressed: () async {
              final ok = await PrismDialog.confirm(context: context, title: tr(context, 'Delete "${r.title}"?', '¿Eliminar "${r.title}"?'), destructive: true, confirmLabel: tr(context, 'Delete', 'Eliminar'), cancelLabel: tr(context, 'Cancel', 'Cancelar'));
              if (ok) await ref.read(studioActionsProvider).deleteTemplate(r);
            },
          ),
        ),
    ]);
  }
}
