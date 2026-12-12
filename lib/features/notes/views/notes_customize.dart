part of 'notes_workspace.dart';

Widget _sliderRow(BuildContext context, String label, double value, double min, double max, ValueChanged<double> onChanged, {int? divisions, String Function(double)? fmt}) {
  final theme = Theme.of(context);
  return Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Row(children: [
      SizedBox(width: 120, child: Text(label, style: theme.textTheme.bodyMedium)),
      Expanded(child: Slider(value: value.clamp(min, max), min: min, max: max, divisions: divisions, label: fmt?.call(value) ?? value.toStringAsFixed(0), onChanged: onChanged)),
      SizedBox(width: 44, child: Text(fmt?.call(value) ?? value.toStringAsFixed(0), textAlign: TextAlign.end, style: theme.textTheme.labelMedium)),
    ]),
  );
}

Widget _sheetTop(BuildContext ctx, String title, {List<Widget> actions = const []}) => Padding(
  padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
  child: Row(children: [
    Expanded(child: Text(title, style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
    ...actions,
    PrismIconButton(icon: PhosphorIcons.x(), tooltip: tr(ctx, 'Close', 'Cerrar'), onPressed: () => Navigator.pop(ctx)),
  ]),
);

// ─────────────────────────────── Layout ───────────────────────────────

String layoutDescription(BuildContext context, String l) => switch (l) {
  StudioLayout.masonry => tr(context, 'Staggered cards of different heights', 'Tarjetas escalonadas de distintas alturas'),
  StudioLayout.compactMasonry => tr(context, 'Smaller staggered cards, more per row', 'Tarjetas escalonadas más pequeñas'),
  StudioLayout.grid => tr(context, 'Cards all the same size', 'Tarjetas del mismo tamaño'),
  StudioLayout.list => tr(context, 'Rows with a preview', 'Filas con vista previa'),
  StudioLayout.minimal => tr(context, 'One line per note', 'Una línea por nota'),
  StudioLayout.notebook => tr(context, 'Grouped by notebook', 'Agrupadas por cuaderno'),
  StudioLayout.sticky => tr(context, 'Colourful sticky notes, slightly tilted', 'Notas adhesivas de colores'),
  StudioLayout.timeline => tr(context, 'By day, newest first', 'Por día, las más nuevas primero'),
  StudioLayout.board => tr(context, 'Columns by notebook; drag to move', 'Columnas por cuaderno; arrastra para mover'),
  _ => '',
};

/// The grid button: choose a layout and how cards look.
Future<void> showLayoutSheet(BuildContext context, WidgetRef ref, String place) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => Consumer(builder: (ctx, ref, _) {
    final s = ref.watch(studioSettingsProvider);
    final p = s.cards;
    final studio = ref.read(studioActionsProvider);
    final current = s.layoutFor(place);
    final theme = Theme.of(ctx);
    final cs = theme.colorScheme;
    void setCards(NoteCardPrefs n) => unawaited(studio.updateSettings({'cards': n.toJson()}));
    Widget chips<T>(List<(T, String)> items, T value, void Function(T) on) => Wrap(spacing: 6, runSpacing: 6, children: [for (final (v, l) in items) PrismChip(label: l, selected: v == value, onTap: () => on(v))]);
    return Column(children: [
      _sheetTop(ctx, tr(ctx, 'Layout', 'Diseño'), actions: [
        PrismButton(label: tr(ctx, 'Reset', 'Restablecer'), tone: PrismButtonTone.subtle, density: PrismControlDensity.compact, onPressed: () => studio.updateSettings({'cards': null})),
      ]),
      Expanded(
        child: ListView(controller: scroll, padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
          LayoutBuilder(builder: (context, c) {
            final cols = c.maxWidth > 560 ? 3 : 2;
            final w = (c.maxWidth - (cols - 1) * 8) / cols;
            return Wrap(spacing: 8, runSpacing: 8, children: [
              for (final l in StudioLayout.values)
                SizedBox(
                  width: w,
                  child: Material(
                    color: l == current ? cs.primary.withValues(alpha: 0.14) : cs.surfaceContainerHigh,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: l == current ? cs.primary : cs.outlineVariant.withValues(alpha: 0.5), width: l == current ? 1.5 : 1)),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => ref.read(noteActionsProvider).rememberLayout(place, l),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            Icon(layoutIcon(l), size: 20, color: l == current ? cs.primary : cs.onSurfaceVariant),
                            const Spacer(),
                            if (l == s.defaultLayout) Text(tr(ctx, 'Default', 'Predet.'), style: theme.textTheme.labelSmall?.copyWith(color: cs.primary)),
                          ]),
                          const SizedBox(height: 8),
                          Text(layoutName(ctx, l), style: theme.textTheme.titleSmall),
                          Text(layoutDescription(ctx, l), maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
                        ]),
                      ),
                    ),
                  ),
                ),
            ]);
          }),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: PrismButton(
              onPressed: () => studio.updateSettings({'defaultLayout': current}),
              icon: PhosphorIcons.pushPinSimple(),
              tone: PrismButtonTone.subtle,
              density: PrismControlDensity.compact,
              label: tr(ctx, 'Use ${layoutName(ctx, current)} wherever I haven\'t chosen', 'Usar ${layoutName(ctx, current)} donde no haya elegido'),
            ),
          ),
          StudioLabel(tr(ctx, 'Columns', 'Columnas')),
          chips<int>([(0, tr(ctx, 'Auto', 'Auto')), for (var i = 1; i <= 6; i++) (i, '$i')], p.columns, (v) => setCards(p.copyWith(columns: v))),
          Padding(padding: const EdgeInsets.only(top: 4), child: Text(tr(ctx, 'Fewer columns are used when the screen is too narrow.', 'Se usan menos columnas si la pantalla es estrecha.'), style: theme.textTheme.bodySmall)),
          StudioLabel(tr(ctx, 'Density', 'Densidad')),
          chips<String>([('compact', tr(ctx, 'Compact', 'Compacta')), ('comfortable', tr(ctx, 'Comfortable', 'Cómoda')), ('cozy', tr(ctx, 'Roomy', 'Amplia'))], p.density, (v) => setCards(p.copyWith(density: v))),
          StudioLabel(tr(ctx, 'Title size', 'Tamaño del título')),
          chips<String>([('s', tr(ctx, 'Small', 'Pequeño')), ('m', tr(ctx, 'Medium', 'Mediano')), ('l', tr(ctx, 'Large', 'Grande'))], p.titleSize, (v) => setCards(p.copyWith(titleSize: v))),
          StudioLabel(tr(ctx, 'Sizes', 'Tamaños')),
          _sliderRow(ctx, tr(ctx, 'Spacing', 'Espaciado'), p.gap, 4, 24, (v) => setCards(p.copyWith(gap: v.roundToDouble())), divisions: 20),
          _sliderRow(ctx, tr(ctx, 'Padding', 'Relleno'), p.padding, 8, 24, (v) => setCards(p.copyWith(padding: v.roundToDouble())), divisions: 16),
          _sliderRow(ctx, tr(ctx, 'Corners', 'Esquinas'), p.radius, 4, 28, (v) => setCards(p.copyWith(radius: v.roundToDouble())), divisions: 24),
          _sliderRow(ctx, tr(ctx, 'Preview lines', 'Líneas de vista previa'), p.previewLines.toDouble(), 1, 12, (v) => setCards(p.copyWith(previewLines: v.round())), divisions: 11),
          StudioLabel(tr(ctx, 'Show on cards', 'Mostrar en tarjetas')),
          PrismSwitchRow(title: tr(ctx, 'Details row', 'Fila de detalles'), subtitle: tr(ctx, 'Date, tags, attachments and author', 'Fecha, etiquetas, adjuntos y autor'), value: p.showMeta, onChanged: (v) => setCards(p.copyWith(showMeta: v))),
          PrismSwitchRow(title: tr(ctx, 'Dates', 'Fechas'), value: p.showDate, onChanged: (v) => setCards(p.copyWith(showDate: v))),
          PrismSwitchRow(title: tr(ctx, 'Tags', 'Etiquetas'), value: p.showTags, onChanged: (v) => setCards(p.copyWith(showTags: v))),
          PrismSwitchRow(title: tr(ctx, 'Author avatars', 'Avatares de autor'), value: p.showAvatar, onChanged: (v) => setCards(p.copyWith(showAvatar: v))),
          PrismSwitchRow(title: tr(ctx, 'Checklists', 'Listas'), subtitle: tr(ctx, 'Tick items right on the card', 'Marca elementos en la tarjeta'), value: p.showChecklist, onChanged: (v) => setCards(p.copyWith(showChecklist: v))),
          PrismSwitchRow(title: tr(ctx, 'Images, audio, links and files', 'Imágenes, audio, enlaces y archivos'), value: p.showAttachments, onChanged: (v) => setCards(p.copyWith(showAttachments: v))),
          PrismSwitchRow(title: tr(ctx, 'Background illustrations', 'Ilustraciones de fondo'), subtitle: tr(ctx, 'Turn off to keep the same layout with plain cards', 'Desactívalo para tarjetas lisas con el mismo diseño'), value: s.decorations, onChanged: (v) => studio.updateSettings({'decorations': v})),
          PrismSwitchRow(title: tr(ctx, 'Moon and clouds by the heading', 'Luna y nubes junto al título'), value: s.headerArt && s.decorations, onChanged: (v) => studio.updateSettings({'headerArt': v, if (v) 'decorations': true})),
        ]),
      ),
    ]);
  }),
);

