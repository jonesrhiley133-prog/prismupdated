part of 'notes_workspace.dart';

/// The headmates notes can show, by id (one shared map for every card).
final noteMembersProvider = Provider<Map<String, Member>>((ref) => {
  for (final m in ref.watch(userVisibleMemberListProvider).value ?? const <Member>[]) m.id: m,
});

/// Everything a card needs besides its note. Records compare by value, so
/// an unchanged config lets the library reuse a card without rebuilding it.
typedef NoteCardConfig = ({NoteCardPrefs prefs, bool decorations, bool inheritAccent, String dateStyle, bool privatePreviews, double detail});

IconData categoryIcon(String c) => switch (c) {
  NoteCategory.all => PhosphorIcons.squaresFour(),
  NoteCategory.pinned => PhosphorIcons.pushPin(),
  NoteCategory.shared => PhosphorIcons.usersThree(),
  NoteCategory.tags => PhosphorIcons.tag(),
  NoteCategory.folders => PhosphorIcons.folder(),
  NoteCategory.favorites => PhosphorIcons.star(),
  NoteCategory.checklists => PhosphorIcons.checkSquare(),
  NoteCategory.headmates => PhosphorIcons.userCircle(),
  NoteCategory.archived => PhosphorIcons.archive(),
  NoteCategory.recent => PhosphorIcons.clockCounterClockwise(),
  NoteCategory.notebooks => PhosphorIcons.notebook(),
  NoteCategory.templates => PhosphorIcons.squaresFour(PhosphorIconsStyle.duotone),
  NoteCategory.quick => PhosphorIcons.lightning(),
  NoteCategory.attachments => PhosphorIcons.paperclip(),
  _ => PhosphorIcons.circle(),
};

/// The Notes page: header, search, category pills, pinned notes, recent
/// notes in the chosen layout, and the + button.
class NotesLibrary extends ConsumerStatefulWidget {
  const NotesLibrary({super.key, required this.state, required this.place, required this.category, required this.filter, required this.selected, required this.selecting, required this.openId, required this.compactHeader});
  final NotesWorkspaceState state;
  final String place;
  final String category;
  final NoteFilter filter;
  final Set<String> selected;
  final bool selecting;
  final String? openId;
  final bool compactHeader;

  @override
  ConsumerState<NotesLibrary> createState() => _NotesLibraryState();
}

class _NotesLibraryState extends ConsumerState<NotesLibrary> {
  final _scroll = ScrollController();

