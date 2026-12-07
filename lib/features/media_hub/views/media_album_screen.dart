import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/media_hub/media_data.dart';
import 'package:prism_plurality/features/media_hub/views/media_gallery.dart';
import 'package:prism_plurality/features/media_hub/views/media_item_screen.dart';
import 'package:prism_plurality/features/media_hub/views/media_library_screen.dart';
import 'package:prism_plurality/features/media_hub/views/media_ops.dart';
import 'package:prism_plurality/features/media_hub/views/media_widgets.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

Future<void> openAlbum(BuildContext context, String id) => Navigator.of(
  context,
).push(MaterialPageRoute<void>(builder: (_) => MediaAlbumScreen(albumId: id)));

Future<void> openSmartAlbum(BuildContext context, String id) => Navigator.of(
  context,
).push(MaterialPageRoute<void>(builder: (_) => SmartAlbumScreen(smartId: id)));

/// Grid of album covers with nested albums that expand and collapse.
class AlbumCoverGrid extends ConsumerWidget {
  const AlbumCoverGrid({
    super.key,
    required this.albums,
    required this.allAlbums,
    required this.bySrc,
  });

  final List<MediaAlbum> albums;
  final List<MediaAlbum> allAlbums;
  final Map<String, MediaEntry> bySrc;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (albums.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Text(
          tr(
            context,
            'No albums yet. Albums hold references, so adding a file to several albums never copies it.',
            'Aún no hay álbumes. Los álbumes guardan referencias: añadir un archivo a varios nunca lo copia.',
          ),
          style: Theme.of(context).textTheme.bodySmall,
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, c) {
        final cols = (c.maxWidth / 170).floor().clamp(2, 6);
        final w = (c.maxWidth - 32 - (cols - 1) * 12) / cols;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final a in albums)
                    SizedBox(
                      width: w,
                      child: AlbumCover(
                        album: a,
                        allAlbums: allAlbums,
                        bySrc: bySrc,
                      ),
                    ),
                ],
              ),
              for (final a in albums)
                if (!a.collapsed &&
                    allAlbums.any((x) => x.parentId == a.id && !x.isCollection))
                  Padding(
                    padding: const EdgeInsets.only(top: 12, left: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.subdirectory_arrow_right,
                              size: 16,
                              color: Theme.of(context).hintColor,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              a.name,
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        AlbumCoverGrid(
                          albums: allAlbums
                              .where(
                                (x) => x.parentId == a.id && !x.isCollection,
                              )
                              .toList(),
                          allAlbums: allAlbums,
                          bySrc: bySrc,
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        );
      },
    );
  }
}

class AlbumCover extends ConsumerWidget {
  const AlbumCover({
    super.key,
    required this.album,
    required this.allAlbums,
    required this.bySrc,
  });
  final MediaAlbum album;
  final List<MediaAlbum> allAlbums;
  final Map<String, MediaEntry> bySrc;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final items = albumEntries(album, bySrc);
    final coverSrc = album.cover ?? (items.isEmpty ? null : items.first.src);
    final cover = coverSrc == null ? null : bySrc[coverSrc];
    final color = album.color == null
        ? theme.colorScheme.primary
        : Color(album.color!);
    final children = allAlbums.where((x) => x.parentId == album.id).length;
    return GestureDetector(
      onTap: () => openAlbum(context, album.id),
      onLongPress: () => editAlbumSheet(context, ref, album: album),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // A stacked-card look for albums with several items.
                if (items.length > 1)
                  Positioned(
                    left: 6,
                    right: 6,
                    top: 0,
                    bottom: 8,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                Positioned.fill(
                  top: items.length > 1 ? 6 : 0,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: cover != null
                        ? MediaThumb(entry: cover, size: 200, radius: 0)
                        : DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  color.withValues(alpha: 0.35),
                                  color.withValues(alpha: 0.1),
                                ],
                              ),
                            ),
                            child: Icon(
                              iconChoices[album.icon] ??
                                  Icons.photo_album_outlined,
                              color: color,
                              size: 36,
                            ),
                          ),
                  ),
                ),
                if (album.favorite || album.isPrivate || children > 0)
                  Positioned(
                    right: 6,
                    bottom: 6,
                    child: Row(
                      children: [
                        if (children > 0)
                          _pill(context, Icons.folder_outlined, '$children'),
                        if (album.isPrivate)
                          _pill(context, Icons.lock_outline, null),
                        if (album.favorite)
                          _pill(context, Icons.favorite, null),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  album.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall,
                ),
              ),
              if (children > 0)
                GestureDetector(
                  onTap: () => ref
                      .read(mediaHubActionsProvider)
                      .saveAlbum(
                        album.record.withFields({
                          ...album.record.fields,
                          'collapsed': !album.collapsed,
                        }),
                      ),
                  child: Icon(
                    album.collapsed ? Icons.expand_more : Icons.expand_less,
                    size: 18,
                  ),
                ),
            ],
          ),
          Text('${items.length}', style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }

  Widget _pill(BuildContext context, IconData i, String? t) => Container(
    margin: const EdgeInsets.only(left: 4),
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      color: Colors.black54,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(i, size: 12, color: Colors.white),
        if (t != null) ...[
          const SizedBox(width: 2),
          Text(t, style: const TextStyle(color: Colors.white, fontSize: 11)),
        ],
      ],
    ),
  );
}