// ─────────────────────────────── Appearance ───────────────────────────────

/// Edits the look of one or more notes' cards.
Future<void> showAppearanceEditor(BuildContext context, WidgetRef ref, List<NoteView> notes) async {
  if (notes.isEmpty) return;
  final result = await PrismSheet.showFullScreen<CardLook>(
    context: context,
    builder: (ctx, scroll) => _AppearanceEditor(initial: notes.length == 1 ? notes.first.look : const CardLook(), count: notes.length, title: notes.length == 1 ? notes.first.title : '', scroll: scroll),
  );
  if (result == null) return;
  await ref.read(studioActionsProvider).bulkMeta(notes.map((v) => v.id), {CardLook.key: result.isEmpty ? null : result.toJson()});
}

class _AppearanceEditor extends ConsumerStatefulWidget {
  const _AppearanceEditor({required this.initial, required this.count, required this.title, required this.scroll});
  final CardLook initial;
  final int count;
  final String title;
  final ScrollController scroll;

  @override
  ConsumerState<_AppearanceEditor> createState() => _AppearanceEditorState();
}

class _AppearanceEditorState extends ConsumerState<_AppearanceEditor> {
  late CardLook _look = widget.initial;
  String _cat = NoteArtCategory.celestial;

  @override
  void initState() {
    super.initState();
    final p = noteArtPreset(_look.preset);
    if (p != null) _cat = p.category;
  }