  /// Built cards by id, with what they were built from. Returning the same
  /// widget lets Flutter skip cards that haven't changed.
  final _cards = <String, (Object, Widget)>{};
  List<String>? _order;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Widget _card(String id, NoteCardKind kind, NoteCardConfig cfg, {double? height}) {
    final w = widget;
    final key = (kind, cfg, height, w.selected.contains(id), w.selecting, w.openId == id);
    final hit = _cards['$kind$id'];
    if (hit != null && hit.$1 == key) return hit.$2;
    final card = NoteCard(key: ValueKey('$kind$id'), id: id, state: w.state, kind: kind, cfg: cfg, height: height, selected: w.selected.contains(id), selecting: w.selecting, open: w.openId == id);
    _cards['$kind$id'] = (key, card);
    return card;
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final theme = Theme.of(context);
    final settings = ref.watch(studioSettingsProvider);
    final all = ref.watch(noteViewsProvider);
    final now = DateTime.now();
    final books = ref.watch(noteNotebooksProvider);
    final bookNames = {for (final b in books) b.id: b.name};
    final folders = ref.watch(noteFoldersProvider);
    final names = ref.watch(memberNameMapProvider);
    final place = w.place;
    final browsing = NoteCategory.browsers.contains(w.category) && NoteCategory.ofPlace(place) != w.category;
    final base = notesForPlace(place, all, now: now, me: ref.watch(primaryFronterIdProvider), folders: folders, smart: ref.watch(smartCollectionsProvider), notebookNames: bookNames);
    final q = w.filter.query.trim();
    final rest = w.filter.copyWith(query: '');
    var notes = rest.isEmpty ? base : base.where((v) => rest.matches(v, now: now, notebookNames: bookNames)).toList();
    final sort = settings.sortFor(place);
    if (q.isNotEmpty) {
      final folderNames = {for (final f in folders) f.id: f.name};
      final scored = [for (final v in notes) (v, searchScore(v, q, notebookNames: bookNames, folderNames: folderNames) + _extraScore(v, q, names))].where((x) => x.$2 > 0).toList()..sort((a, b) => b.$2.compareTo(a.$2));
      notes = [for (final x in scored) x.$1];
    } else {
      notes = sortNotes(notes, sort, names: names, pinnedFirst: false);
    }

    // Pinned notes get their own row on the main page.
    final live = [for (final v in all) if (!v.inTrash && !v.archived) v];
    final pinnedAll = [for (final v in live) if (v.pinned) v];
    final showPinnedRow = place == NoteCollection.all && q.isEmpty && rest.isEmpty && settings.showPinned && pinnedAll.isNotEmpty && !browsing;
    final pinned = showPinnedRow ? _orderPinned(pinnedAll, settings.pinOrder) : const <NoteView>[];
    if (showPinnedRow) notes = [for (final v in notes) if (!v.pinned) v];

    // Keep the order steady for a moment after a checklist tick on a card,
    // so the card doesn't jump to the top under "recently edited".
    var ids = [for (final v in notes) v.id];
    final prev = _order;
    if (w.state.orderHeld && prev != null && prev.length == ids.length && prev.toSet().containsAll(ids)) ids = prev;
    _order = ids;
    final byId = {for (final v in notes) v.id: v};
    notes = [for (final id in ids) byId[id]!];

    final layout = settings.layoutFor(place);
    final cfg = (
      prefs: settings.cards,
      decorations: settings.decorations,
      inheritAccent: settings.inheritAccent,
      dateStyle: settings.dateStyle,
      privatePreviews: settings.privatePreviews,
      detail: GraphicsScope.of(context).animationDetail,
    );
    final prefs = cfg.prefs;
    final width = MediaQuery.sizeOf(context).width;
    final hPad = width < 380 ? 14.0 : 16.0;
    final navInset = NavBarInset.of(context);
    final bottomPad = navInset + 104;

    final slivers = <Widget>[
      SliverToBoxAdapter(child: _NotesHeader(state: w.state, place: place, total: live.length, pinned: pinnedAll.length, art: settings.decorations && settings.headerArt, openId: w.openId)),
      SliverToBoxAdapter(child: _SearchRow(state: w.state, filter: w.filter, active: rest.activeCount, hPad: hPad)),
      SliverToBoxAdapter(child: _CategoryPills(state: w.state, current: w.category, categories: settings.categories, hPad: hPad)),
      if (!browsing && NoteCategory.ofPlace(place) != place && !_isCategoryPlace(place)) SliverToBoxAdapter(child: _PlaceChip(state: w.state, place: place, count: notes.length, hPad: hPad)),
      if (q.isNotEmpty && place != NoteCollection.all)
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 8),
            child: Align(alignment: Alignment.centerLeft, child: PrismChip(label: tr(context, 'Search all notes instead', 'Buscar en todas las notas'), selected: false, onTap: () => w.state.goPlace(NoteCollection.all))),
          ),
        ),
      if (rest.activeCount > 0)
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 8),
            child: Wrap(spacing: 6, runSpacing: 6, children: [
              PrismChip(label: tr(context, '${rest.activeCount} filters on · Clear', '${rest.activeCount} filtros · Borrar'), selected: true, onTap: () => w.state.setFilter(NoteFilter(query: w.filter.query))),
              PrismChip(label: tr(context, 'Save as smart collection', 'Guardar como colección'), selected: false, onTap: () => editSmartSheet(context, ref, initial: rest, onSaved: (id) => w.state.goPlace(NoteCollection.smart(id)))),
            ]),
          ),
        ),
      if (w.selecting) SliverToBoxAdapter(child: _BulkBar(state: w.state, place: place, notes: [...pinned, ...notes], selected: w.selected)),
      if (place == NoteCollection.deleted && !browsing) SliverToBoxAdapter(child: _TrashBanner(count: notes.length)),
      if (place == NoteCollection.quick && notes.isNotEmpty && !w.selecting)
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 8),
            child: Text(tr(context, 'Your inbox. Quick captures land here until you move them to a notebook.', 'Tu bandeja. Las capturas rápidas quedan aquí hasta que las muevas a un cuaderno.'), style: theme.textTheme.bodySmall),
          ),
        ),
    ];

    if (browsing) {
      slivers.add(_browser(context, w.category, live, hPad));
    } else if (place == NoteCollection.templates) {
      slivers.add(SliverToBoxAdapter(child: _TemplatesPane(state: w.state)));
    } else {
      if (showPinnedRow) {
        slivers.add(SliverToBoxAdapter(child: _PinnedSection(state: w.state, notes: pinned, collapsed: settings.pinnedCollapsed, hPad: hPad, gap: prefs.gap, builder: (id, h) => _card(id, NoteCardKind.pinned, cfg, height: h))));
      }
      slivers.add(SliverToBoxAdapter(child: _RecentHeader(place: place, category: w.category, sort: sort, count: notes.length, hPad: hPad, searching: q.isNotEmpty)));
      if (notes.isEmpty) {
        slivers.add(SliverToBoxAdapter(child: _EmptyLibrary(place: place, searching: q.isNotEmpty || rest.activeCount > 0, onNew: w.state.newNote)));
      } else {
        slivers.add(SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: layout == StudioLayout.board ? 0 : hPad - (layout == StudioLayout.list || layout == StudioLayout.minimal || layout == StudioLayout.timeline || layout == StudioLayout.notebook ? 6 : 0)),
          sliver: SliverLayoutBuilder(builder: (context, c) => _notesSliver(context, notes, layout, cfg, sort == StudioSort.manual && q.isEmpty, c.crossAxisExtent)),
        ));
      }
    }
    slivers.add(SliverToBoxAdapter(child: SizedBox(height: bottomPad)));

    final scroll = CustomScrollView(
      controller: _scroll,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: slivers,
    );

    final fab = w.selecting ? null : _NotesFab(state: w.state, place: place);

    return ColoredBox(
      color: Colors.transparent,
      child: Stack(children: [
        Positioned.fill(child: scroll),
        if (fab != null) Positioned(right: hPad, bottom: navInset + (navInset == 0 ? MediaQuery.paddingOf(context).bottom : 0) + 16, child: fab),
      ]),
    );
  }

  bool _isCategoryPlace(String place) => NoteCategory.values.any((c) => !NoteCategory.browsers.contains(c) && NoteCategory.placeOf(c) == place);

  /// Author names and checklist text also count when searching.
  int _extraScore(NoteView v, String q, Map<String, String> names) {
    final l = q.toLowerCase();
    var s = 0;
    for (final a in v.authors) {
      if ((names[a] ?? '').toLowerCase().contains(l)) s += 3;
    }
    for (final (t, _) in checklistItems(v.note.body)) {
      if (t.toLowerCase().contains(l)) {
        s += 2;
        break;
      }
    }
    return s;
  }

  List<NoteView> _orderPinned(List<NoteView> pinned, List<String> order) {
    final idx = {for (var i = 0; i < order.length; i++) order[i]: i};
    return [...pinned]..sort((a, b) {
      final ia = idx[a.id], ib = idx[b.id];
      if (ia != null && ib != null) return ia.compareTo(ib);
      if (ia != null) return 1;
      if (ib != null) return -1;
      return b.updated.compareTo(a.updated);
    });
  }

  int _columns(double width, NoteCardPrefs p, {double minW = 150}) {
    final fit = ((width + p.gap) / (minW + p.gap)).floor().clamp(1, 6);
    return p.columns == 0 ? fit : math.min(p.columns, math.max(fit, 1));
  }

  Widget _notesSliver(BuildContext context, List<NoteView> notes, String layout, NoteCardConfig cfg, bool manual, double width) {
    final p = cfg.prefs;
    final w = widget;
    final members = ref.watch(noteMembersProvider);
    Widget tile(NoteView v, _TileStyle s) => _NoteTile(
      view: v,
      style: s,
      members: members,
      selected: w.selected.contains(v.id),
      open: w.openId == v.id,
      selecting: w.selecting,
      onTap: () => w.selecting ? w.state.toggleSelect(v.id) : w.state.openNote(v.id),
      onSelect: () => w.state.toggleSelect(v.id),
      onMenu: () => w.state.noteMenu(v),
    );
    final gap = p.gap;
    switch (layout) {
      case StudioLayout.masonry || StudioLayout.compactMasonry || StudioLayout.sticky:
        final compact = layout == StudioLayout.compactMasonry;
        final kind = switch (layout) {
          StudioLayout.compactMasonry => NoteCardKind.compact,
          StudioLayout.sticky => NoteCardKind.sticky,
          _ => NoteCardKind.masonry,
        };
        return SliverMasonryGrid.count(
          crossAxisCount: _columns(width, p, minW: compact ? 120 : 150),
          mainAxisSpacing: compact ? gap * 0.7 : gap,
          crossAxisSpacing: compact ? gap * 0.7 : gap,
          childCount: notes.length,
          itemBuilder: (context, i) => _card(notes[i].id, kind, cfg),
        );
      case StudioLayout.grid:
        final cols = _columns(width, p, minW: 150);
        final h = 150 + p.previewLines * 6.0 * p.densityScale;
        return SliverGrid(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: cols, mainAxisExtent: h, mainAxisSpacing: gap, crossAxisSpacing: gap),
          delegate: SliverChildBuilderDelegate((context, i) => _card(notes[i].id, NoteCardKind.grid, cfg, height: h), childCount: notes.length),
        );
      case StudioLayout.board:
        return SliverToBoxAdapter(child: SizedBox(height: math.max(360, MediaQuery.sizeOf(context).height * 0.62), child: _Board(notes: notes, builder: (v) => tile(v, _TileStyle.board))));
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
        return SliverList.builder(
          itemCount: rows.length,
          itemBuilder: (context, i) {
            final r = rows[i];
            if (r is DateTime) return _DayHeader(day: r);
            return _TimelineRow(child: tile(r as NoteView, _TileStyle.list));
          },
        );
      case StudioLayout.notebook:
        final byId = {for (final b in ref.watch(noteNotebooksProvider)) b.id: b};
        final groups = <String?, List<NoteView>>{};
        for (final v in notes) {
          (groups[byId.containsKey(v.notebook) ? v.notebook : null] ??= []).add(v);
        }
        final keys = groups.keys.toList()..sort((a, b) => a == null ? 1 : b == null ? -1 : byId[a]!.name.toLowerCase().compareTo(byId[b]!.name.toLowerCase()));
        final rows = <Object>[for (final k in keys) ...[(k ?? '', byId[k]?.name ?? tr(context, 'No notebook', 'Sin cuaderno'), groups[k]!.length), ...groups[k]!]];
        return SliverList.builder(
          itemCount: rows.length,
          itemBuilder: (context, i) {
            final r = rows[i];
            if (r is (String, String, int)) {
              final b = byId[r.$1];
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
      default:
        final style = layout == StudioLayout.minimal ? _TileStyle.minimal : _TileStyle.list;
        if (manual) {
          return SliverReorderableList(
            itemCount: notes.length,
            onReorderItem: (o, n) {
              final list = [...notes];
              final v = list.removeAt(o);
              list.insert(n, v);
              unawaited(ref.read(studioActionsProvider).setManualOrder(list));
            },
            itemBuilder: (context, i) => ReorderableDelayedDragStartListener(key: ValueKey(notes[i].id), index: i, child: tile(notes[i], style)),
          );
        }
        return SliverList.builder(itemCount: notes.length, itemBuilder: (context, i) => tile(notes[i], style));
    }
  }

  // ─────────────────────────── Browsers ───────────────────────────

  Widget _browser(BuildContext context, String category, List<NoteView> live, double hPad) => SliverPadding(
    padding: EdgeInsets.fromLTRB(hPad, 4, hPad, 0),
    sliver: switch (category) {
      NoteCategory.tags => SliverToBoxAdapter(child: _TagBrowser(state: widget.state)),
      NoteCategory.headmates => SliverToBoxAdapter(child: _HeadmateBrowser(state: widget.state, live: live)),
      NoteCategory.notebooks => SliverToBoxAdapter(child: _NotebookShelf(state: widget.state, live: live, foldersToo: false)),
      _ => SliverToBoxAdapter(child: _NotebookShelf(state: widget.state, live: live, foldersToo: true)),
    },
  );
}

// ─────────────────────────────── Header ───────────────────────────────

class _NotesHeader extends ConsumerWidget {
  const _NotesHeader({required this.state, required this.place, required this.total, required this.pinned, required this.art, required this.openId});
  final NotesWorkspaceState state;
  final String place;
  final int total;
  final int pinned;
  final bool art;
  final String? openId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final settings = ref.watch(studioSettingsProvider);
    final notesLabel = tr(context, total == 1 ? '1 note' : '$total notes', total == 1 ? '1 nota' : '$total notas');
    final pinLabel = tr(context, '$pinned pinned', '$pinned fijadas');
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 84),
      child: Stack(children: [
        if (art)
          Positioned(
            right: 92,
            top: 4,
            width: 120,
            height: 64,
            child: IgnorePointer(child: RepaintBoundary(child: CustomPaint(painter: NoteArtPainter(motifs: const ['moon', 'clouds', 'sparkles'], ink: cs.primary.withValues(alpha: 0.55), seed: 3)))),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 10, 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(PhosphorIcons.sparkle(PhosphorIconsStyle.fill), size: 20, color: cs.primary),
                  const SizedBox(width: 8),
                  Flexible(child: Text(tr(context, 'Notes', 'Notas'), maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5))),
                ]),
                const SizedBox(height: 2),
                Text('$notesLabel · $pinLabel', style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
              ]),
            ),
            _RoundButton(icon: PhosphorIcons.squaresFour(), tooltip: tr(context, 'Layout', 'Diseño'), onTap: () => showLayoutSheet(context, ref, place)),
            const SizedBox(width: 8),
            BlurPopupAnchor(
              width: 260,
              maxHeight: 460,
              itemCount: _menu(context, settings).length,
              semanticLabel: tr(context, 'More', 'Más'),
              itemBuilder: (ctx, i, close) {
                final (icon, label, run) = _menu(context, settings)[i];
                return PrismListRow(
                  dense: true,
                  leading: Icon(icon, size: 20),
                  title: Text(label),
                  onTap: () {
                    close();
                    run();
                  },
                );
              },
              child: _RoundButton(icon: PhosphorIcons.dotsThreeVertical(), tooltip: tr(context, 'More', 'Más')),
            ),
          ]),
        ),
      ]),
    );
  }

  List<(IconData, String, VoidCallback)> _menu(BuildContext context, StudioSettings s) {
    final ref = state.ref;
    return [
      (PhosphorIcons.sidebar(), tr(context, 'Notebooks and collections', 'Cuadernos y colecciones'), state.showSidebar),
      (state._selecting ? PhosphorIcons.xSquare() : PhosphorIcons.checkSquareOffset(), state._selecting ? tr(context, 'Stop selecting', 'Dejar de seleccionar') : tr(context, 'Select notes', 'Seleccionar notas'), () => state.setSelecting(!state._selecting)),
      (PhosphorIcons.lightning(), tr(context, 'Quick capture', 'Captura rápida'), () => unawaited(showQuickCapture(context, ref, onOpen: state.openNote))),
      (PhosphorIcons.squaresFour(PhosphorIconsStyle.duotone), tr(context, 'New from a template', 'Nueva desde plantilla'), () => unawaited(state.newFromTemplate())),
      (PhosphorIcons.tag(), tr(context, 'Manage tags', 'Gestionar etiquetas'), () => unawaited(showTagManager(context, ref))),
      (PhosphorIcons.listChecks(), tr(context, 'Customize categories', 'Personalizar categorías'), () => unawaited(showCategoriesEditor(context, ref))),
      (PhosphorIcons.trash(), tr(context, 'Recently Deleted', 'Eliminadas'), () => state.goPlace(NoteCollection.deleted)),
      (PhosphorIcons.archive(), tr(context, 'Archived', 'Archivadas'), () => state.goPlace(NoteCollection.archived)),
      if (state.wide && openId != null) (PhosphorIcons.arrowLineLeft(), tr(context, 'Hide note list', 'Ocultar lista'), state.toggleLibrary),
      (PhosphorIcons.gearSix(), tr(context, 'Notes settings', 'Ajustes de notas'), () => unawaited(showNotesSettings(context, ref, state: state))),
    ];
  }
}