/// A single album or collection.
class MediaAlbumScreen extends ConsumerStatefulWidget {
  const MediaAlbumScreen({super.key, required this.albumId});
  final String albumId;
  @override
  ConsumerState<MediaAlbumScreen> createState() => _MediaAlbumScreenState();
}

class _MediaAlbumScreenState extends ConsumerState<MediaAlbumScreen> {
  final _selection = MediaSelection();

  @override
  void dispose() {
    _selection.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final albums = ref.watch(mediaAlbumsProvider);
    final album = albums.where((a) => a.id == widget.albumId).firstOrNull;
    if (album == null) {
      return PrismPageScaffold(
        topBar: PrismTopBar(
          title: tr(context, 'Album', 'Álbum'),
          showBackButton: true,
        ),
        body: EmptyState(
          icon: const Icon(Icons.photo_album_outlined),
          title: tr(context, 'Album not found', 'Álbum no encontrado'),
          subtitle: tr(
            context,
            'It may have been deleted.',
            'Puede que se haya eliminado.',
          ),
        ),
      );
    }
    final bySrc = ref.watch(mediaBySrcProvider);
    final s = ref.watch(mediaHubSettingsProvider);
    final entries = albumEntries(album, bySrc);
    final mode = GalleryMode.values.asNameMap()[album.layout];
    final manual = album.sort == AlbumSort.manual;
    final subs = albums.where((a) => a.parentId == album.id).toList();
    final theme = Theme.of(context);
    final banner = album.banner == null ? null : bySrc[album.banner];
    final color = album.color == null
        ? theme.colorScheme.primary
        : Color(album.color!);

    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: album.name,
        showBackButton: true,
        actions: [
          PrismTopBarAction(
            icon: Icons.add_photo_alternate_outlined,
            tooltip: tr(context, 'Add media', 'Añadir'),
            onPressed: () => _addItems(album),
          ),
          PrismPopupMenu<String>(
            icon: Icons.more_vert,
            items: [
              PrismMenuItem(
                value: 'edit',
                label: tr(context, 'Edit album', 'Editar álbum'),
                icon: Icons.edit_outlined,
              ),
              PrismMenuItem(
                value: 'import',
                label: tr(
                  context,
                  'Import from device',
                  'Importar del dispositivo',
                ),
                icon: Icons.upload_outlined,
              ),
              PrismMenuItem(
                value: 'sub',
                label: tr(context, 'New nested album', 'Álbum anidado'),
                icon: Icons.create_new_folder_outlined,
              ),
              PrismMenuItem(
                value: 'select',
                label: tr(context, 'Select', 'Seleccionar'),
                icon: Icons.check_circle_outline,
              ),
              PrismMenuItem(
                value: 'reorder',
                label: tr(context, 'Reorder', 'Reordenar'),
                icon: Icons.reorder,
              ),
              PrismMenuItem(
                value: 'fav',
                label: album.favorite
                    ? tr(context, 'Unfavorite', 'Quitar favorito')
                    : tr(context, 'Favorite', 'Favorito'),
                icon: Icons.favorite_border,
              ),
              PrismMenuItem(
                value: 'export',
                label: tr(context, 'Export album', 'Exportar álbum'),
                icon: Icons.ios_share,
              ),
              PrismMenuItem(
                value: 'delete',
                label: tr(context, 'Delete album', 'Eliminar álbum'),
                icon: Icons.delete_outline,
                destructive: true,
              ),
            ],
            onSelected: (v) => _menu(v, album, entries),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Container(
                    height: banner != null ? 150 : 72,
                    margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      gradient: LinearGradient(
                        colors: [
                          color.withValues(alpha: 0.3),
                          color.withValues(alpha: 0.08),
                        ],
                      ),
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (banner != null)
                          MediaThumb(entry: banner, size: 600, radius: 0),
                        Padding(
                          padding: const EdgeInsets.all(14),
                          child: Align(
                            alignment: Alignment.bottomLeft,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${entries.length} ${tr(context, 'items', 'elementos')}'
                                  '${album.isCollection ? ' · ${tr(context, 'Collection', 'Colección')}' : ''}'
                                  '${album.isPrivate ? ' · ${tr(context, 'Private', 'Privado')}' : ''}',
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    color: banner != null ? Colors.white : null,
                                    shadows: banner != null
                                        ? const [Shadow(blurRadius: 6)]
                                        : null,
                                  ),
                                ),
                                if (album.description.isNotEmpty)
                                  Text(
                                    album.description,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: banner != null
                                          ? Colors.white
                                          : null,
                                      shadows: banner != null
                                          ? const [Shadow(blurRadius: 6)]
                                          : null,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (album.tags.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: Wrap(
                        spacing: 6,
                        children: [
                          for (final t in album.tags)
                            Text('#$t', style: theme.textTheme.labelMedium),
                        ],
                      ),
                    ),
                  ),
                if (subs.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: AlbumCoverGrid(
                        albums: subs,
                        allAlbums: albums,
                        bySrc: bySrc,
                      ),
                    ),
                  ),
                if (entries.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 48),
                      child: EmptyState(
                        icon: const Icon(Icons.photo_library_outlined),
                        title: tr(context, 'Empty album', 'Álbum vacío'),
                        subtitle: tr(
                          context,
                          'Add files from your library. They are referenced, not copied.',
                          'Añade archivos de tu biblioteca. Se referencian, no se copian.',
                        ),
                        actionLabel: tr(context, 'Add media', 'Añadir'),
                        onAction: () => _addItems(album),
                      ),
                    ),
                  )
                else
                  MediaGallerySliver(
                    entries: entries,
                    settings: s,
                    selection: _selection,
                    mode: _reordering ? GalleryMode.list : mode,
                    reorderable: _reordering && manual,
                    onReorder: (order) => ref
                        .read(mediaHubActionsProvider)
                        .reorderAlbum(album.id, order),
                    onOpen: (e) => openMediaItem(context, e.src),
                  ),
                SliverToBoxAdapter(
                  child: SizedBox(height: NavBarInset.of(context) + 96),
                ),
              ],
            ),
          ),
          ListenableBuilder(
            listenable: _selection,
            builder: (c, _) => _selection.active
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        child: Row(
                          children: [
                            PrismButton(
                              label: tr(
                                context,
                                'Remove from album',
                                'Quitar del álbum',
                              ),
                              icon: Icons.remove_circle_outline,
                              density: PrismControlDensity.compact,
                              onPressed: () async {
                                await ref
                                    .read(mediaHubActionsProvider)
                                    .removeFromAlbum(album.id, _selection.srcs);
                                _selection.clear();
                              },
                            ),
                            const SizedBox(width: 8),
                            PrismButton(
                              label: tr(
                                context,
                                'Set as cover',
                                'Usar de portada',
                              ),
                              icon: Icons.image_outlined,
                              density: PrismControlDensity.compact,
                              enabled: _selection.count == 1,
                              onPressed: () async {
                                await ref
                                    .read(mediaHubActionsProvider)
                                    .saveAlbum(
                                      album.record.withFields({
                                        ...album.record.fields,
                                        'cover': _selection.srcs.first,
                                      }),
                                    );
                                _selection.clear();
                              },
                            ),
                          ],
                        ),
                      ),
                      MediaBulkBar(
                        selection: _selection,
                        allSrcs: [for (final e in entries) e.src],
                        albumId: album.id,
                      ),
                    ],
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  bool _reordering = false;

  Future<void> _addItems(MediaAlbum album) async {
    final picked = await pickFromLibrary(
      context,
      ref,
      title: tr(context, 'Add to ${album.name}', 'Añadir a ${album.name}'),
      multiple: true,
    );
    if (picked == null || picked.isEmpty) return;
    await ref.read(mediaHubActionsProvider).addToAlbum(album.id, picked);
  }

  Future<void> _menu(
    String v,
    MediaAlbum album,
    List<MediaEntry> entries,
  ) async {
    final a = ref.read(mediaHubActionsProvider);
    switch (v) {
      case 'edit':
        await editAlbumSheet(context, ref, album: album);
      case 'import':
        final kind = await mediaChoose<MediaImportKind>(
          context,
          title: tr(context, 'Import', 'Importar'),
          options: [
            (
              MediaImportKind.photos,
              tr(context, 'Photos', 'Fotos'),
              Icons.photo_outlined,
            ),
            (
              MediaImportKind.video,
              tr(context, 'Video', 'Video'),
              Icons.movie_outlined,
            ),
            (
              MediaImportKind.audio,
              tr(context, 'Audio', 'Audio'),
              Icons.music_note_outlined,
            ),
            (
              MediaImportKind.files,
              tr(context, 'Files', 'Archivos'),
              Icons.attach_file,
            ),
          ],
        );
        if (kind == null || !mounted) return;
        final added = await importMedia(context, ref, kind);
        if (added.isNotEmpty) await a.addToAlbum(album.id, added);
      case 'sub':
        await editAlbumSheet(context, ref, parentId: album.id);
      case 'select':
        _selection.start();
      case 'reorder':
        if (album.sort != AlbumSort.manual) {
          await a.reorderAlbum(album.id, [for (final e in entries) e.src]);
        }
        setState(() => _reordering = !_reordering);
      case 'fav':
        await a.saveAlbum(album.record.copyWith(isPinned: !album.favorite));
      case 'export':
        if (!mounted) return;
        await shareMedia(
          context,
          ref,
          entries,
          zipName: album.name,
          withMetadata: true,
          albums: [album],
        );
      case 'delete':
        final ok = await PrismDialog.confirm(
          context: context,
          title: tr(context, 'Delete album?', '¿Eliminar álbum?'),
          message: tr(
            context,
            'Only the album is removed. Files stay in your library and nested albums move up a level.',
            'Solo se elimina el álbum. Los archivos se quedan en tu biblioteca y los álbumes anidados suben un nivel.',
          ),
          confirmLabel: tr(context, 'Delete', 'Eliminar'),
          destructive: true,
        );
        if (!ok) return;
        await a.deleteAlbum(album.id);
        if (mounted) Navigator.of(context).pop();
    }
  }
}