  void _set(CardLook l) => setState(() => _look = l);

  Future<void> _pickColor(String label, int? current, void Function(int?) on) async {
    final hex = await showPrismColorPickerDialog(context: context, initialColor: current == null ? Theme.of(context).colorScheme.primary : Color(current), title: label);
    if (hex == null || !mounted) return;
    on(AppColors.fromHex(hex).toARGB32());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final es = isEs(context);
    final r = ResolvedLook.of(theme, _look);
    final presets = noteArtPresets.where((p) => p.category == _cat).toList();
    Widget colorRow(String label, int? value, void Function(int?) on) => StudioRow(
      dense: true,
      title: label,
      leading: Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(color: value == null ? null : Color(value), shape: BoxShape.circle, border: Border.all(color: cs.outlineVariant)),
        child: value == null ? Icon(PhosphorIcons.prohibit(), size: 14, color: cs.onSurfaceVariant) : null,
      ),
      trailing: value == null ? null : PrismIconButton(icon: PhosphorIcons.x(), size: 30, iconSize: 14, tooltip: tr(context, 'Clear', 'Quitar'), onPressed: () => on(null)),
      onTap: () => _pickColor(label, value, on),
    );
    return Column(children: [
      _sheetTop(context, widget.count == 1 ? tr(context, 'Card appearance', 'Apariencia de la tarjeta') : tr(context, 'Appearance of ${widget.count} notes', 'Apariencia de ${widget.count} notas'), actions: [
        PrismButton(label: tr(context, 'Plain', 'Lisa'), tone: PrismButtonTone.subtle, density: PrismControlDensity.compact, onPressed: () => _set(const CardLook())),
        const SizedBox(width: 4),
        PrismButton(label: tr(context, 'Save', 'Guardar'), tone: PrismButtonTone.filled, density: PrismControlDensity.compact, onPressed: () => Navigator.pop(context, _look)),
        const SizedBox(width: 4),
      ]),
      // Live preview.
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: SizedBox(
          height: 130,
          child: NoteCardSurface(
            look: r,
            radius: 16,
            seed: 11,
            imageBuilder: (src) => NoteMedia(src: src, fit: BoxFit.cover),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(widget.title.isEmpty ? tr(context, 'Your note', 'Tu nota') : widget.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleMedium?.copyWith(color: r.text, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Text(tr(context, 'This is how the text on the card will read.', 'Así se leerá el texto en la tarjeta.'), style: theme.textTheme.bodySmall?.copyWith(color: r.subtle)),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(color: r.accent.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(8)),
                  child: Text(tr(context, 'tag', 'etiqueta'), style: theme.textTheme.labelSmall?.copyWith(color: r.accent)),
                ),
              ]),
            ),
          ),
        ),
      ),
      Expanded(
        child: ListView(controller: widget.scroll, padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
          StudioLabel(tr(context, 'Backgrounds (${noteArtPresets.length})', 'Fondos (${noteArtPresets.length})')),
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: NoteArtCategory.values.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (_, i) {
                final c = NoteArtCategory.values[i];
                return PrismChip(label: NoteArtCategory.label(c, es: es), selected: c == _cat, onTap: () => setState(() => _cat = c));
              },
            ),
          ),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _SwatchButton(
              selected: _look.preset == null,
              label: tr(context, 'None', 'Ninguno'),
              onTap: () => _set(_look.copyWith(preset: null)),
              child: Container(width: 96, height: 72, decoration: BoxDecoration(color: cs.surfaceContainerHigh, borderRadius: BorderRadius.circular(12)), child: Icon(PhosphorIcons.prohibit(), color: cs.onSurfaceVariant)),
            ),
            for (final p in presets)
              _SwatchButton(selected: _look.preset == p.id, label: p.name(es: es), onTap: () => _set(_look.copyWith(preset: p.id)), child: NoteArtSwatch(preset: p, adaptive: _look.adaptive)),
          ]),
          const SizedBox(height: 8),
          PrismSwitchRow(title: tr(context, 'Use my theme\'s colours', 'Usar los colores de mi tema'), subtitle: tr(context, 'The illustration follows your theme and accent', 'La ilustración sigue tu tema y acento'), value: _look.adaptive, onChanged: (v) => _set(_look.copyWith(adaptive: v))),
          PrismSwitchRow(title: tr(context, 'Show the illustration', 'Mostrar la ilustración'), value: _look.decorations, onChanged: (v) => _set(_look.copyWith(decorations: v))),
          StudioLabel(tr(context, 'Your own image', 'Tu propia imagen')),
          Wrap(spacing: 8, runSpacing: 8, children: [
            PrismButton(
              label: _look.image == null ? tr(context, 'Choose an image', 'Elegir una imagen') : tr(context, 'Change image', 'Cambiar imagen'),
              icon: PhosphorIcons.image(),
              onPressed: () async {
                final id = await PrismMedia.pickImage(ref);
                if (id != null && mounted) _set(_look.copyWith(image: id));
              },
            ),
            if (_look.image != null) PrismButton(label: tr(context, 'Remove image', 'Quitar imagen'), icon: PhosphorIcons.trash(), onPressed: () => _set(_look.copyWith(image: null))),
          ]),
          if (_look.image != null) ...[
            _sliderRow(context, tr(context, 'Zoom', 'Zoom'), _look.imageScale, 1, 3, (v) => _set(_look.copyWith(imageScale: v)), fmt: (v) => '${v.toStringAsFixed(1)}×'),
            _sliderRow(context, tr(context, 'Left ↔ right', 'Izq. ↔ der.'), _look.imageX, -1, 1, (v) => _set(_look.copyWith(imageX: v)), fmt: (v) => v.toStringAsFixed(1)),
            _sliderRow(context, tr(context, 'Top ↕ bottom', 'Arriba ↕ abajo'), _look.imageY, -1, 1, (v) => _set(_look.copyWith(imageY: v)), fmt: (v) => v.toStringAsFixed(1)),
            _sliderRow(context, tr(context, 'Image opacity', 'Opacidad'), _look.imageOpacity, 0, 1, (v) => _set(_look.copyWith(imageOpacity: v)), fmt: (v) => '${(v * 100).round()}%'),
          ],
          StudioLabel(tr(context, 'Colours', 'Colores')),
          colorRow(tr(context, 'Background colour', 'Color de fondo'), _look.color, (c) => _set(_look.copyWith(color: c))),
          colorRow(tr(context, 'Text colour', 'Color del texto'), _look.text, (c) => _set(_look.copyWith(text: c))),
          colorRow(tr(context, 'Accent colour', 'Color de acento'), _look.accent, (c) => _set(_look.copyWith(accent: c))),
          colorRow(tr(context, 'Border colour', 'Color del borde'), _look.border, (c) => _set(_look.copyWith(border: c))),
          colorRow(tr(context, 'Overlay colour', 'Color de superposición'), _look.overlay, (c) => _set(_look.copyWith(overlay: c, overlayOpacity: c == null ? 0 : (_look.overlayOpacity == 0 ? 0.3 : _look.overlayOpacity)))),
          if (_look.overlay != null) _sliderRow(context, tr(context, 'Overlay', 'Superposición'), _look.overlayOpacity, 0, 0.9, (v) => _set(_look.copyWith(overlayOpacity: v)), fmt: (v) => '${(v * 100).round()}%'),
          _sliderRow(context, tr(context, 'Background opacity', 'Opacidad del fondo'), _look.opacity, 0.2, 1, (v) => _set(_look.copyWith(opacity: v)), fmt: (v) => '${(v * 100).round()}%'),
          _sliderRow(context, tr(context, 'Corners', 'Esquinas'), _look.radius ?? 16, 0, 32, (v) => _set(_look.copyWith(radius: v.roundToDouble())), divisions: 32),
        ]),
      ),
    ]);
  }
}

