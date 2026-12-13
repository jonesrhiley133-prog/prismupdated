part of 'block_editor.dart';

/// The editor's side panel: outline, links, connected Prism records,
/// details, contributors and versions.
class NoteSidePanel extends ConsumerStatefulWidget {
  const NoteSidePanel({super.key, required this.state, required this.view, this.scroll});
  final NoteEditorPaneState state;
  final NoteView view;
  final ScrollController? scroll;

  @override
  ConsumerState<NoteSidePanel> createState() => _NoteSidePanelState();
}

class _NoteSidePanelState extends ConsumerState<NoteSidePanel> {
  String _tab = 'outline';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final v = ref.watch(noteViewsProvider.select((all) => all.where((x) => x.id == widget.view.id).firstOrNull)) ?? widget.view;
    final sheet = widget.scroll != null;
    final tabs = [
      ('outline', tr(context, 'Outline', 'Índice')),
      ('links', tr(context, 'Links', 'Enlaces')),
      ('info', tr(context, 'Info', 'Info')),
      ('history', tr(context, 'History', 'Historial')),
    ];
    return ColoredBox(
      color: theme.colorScheme.surface,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 6, 4),
          child: Row(children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  for (final (id, label) in tabs) Padding(padding: const EdgeInsets.only(right: 4), child: PrismChip(label: label, selected: _tab == id, onTap: () => setState(() => _tab = id))),
                ]),
              ),
            ),
            PrismIconButton(icon: PhosphorIcons.x(), size: 32, tooltip: tr(context, 'Close panel', 'Cerrar panel'), onPressed: sheet ? () => Navigator.pop(context) : widget.state.togglePanel),
          ]),
        ),
        Expanded(
          child: ListView(
            controller: widget.scroll,
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 32),
            children: switchIn(_tab, switch (_tab) {
              'links' => _links(context, v),
              'info' => _info(context, v),
              'history' => _history(context, v),
              _ => _outline(context),
            }),
          ),
        ),
      ]),
    );
  }

  List<Widget> _outline(BuildContext context) {
    final s = widget.state;
    final heads = outlineOf(s._blocks);
    final theme = Theme.of(context);
    if (heads.isEmpty) {
      return [Padding(padding: const EdgeInsets.all(8), child: Text(tr(context, 'Headings you add appear here so you can jump to them.', 'Los títulos que añadas aparecen aquí para saltar a ellos.'), style: theme.textTheme.bodySmall))];
    }
    final minLevel = heads.map((h) => h.$1).reduce((a, b) => a < b ? a : b);
    return [
      for (final (level, text, index) in heads)
        Padding(
          padding: EdgeInsets.only(left: 12.0 * (level - minLevel)),
          child: StudioRow(
            dense: true,
            title: inlinePlain(text).isEmpty ? '—' : inlinePlain(text),
            onTap: () {
              if (widget.scroll != null) Navigator.pop(context);
              s.jumpToBlock(index);
            },
          ),
        ),
    ];
  }

  List<Widget> _links(BuildContext context, NoteView v) {
    final all = ref.watch(noteViewsProvider);
    final theme = Theme.of(context);
    final back = backlinksTo(all, v);
    final out = [for (final t in v.links) (t, resolveLink(all, t))];
    final related = relatedNotes(all, v).take(8).toList();
    Widget noteRow(NoteView n) => StudioRow(
      dense: true,
      title: n.title.isEmpty ? tr(context, 'Untitled', 'Sin título') : n.title,
      leading: Icon(noteTypeIcon(n.type), size: 18),
      onTap: () => widget.state._openOther(n.id),
    );
    Widget empty(String en, String es) => Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 4), child: Text(tr(context, en, es), style: theme.textTheme.bodySmall));
    final showMap = ref.watch(studioSettingsProvider).relationshipMap;
    return [
      StudioLabel(tr(context, 'Linked from (${back.length})', 'Enlazada desde (${back.length})')),
      if (back.isEmpty) empty('No other note links here yet. Type [[${v.title}]] in a note to link it.', 'Ninguna nota enlaza aquí. Escribe [[${v.title}]] en otra nota para enlazarla.'),
      for (final n in back) noteRow(n),
      StudioLabel(tr(context, 'Links in this note (${out.length})', 'Enlaces en esta nota (${out.length})')),
      if (out.isEmpty) empty('Type [[ and a note title to link another note.', 'Escribe [[ y un título para enlazar otra nota.'),
      for (final (t, n) in out)
        n != null
            ? noteRow(n)
            : StudioRow(dense: true, title: t, subtitle: tr(context, 'No note yet. Tap to create it.', 'Aún no existe. Toca para crearla.'), leading: Icon(PhosphorIcons.plusCircle(), size: 18), onTap: () => widget.state.openWikiLink(t)),
      StudioLabel(tr(context, 'Related notes', 'Notas relacionadas')),
      if (related.isEmpty) empty('Notes that share tags, a notebook or links show up here.', 'Aquí aparecen notas con etiquetas, cuaderno o enlaces en común.'),
      for (final n in related) noteRow(n),
      if (showMap && (back.isNotEmpty || out.any((o) => o.$2 != null))) ...[
        StudioLabel(tr(context, 'Relationship map', 'Mapa de relaciones')),
        SizedBox(height: 220, child: _LinkMap(center: v, around: {...back, for (final o in out) ?o.$2}.toList(), onOpen: widget.state._openOther)),
      ],
      RelatedRecordsSection(self: RecordRef('note', v.id)),
    ];
  }

  List<Widget> _info(BuildContext context, NoteView v) {
    final theme = Theme.of(context);
    final members = watchMembers(ref);
    final plain = blocksToMarkdown(widget.state._blocks);
    final words = RegExp(r"[\p{L}\p{N}']+", unicode: true).allMatches(inlinePlain(plain)).length;
    final loc = context.dateLocale;
    Widget row(String k, String val) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 110, child: Text(k, style: theme.textTheme.bodySmall)),
        Expanded(child: Text(val, style: theme.textTheme.bodyMedium)),
      ]),
    );
    final f = DateFormat.yMMMd(loc).add_jm();
    return [
      row(tr(context, 'Type', 'Tipo'), noteTypeName(context, v.type)),
      row(tr(context, 'Created', 'Creada'), f.format(v.note.createdAt)),
      row(tr(context, 'Modified', 'Modificada'), f.format(v.note.modifiedAt)),
      row(tr(context, 'Author', 'Autor'), members[v.note.memberId]?.name ?? tr(context, 'Unassigned', 'Sin asignar')),
      row(tr(context, 'Last edited by', 'Última edición'), members[v.lastEditor]?.name ?? '—'),
      if (v.group != null) row(tr(context, 'Group', 'Grupo'), v.group!),
      row(tr(context, 'Visibility', 'Visibilidad'), v.isPrivate ? tr(context, 'Hidden from previews', 'Oculta en vistas previas') : (v.shared ? tr(context, 'Shared with the system', 'Compartida con el sistema') : tr(context, 'Personal', 'Personal'))),
      row(tr(context, 'Words', 'Palabras'), '$words'),
      row(tr(context, 'Reading time', 'Lectura'), tr(context, '${(words / 220).ceil()} min', '${(words / 220).ceil()} min')),
      row(tr(context, 'Blocks', 'Bloques'), '${widget.state._blocks.length}'),
      if (v.checklist.any) row(tr(context, 'Checklist', 'Lista'), '${v.checklist.done}/${v.checklist.total}'),
      const SizedBox(height: 8),
      PrismButton(label: tr(context, 'Authors & visibility', 'Autoría y visibilidad'), icon: PhosphorIcons.usersThree(), onPressed: () => editNoteAuthorsSheet(context, ref, v)),
      if (v.contributions.isNotEmpty) ...[
        StudioLabel(tr(context, 'Contributors', 'Colaboradores')),
        for (final (m, at) in v.contributions.reversed.take(20))
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Row(children: [
              MemberDot(members[m], size: 18),
              const SizedBox(width: 8),
              Expanded(child: Text(members[m]?.name ?? tr(context, 'Unknown', 'Desconocido'))),
              Text(relTime(context, at), style: theme.textTheme.bodySmall),
            ]),
          ),
      ],
    ];
  }

  List<Widget> _history(BuildContext context, NoteView v) {
    final theme = Theme.of(context);
    final versions = ref.watch(noteVersionsProvider(v.id));
    final members = watchMembers(ref);
    if (versions.isEmpty) {
      return [Padding(padding: const EdgeInsets.all(8), child: Text(tr(context, 'Earlier versions are saved as you write (at most every 10 minutes) and before big changes.', 'Las versiones anteriores se guardan mientras escribes (como mucho cada 10 minutos) y antes de cambios grandes.'), style: theme.textTheme.bodySmall))];
    }
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
        child: Text(tr(context, 'Restoring a version saves the current text as a version first.', 'Al restaurar una versión, el texto actual se guarda antes como versión.'), style: theme.textTheme.bodySmall),
      ),
      for (final r in versions)
        StudioRow(
          dense: true,
          title: DateFormat.yMMMd(context.dateLocale).add_jm().format(r.createdAt),
          subtitle: [
            if (r.str('reason') != null) _reasonLabel(context, r.str('reason')!),
            if (members[r.str('recordedBy')] != null) members[r.str('recordedBy')]!.name,
            notePreview(r.body ?? '', max: 70),
          ].join(' · '),
          leading: Icon(PhosphorIcons.clockCounterClockwise(), size: 18),
          onTap: () => _previewVersion(context, v, r),
        ),
    ];
  }

  String _reasonLabel(BuildContext context, String r) => switch (r) {
    'autosave' => tr(context, 'While writing', 'Al escribir'),
    'conflict-mine' => tr(context, 'Your version (conflict)', 'Tu versión (conflicto)'),
    'conflict-theirs' => tr(context, 'Other version (conflict)', 'Otra versión (conflicto)'),
    'restore' => tr(context, 'Before restoring', 'Antes de restaurar'),
    'convert' => tr(context, 'Before converting', 'Antes de convertir'),
    'block-move' => tr(context, 'Before a block was added', 'Antes de añadir un bloque'),
    _ => tr(context, 'Saved', 'Guardada'),
  };

  Future<void> _previewVersion(BuildContext context, NoteView v, TrackerRecord r) async {
    final restore = await PrismSheet.showFullScreen<bool>(
      context: context,
      builder: (ctx, scroll) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
          child: Row(children: [
            Expanded(child: Text(DateFormat.yMMMd(ctx.dateLocale).add_jm().format(r.createdAt), style: Theme.of(ctx).textTheme.titleMedium)),
            PrismButton(label: tr(ctx, 'Restore this version', 'Restaurar esta versión'), tone: PrismButtonTone.filled, density: PrismControlDensity.compact, onPressed: () => Navigator.pop(ctx, true)),
            PrismIconButton(icon: PhosphorIcons.x(), tooltip: tr(ctx, 'Close', 'Cerrar'), onPressed: () => Navigator.pop(ctx)),
          ]),
        ),
        Expanded(
          child: ListView(controller: scroll, padding: const EdgeInsets.all(16), children: [
            Text(r.title, style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 12),
            PrismMarkdownText(data: r.body ?? ''),
          ]),
        ),
      ]),
    );
    if (restore != true || !mounted) return;
    final s = widget.state;
    // Save what's on screen first so nothing typed is lost.
    s._flush();
    await ref.read(noteActionsProvider).restoreVersion(v.note, r);
  }
}