/// Prism's rounded header button.
class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.tooltip, this.onTap, this.active = false, this.badge = 0, this.size = 44});
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool active;
  final int badge;
  final double size;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final button = Semantics(
      button: true,
      label: tooltip,
      child: Material(
        color: active ? cs.primary.withValues(alpha: 0.16) : cs.surfaceContainerHigh,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(size * 0.34), side: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.6))),
        child: InkWell(
          customBorder: RoundedRectangleBorder(borderRadius: BorderRadius.circular(size * 0.34)),
          onTap: onTap,
          child: SizedBox(width: size, height: size, child: Icon(icon, size: 20, color: active ? cs.primary : cs.onSurface)),
        ),
      ),
    );
    if (badge <= 0) return button;
    return Stack(clipBehavior: Clip.none, children: [
      button,
      Positioned(
        right: -3,
        top: -3,
        child: Container(
          constraints: const BoxConstraints(minWidth: 18),
          height: 18,
          padding: const EdgeInsets.symmetric(horizontal: 5),
          alignment: Alignment.center,
          decoration: BoxDecoration(color: cs.primary, borderRadius: BorderRadius.circular(9)),
          child: Text('$badge', style: TextStyle(color: cs.onPrimary, fontSize: 11, fontWeight: FontWeight.w700)),
        ),
      ),
    ]);
  }
}