class _SwatchButton extends StatelessWidget {
  const _SwatchButton({required this.selected, required this.label, required this.onTap, required this.child});
  final bool selected;
  final String label;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: SizedBox(
          width: 100,
          child: Column(children: [
            Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: selected ? cs.primary : Colors.transparent, width: 2)),
              child: child,
            ),
            const SizedBox(height: 4),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.labelSmall),
          ]),
        ),
      ),
    );
  }
}

/// Picks a background preset (for the "default background" setting).
Future<String?> pickArtPreset(BuildContext context, {String? current}) => PrismSheet.showFullScreen<String>(
  context: context,
  builder: (ctx, scroll) {
    final es = isEs(ctx);
    return Column(children: [
      _sheetTop(ctx, tr(ctx, 'Default background', 'Fondo predeterminado')),
      Expanded(
        child: ListView(controller: scroll, padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
          _SwatchButton(
            selected: current == null,
            label: tr(ctx, 'None', 'Ninguno'),
            onTap: () => Navigator.pop(ctx, ''),
            child: Container(width: 96, height: 72, decoration: BoxDecoration(color: Theme.of(ctx).colorScheme.surfaceContainerHigh, borderRadius: BorderRadius.circular(12)), child: Icon(PhosphorIcons.prohibit())),
          ),
          for (final c in NoteArtCategory.values) ...[
            StudioLabel(NoteArtCategory.label(c, es: es)),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final p in noteArtPresets.where((p) => p.category == c)) _SwatchButton(selected: current == p.id, label: p.name(es: es), onTap: () => Navigator.pop(ctx, p.id), child: NoteArtSwatch(preset: p)),
            ]),
          ],
        ]),
      ),
    ]);
  },
);