/// Notes that share tags, notebook or links with [v], best first.
List<NoteView> relatedNotes(List<NoteView> all, NoteView v) {
  final tags = allTagsOf(v);
  final links = {for (final l in v.links) l.toLowerCase()};
  final title = v.title.toLowerCase().trim();
  final scored = <(NoteView, int)>[];
  for (final n in all) {
    if (n.id == v.id || n.inTrash) continue;
    var s = 0;
    s += allTagsOf(n).intersection(tags).length * 3;
    if (v.notebook != null && n.notebook == v.notebook) s += 1;
    if (links.contains(n.title.toLowerCase().trim())) s += 2;
    if (title.isNotEmpty && n.links.any((l) => l.toLowerCase() == title)) s += 2;
    if (v.note.memberId != null && n.note.memberId == v.note.memberId) s += 1;
    if (s >= 2) scored.add((n, s));
  }
  scored.sort((a, b) => b.$2 != a.$2 ? b.$2.compareTo(a.$2) : b.$1.updated.compareTo(a.$1.updated));
  return [for (final x in scored) x.$1];
}

/// A small radial map of the notes linked to and from [center].
class _LinkMap extends StatelessWidget {
  const _LinkMap({required this.center, required this.around, required this.onOpen});
  final NoteView center;
  final List<NoteView> around;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final shown = around.take(10).toList();
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth, h = c.maxHeight;
      final cx = w / 2, cy = h / 2;
      final r = (w < h ? w : h) / 2 - 34;
      final pts = [
        for (var i = 0; i < shown.length; i++)
          Offset(cx + r * math.cos(2 * math.pi * i / shown.length - math.pi / 2), cy + r * math.sin(2 * math.pi * i / shown.length - math.pi / 2)),
      ];
      Widget node(NoteView n, Offset p, {bool main = false}) => Positioned(
        left: (p.dx - 50).clamp(0, w - 100),
        top: p.dy - 14,
        width: 100,
        child: Semantics(
          button: !main,
          child: GestureDetector(
            onTap: main ? null : () => onOpen(n.id),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              decoration: BoxDecoration(color: main ? cs.primaryContainer : cs.surfaceContainerHigh, borderRadius: BorderRadius.circular(8), border: Border.all(color: main ? cs.primary : cs.outlineVariant)),
              child: Text(n.title.isEmpty ? '…' : n.title, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: Theme.of(context).textTheme.labelSmall),
            ),
          ),
        ),
      );
      return Stack(children: [
        Positioned.fill(child: CustomPaint(painter: _MapLines(Offset(cx, cy), pts, cs.outline.withValues(alpha: 0.5)))),
        for (var i = 0; i < shown.length; i++) node(shown[i], pts[i]),
        node(center, Offset(cx, cy), main: true),
      ]);
    });
  }
}

class _MapLines extends CustomPainter {
  _MapLines(this.c, this.pts, this.color);
  final Offset c;
  final List<Offset> pts;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1.2;
    for (final o in pts) {
      canvas.drawLine(c, o, p);
    }
  }

  @override
  bool shouldRepaint(_MapLines old) => old.pts != pts || old.color != color;
}
