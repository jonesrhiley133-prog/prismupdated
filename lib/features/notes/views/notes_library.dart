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
  StudioLayout.grid => tr(context, 'Uniform grid', 'Cuadrícula uniforme'),
  StudioLayout.masonry => tr(context, 'Masonry', 'Mosaico'),
  StudioLayout.timeline => tr(context, 'Timeline', 'Cronología'),
  StudioLayout.board => tr(context, 'Board', 'Tablero'),
  StudioLayout.minimal => tr(context, 'Compact list', 'Lista compacta'),
  StudioLayout.compactMasonry => tr(context, 'Compact masonry', 'Mosaico compacto'),
  StudioLayout.sticky => tr(context, 'Sticky note board', 'Tablero de notas adhesivas'),
  _ => tr(context, 'Detailed list', 'Lista detallada'),
};

IconData layoutIcon(String l) => switch (l) {
  StudioLayout.notebook => PhosphorIcons.notebook(),
  StudioLayout.grid => PhosphorIcons.squaresFour(),
  StudioLayout.masonry => PhosphorIcons.layout(),
  StudioLayout.timeline => PhosphorIcons.clockCounterClockwise(),
  StudioLayout.board => PhosphorIcons.kanban(),
  StudioLayout.minimal => PhosphorIcons.list(),
  StudioLayout.compactMasonry => PhosphorIcons.squaresFour(),
  StudioLayout.sticky => PhosphorIcons.note(),
  _ => PhosphorIcons.rows(),
};

String sortName(BuildContext context, String s) => switch (s) {
  StudioSort.created => tr(context, 'Recently created', 'Creadas recientemente'),
  StudioSort.oldest => tr(context, 'Oldest first', 'Más antiguas primero'),
  StudioSort.title => tr(context, 'Alphabetical', 'Alfabético'),
  StudioSort.titleDesc => tr(context, 'Reverse alphabetical', 'Alfabético inverso'),
  StudioSort.author => tr(context, 'Author', 'Autor'),
  StudioSort.manual => tr(context, 'Manual order', 'Orden manual'),
  StudioSort.type => tr(context, 'Note type', 'Tipo de nota'),
  _ => tr(context, 'Recently edited', 'Editadas recientemente'),
};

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
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 8),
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
                    btn(PhosphorIcons.notebook(), tr(context, 'Move to notebook or folder', 'Mover a cuaderno o carpeta'), () => moveNoteToNotebook(context, ref, picked)),
                    btn(PhosphorIcons.palette(), tr(context, 'Change appearance', 'Cambiar apariencia'), () => showAppearanceEditor(context, ref, picked)),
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
                  color: cand.isNotEmpty ? cs.primary.withValues(alpha: 0.08) : lookFillOf(context, cs.surfaceContainerLow),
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
    return Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 0), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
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
    ]));
  }
}
