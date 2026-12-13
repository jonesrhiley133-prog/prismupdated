import 'package:prism_plurality/shared/widgets/tab_scroll_reset.dart';
import 'package:prism_plurality/shared/widgets/prism_reveal.dart';
import 'package:go_router/go_router.dart';

import 'package:prism_plurality/core/router/app_routes.dart';
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/media_hub/media_data.dart';
import 'package:prism_plurality/features/media_hub/views/media_album_screen.dart';
import 'package:prism_plurality/features/media_hub/views/media_gallery.dart';
import 'package:prism_plurality/features/media_hub/views/media_item_screen.dart';
import 'package:prism_plurality/features/media_hub/views/media_ops.dart';
import 'package:prism_plurality/features/media_hub/views/media_storage_screen.dart';
import 'package:prism_plurality/features/media_hub/views/media_widgets.dart';
import 'package:prism_plurality/features/media_hub/views/emoji_studio_screen.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/shared/widgets/member_avatar.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Which slice of the library is shown.
enum LibraryView {
  home('Library', 'Biblioteca', Icons.photo_library_outlined),
  all('All media', 'Todo', Icons.grid_view),
  favorites('Favorites', 'Favoritos', Icons.favorite_border),
  recentUsed('Recently used', 'Usados recientemente', Icons.history),
  recentViewed(
    'Recently viewed',
    'Vistos recientemente',
    Icons.visibility_outlined,
  ),
  unsorted('Unsorted', 'Sin ordenar', Icons.inbox_outlined),
  shared('Shared system media', 'Del sistema', Icons.groups_outlined),
  downloads('Downloads & chat', 'Descargas y chat', Icons.download_outlined),
  archived('Archived', 'Archivados', Icons.archive_outlined),
  deleted('Recently deleted', 'Eliminados', Icons.delete_outline);

  const LibraryView(this.en, this.es, this.icon);
  final String en;
  final String es;
  final IconData icon;
  String label(bool spanish) => spanish ? es : en;
}

/// The Media Library: shelves, albums, collections, smart albums, alter
/// libraries and a gallery in the chosen view mode.
class MediaLibraryScreen extends ConsumerStatefulWidget {
  const MediaLibraryScreen({super.key, this.initialOwner});

  /// Open filtered to one alter's library.
  final String? initialOwner;

  @override
  ConsumerState<MediaLibraryScreen> createState() => _MediaLibraryScreenState();
}

class _MediaLibraryScreenState extends ConsumerState<MediaLibraryScreen> {
  final _selection = MediaSelection();
  final _search = TextEditingController();
  LibraryView _view = LibraryView.home;
  MediaGroup? _group;
  String? _owner;
  bool _searching = false;