// ─────────────────────────────── Categories ───────────────────────────────

Future<void> showCategoriesEditor(BuildContext context, WidgetRef ref) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => Consumer(builder: (ctx, ref, _) {
    final s = ref.watch(studioSettingsProvider);
    final es = isEs(ctx);
    final shown = s.categories;
    final order = [...shown, for (final c in NoteCategory.values) if (!shown.contains(c)) c];
    final studio = ref.read(studioActionsProvider);
    void save(List<String> list) => unawaited(studio.updateSettings({'categories': list}));
    return Column(children: [
      _sheetTop(ctx, tr(ctx, 'Categories', 'Categorías'), actions: [PrismButton(label: tr(ctx, 'Reset', 'Restablecer'), tone: PrismButtonTone.subtle, density: PrismControlDensity.compact, onPressed: () => studio.updateSettings({'categories': null}))]),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Text(tr(ctx, 'Choose which pills show under the search bar, and drag to reorder them.', 'Elige qué categorías aparecen bajo la búsqueda y arrástralas para ordenarlas.'), style: Theme.of(ctx).textTheme.bodySmall),
      ),
      Expanded(
        child: ReorderableListView.builder(
          scrollController: scroll,
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 24),
          itemCount: order.length,
          onReorderItem: (o, n) {
            final list = [...order];
            final c = list.removeAt(o);
            list.insert(n, c);
            save([for (final x in list) if (shown.contains(x)) x]);
          },
          itemBuilder: (ctx, i) {
            final c = order[i];
            final on = shown.contains(c);
            return StudioRow(
              key: ValueKey(c),
              title: NoteCategory.label(c, es: es),
              leading: Icon(categoryIcon(c)),
              trailing: Switch(
                value: on,
                onChanged: c == NoteCategory.all
                    ? null
                    : (v) => save(v ? [...shown, c] : [for (final x in shown) if (x != c) x]),
              ),
            );
          },
        ),
      ),
    ]);
  }),
);

