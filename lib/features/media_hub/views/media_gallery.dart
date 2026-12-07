import 'package:prism_plurality/features/media_hub/media_data.dart';
import 'package:prism_plurality/features/media_hub/views/media_widgets.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Selection state shared by galleries and the bulk action bar.
class MediaSelection extends ChangeNotifier {
  final Set<String> _srcs = {};
  bool _active = false;

  bool get active => _active;
  Set<String> get srcs => _srcs;
  int get count => _srcs.length;
  bool contains(String s) => _srcs.contains(s);

  void start([String? first]) {
    _active = true;
    if (first != null) _srcs.add(first);
    notifyListeners();
  }

  void toggle(String s) {
    _srcs.contains(s) ? _srcs.remove(s) : _srcs.add(s);
    notifyListeners();
  }

  void selectAll(Iterable<String> all) {
    _srcs.addAll(all);
    notifyListeners();
  }

  void clear() {
    _srcs.clear();
    _active = false;
    notifyListeners();
  }
}

/// A gallery of entries as slivers, in any [GalleryMode]. Only visible tiles
/// are built (grids and lists are lazy), and thumbnails decode at tile size.
class MediaGallerySliver extends StatelessWidget {
  const MediaGallerySliver({
    super.key,
    required this.entries,
    required this.settings,
    required this.selection,
    required this.onOpen,
    this.mode,
    this.reorderable = false,
    this.onReorder,
  });