// ─────────────────────────────── Search ───────────────────────────────

class _SearchRow extends StatefulWidget {
  const _SearchRow({required this.state, required this.filter, required this.active, required this.hPad});
  final NotesWorkspaceState state;
  final NoteFilter filter;
  final int active;
  final double hPad;

  @override
  State<_SearchRow> createState() => _SearchRowState();
}

class _SearchRowState extends State<_SearchRow> {
  @override
  void initState() {
    super.initState();
    widget.state._search.addListener(_changed);
  }

  @override
  void dispose() {
    widget.state._search.removeListener(_changed);
    super.dispose();
  }

  bool _hadText = false;
  void _changed() {
    final has = widget.state._search.text.isNotEmpty;
    if (has != _hadText && mounted) setState(() => _hadText = has);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final cs = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(16);
    return Padding(
      padding: EdgeInsets.fromLTRB(widget.hPad, 4, widget.hPad, 12),
      child: Row(children: [
        Expanded(
          child: SizedBox(
            height: 48,
            child: TextField(
              controller: s._search,
              focusNode: s._searchFocus,
              onChanged: s.setQuery,
              textInputAction: TextInputAction.search,
              textAlignVertical: TextAlignVertical.center,
              decoration: InputDecoration(
                isDense: true,
                hintText: tr(context, 'Search notes', 'Buscar notas'),
                prefixIcon: Icon(PhosphorIcons.magnifyingGlass(), size: 20, color: cs.onSurfaceVariant),
                suffixIcon: s._search.text.isEmpty
                    ? null
                    : PrismIconButton(icon: PhosphorIcons.x(), size: 30, iconSize: 14, tooltip: tr(context, 'Clear search', 'Borrar búsqueda'), onPressed: () {
                        s._search.clear();
                        s.setFilter(widget.filter.copyWith(query: ''));
                      }),
                filled: true,
                fillColor: cs.surfaceContainerHigh,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                enabledBorder: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.6))),
                focusedBorder: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: cs.primary, width: 1.4)),
                border: OutlineInputBorder(borderRadius: radius),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Consumer(
          builder: (context, ref, _) => _RoundButton(
            icon: PhosphorIcons.funnelSimple(),
            tooltip: tr(context, 'Filters', 'Filtros'),
            size: 48,
            active: widget.active > 0,
            badge: widget.active,
            onTap: () async {
              final f = await showFilterSheet(context, ref, widget.filter);
              if (f != null) s.setFilter(f);
            },
          ),
        ),
      ]),
    );
  }
}