/// Lets the user choose an album, or create one.
Future<String?> pickAlbum(BuildContext context, WidgetRef ref) async {
  final albums = ref.read(mediaAlbumsProvider);
  String path(MediaAlbum a) {
    final parts = [a.name];
    var p = a.parentId;
    var guard = 0;
    while (p != null && guard++ < 10) {
      final parent = albums.where((x) => x.id == p).firstOrNull;
      if (parent == null) break;
      parts.insert(0, parent.name);
      p = parent.parentId;
    }
    return parts.join(' › ');
  }

  final id = await mediaChoose<String>(
    context,
    title: tr(context, 'Choose album', 'Elegir álbum'),
    options: [
      ('+', tr(context, 'New album…', 'Nuevo álbum…'), Icons.add),
      for (final a in albums)
        (
          a.id,
          path(a),
          a.isCollection
              ? Icons.view_carousel_outlined
              : Icons.photo_album_outlined,
        ),
    ],
  );
  if (id != '+' || !context.mounted) return id;
  final name = await mediaAskText(
    context,
    title: tr(context, 'Album name', 'Nombre del álbum'),
  );
  if (name == null || name.trim().isEmpty) return null;
  final r = await ref
      .read(mediaHubActionsProvider)
      .createAlbum(name: name.trim());
  return r.id;
}

