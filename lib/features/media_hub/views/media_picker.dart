import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/media_hub/media_data.dart';
import 'package:prism_plurality/features/media_hub/views/media_ops.dart';
import 'package:prism_plurality/features/media_hub/views/media_widgets.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/utils/prism_image_picker.dart';

/// Wires the universal picker into shared code (image pickers everywhere
/// gain a "Prism library" source). Called once at startup.
void registerMediaPicker() {
  pickFromLibrary = (context, ref, {title, multiple = false, groups}) =>
      showMediaPicker(
        context,
        ref,
        title: title,
        multiple: multiple,
        groups: groups,
      );
  PrismImageCrop.libraryPicker = (context) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final picked = await showMediaPickerWith(
      context,
      container,
      title: tr(context, 'Prism library', 'Biblioteca de Prism'),
      groups: const {MediaGroup.images, MediaGroup.emojis, MediaGroup.stickers},
      allowImport: false,
    );
    if (picked == null || picked.isEmpty) return null;
    final e = container.read(mediaEntryProvider(picked.first));
    if (e == null) return null;
    final bytes = await loadMediaBytesFrom(container, e);
    if (bytes == null) return null;
    await container.read(mediaHubActionsProvider).markUsed(e.src);
    return (src: e.src, bytes: bytes);
  };
}

enum _PickTab { all, recent, favorites, albums, alters }

/// The universal media picker: browse the library, recents, favourites,
/// albums and alter libraries, or import from the device. Returns
/// references; nothing is copied.
Future<List<String>?> showMediaPicker(
  BuildContext context,
  WidgetRef ref, {
  String? title,
  bool multiple = false,
  Set<MediaGroup>? groups,
  bool allowImport = true,
}) => showMediaPickerWith(
  context,
  ProviderScope.containerOf(context, listen: false),
  title: title,
  multiple: multiple,
  groups: groups,
  allowImport: allowImport,
);

Future<List<String>?> showMediaPickerWith(
  BuildContext context,
  ProviderContainer container, {
  String? title,
  bool multiple = false,
  Set<MediaGroup>? groups,
  bool allowImport = true,
}) async {
  final picked = await PrismSheet.showFullScreen<List<String>>(
    context: context,
    builder: (ctx, scroll) => UncontrolledProviderScope(
      container: container,
      child: _MediaPickerBody(
        title: title ?? tr(ctx, 'Choose media', 'Elegir medios'),
        multiple: multiple,
        groups: groups,
        allowImport: allowImport,
        scroll: scroll,
      ),
    ),
  );
  if (picked != null) {
    final a = container.read(mediaHubActionsProvider);
    for (final s in picked) {
      await a.markUsed(s);
    }
  }
  return picked;
}

class _MediaPickerBody extends ConsumerStatefulWidget {
  const _MediaPickerBody({
    required this.title,
    required this.multiple,
    required this.groups,
    required this.allowImport,
    required this.scroll,
  });
  final String title;
  final bool multiple;
  final Set<MediaGroup>? groups;
  final bool allowImport;
  final ScrollController scroll;
  @override
  ConsumerState<_MediaPickerBody> createState() => _MediaPickerBodyState();
}

class _MediaPickerBodyState extends ConsumerState<_MediaPickerBody> {
  final _chosen = <String>[];
  final _search = TextEditingController();
  _PickTab _tab = _PickTab.all;
  String? _album;
  String? _owner;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _fits(MediaEntry e) {
    final g = widget.groups;
    if (g == null) return true;
    if (g.contains(e.group)) return true;
    // Chat images still count as images.
    return g.contains(MediaGroup.images) && e.isVisual;
  }