  final List<MediaEntry> entries;
  final MediaHubSettings settings;
  final MediaSelection selection;
  final void Function(MediaEntry) onOpen;
  final GalleryMode? mode;
  final bool reorderable;
  final void Function(List<String>)? onReorder;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
          child: EmptyState(
            icon: Icon(AppIcons.navMedia),
            title: tr(context, 'Nothing here yet', 'Aún no hay nada'),
            subtitle: tr(
              context,
              'Add photos, videos, audio or files with the + button.',
              'Añade fotos, videos, audio o archivos con el botón +.',
            ),
          ),
        ),
      );
    }
    return ListenableBuilder(
      listenable: selection,
      builder: (context, _) => _build(context, mode ?? settings.mode),
    );
  }

  void _tap(MediaEntry e) =>
      selection.active ? selection.toggle(e.src) : onOpen(e);
  void _long(MediaEntry e) =>
      selection.active ? selection.toggle(e.src) : selection.start(e.src);

  Widget _tile(
    MediaEntry e,
    double size,
    double radius, {
    bool names = false,
  }) => MediaTile(
    entry: e,
    size: size,
    radius: radius,
    selecting: selection.active,
    selected: selection.contains(e.src),
    showName: names || settings.showNames,
    showBadges: settings.showBadges,
    onTap: () => _tap(e),
    onLongPress: () => _long(e),
  );

  Widget _grid(
    double extent,
    double spacing,
    double radius, {
    double ratio = 1,
  }) {
    final names = settings.showNames;
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      sliver: SliverGrid(
        gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: extent,
          mainAxisSpacing: spacing,
          crossAxisSpacing: spacing,
          childAspectRatio: names ? ratio * 0.82 : ratio,
        ),
        delegate: SliverChildBuilderDelegate(
          (c, i) => _tile(entries[i], extent, radius),
          childCount: entries.length,
        ),
      ),
    );
  }

  Widget _build(BuildContext context, GalleryMode m) {
    final s = settings;
    switch (m) {
      case GalleryMode.standard:
      case GalleryMode.albums:
      case GalleryMode.folders:
        return _grid(s.thumb, s.spacing, s.radius);
      case GalleryMode.compact:
        return _grid(s.thumb * 0.62, 2, s.radius * 0.4);
      case GalleryMode.large:
        return SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          sliver: SliverList.separated(
            itemCount: entries.length,
            separatorBuilder: (_, _) => SizedBox(height: s.spacing * 2),
            itemBuilder: (c, i) {
              final e = entries[i];
              return AspectRatio(
                aspectRatio: e.isVisual ? e.aspect.clamp(0.6, 2.2) : 2.2,
                child: _tile(e, MediaQuery.sizeOf(c).width, s.radius),
              );
            },
          ),
        );
      case GalleryMode.masonry:
        return _masonry(context);
      case GalleryMode.list:
        if (reorderable && onReorder != null) return _reorderList(context);
        return SliverList.builder(
          itemCount: entries.length,
          itemBuilder: (c, i) => _row(c, entries[i]),
        );
      case GalleryMode.timeline:
        return _timeline(context);
    }
  }

  Widget _row(BuildContext context, MediaEntry e, {Widget? trailing}) {
    final theme = Theme.of(context);
    final sel = selection.contains(e.src);
    return PrismListRow(
      leading: SizedBox(
        width: 52,
        height: 52,
        child: MediaThumb(entry: e, size: 52, radius: 8, showType: false),
      ),
      title: Text(e.displayName, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        [
          e.cls.label(isSpanish(context)),
          if (e.sizeBytes > 0) formatBytes(e.sizeBytes),
          if (e.width > 0) '${e.width}×${e.height}',
          _date(e.addedAt),
        ].join(' · '),
        style: theme.textTheme.bodySmall,
      ),
      trailing:
          trailing ??
          (selection.active
              ? Icon(
                  sel ? Icons.check_circle : Icons.radio_button_unchecked,
                  color: sel ? theme.colorScheme.primary : null,
                )
              : (e.favorite ? const Icon(Icons.favorite, size: 18) : null)),
      onTap: () => _tap(e),
      onLongPress: () => _long(e),
    );
  }

  Widget _reorderList(BuildContext context) {
    return SliverReorderableList(
      itemCount: entries.length,
      onReorder: (a, b) {
        final list = [for (final e in entries) e.src];
        if (b > a) b--;
        list.insert(b, list.removeAt(a));
        onReorder!(list);
      },
      itemBuilder: (c, i) => Material(
        key: ValueKey(entries[i].src),
        type: MaterialType.transparency,
        child: _row(
          c,
          entries[i],
          trailing: ReorderableDragStartListener(
            index: i,
            child: const Padding(
              padding: EdgeInsets.all(8),
              child: Icon(Icons.drag_handle),
            ),
          ),
        ),
      ),
    );
  }

  Widget _masonry(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width - 24;
    final cols = (width / settings.thumb).floor().clamp(2, 6);
    final colW = (width - settings.spacing * (cols - 1)) / cols;
    // Lay out in blocks of cols×4 so the list stays lazy.
    final per = cols * 4;
    final blocks = (entries.length / per).ceil();
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      sliver: SliverList.builder(
        itemCount: blocks,
        itemBuilder: (c, b) {
          final slice = entries.skip(b * per).take(per).toList();
          final columns = List.generate(cols, (_) => <MediaEntry>[]);
          final heights = List.filled(cols, 0.0);
          for (final e in slice) {
            var k = 0;
            for (var j = 1; j < cols; j++) {
              if (heights[j] < heights[k]) k = j;
            }
            columns[k].add(e);
            heights[k] += colW / (e.isVisual ? e.aspect.clamp(0.5, 2.0) : 1.4);
          }
          return Padding(
            padding: EdgeInsets.only(bottom: settings.spacing),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var j = 0; j < cols; j++) ...[
                  if (j > 0) SizedBox(width: settings.spacing),
                  SizedBox(
                    width: colW,
                    child: Column(
                      children: [
                        for (final e in columns[j])
                          Padding(
                            padding: EdgeInsets.only(bottom: settings.spacing),
                            child: SizedBox(
                              height:
                                  colW /
                                  (e.isVisual ? e.aspect.clamp(0.5, 2.0) : 1.4),
                              child: _tile(e, colW, settings.radius),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _timeline(BuildContext context) {
    final groups = <String, List<MediaEntry>>{};
    for (final e in entries) {
      final d = e.addedAt;
      (groups['${d.year}-${d.month.toString().padLeft(2, '0')}'] ??= []).add(e);
    }
    final keys = groups.keys.toList()..sort((a, b) => b.compareTo(a));
    final theme = Theme.of(context);
    final loc = MaterialLocalizations.of(context);
    return SliverList.builder(
      itemCount: keys.length,
      itemBuilder: (c, i) {
        final k = keys[i];
        final list = groups[k]!;
        final parts = k.split('-');
        final label = loc.formatMonthYear(
          DateTime(int.parse(parts[0]), int.parse(parts[1])),
        );
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(label, style: theme.textTheme.titleSmall),
                  const SizedBox(width: 8),
                  Text('${list.length}', style: theme.textTheme.bodySmall),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: settings.spacing,
                runSpacing: settings.spacing,
                children: [
                  for (final e in list)
                    SizedBox(
                      width: settings.thumb * 0.8,
                      height: settings.thumb * 0.8,
                      child: _tile(e, settings.thumb * 0.8, settings.radius),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  static String _date(DateTime d) => d.millisecondsSinceEpoch == 0
      ? ''
      : '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

/// A horizontal shelf of large thumbnails with a title.
class MediaShelf extends StatelessWidget {
  const MediaShelf({
    super.key,
    required this.title,
    required this.entries,
    required this.onOpen,
    this.onSeeAll,
    this.height = 132,
    this.radius = 14,
    this.icon,
  });

  final String title;
  final List<MediaEntry> entries;
  final void Function(MediaEntry) onOpen;
  final VoidCallback? onSeeAll;
  final double height;
  final double radius;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
          child: Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: theme.colorScheme.primary),
                const SizedBox(width: 6),
              ],
              Expanded(child: Text(title, style: theme.textTheme.titleMedium)),
              if (onSeeAll != null)
                PrismButton(
                  label: tr(context, 'See all', 'Ver todo'),
                  density: PrismControlDensity.compact,
                  onPressed: onSeeAll!,
                ),
            ],
          ),
        ),
        SizedBox(
          height: height,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: entries.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (c, i) {
              final e = entries[i];
              final w = e.isVisual
                  ? (height * e.aspect).clamp(height * 0.6, height * 1.6)
                  : height;
              return GestureDetector(
                onTap: () => onOpen(e),
                child: SizedBox(
                  width: w,
                  child: MediaThumb(entry: e, size: w, radius: radius),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