  @override
  void initState() {
    super.initState();
    _owner = widget.initialOwner;
    if (_owner != null) _view = LibraryView.all;
    // Clear out expired Recently Deleted items in the background.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(const Duration(seconds: 3), () {
        if (mounted) ref.read(mediaHubActionsProvider).purgeExpired();
      });
    });
  }

  @override
  void dispose() {
    _selection.dispose();
    _search.dispose();
    super.dispose();
  }

  List<MediaEntry> _filtered(List<MediaEntry> all, MediaHubSettings s) {
    final q = _search.text.trim().toLowerCase();
    final inAlbum = {
      for (final a in ref.watch(mediaAlbumsProvider)) ...a.items,
    };
    Iterable<MediaEntry> list = switch (_view) {
      LibraryView.deleted => all.where((e) => e.isDeleted),
      LibraryView.archived => all.where((e) => e.archived && !e.isDeleted),
      _ => all.where((e) => !e.archived && !e.isDeleted),
    };
    switch (_view) {
      case LibraryView.favorites:
        list = list.where((e) => e.favorite);
      case LibraryView.recentUsed:
        final order = s.recent;
        final pos = {for (var i = 0; i < order.length; i++) order[i]: i};
        list = list.where((e) => pos.containsKey(e.src)).toList()
          ..sort((a, b) => pos[a.src]!.compareTo(pos[b.src]!));
      case LibraryView.recentViewed:
        list = list.where((e) => e.viewedAt != null).toList()
          ..sort((a, b) => b.viewedAt!.compareTo(a.viewedAt!));
      case LibraryView.unsorted:
        list = list.where(
          (e) => !inAlbum.contains(e.src) && e.tags.isEmpty && e.owners.isEmpty,
        );
      case LibraryView.shared:
        list = list.where((e) => e.scope == MediaScope.system);
      case LibraryView.downloads:
        list = list.where(
          (e) => e.source == MediaSource.chat || e.source == MediaSource.file,
        );
      default:
        break;
    }
    if (_owner != null) list = list.where((e) => e.owners.contains(_owner));
    if (_group != null) list = list.where((e) => e.group == _group);
    if (q.isNotEmpty) {
      list = list.where(
        (e) =>
            e.displayName.toLowerCase().contains(q) ||
            e.tags.any((t) => t.toLowerCase().contains(q)) ||
            e.alt.toLowerCase().contains(q) ||
            e.description.toLowerCase().contains(q) ||
            e.cls.en.toLowerCase().contains(q),
      );
    }
    final out = list.toList();
    if (_view != LibraryView.recentUsed && _view != LibraryView.recentViewed) {
      sortEntries(out, s.sort);
    }
    return out;
  }

  void _open(MediaEntry e) => openMediaItem(context, e.src);

  @override
  Widget build(BuildContext context) {
    final es = isSpanish(context);
    final s = ref.watch(mediaHubSettingsProvider);
    final all = ref.watch(mediaEntriesProvider);
    final home =
        _view == LibraryView.home && _search.text.isEmpty && _owner == null;
    final entries = _filtered(all, s);
    final ownerName = _owner == null
        ? null
        : (ref.watch(allMembersProvider).value ?? const <Member>[])
              .where((m) => m.id == _owner)
              .firstOrNull
              ?.name;

    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: ownerName != null
            ? tr(context, '$ownerName\'s media', 'Medios de $ownerName')
            : home
            ? tr(context, 'Media', 'Medios')
            : _view.label(es),
        showBackButton: Navigator.of(context).canPop(),
        actions: [
          PrismTopBarAction(
            icon: _searching ? Icons.close : Icons.search,
            tooltip: tr(context, 'Search', 'Buscar'),
            onPressed: () => setState(() {
              _searching = !_searching;
              if (!_searching) _search.clear();
            }),
          ),
          PrismTopBarAction(
            icon: Icons.add,
            tooltip: tr(context, 'Add media', 'Añadir'),
            onPressed: _add,
          ),
          PrismPopupMenu<String>(
            icon: Icons.more_vert,
            items: [
              PrismMenuItem(
                value: 'view',
                label: tr(context, 'View options', 'Vista'),
                icon: Icons.tune,
              ),
              PrismMenuItem(
                value: 'album',
                label: tr(context, 'New album', 'Nuevo álbum'),
                icon: Icons.create_new_folder_outlined,
              ),
              PrismMenuItem(
                value: 'collection',
                label: tr(context, 'New collection', 'Nueva colección'),
                icon: Icons.view_carousel_outlined,
              ),
              PrismMenuItem(
                value: 'smart',
                label: tr(context, 'New smart album', 'Álbum inteligente'),
                icon: Icons.auto_awesome_outlined,
              ),
              PrismMenuItem(
                value: 'select',
                label: tr(context, 'Select', 'Seleccionar'),
                icon: Icons.check_circle_outline,
              ),
              PrismMenuItem(
                value: 'emoji',
                label: tr(context, 'Emojis & stickers', 'Emojis y stickers'),
                icon: Icons.emoji_emotions_outlined,
              ),
              PrismMenuItem(
                value: 'storage',
                label: tr(
                  context,
                  'Media & storage',
                  'Medios y almacenamiento',
                ),
                icon: Icons.storage_outlined,
              ),
              PrismMenuItem(
                value: 'tags',
                label: tr(
                  context,
                  'Chat images & library tags',
                  'Imágenes de chat y etiquetas',
                ),
                icon: Icons.local_offer_outlined,
              ),
            ],
            onSelected: _menu,
          ),
        ],
      ),
      body: TabScrollReset(
        id: _view,
        child: Column(
        children: [
          PrismReveal(open: _searching, child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: PrismTextField(
                controller: _search,
                autofocus: true,
                hintText: tr(
                  context,
                  'Search names, tags, descriptions…',
                  'Buscar nombres, etiquetas, descripciones…',
                ),
                prefixIcon: const Icon(Icons.search),
                onChanged: (_) => setState(() {}),
              ),
            )),
          Expanded(
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(child: _viewChips(es)),
                SliverToBoxAdapter(child: _groupChips(es)),
                if (home) ..._homeSlivers(all, s),
                if (home)
                  SliverToBoxAdapter(
                    child: _sectionTitle(
                      tr(context, 'Everything', 'Todo'),
                      Icons.grid_view,
                      trailing: '${entries.length}',
                    ),
                  ),
                if (_view == LibraryView.deleted && entries.isNotEmpty)
                  SliverToBoxAdapter(child: _deletedBanner(s)),
                SliverSectionSwitcher(
                  id: _view,
                  sliver: MediaGallerySliver(
                    entries: entries,
                    settings: s,
                    selection: _selection,
                    onOpen: _open,
                  ),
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
                    inDeleted: _view == LibraryView.deleted,
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
      ),
    );
  }

  Widget _viewChips(bool es) {
    final views = LibraryView.values;
    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        children: [
          if (_owner != null)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: PrismChip(
                label: tr(context, 'All alters', 'Todos'),
                selected: false,
                avatar: const Icon(Icons.close, size: 16),
                onTap: () => setState(() => _owner = null),
              ),
            ),
          for (final v in views)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: PrismChip(
                label: v.label(es),
                selected: _view == v,
                avatar: Icon(v.icon, size: 16),
                onTap: () => setState(() {
                  _view = v;
                  _selection.clear();
                }),
              ),
            ),
        ],
      ),
    );
  }

  Widget _groupChips(bool es) {
    const labels = {
      MediaGroup.images: ('Images', 'Imágenes'),
      MediaGroup.videos: ('Videos', 'Videos'),
      MediaGroup.audio: ('Audio', 'Audio'),
      MediaGroup.documents: ('Documents', 'Documentos'),
      MediaGroup.emojis: ('Emojis', 'Emojis'),
      MediaGroup.stickers: ('Stickers', 'Stickers'),
      MediaGroup.chat: ('Chat', 'Chat'),
      MediaGroup.other: ('Other', 'Otros'),
    };
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        children: [
          for (final g in MediaGroup.values)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: PrismChip(
                label: es ? labels[g]!.$2 : labels[g]!.$1,
                selected: _group == g,
                variant: PrismChipVariant.inline,
                onTap: () => setState(() => _group = _group == g ? null : g),
              ),
            ),
        ],
      ),
    );
  }

  Widget _sectionTitle(
    String t,
    IconData icon, {
    String? trailing,
    VoidCallback? onAdd,
  }) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 8, 8),
      child: Row(
        children: [
          Icon(icon, size: 18, color: theme.colorScheme.primary),
          const SizedBox(width: 6),
          Expanded(child: Text(t, style: theme.textTheme.titleMedium)),
          if (trailing != null)
            Text(trailing, style: theme.textTheme.bodySmall),
          if (onAdd != null)
            PrismIconButton(
              icon: Icons.add,
              size: 32,
              onPressed: onAdd,
              tooltip: t,
            ),
        ],
      ),
    );
  }

  List<Widget> _homeSlivers(List<MediaEntry> all, MediaHubSettings s) {
    final live = [
      for (final e in all)
        if (!e.archived && !e.isDeleted) e,
    ];
    final bySrc = {for (final e in all) e.src: e};
    final recent = live
        .where(
          (e) =>
              e.source != MediaSource.avatar && e.source != MediaSource.banner,
        )
        .take(14)
        .toList();
    final used = [
      for (final r in s.recent) ?bySrc[r],
    ].where((e) => !e.isDeleted).take(14).toList();
    final favs = live.where((e) => e.favorite).take(14).toList();
    final albums = ref.watch(mediaAlbumsProvider);
    final topAlbums =
        albums.where((a) => !a.isCollection && a.parentId == null).toList()
          ..sort((a, b) => (b.pinned ? 1 : 0).compareTo(a.pinned ? 1 : 0));
    final collections = albums.where((a) => a.isCollection).toList();
    final smart = ref.watch(smartAlbumsProvider);
    final usedSet = ref.watch(usedMediaSrcsProvider);
    final members =
        ref.watch(userVisibleMembersProvider).value ?? const <Member>[];
    final ownerCounts = <String, int>{};
    for (final e in live) {
      for (final o in e.owners) {
        ownerCounts[o] = (ownerCounts[o] ?? 0) + 1;
      }
    }
    return [
      SliverToBoxAdapter(
        child: MediaShelf(
          title: tr(context, 'Recently added', 'Añadidos recientemente'),
          icon: Icons.fiber_new_outlined,
          entries: recent,
          height: 150,
          onOpen: _open,
          onSeeAll: () => setState(() => _view = LibraryView.all),
        ),
      ),
      SliverToBoxAdapter(
        child: MediaShelf(
          title: tr(context, 'Recently used', 'Usados recientemente'),
          icon: Icons.history,
          entries: used,
          height: 96,
          onOpen: _open,
          onSeeAll: () => setState(() => _view = LibraryView.recentUsed),
        ),
      ),
      SliverToBoxAdapter(
        child: MediaShelf(
          title: tr(context, 'Favorites', 'Favoritos'),
          icon: Icons.favorite_border,
          entries: favs,
          height: 110,
          onOpen: _open,
          onSeeAll: () => setState(() => _view = LibraryView.favorites),
        ),
      ),
      SliverToBoxAdapter(
        child: _sectionTitle(
          tr(context, 'Albums', 'Álbumes'),
          Icons.photo_album_outlined,
          trailing: '${albums.where((a) => !a.isCollection).length}',
          onAdd: () => editAlbumSheet(context, ref),
        ),
      ),
      SliverToBoxAdapter(
        child: AlbumCoverGrid(
          albums: topAlbums,
          allAlbums: albums,
          bySrc: bySrc,
        ),
      ),
      for (final c in collections)
        SliverToBoxAdapter(
          child: MediaShelf(
            title: c.name,
            icon: Icons.view_carousel_outlined,
            entries: albumEntries(c, bySrc),
            height: 120,
            onOpen: _open,
            onSeeAll: () => openAlbum(context, c.id),
          ),
        ),
      SliverToBoxAdapter(
        child: _sectionTitle(
          tr(context, 'Smart albums', 'Álbumes inteligentes'),
          Icons.auto_awesome_outlined,
          onAdd: () => editSmartAlbumSheet(context, ref),
        ),
      ),
      SliverToBoxAdapter(
        child: SizedBox(
          height: 84,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              for (final sa in smart)
                _SmartCard(
                  title: sa.name,
                  count: live.where((e) => sa.matches(e, used: usedSet)).length,
                  color: sa.color,
                  onTap: () => openSmartAlbum(context, sa.id),
                ),
              _SmartCard(
                title: tr(context, 'Add from ideas', 'Añadir de ideas'),
                icon: Icons.lightbulb_outline,
                onTap: () => _smartPresets(),
              ),
            ],
          ),
        ),
      ),
      if (members.isNotEmpty) ...[
        SliverToBoxAdapter(
          child: _sectionTitle(
            tr(context, 'Alter libraries', 'Bibliotecas de alters'),
            Icons.person_outline,
          ),
        ),
        SliverToBoxAdapter(
          child: SizedBox(
            height: 92,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final m in members)
                  GestureDetector(
                    onTap: () => setState(() {
                      _owner = m.id;
                      _view = LibraryView.all;
                    }),
                    child: Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: SizedBox(
                        width: 64,
                        child: Column(
                          children: [
                            MemberAvatar(
                              avatarImageData: m.avatarImageData,
                              memberName: m.name,
                              emoji: m.emoji,
                              customColorEnabled: m.customColorEnabled,
                              customColorHex: m.customColorHex,
                              size: 48,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              m.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                            Text(
                              '${ownerCounts[m.id] ?? 0}',
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    ];
  }

  Widget _deletedBanner(MediaHubSettings s) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Text(
        s.retentionDays > 0
            ? tr(
                context,
                'Items here are deleted for good after ${s.retentionDays} days. Change this in Media & storage.',
                'Se eliminan definitivamente tras ${s.retentionDays} días. Cámbialo en Medios y almacenamiento.',
              )
            : tr(
                context,
                'Items here are kept until you delete them.',
                'Se conservan hasta que los elimines.',
              ),
        style: theme.textTheme.bodySmall,
      ),
    );
  }

  Future<void> _add() async {
    final kind = await mediaChoose<MediaImportKind>(
      context,
      title: tr(context, 'Add to library', 'Añadir a la biblioteca'),
      options: [
        (
          MediaImportKind.photos,
          tr(context, 'Photos', 'Fotos'),
          Icons.photo_outlined,
        ),
        (
          MediaImportKind.camera,
          tr(context, 'Camera', 'Cámara'),
          Icons.photo_camera_outlined,
        ),
        (
          MediaImportKind.video,
          tr(context, 'Video', 'Video'),
          Icons.movie_outlined,
        ),
        (
          MediaImportKind.audio,
          tr(context, 'Audio or music file', 'Audio o música'),
          Icons.music_note_outlined,
        ),
        (
          MediaImportKind.record,
          tr(context, 'Record audio', 'Grabar audio'),
          Icons.mic_none,
        ),
        (
          MediaImportKind.files,
          tr(context, 'Files & documents', 'Archivos y documentos'),
          Icons.attach_file,
        ),
      ],
    );
    if (kind == null || !mounted) return;
    final added = await importMedia(context, ref, kind, owner: _owner);
    if (!mounted || added.isEmpty) return;
    PrismToast.show(
      context,
      message: tr(context, 'Added ${added.length}', 'Añadidos ${added.length}'),
    );
  }

  Future<void> _menu(String v) async {
    switch (v) {
      case 'view':
        await showGalleryOptions(context, ref);
      case 'album':
        await editAlbumSheet(context, ref);
      case 'collection':
        await editAlbumSheet(context, ref, collection: true);
      case 'smart':
        await editSmartAlbumSheet(context, ref);
      case 'select':
        _selection.start();
      case 'emoji':
        await Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const EmojiStudioScreen()),
        );
      case 'tags':
        await context.push(AppRoutePaths.mediaTags);
      case 'storage':
        await Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const MediaStorageScreen()),
        );
    }
  }

  Future<void> _smartPresets() async {
    final es = isSpanish(context);
    final presets = smartAlbumPresets();
    final i = await mediaChoose<int>(
      context,
      title: tr(context, 'Smart album ideas', 'Ideas de álbumes'),
      options: [
        for (var k = 0; k < presets.length; k++)
          (k, es ? presets[k].$2 : presets[k].$1, Icons.auto_awesome_outlined),
      ],
    );
    if (i == null) return;
    final p = presets[i];
    await ref
        .read(mediaHubActionsProvider)
        .saveSmartAlbum(name: es ? p.$2 : p.$1, rules: p.$3, matchAll: p.$4);
  }
}