// ─────────────────────────────── Categories ───────────────────────────────

class _CategoryPills extends StatelessWidget {
  const _CategoryPills({required this.state, required this.current, required this.categories, required this.hPad});
  final NotesWorkspaceState state;
  final String current;
  final List<String> categories;
  final double hPad;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final es = isEs(context);
    final reduce = MediaQuery.disableAnimationsOf(context);
    final list = [...categories];
    if (!list.contains(current)) list.add(current);
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: hPad),
        itemCount: list.length + 1,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          if (i == list.length) {
            return Consumer(
              builder: (context, ref, _) => _RoundButton(icon: PhosphorIcons.slidersHorizontal(), tooltip: tr(context, 'Customize categories', 'Personalizar categorías'), size: 40, onTap: () => showCategoriesEditor(context, ref)),
            );
          }
          final c = list[i];
          final on = c == current;
          return Semantics(
            selected: on,
            button: true,
            child: AnimatedContainer(
              duration: reduce ? Duration.zero : const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              decoration: BoxDecoration(
                color: on ? cs.primary : cs.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: on ? cs.primary : cs.outlineVariant.withValues(alpha: 0.5)),
              ),
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => state.setCategory(c),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(categoryIcon(c), size: 16, color: on ? cs.onPrimary : cs.onSurfaceVariant),
                      const SizedBox(width: 6),
                      Text(NoteCategory.label(c, es: es), style: theme.textTheme.labelLarge?.copyWith(color: on ? cs.onPrimary : cs.onSurface, fontWeight: on ? FontWeight.w700 : FontWeight.w500)),
                    ]),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Shows which notebook, folder, tag or headmate is open, with a way back.
class _PlaceChip extends ConsumerWidget {
  const _PlaceChip({required this.state, required this.place, required this.count, required this.hPad});
  final NotesWorkspaceState state;
  final String place;
  final int count;
  final double hPad;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final title = placeTitle(context, ref, place);
    final isBook = place.startsWith('notebook:') || place.startsWith('folder:');
    return Padding(
      padding: EdgeInsets.fromLTRB(hPad, 12, hPad, 0),
      child: Row(children: [
        PrismIconButton(icon: PhosphorIcons.arrowLeft(), size: 34, iconSize: 18, tooltip: tr(context, 'Back', 'Atrás'), onPressed: () => state.setCategory(state._category)),
        const SizedBox(width: 4),
        Expanded(
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              TextSpan(text: '  ·  $count', style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
            ]),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (isBook)
          PrismIconButton(icon: PhosphorIcons.dotsThree(), size: 34, tooltip: tr(context, 'Notebook options', 'Opciones del cuaderno'), onPressed: () {
            if (place.startsWith('notebook:')) {
              final b = ref.read(noteNotebooksProvider).where((x) => x.id == place.substring(9)).firstOrNull;
              if (b != null) unawaited(notebookMenu(context, ref, b, state));
            } else {
              final f = ref.read(noteFoldersProvider).where((x) => x.id == place.substring(7)).firstOrNull;
              if (f != null) unawaited(folderMenu(context, ref, f, state));
            }
          }),
      ]),
    );
  }
}