// ─────────────────────────────── Reordering ───────────────────────────────

Future<void> showPinnedReorder(BuildContext context, WidgetRef ref, List<NoteView> pinned) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) {
    var list = [...pinned];
    return StatefulBuilder(builder: (ctx, setState) => Column(children: [
      _sheetTop(ctx, tr(ctx, 'Reorder pinned notes', 'Reordenar notas fijadas')),
      Expanded(
        child: ReorderableListView.builder(
          scrollController: scroll,
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 24),
          itemCount: list.length,
          onReorderItem: (o, n) {
            setState(() {
              final v = list.removeAt(o);
              list.insert(n, v);
            });
            list = [...list];
            unawaited(ref.read(studioActionsProvider).updateSettings({'pinOrder': [for (final v in list) v.id]}));
          },
          itemBuilder: (ctx, i) => StudioRow(key: ValueKey(list[i].id), title: list[i].title.isEmpty ? tr(ctx, 'Untitled', 'Sin título') : list[i].title, leading: Icon(PhosphorIcons.pushPin(PhosphorIconsStyle.fill), size: 18), trailing: Icon(PhosphorIcons.dotsSixVertical())),
        ),
      ),
    ]));
  },
);

Future<void> showNotebookReorder(BuildContext context, WidgetRef ref) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) {
    var list = ref.read(orderedNotebooksProvider).where((b) => !b.archived).toList();
    return StatefulBuilder(builder: (ctx, setState) => Column(children: [
      _sheetTop(ctx, tr(ctx, 'Reorder notebooks', 'Reordenar cuadernos')),
      Expanded(
        child: ReorderableListView.builder(
          scrollController: scroll,
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 24),
          itemCount: list.length,
          onReorderItem: (o, n) {
            setState(() {
              final b = list.removeAt(o);
              list.insert(n, b);
            });
            list = [...list];
            unawaited(ref.read(studioActionsProvider).reorderNotebooks(list));
          },
          itemBuilder: (ctx, i) => StudioRow(key: ValueKey(list[i].id), title: list[i].name, leading: Icon(iconFor(list[i].icon, fallback: PhosphorIcons.notebook()), color: list[i].color == null ? null : Color(list[i].color!)), trailing: Icon(PhosphorIcons.dotsSixVertical())),
        ),
      ),
    ]));
  },
);

// ─────────────────────────────── Create menu ───────────────────────────────

/// The kinds the + button can make: (id, icon, English, Spanish).
List<(String, IconData, String, String)> createKinds() => [
  ('standard', PhosphorIcons.notePencil(), 'Text note', 'Nota de texto'),
  ('checklist', PhosphorIcons.checkSquare(), 'Checklist', 'Lista de tareas'),
  ('quick', PhosphorIcons.lightning(), 'Quick thought', 'Pensamiento rápido'),
  ('photo', PhosphorIcons.image(), 'Photo note', 'Nota con foto'),
  ('audio', PhosphorIcons.microphone(), 'Audio note', 'Nota de audio'),
  ('drawing', PhosphorIcons.pencilLine(), 'Drawing', 'Dibujo'),
  ('document', PhosphorIcons.fileText(), 'Document note', 'Nota con documento'),
  ('template', PhosphorIcons.squaresFour(), 'From a template', 'Desde una plantilla'),
  ('shared', PhosphorIcons.usersThree(), 'Shared note', 'Nota compartida'),
];

Future<void> showCreateMenu(BuildContext context, WidgetRef ref, NotesWorkspaceState state) => showHubActions(
  context,
  title: tr(context, 'New', 'Nuevo'),
  actions: [for (final (id, icon, en, es) in createKinds()) HubAction(icon, tr(context, en, es), () => state.createKind(id))],
);

/// A one-of-many picker in a sheet.
Future<T?> chooseOne<T>(BuildContext context, {required String title, required List<(T, String, IconData)> options, T? current}) => PrismSheet.show<T>(
  context: context,
  title: title,
  builder: (ctx) => Flexible(
    child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(8, 0, 8, 16), children: [
      for (final (v, label, icon) in options) StudioRow(title: label, leading: Icon(icon), selected: v == current, onTap: () => Navigator.pop(ctx, v)),
    ]),
  ),
);