class _SmartCard extends StatelessWidget {
  const _SmartCard({
    required this.title,
    this.count,
    this.color,
    this.icon,
    required this.onTap,
  });
  final String title;
  final int? count;
  final int? color;
  final IconData? icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = color == null ? theme.colorScheme.primary : Color(color!);
    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 150,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(
              colors: [c.withValues(alpha: 0.22), c.withValues(alpha: 0.06)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(color: c.withValues(alpha: 0.35)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(icon ?? Icons.auto_awesome, size: 18, color: c),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall,
              ),
              if (count != null)
                Text('$count', style: theme.textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}

/// Gallery appearance: mode, sizes, spacing, corners, names and sorting.
Future<void> showGalleryOptions(BuildContext context, WidgetRef ref) {
  final es = isSpanish(context);
  return PrismSheet.show<void>(
    context: context,
    title: tr(context, 'View options', 'Opciones de vista'),
    builder: (ctx) => Consumer(
      builder: (ctx, ref, _) {
        final s = ref.watch(mediaHubSettingsProvider);
        final a = ref.read(mediaHubActionsProvider);
        return ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final m in GalleryMode.values)
                  PrismChip(
                    label: m.label(es),
                    selected: s.mode == m,
                    onTap: () => a.saveSettings({'mode': m.name}),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            _slider(
              ctx,
              tr(ctx, 'Thumbnail size', 'Tamaño'),
              s.thumb,
              64,
              220,
              (v) => a.saveSettings({'thumb': v}),
            ),
            _slider(
              ctx,
              tr(ctx, 'Spacing', 'Espaciado'),
              s.spacing,
              0,
              16,
              (v) => a.saveSettings({'spacing': v}),
            ),
            _slider(
              ctx,
              tr(ctx, 'Corner radius', 'Esquinas'),
              s.radius,
              0,
              28,
              (v) => a.saveSettings({'radius': v}),
            ),
            PrismSwitchRow(
              title: tr(ctx, 'Show names', 'Mostrar nombres'),
              value: s.showNames,
              onChanged: (v) => a.saveSettings({'names': v}),
            ),
            PrismSwitchRow(
              title: tr(
                ctx,
                'Show favorite and colour badges',
                'Mostrar insignias',
              ),
              value: s.showBadges,
              onChanged: (v) => a.saveSettings({'badges': v}),
            ),
            const SizedBox(height: 8),
            Text(
              tr(ctx, 'Sort by', 'Ordenar por'),
              style: Theme.of(ctx).textTheme.titleSmall,
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              children: [
                for (final o in AlbumSort.values.where(
                  (x) => x != AlbumSort.manual,
                ))
                  PrismChip(
                    label: sortLabel(ctx, o),
                    selected: s.sort == o,
                    onTap: () => a.saveSettings({'sort': o.name}),
                  ),
              ],
            ),
          ],
        );
      },
    ),
  );
}

String sortLabel(BuildContext context, AlbumSort s) => switch (s) {
  AlbumSort.manual => tr(context, 'Manual', 'Manual'),
  AlbumSort.newest => tr(context, 'Newest', 'Más recientes'),
  AlbumSort.oldest => tr(context, 'Oldest', 'Más antiguos'),
  AlbumSort.name => tr(context, 'Name', 'Nombre'),
  AlbumSort.size => tr(context, 'Size', 'Tamaño'),
  AlbumSort.rating => tr(context, 'Rating', 'Valoración'),
};

Widget _slider(
  BuildContext context,
  String label,
  double v,
  double min,
  double max,
  ValueChanged<double> onEnd,
) {
  return _LiveSlider(label: label, value: v, min: min, max: max, onEnd: onEnd);
}

class _LiveSlider extends StatefulWidget {
  const _LiveSlider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onEnd,
  });
  final String label;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onEnd;
  @override
  State<_LiveSlider> createState() => _LiveSliderState();
}