// ─────────────────────────────── Pinned ───────────────────────────────

class _PinnedSection extends ConsumerWidget {
  const _PinnedSection({required this.state, required this.notes, required this.collapsed, required this.hPad, required this.gap, required this.builder});
  final NotesWorkspaceState state;
  final List<NoteView> notes;
  final bool collapsed;
  final double hPad;
  final double gap;
  final Widget Function(String id, double height) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final studio = ref.read(studioActionsProvider);
    final reduce = MediaQuery.disableAnimationsOf(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: EdgeInsets.fromLTRB(hPad, 18, hPad - 6, 8),
        child: LayoutBuilder(builder: (context, c) => Row(children: [
          Icon(PhosphorIcons.pushPin(PhosphorIconsStyle.fill), size: 18, color: cs.primary),
          const SizedBox(width: 8),
          Flexible(child: Text(tr(context, 'Pinned', 'Fijadas'), maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(color: cs.primary.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(10)),
            child: Text('${notes.length}', style: theme.textTheme.labelSmall?.copyWith(color: cs.primary, fontWeight: FontWeight.w700)),
          ),
          const Spacer(),
          if (c.maxWidth >= 360)
            PrismButton(label: tr(context, 'View all', 'Ver todas'), tone: PrismButtonTone.subtle, density: PrismControlDensity.compact, onPressed: () => state.setCategory(NoteCategory.pinned))
          else
            PrismIconButton(icon: PhosphorIcons.caretRight(), size: 32, iconSize: 16, tooltip: tr(context, 'View all', 'Ver todas'), onPressed: () => state.setCategory(NoteCategory.pinned)),
          PrismIconButton(icon: PhosphorIcons.arrowsDownUp(), size: 32, iconSize: 16, tooltip: tr(context, 'Reorder pinned notes', 'Reordenar fijadas'), onPressed: () => showPinnedReorder(context, ref, notes)),
          PrismIconButton(
            icon: collapsed ? PhosphorIcons.caretDown() : PhosphorIcons.caretUp(),
            size: 32,
            iconSize: 16,
            tooltip: collapsed ? tr(context, 'Show pinned notes', 'Mostrar fijadas') : tr(context, 'Collapse pinned notes', 'Contraer fijadas'),
            onPressed: () => studio.updateSettings({'pinnedCollapsed': !collapsed}),
          ),
        ])),
      ),
      AnimatedSize(
        duration: reduce ? Duration.zero : const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: collapsed
            ? const SizedBox(width: double.infinity)
            : LayoutBuilder(builder: (context, c) {
                final cardW = ((c.maxWidth - hPad * 2 - gap) / 2).clamp(150.0, 300.0);
                const h = 158.0;
                return SizedBox(
                  height: h,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: EdgeInsets.symmetric(horizontal: hPad),
                    itemCount: notes.length,
                    separatorBuilder: (_, _) => SizedBox(width: gap),
                    itemBuilder: (context, i) => SizedBox(width: cardW, child: builder(notes[i].id, h)),
                  ),
                );
              }),
      ),
    ]);
  }
}

// ─────────────────────────────── Recent header ───────────────────────────────

class _RecentHeader extends ConsumerWidget {
  const _RecentHeader({required this.place, required this.category, required this.sort, required this.count, required this.hPad, required this.searching});
  final String place;
  final String category;
  final String sort;
  final int count;
  final double hPad;
  final bool searching;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final title = searching
        ? tr(context, 'Results ($count)', 'Resultados ($count)')
        : place == NoteCollection.all
        ? tr(context, 'Recent Notes', 'Notas recientes')
        : placeTitle(context, ref, place);
    final studio = ref.read(studioActionsProvider);
    return Padding(
      padding: EdgeInsets.fromLTRB(hPad, 18, hPad, 10),
      child: Row(children: [
        Icon(searching ? PhosphorIcons.magnifyingGlass() : PhosphorIcons.clock(), size: 18, color: cs.primary),
        const SizedBox(width: 8),
        Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
        if (!searching)
          BlurPopupAnchor(
            width: 230,
            maxHeight: 400,
            itemCount: StudioSort.values.length,
            semanticLabel: tr(context, 'Sort notes', 'Ordenar notas'),
            itemBuilder: (ctx, i, close) {
              final s = StudioSort.values[i];
              return PrismListRow(
                dense: true,
                leading: Icon(s == sort ? PhosphorIcons.check() : PhosphorIcons.circle(), size: 18, color: s == sort ? cs.primary : null),
                title: Text(sortName(context, s)),
                onTap: () {
                  close();
                  unawaited(studio.setSort(place, s));
                },
              );
            },
            child: Container(
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(color: cs.surfaceContainerHigh, borderRadius: BorderRadius.circular(17), border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.6))),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(sortName(context, sort), style: theme.textTheme.labelMedium),
                const SizedBox(width: 4),
                Icon(PhosphorIcons.caretDown(), size: 14, color: cs.onSurfaceVariant),
              ]),
            ),
          ),
      ]),
    );
  }
}

// ─────────────────────────────── New note button ───────────────────────────────