/// Creates or edits an album or collection.
Future<void> editAlbumSheet(
  BuildContext context,
  WidgetRef ref, {
  MediaAlbum? album,
  bool collection = false,
  String? parentId,
}) {
  final es = isSpanish(context);
  final name = TextEditingController(text: album?.name ?? '');
  final desc = TextEditingController(text: album?.description ?? '');
  final tags = TextEditingController(text: album?.tags.join(', ') ?? '');
  int? color = album?.color;
  String? icon = album?.icon;
  String? cover = album?.cover;
  String? banner = album?.banner;
  var owners = [...?album?.owners];
  var isPrivate = album?.isPrivate ?? false;
  var isCollection = album?.isCollection ?? collection;
  var sort = album?.sort ?? AlbumSort.manual;
  String? layout = album?.layout == 'grid' ? null : album?.layout;
  String? parent = album?.parentId ?? parentId;
  final allAlbums = ref.read(mediaAlbumsProvider);

  // Albums that can't be the parent (itself and its descendants).
  final blocked = <String>{};
  if (album != null) {
    blocked.add(album.id);
    var grew = true;
    while (grew) {
      grew = false;
      for (final a in allAlbums) {
        if (a.parentId != null &&
            blocked.contains(a.parentId) &&
            blocked.add(a.id))
          grew = true;
      }
    }
  }

  return PrismSheet.show<void>(
    context: context,
    title: album == null
        ? (isCollection
              ? tr(context, 'New collection', 'Nueva colección')
              : tr(context, 'New album', 'Nuevo álbum'))
        : tr(context, 'Edit album', 'Editar álbum'),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final members =
            ref.read(userVisibleMembersProvider).value ?? const <Member>[];
        final bySrc = ref.read(mediaBySrcProvider);
        Widget pickTile(
          String label,
          String? src,
          ValueChanged<String?> onPick,
        ) => PrismListRow(
          dense: true,
          leading: src != null && bySrc[src] != null
              ? MediaThumb(entry: bySrc[src]!, size: 40, radius: 8)
              : const Icon(Icons.image_outlined),
          title: Text(label),
          trailing: src == null
              ? const Icon(Icons.chevron_right)
              : PrismIconButton(
                  icon: Icons.close,
                  size: 32,
                  tooltip: tr(ctx, 'Clear', 'Quitar'),
                  onPressed: () => set(() => onPick(null)),
                ),
          onTap: () async {
            final r = await pickFromLibrary(
              ctx,
              ref,
              title: label,
              groups: {MediaGroup.images},
            );
            if (r != null && r.isNotEmpty) set(() => onPick(r.first));
          },
        );
        return ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            PrismTextField(
              controller: name,
              labelText: tr(ctx, 'Name', 'Nombre'),
              autofocus: album == null,
            ),
            const SizedBox(height: 10),
            PrismTextField(
              controller: desc,
              labelText: tr(ctx, 'Description', 'Descripción'),
              maxLines: 3,
            ),
            const SizedBox(height: 10),
            PrismTextField(
              controller: tags,
              labelText: tr(
                ctx,
                'Tags (comma separated)',
                'Etiquetas (separadas por comas)',
              ),
            ),
            const SizedBox(height: 12),
            Text(
              tr(ctx, 'Colour', 'Color'),
              style: Theme.of(ctx).textTheme.titleSmall,
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                GestureDetector(
                  onTap: () => set(() => color = null),
                  child: CircleAvatar(
                    radius: 14,
                    child: Icon(
                      Icons.block,
                      size: 14,
                      color: color == null
                          ? Theme.of(ctx).colorScheme.primary
                          : null,
                    ),
                  ),
                ),
                for (final c in mediaColorLabels)
                  GestureDetector(
                    onTap: () => set(() => color = c),
                    child: CircleAvatar(
                      radius: 14,
                      backgroundColor: Color(c),
                      child: color == c
                          ? const Icon(
                              Icons.check,
                              size: 14,
                              color: Colors.white,
                            )
                          : null,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              tr(ctx, 'Icon', 'Icono'),
              style: Theme.of(ctx).textTheme.titleSmall,
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final e in iconChoices.entries)
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: PrismIconButton(
                        icon: e.value,
                        size: 36,
                        tooltip: e.key,
                        color: icon == e.key
                            ? Theme.of(ctx).colorScheme.primary
                            : null,
                        onPressed: () =>
                            set(() => icon = icon == e.key ? null : e.key),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            pickTile(tr(ctx, 'Cover', 'Portada'), cover, (v) => cover = v),
            pickTile(tr(ctx, 'Banner', 'Banner'), banner, (v) => banner = v),
            PrismListRow(
              dense: true,
              leading: const Icon(Icons.person_outline),
              title: Text(tr(ctx, 'Alters', 'Alters')),
              subtitle: Text(
                owners.isEmpty
                    ? tr(
                        ctx,
                        'Shared with the whole system',
                        'De todo el sistema',
                      )
                    : [
                        for (final m in members)
                          if (owners.contains(m.id)) m.name,
                      ].join(', '),
              ),
              onTap: () async {
                final r = await mediaPickMembers(ctx, ref, initial: owners);
                if (r != null) set(() => owners = r);
              },
            ),
            if (allAlbums.any((a) => !blocked.contains(a.id)))
              PrismSelect<String?>(
                labelText: tr(ctx, 'Inside album', 'Dentro de'),
                value: parent,
                items: [
                  PrismSelectItem(
                    value: null,
                    label: tr(ctx, 'Top level', 'Nivel superior'),
                  ),
                  for (final a in allAlbums)
                    if (!blocked.contains(a.id))
                      PrismSelectItem(value: a.id, label: a.name),
                ],
                onChanged: (v) => set(() => parent = v),
              ),
            const SizedBox(height: 10),
            PrismSelect<AlbumSort>(
              labelText: tr(ctx, 'Sorting', 'Orden'),
              value: sort,
              items: [
                for (final o in AlbumSort.values)
                  PrismSelectItem(value: o, label: sortLabel(ctx, o)),
              ],
              onChanged: (v) => set(() => sort = v ?? sort),
            ),
            const SizedBox(height: 10),
            PrismSelect<String?>(
              labelText: tr(ctx, 'Layout', 'Diseño'),
              value: layout,
              items: [
                PrismSelectItem(
                  value: null,
                  label: tr(ctx, 'Same as library', 'Igual que la biblioteca'),
                ),
                for (final m in GalleryMode.values)
                  PrismSelectItem(value: m.name, label: m.label(es)),
              ],
              onChanged: (v) => set(() => layout = v),
            ),
            PrismSwitchRow(
              title: tr(
                ctx,
                'Collection (shown as a shelf on the library page)',
                'Colección (estante en la biblioteca)',
              ),
              value: isCollection,
              onChanged: (v) => set(() => isCollection = v),
            ),
            PrismSwitchRow(
              title: tr(ctx, 'Private', 'Privado'),
              subtitle: tr(
                ctx,
                'Hidden from shared views and never sent to Social.',
                'Oculto en vistas compartidas y nunca enviado a Social.',
              ),
              value: isPrivate,
              onChanged: (v) => set(() => isPrivate = v),
            ),
            const SizedBox(height: 12),
            PrismButton(
              label: tr(ctx, 'Save', 'Guardar'),
              tone: PrismButtonTone.filled,
              onPressed: () async {
                final n = name.text.trim();
                if (n.isEmpty) return;
                final a = ref.read(mediaHubActionsProvider);
                final base =
                    album?.record ??
                    await a.createAlbum(
                      name: n,
                      parentId: parent,
                      collection: isCollection,
                    );
                final fields = {...base.fields};
                void put(String k, Object? v) =>
                    v == null ? fields.remove(k) : fields[k] = v;
                put('color', color);
                put('icon', icon);
                put('cover', cover);
                put('banner', banner);
                put('owners', owners.isEmpty ? null : owners);
                put('type', isCollection ? 'collection' : null);
                put('sort', sort.name);
                put('layout', layout);
                await a.saveAlbum(
                  base
                      .copyWith(
                        title: n,
                        body: desc.text.trim(),
                        tags: parseTagInput(tags.text),
                        isPrivate: isPrivate,
                        parentId: parent,
                      )
                      .withFields(fields),
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
            ),
          ],
        );
      },
    ),
  );
}

/// Rule-based albums that fill themselves.
class SmartAlbumScreen extends ConsumerStatefulWidget {
  const SmartAlbumScreen({super.key, required this.smartId});
  final String smartId;
  @override
  ConsumerState<SmartAlbumScreen> createState() => _SmartAlbumScreenState();
}

class _SmartAlbumScreenState extends ConsumerState<SmartAlbumScreen> {
  final _selection = MediaSelection();

  @override
  void dispose() {
    _selection.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sa = ref
        .watch(smartAlbumsProvider)
        .where((x) => x.id == widget.smartId)
        .firstOrNull;
    if (sa == null) {
      return PrismPageScaffold(
        topBar: PrismTopBar(
          title: tr(context, 'Smart album', 'Álbum inteligente'),
          showBackButton: true,
        ),
        body: EmptyState(
          icon: const Icon(Icons.auto_awesome_outlined),
          title: tr(context, 'Not found', 'No encontrado'),
          subtitle: tr(
            context,
            'It may have been deleted.',
            'Puede que se haya eliminado.',
          ),
        ),
      );
    }
    final used = ref.watch(usedMediaSrcsProvider);
    final s = ref.watch(mediaHubSettingsProvider);
    final entries = ref
        .watch(liveMediaProvider)
        .where((e) => sa.matches(e, used: used))
        .toList();
    sortEntries(entries, s.sort);
    final es = isSpanish(context);
    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: sa.name,
        showBackButton: true,
        actions: [
          PrismTopBarAction(
            icon: Icons.edit_outlined,
            tooltip: tr(context, 'Edit rules', 'Editar reglas'),
            onPressed: () => editSmartAlbumSheet(context, ref, smart: sa),
          ),
          PrismPopupMenu<String>(
            icon: Icons.more_vert,
            items: [
              PrismMenuItem(
                value: 'select',
                label: tr(context, 'Select', 'Seleccionar'),
                icon: Icons.check_circle_outline,
              ),
              PrismMenuItem(
                value: 'save',
                label: tr(
                  context,
                  'Save as regular album',
                  'Guardar como álbum',
                ),
                icon: Icons.photo_album_outlined,
              ),
              PrismMenuItem(
                value: 'delete',
                label: tr(context, 'Delete smart album', 'Eliminar'),
                icon: Icons.delete_outline,
                destructive: true,
              ),
            ],
            onSelected: (v) async {
              final a = ref.read(mediaHubActionsProvider);
              switch (v) {
                case 'select':
                  _selection.start();
                case 'save':
                  await a.createAlbum(
                    name: sa.name,
                    items: [for (final e in entries) e.src],
                  );
                  if (context.mounted)
                    PrismToast.show(
                      context,
                      message: tr(context, 'Album created', 'Álbum creado'),
                    );
                case 'delete':
                  await a.deleteSmartAlbum(sa.id);
                  if (context.mounted) Navigator.of(context).pop();
              }
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          sa.matchAll
                              ? tr(context, 'Matches all of:', 'Cumple todo:')
                              : tr(
                                  context,
                                  'Matches any of:',
                                  'Cumple alguno:',
                                ),
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                        for (final r in sa.rules)
                          PrismChip(
                            label: ruleLabel(context, ref, r, es),
                            selected: true,
                            onTap: null,
                          ),
                      ],
                    ),
                  ),
                ),
                if (entries.isEmpty)
                  SliverToBoxAdapter(
                    child: EmptyState(
                      icon: const Icon(Icons.auto_awesome_outlined),
                      title: tr(
                        context,
                        'Nothing matches yet',
                        'Aún no coincide nada',
                      ),
                      subtitle: tr(
                        context,
                        'New media that fits these rules appears here automatically.',
                        'Los medios que cumplan estas reglas aparecerán aquí.',
                      ),
                    ),
                  )
                else
                  MediaGallerySliver(
                    entries: entries,
                    settings: s,
                    selection: _selection,
                    onOpen: (e) => openMediaItem(context, e.src),
                  ),
                SliverToBoxAdapter(
                  child: SizedBox(height: NavBarInset.of(context) + 96),
                ),
              ],
            ),
          ),
          ListenableBuilder(
            listenable: _selection,
            builder: (c, _) => _selection.active
                ? MediaBulkBar(
                    selection: _selection,
                    allSrcs: [for (final e in entries) e.src],
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

String ruleLabel(BuildContext context, WidgetRef ref, SmartRule r, bool es) {
  var v = r.value;
  if (r.field == SmartField.owner) {
    v =
        (ref.read(allMembersProvider).value ?? const <Member>[])
            .where((m) => m.id == r.value)
            .firstOrNull
            ?.name ??
        v;
  } else if (r.field == SmartField.cls) {
    v = MediaClass.byName(r.value)?.label(es) ?? v;
  }
  final base = r.field.label(es);
  final text = v.isEmpty ? base : '$base: $v';
  return r.negate ? '${tr(context, 'NOT', 'NO')} $text' : text;
}

bool _needsValue(SmartField f) => switch (f) {
  SmartField.unused ||
  SmartField.animated ||
  SmartField.chat ||
  SmartField.favorite ||
  SmartField.journal => false,
  _ => true,
};

/// Builds a smart album from AND / OR rules, with a live match count.
Future<void> editSmartAlbumSheet(
  BuildContext context,
  WidgetRef ref, {
  SmartAlbum? smart,
}) {
  final es = isSpanish(context);
  final name = TextEditingController(text: smart?.name ?? '');
  var rules = [...?smart?.rules];
  var matchAll = smart?.matchAll ?? true;
  int? color = smart?.color;
  if (rules.isEmpty) rules = [const SmartRule(SmartField.addedWithin, '7')];

  return PrismSheet.show<void>(
    context: context,
    title: smart == null
        ? tr(context, 'New smart album', 'Nuevo álbum inteligente')
        : tr(context, 'Edit smart album', 'Editar álbum inteligente'),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final used = ref.read(usedMediaSrcsProvider);
        final count = ref
            .read(liveMediaProvider)
            .where(
              (e) => evaluateRules(rules, e, matchAll: matchAll, used: used),
            )
            .length;
        final members =
            ref.read(userVisibleMembersProvider).value ?? const <Member>[];
        Widget valueEditor(int i) {
          final r = rules[i];
          void setValue(String v) => rules[i] = SmartRule(r.field, v, r.negate);
          return switch (r.field) {
            SmartField.owner => PrismSelect<String>(
              value: members.any((m) => m.id == r.value) ? r.value : null,
              hintText: tr(ctx, 'Alter', 'Alter'),
              items: [
                for (final m in members)
                  PrismSelectItem(value: m.id, label: m.name),
              ],
              onChanged: (v) => set(() => setValue(v ?? '')),
            ),
            SmartField.cls => PrismSelect<String>(
              value: MediaClass.byName(r.value)?.name,
              hintText: tr(ctx, 'Type', 'Tipo'),
              items: [
                for (final c in MediaClass.values)
                  PrismSelectItem(value: c.name, label: c.label(es)),
              ],
              onChanged: (v) => set(() => setValue(v ?? '')),
            ),
            _ => PrismTextField(
              initialValue: r.value,
              keyboardType: switch (r.field) {
                SmartField.tag || SmartField.nameContains => TextInputType.text,
                _ => TextInputType.number,
              },
              hintText: tr(ctx, 'Value', 'Valor'),
              onChanged: (v) {
                setValue(v);
                set(() {});
              },
            ),
          };
        }

        return ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            PrismTextField(
              controller: name,
              labelText: tr(ctx, 'Name', 'Nombre'),
            ),
            const SizedBox(height: 12),
            PrismSegmentedControl<bool>(
              segments: [
                PrismSegment(
                  value: true,
                  label: tr(ctx, 'Match ALL (AND)', 'Cumplir TODO (Y)'),
                ),
                PrismSegment(
                  value: false,
                  label: tr(ctx, 'Match ANY (OR)', 'Cumplir ALGUNO (O)'),
                ),
              ],
              selected: matchAll,
              onChanged: (v) => set(() => matchAll = v),
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < rules.length; i++)
              Padding(
                key: ValueKey('rule-$i-${rules[i].field.name}'),
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: PrismSelect<SmartField>(
                            value: rules[i].field,
                            items: [
                              for (final f in SmartField.values)
                                PrismSelectItem(value: f, label: f.label(es)),
                            ],
                            onChanged: (f) => set(
                              () => rules[i] = SmartRule(
                                f ?? rules[i].field,
                                '',
                                rules[i].negate,
                              ),
                            ),
                          ),
                        ),
                        PrismIconButton(
                          icon: rules[i].negate
                              ? Icons.not_interested
                              : Icons.check_circle_outline,
                          tooltip: rules[i].negate
                              ? tr(ctx, 'Excluding (NOT)', 'Excluyendo (NO)')
                              : tr(ctx, 'Including', 'Incluyendo'),
                          color: rules[i].negate
                              ? Theme.of(ctx).colorScheme.error
                              : null,
                          onPressed: () => set(
                            () => rules[i] = SmartRule(
                              rules[i].field,
                              rules[i].value,
                              !rules[i].negate,
                            ),
                          ),
                        ),
                        PrismIconButton(
                          icon: Icons.delete_outline,
                          tooltip: tr(ctx, 'Remove rule', 'Quitar regla'),
                          enabled: rules.length > 1,
                          onPressed: () => set(() => rules.removeAt(i)),
                        ),
                      ],
                    ),
                    if (_needsValue(rules[i].field)) ...[
                      const SizedBox(height: 6),
                      valueEditor(i),
                    ],
                  ],
                ),
              ),
            PrismButton(
              label: tr(ctx, 'Add rule', 'Añadir regla'),
              icon: Icons.add,
              onPressed: () =>
                  set(() => rules.add(const SmartRule(SmartField.tag))),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                for (final c in mediaColorLabels)
                  GestureDetector(
                    onTap: () => set(() => color = color == c ? null : c),
                    child: CircleAvatar(
                      radius: 13,
                      backgroundColor: Color(c),
                      child: color == c
                          ? const Icon(
                              Icons.check,
                              size: 13,
                              color: Colors.white,
                            )
                          : null,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              tr(
                ctx,
                '$count items match right now',
                '$count elementos coinciden ahora',
              ),
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            PrismButton(
              label: tr(ctx, 'Save', 'Guardar'),
              tone: PrismButtonTone.filled,
              onPressed: () async {
                final n = name.text.trim().isEmpty
                    ? tr(ctx, 'Smart album', 'Álbum inteligente')
                    : name.text.trim();
                await ref
                    .read(mediaHubActionsProvider)
                    .saveSmartAlbum(
                      id: smart?.id,
                      name: n,
                      rules: rules,
                      matchAll: matchAll,
                      color: color,
                    );
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
            ),
          ],
        );
      },
    ),
  );
}