class _LiveSliderState extends State<_LiveSlider> {
  late double _v = widget.value.clamp(widget.min, widget.max);
  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox(width: 120, child: Text(widget.label)),
      Expanded(
        child: Slider(
          value: _v,
          min: widget.min,
          max: widget.max,
          onChanged: (v) => setState(() => _v = v),
          onChangeEnd: (v) => widget.onEnd(v.roundToDouble()),
        ),
      ),
      SizedBox(
        width: 36,
        child: Text(_v.round().toString(), textAlign: TextAlign.end),
      ),
    ],
  );
}

/// Bulk actions for the current selection.
class MediaBulkBar extends ConsumerWidget {
  const MediaBulkBar({
    super.key,
    required this.selection,
    required this.allSrcs,
    this.albumId,
    this.inDeleted = false,
  });

  final MediaSelection selection;
  final List<String> allSrcs;
  final String? albumId;
  final bool inDeleted;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final a = ref.read(mediaHubActionsProvider);
    final srcs = selection.srcs.toList();
    List<MediaEntry> entries() {
      final by = ref.read(mediaBySrcProvider);
      return [for (final s in srcs) ?by[s]];
    }

    Widget btn(IconData i, String t, VoidCallback f) => PrismIconButton(
      icon: i,
      tooltip: t,
      onPressed: srcs.isEmpty ? () {} : f,
    );

    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHigh,
          border: Border(top: BorderSide(color: theme.dividerColor)),
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              PrismIconButton(
                icon: Icons.close,
                tooltip: tr(context, 'Done', 'Listo'),
                onPressed: selection.clear,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  '${selection.count}',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              btn(
                Icons.select_all,
                tr(context, 'Select all', 'Todo'),
                () => selection.selectAll(allSrcs),
              ),
              if (inDeleted) ...[
                btn(
                  Icons.restore,
                  tr(context, 'Restore', 'Restaurar'),
                  () async {
                    await a.bulk(srcs, a.restore);
                    selection.clear();
                  },
                ),
              ] else ...[
                btn(
                  Icons.photo_album_outlined,
                  tr(context, 'Add to album', 'Añadir a álbum'),
                  () async {
                    final id = await pickAlbum(context, ref);
                    if (id == null) return;
                    await a.moveToAlbum(null, id, srcs);
                    selection.clear();
                  },
                ),
                if (albumId != null)
                  btn(
                    Icons.drive_file_move_outline,
                    tr(context, 'Move to album', 'Mover'),
                    () async {
                      final id = await pickAlbum(context, ref);
                      if (id == null) return;
                      await a.moveToAlbum(albumId, id, srcs);
                      selection.clear();
                    },
                  ),
                btn(
                  Icons.sell_outlined,
                  tr(context, 'Add tags', 'Etiquetar'),
                  () async {
                    final t = await mediaAskText(
                      context,
                      title: tr(context, 'Add tags', 'Añadir etiquetas'),
                      hint: 'cozy, art',
                    );
                    if (t == null) return;
                    await a.bulkAddTags(srcs, parseTagInput(t));
                  },
                ),
                btn(
                  Icons.drive_file_rename_outline,
                  tr(context, 'Rename', 'Renombrar'),
                  () async {
                    final t = await mediaAskText(
                      context,
                      title: tr(context, 'Base name', 'Nombre base'),
                    );
                    if (t == null || t.trim().isEmpty) return;
                    await a.bulkRename(srcs, t.trim());
                  },
                ),
                btn(
                  Icons.person_add_alt,
                  tr(context, 'Assign alters', 'Asignar alters'),
                  () async {
                    final m = await mediaPickMembers(
                      context,
                      ref,
                      initial: const [],
                    );
                    if (m == null) return;
                    await a.bulk(srcs, (s) => a.setOwners(s, m));
                  },
                ),
                btn(
                  Icons.favorite_border,
                  tr(context, 'Favorite', 'Favorito'),
                  () => a.bulk(srcs, (s) => a.setFavorite(s, true)),
                ),
                btn(
                  Icons.ios_share,
                  tr(context, 'Export', 'Exportar'),
                  () => shareMedia(
                    context,
                    ref,
                    entries(),
                    withMetadata: srcs.length > 1,
                  ),
                ),
                btn(
                  Icons.archive_outlined,
                  tr(context, 'Archive', 'Archivar'),
                  () async {
                    await a.bulk(srcs, (s) => a.archive(s, true));
                    selection.clear();
                  },
                ),
              ],
              btn(
                Icons.delete_outline,
                tr(context, 'Delete', 'Eliminar'),
                () async {
                  await safeDeleteMedia(
                    context,
                    ref,
                    entries(),
                    albumId: albumId,
                  );
                  selection.clear();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