class _NotesFab extends ConsumerWidget {
  const _NotesFab({required this.state, required this.place});
  final NotesWorkspaceState state;
  final String place;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final action = ref.watch(studioSettingsProvider.select((s) => s.fabAction));
    final q = GraphicsScope.of(context);
    return Semantics(
      button: true,
      label: tr(context, 'New note. Long-press for more kinds.', 'Nota nueva. Mantén pulsado para más tipos.'),
      child: Material(
        color: cs.primary,
        elevation: q.shadowLevel >= 2 ? 6 : (q.shadowLevel == 1 ? 2 : 0),
        shadowColor: cs.primary.withValues(alpha: 0.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: InkWell(
          customBorder: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          onTap: () => action == 'menu' ? showCreateMenu(context, ref, state) : state.createKind(action),
          onLongPress: () => showCreateMenu(context, ref, state),
          child: SizedBox(width: 60, height: 60, child: Icon(PhosphorIcons.plus(PhosphorIconsStyle.bold), color: cs.onPrimary, size: 26)),
        ),
      ),
    );
  }
}

// ─────────────────────────────── Browsers ───────────────────────────────

class _TagBrowser extends ConsumerWidget {
  const _TagBrowser({required this.state});
  final NotesWorkspaceState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final tags = [...ref.watch(noteTagsProvider)]..sort((a, b) => b.count != a.count ? b.count.compareTo(a.count) : a.name.compareTo(b.name));
    if (tags.isEmpty) {
      return _BrowserEmpty(icon: PhosphorIcons.tag(), text: tr(context, 'No tags yet. Add tags to a note from its ⋮ menu, or write #tag in a note.', 'Aún no hay etiquetas. Añádelas desde el menú ⋮ de una nota o escribe #etiqueta.'));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final t in tags)
          Material(
            color: (t.color == null ? cs.primary : Color(t.color!)).withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => state.goPlace('tag:${t.name}', keepCategory: true),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(PhosphorIcons.hash(), size: 15, color: t.color == null ? cs.primary : Color(t.color!)),
                  const SizedBox(width: 4),
                  Text(t.name, style: theme.textTheme.labelLarge),
                  const SizedBox(width: 8),
                  Text('${t.count}', style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
                ]),
              ),
            ),
          ),
      ]),
      const SizedBox(height: 14),
      PrismButton(label: tr(context, 'Manage tags', 'Gestionar etiquetas'), icon: PhosphorIcons.gearSix(), onPressed: () => showTagManager(context, ref)),
    ]);
  }
}

class _HeadmateBrowser extends ConsumerWidget {
  const _HeadmateBrowser({required this.state, required this.live});
  final NotesWorkspaceState state;
  final List<NoteView> live;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final members = ref.watch(noteMembersProvider).values.toList()..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final counts = <String, int>{};
    var system = 0;
    for (final v in live) {
      if (v.authors.isEmpty) system++;
      for (final a in {...v.authors, ?v.personalFor}) {
        counts[a] = (counts[a] ?? 0) + 1;
      }
    }
    Widget tile(Widget avatar, String name, int n, VoidCallback onTap, {Color? color}) => Material(
      color: Color.alphaBlend((color ?? cs.primary).withValues(alpha: 0.08), cs.surfaceContainerHigh),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            avatar,
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleSmall),
                Text(tr(context, '$n notes', '$n notas'), style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
              ]),
            ),
          ]),
        ),
      ),
    );
    return LayoutBuilder(builder: (context, c) {
      final cols = (c.maxWidth / 170).floor().clamp(1, 6);
      final w = (c.maxWidth - (cols - 1) * 10) / cols;
      return Wrap(spacing: 10, runSpacing: 10, children: [
        SizedBox(width: w, child: tile(CircleAvatar(radius: 16, backgroundColor: cs.secondaryContainer, child: Icon(PhosphorIcons.usersThree(), size: 16)), tr(context, 'System-wide', 'Todo el sistema'), system, () => state.goPlace(NoteCollection.unassigned, keepCategory: true))),
        for (final m in members) SizedBox(width: w, child: tile(MemberDot(m, size: 32), m.name, counts[m.id] ?? 0, () => state.goPlace('member:${m.id}', keepCategory: true), color: memberColor(m))),
      ]);
    });
  }
}

/// Notebooks as a shelf of covers, with their folders underneath.
class _NotebookShelf extends ConsumerWidget {
  const _NotebookShelf({required this.state, required this.live, required this.foldersToo});
  final NotesWorkspaceState state;
  final List<NoteView> live;
  final bool foldersToo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final books = ref.watch(orderedNotebooksProvider).where((b) => !b.archived).toList();
    final folders = ref.watch(noteFoldersProvider);
    final collapsed = ref.watch(studioSettingsProvider).collections.collapsed;
    final counts = <String, int>{};
    for (final v in live) {
      if (v.notebook != null) counts[v.notebook!] = (counts[v.notebook!] ?? 0) + 1;
      if (v.folder != null) counts['f:${v.folder}'] = (counts['f:${v.folder}'] ?? 0) + 1;
    }
    void toggle(String key) {
      final p = ref.read(studioSettingsProvider).collections;
      final set = {...p.collapsed};
      set.contains(key) ? set.remove(key) : set.add(key);
      unawaited(ref.read(studioActionsProvider).saveCollections(p.copyWith(collapsed: set)));
    }