  List<MediaEntry> _items() {
    final live = ref.watch(liveMediaProvider).where(_fits);
    final q = _search.text.trim().toLowerCase();
    Iterable<MediaEntry> list = live;
    switch (_tab) {
      case _PickTab.all:
        break;
      case _PickTab.recent:
        final order = ref.watch(mediaHubSettingsProvider).recent;
        final pos = {for (var i = 0; i < order.length; i++) order[i]: i};
        final used = list.where((e) => pos.containsKey(e.src)).toList()
          ..sort((a, b) => pos[a.src]!.compareTo(pos[b.src]!));
        // Then recently added.
        list = [
          ...used,
          ...live.where((e) => !pos.containsKey(e.src)).take(40),
        ];
      case _PickTab.favorites:
        list = list.where((e) => e.favorite);
      case _PickTab.albums:
        final al = ref
            .watch(mediaAlbumsProvider)
            .where((a) => a.id == _album)
            .firstOrNull;
        if (al == null) return const [];
        final by = ref.watch(mediaBySrcProvider);
        list = albumEntries(
          al,
          by,
        ).where(_fits).where((e) => !e.isDeleted && !e.archived);
      case _PickTab.alters:
        if (_owner == null) return const [];
        list = list.where((e) => e.owners.contains(_owner));
    }
    if (q.isNotEmpty) {
      list = list.where(
        (e) =>
            e.displayName.toLowerCase().contains(q) ||
            e.tags.any((t) => t.toLowerCase().contains(q)),
      );
    }
    return list.toList();
  }

  void _toggle(MediaEntry e) {
    setState(() {
      if (!widget.multiple) {
        _chosen
          ..clear()
          ..add(e.src);
        return;
      }
      _chosen.contains(e.src) ? _chosen.remove(e.src) : _chosen.add(e.src);
    });
    if (!widget.multiple) Navigator.of(context).pop(List<String>.of(_chosen));
  }

  Future<void> _import() async {
    final g = widget.groups;
    final kinds = [
      if (g == null || g.contains(MediaGroup.images)) ...[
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
      ],
      if (g == null || g.contains(MediaGroup.videos))
        (
          MediaImportKind.video,
          tr(context, 'Video', 'Video'),
          Icons.movie_outlined,
        ),
      if (g == null || g.contains(MediaGroup.audio)) ...[
        (
          MediaImportKind.audio,
          tr(context, 'Audio file', 'Archivo de audio'),
          Icons.music_note_outlined,
        ),
        (
          MediaImportKind.record,
          tr(context, 'Record audio', 'Grabar audio'),
          Icons.mic_none,
        ),
      ],
      (
        MediaImportKind.files,
        tr(context, 'Files', 'Archivos'),
        Icons.attach_file,
      ),
    ];
    final kind = await mediaChoose<MediaImportKind>(
      context,
      title: tr(context, 'Import from device', 'Importar del dispositivo'),
      options: kinds,
    );
    if (kind == null || !mounted) return;
    final added = await importMedia(context, ref, kind);
    if (!mounted || added.isEmpty) return;
    if (!widget.multiple) {
      Navigator.of(context).pop([added.first]);
      return;
    }
    setState(() => _chosen.addAll(added.where((s) => !_chosen.contains(s))));
  }