    List<Widget> folderRows(String? parent, String? notebook, int depth) => [
      for (final f in folders.where((f) => f.parent == parent && (parent != null || f.notebook == notebook)))
        ...[
          Padding(
            padding: EdgeInsets.only(left: 8.0 + depth * 16),
            child: StudioRow(
              dense: true,
              title: f.name,
              leading: Icon(f.isSmart ? PhosphorIcons.lightning() : PhosphorIcons.folder(PhosphorIconsStyle.duotone), size: 18, color: f.color == null ? cs.primary : Color(f.color!)),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                Text('${counts['f:${f.id}'] ?? 0}', style: theme.textTheme.labelSmall),
                if (folders.any((x) => x.parent == f.id))
                  PrismIconButton(icon: collapsed.contains('f:${f.id}') ? PhosphorIcons.caretRight() : PhosphorIcons.caretDown(), size: 30, iconSize: 14, tooltip: tr(context, 'Show or hide subfolders', 'Mostrar u ocultar subcarpetas'), onPressed: () => toggle('f:${f.id}')),
                PrismIconButton(icon: PhosphorIcons.dotsThree(), size: 30, iconSize: 16, tooltip: tr(context, 'Folder options', 'Opciones de carpeta'), onPressed: () => folderMenu(context, ref, f, state)),
              ]),
              onTap: () => state.goPlace('folder:${f.id}', keepCategory: true),
            ),
          ),
          if (!collapsed.contains('f:${f.id}')) ...folderRows(f.id, notebook, depth + 1),
        ],
    ];

    if (books.isEmpty && folders.isEmpty) {
      return Column(children: [
        _BrowserEmpty(icon: PhosphorIcons.notebook(), text: tr(context, 'No notebooks yet. Notebooks hold notes and folders, each with its own cover and colour.', 'Aún no hay cuadernos. Los cuadernos guardan notas y carpetas, cada uno con su portada y color.')),
        PrismButton(label: tr(context, 'New notebook', 'Cuaderno nuevo'), icon: PhosphorIcons.plus(), tone: PrismButtonTone.filled, onPressed: () => editNotebookSheet(context, ref)),
      ]);
    }

    Widget cover(NoteNotebook b) {
      final color = b.color == null ? cs.primary : Color(b.color!);
      final open = !collapsed.contains('nb:${b.id}');
      final hasFolders = folders.any((f) => f.notebook == b.id && f.parent == null);
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: cs.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            InkWell(
              onTap: () => state.goPlace('notebook:${b.id}', keepCategory: true),
              onLongPress: () => notebookMenu(context, ref, b, state),
              child: SizedBox(
                height: 92,
                child: Stack(fit: StackFit.expand, children: [
                  if (b.cover != null)
                    NoteMedia(src: b.cover!, fit: BoxFit.cover)
                  else
                    DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [color.withValues(alpha: 0.55), color.withValues(alpha: 0.2)]))),
                  DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.black.withValues(alpha: 0.45)]))),
                  Positioned(
                    left: 14,
                    right: 8,
                    bottom: 10,
                    child: Row(children: [
                      Icon(iconFor(b.icon, fallback: PhosphorIcons.notebook()), color: Colors.white, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                          Text(b.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
                          Text(
                            [tr(context, '${counts[b.id] ?? 0} notes', '${counts[b.id] ?? 0} notas'), if (b.description.isNotEmpty) b.description].join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(color: Colors.white.withValues(alpha: 0.85)),
                          ),
                        ]),
                      ),
                      if (foldersToo && hasFolders)
                        IconButton(
                          tooltip: tr(context, 'Show or hide folders', 'Mostrar u ocultar carpetas'),
                          icon: Icon(open ? PhosphorIcons.caretUp() : PhosphorIcons.caretDown(), color: Colors.white, size: 18),
                          onPressed: () => toggle('nb:${b.id}'),
                        ),
                      IconButton(
                        tooltip: tr(context, 'Notebook options', 'Opciones del cuaderno'),
                        icon: Icon(PhosphorIcons.dotsThreeVertical(), color: Colors.white, size: 18),
                        onPressed: () => notebookMenu(context, ref, b, state),
                      ),
                    ]),
                  ),
                ]),
              ),
            ),
            if (foldersToo && hasFolders && open) Padding(padding: const EdgeInsets.fromLTRB(4, 4, 4, 6), child: Column(children: folderRows(null, b.id, 0))),
          ]),
        ),
      );
    }

    final loose = folders.where((f) => f.parent == null && f.notebook == null).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      LayoutBuilder(builder: (context, c) {
        final cols = (c.maxWidth / 340).floor().clamp(1, 4);
        if (cols == 1) return Column(children: [for (final b in books) cover(b)]);
        final w = (c.maxWidth - (cols - 1) * 10) / cols;
        return Wrap(spacing: 10, crossAxisAlignment: WrapCrossAlignment.start, children: [for (final b in books) SizedBox(width: w, child: cover(b))]);
      }),
      if (foldersToo && loose.isNotEmpty) ...[
        StudioLabel(tr(context, 'Folders', 'Carpetas')),
        ...folderRows(null, null, 0),
      ],
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, children: [
        PrismButton(label: tr(context, 'New notebook', 'Cuaderno nuevo'), icon: PhosphorIcons.plus(), onPressed: () => editNotebookSheet(context, ref)),
        if (books.length > 1) PrismButton(label: tr(context, 'Reorder', 'Reordenar'), icon: PhosphorIcons.arrowsDownUp(), onPressed: () => showNotebookReorder(context, ref)),
      ]),
    ]);
  }
}

class _BrowserEmpty extends StatelessWidget {
  const _BrowserEmpty({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 12),
    child: Column(children: [
      Icon(icon, size: 36, color: Theme.of(context).colorScheme.outline),
      const SizedBox(height: 10),
      Text(text, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium),
      const SizedBox(height: 12),
    ]),
  );
}