  Future<void> _preview(MediaEntry e) => PrismSheet.show<void>(
    context: context,
    title: e.displayName,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 360),
            child: AspectRatio(
              aspectRatio: e.isVisual ? e.aspect.clamp(.5, 2) : 2,
              child: MediaThumb(
                entry: e,
                size: 700,
                radius: 14,
                fit: BoxFit.contain,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${e.cls.label(isSpanish(ctx))}${e.sizeBytes > 0 ? ' · ${formatBytes(e.sizeBytes)}' : ''}${e.width > 0 ? ' · ${e.width}×${e.height}' : ''}',
            style: Theme.of(ctx).textTheme.bodySmall,
          ),
          if (e.tags.isNotEmpty)
            Text(
              e.tags.map((t) => '#$t').join(' '),
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
          const SizedBox(height: 12),
          PrismButton(
            label: widget.multiple
                ? (_chosen.contains(e.src)
                      ? tr(ctx, 'Unselect', 'Quitar')
                      : tr(ctx, 'Select', 'Seleccionar'))
                : tr(ctx, 'Use this', 'Usar este'),
            tone: PrismButtonTone.filled,
            onPressed: () {
              Navigator.of(ctx).pop();
              _toggle(e);
            },
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = _items();
    final albums = ref.watch(mediaAlbumsProvider);
    final members =
        ref.watch(userVisibleMembersProvider).value ?? const <Member>[];
    final s = ref.watch(mediaHubSettingsProvider);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(widget.title, style: theme.textTheme.titleLarge),
              ),
              if (widget.allowImport)
                PrismIconButton(
                  icon: Icons.upload_outlined,
                  tooltip: tr(
                    context,
                    'Import from device',
                    'Importar del dispositivo',
                  ),
                  onPressed: _import,
                ),
              PrismIconButton(
                icon: Icons.close,
                tooltip: tr(context, 'Close', 'Cerrar'),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: PrismTextField(
            controller: _search,
            hintText: tr(context, 'Search', 'Buscar'),
            prefixIcon: const Icon(Icons.search),
            onChanged: (_) => setState(() {}),
          ),
        ),
        SizedBox(
          height: 46,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            children: [
              for (final (t, en, es) in const [
                (_PickTab.all, 'Library', 'Biblioteca'),
                (_PickTab.recent, 'Recent', 'Recientes'),
                (_PickTab.favorites, 'Favorites', 'Favoritos'),
                (_PickTab.albums, 'Albums', 'Álbumes'),
                (_PickTab.alters, 'Alter libraries', 'De alters'),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: PrismChip(
                    label: isSpanish(context) ? es : en,
                    selected: _tab == t,
                    onTap: () => setState(() => _tab = t),
                  ),
                ),
            ],
          ),
        ),
        if (_tab == _PickTab.albums)
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (final a in albums)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: PrismChip(
                      label: a.name,
                      selected: _album == a.id,
                      variant: PrismChipVariant.inline,
                      onTap: () => setState(() => _album = a.id),
                    ),
                  ),
              ],
            ),
          ),
        if (_tab == _PickTab.alters)
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (final m in members)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: PrismChip(
                      label: m.name,
                      selected: _owner == m.id,
                      variant: PrismChipVariant.inline,
                      onTap: () => setState(() => _owner = m.id),
                    ),
                  ),
              ],
            ),
          ),
        Expanded(
          child: items.isEmpty
              ? EmptyState(
                  icon: const Icon(Icons.photo_library_outlined),
                  title: tr(context, 'Nothing here', 'Nada aquí'),
                  subtitle: _tab == _PickTab.albums && _album == null
                      ? tr(
                          context,
                          'Choose an album above.',
                          'Elige un álbum arriba.',
                        )
                      : _tab == _PickTab.alters && _owner == null
                      ? tr(
                          context,
                          'Choose an alter above.',
                          'Elige un alter arriba.',
                        )
                      : tr(
                          context,
                          'Import something from your device.',
                          'Importa algo desde tu dispositivo.',
                        ),
                  actionLabel: widget.allowImport
                      ? tr(context, 'Import', 'Importar')
                      : null,
                  onAction: widget.allowImport ? _import : null,
                )
              : GridView.builder(
                  controller: widget.scroll,
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                  gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: s.thumb.clamp(80, 160),
                    mainAxisSpacing: 4,
                    crossAxisSpacing: 4,
                  ),
                  itemCount: items.length,
                  itemBuilder: (c, i) {
                    final e = items[i];
                    return MediaTile(
                      entry: e,
                      size: s.thumb.clamp(80, 160),
                      radius: 10,
                      selecting: widget.multiple,
                      selected: _chosen.contains(e.src),
                      showName: false,
                      showBadges: true,
                      onTap: () => _toggle(e),
                      onLongPress: () => _preview(e),
                    );
                  },
                ),
        ),
        if (widget.multiple)
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: PrismButton(
                label: _chosen.isEmpty
                    ? tr(context, 'Select items', 'Selecciona elementos')
                    : tr(
                        context,
                        'Use ${_chosen.length}',
                        'Usar ${_chosen.length}',
                      ),
                tone: PrismButtonTone.filled,
                expanded: true,
                enabled: _chosen.isNotEmpty,
                onPressed: () =>
                    Navigator.of(context).pop(List<String>.of(_chosen)),
              ),
            ),
          ),
      ],
    );
  }
}
