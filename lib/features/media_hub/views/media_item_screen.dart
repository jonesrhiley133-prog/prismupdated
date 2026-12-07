import 'package:go_router/go_router.dart';

import 'package:prism_plurality/core/database/database_providers.dart';
import 'package:prism_plurality/core/router/app_routes.dart';
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/links/providers/link_providers.dart';
import 'package:prism_plurality/features/links/views/record_opener.dart';
import 'package:prism_plurality/features/media_hub/media_data.dart';
import 'package:prism_plurality/features/media_hub/views/media_album_screen.dart';
import 'package:prism_plurality/features/media_hub/views/media_editor_screen.dart';
import 'package:prism_plurality/features/media_hub/views/media_ops.dart';
import 'package:prism_plurality/features/media_hub/views/media_player.dart';
import 'package:prism_plurality/features/media_hub/views/media_widgets.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

Future<void> openMediaItem(BuildContext context, String src) => Navigator.of(
  context,
).push(MaterialPageRoute<void>(builder: (_) => MediaItemScreen(src: src)));

/// Everything about one file: preview, details, organisation, where it is
/// used, and what can be done with it.
class MediaItemScreen extends ConsumerStatefulWidget {
  const MediaItemScreen({super.key, required this.src});
  final String src;
  @override
  ConsumerState<MediaItemScreen> createState() => _MediaItemScreenState();
}

class _MediaItemScreenState extends ConsumerState<MediaItemScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(mediaHubActionsProvider).markViewed(widget.src);
    });
  }

  @override
  Widget build(BuildContext context) {
    final e = ref.watch(mediaEntryProvider(widget.src));
    if (e == null) {
      return PrismPageScaffold(
        topBar: PrismTopBar(
          title: tr(context, 'Media', 'Medio'),
          showBackButton: true,
        ),
        body: EmptyState(
          icon: const Icon(Icons.broken_image_outlined),
          title: tr(context, 'File not found', 'Archivo no encontrado'),
          subtitle: tr(
            context,
            'It may have been permanently deleted.',
            'Puede que se haya eliminado definitivamente.',
          ),
        ),
      );
    }
    final es = isSpanish(context);
    final theme = Theme.of(context);
    final a = ref.read(mediaHubActionsProvider);
    final albums = ref
        .watch(mediaAlbumsProvider)
        .where((x) => x.items.contains(e.src))
        .toList();
    final uses =
        ref.watch(mediaUsageProvider.select((v) => v.value?[e.src])) ??
        const <MediaUse>[];
    final usageLoading = ref.watch(mediaUsageProvider).isLoading;
    final members = ref.watch(allMembersProvider).value ?? const <Member>[];
    final playable =
        e.cls == MediaClass.video ||
        e.cls == MediaClass.audio ||
        e.cls == MediaClass.music;

    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: e.displayName,
        showBackButton: true,
        actions: [
          PrismTopBarAction(
            icon: e.favorite ? Icons.favorite : Icons.favorite_border,
            tooltip: tr(context, 'Favorite', 'Favorito'),
            onPressed: () => a.setFavorite(e.src, !e.favorite),
          ),
          PrismPopupMenu<String>(
            icon: Icons.more_vert,
            items: [
              if (e.editable)
                PrismMenuItem(
                  value: 'edit',
                  label: tr(context, 'Edit image', 'Editar imagen'),
                  icon: Icons.tune,
                ),
              PrismMenuItem(
                value: 'album',
                label: tr(context, 'Add to album', 'Añadir a álbum'),
                icon: Icons.photo_album_outlined,
              ),
              PrismMenuItem(
                value: 'share',
                label: tr(context, 'Share / export', 'Compartir / exportar'),
                icon: Icons.ios_share,
              ),
              if (!e.isVisual)
                PrismMenuItem(
                  value: 'poster',
                  label: tr(context, 'Choose thumbnail', 'Elegir miniatura'),
                  icon: Icons.image_outlined,
                ),
              PrismMenuItem(
                value: 'replace',
                label: tr(
                  context,
                  'Replace everywhere with…',
                  'Reemplazar en todas partes por…',
                ),
                icon: Icons.swap_horiz,
              ),
              if (e.isDeleted)
                PrismMenuItem(
                  value: 'restore',
                  label: tr(context, 'Restore', 'Restaurar'),
                  icon: Icons.restore,
                )
              else
                PrismMenuItem(
                  value: 'archive',
                  label: e.archived
                      ? tr(context, 'Unarchive', 'Desarchivar')
                      : tr(context, 'Archive', 'Archivar'),
                  icon: Icons.archive_outlined,
                ),
              PrismMenuItem(
                value: 'delete',
                label: tr(context, 'Delete…', 'Eliminar…'),
                icon: Icons.delete_outline,
                destructive: true,
              ),
            ],
            onSelected: (v) => _menu(v, e),
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 4, 16, NavBarInset.of(context) + 32),
        children: [
          if (playable)
            MediaPlayerView(entry: e)
          else
            GestureDetector(
              onTap: e.isVisual ? () => _fullscreen(e) : null,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 420),
                child: AspectRatio(
                  aspectRatio: e.isVisual ? e.aspect.clamp(0.5, 2.2) : 2,
                  child: MediaThumb(
                    entry: e,
                    size: 900,
                    radius: 18,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
          if (e.isDeleted)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: _notice(
                context,
                Icons.delete_outline,
                tr(
                  context,
                  'In Recently deleted. Restore it to use it again.',
                  'En Eliminados. Restáuralo para volver a usarlo.',
                ),
              ),
            ),
          const SizedBox(height: 12),
          // Quick actions.
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (e.editable)
                PrismButton(
                  label: tr(context, 'Edit', 'Editar'),
                  icon: Icons.tune,
                  density: PrismControlDensity.compact,
                  onPressed: () => openImageEditor(context, ref, e),
                ),
              PrismButton(
                label: tr(context, 'Album', 'Álbum'),
                icon: Icons.photo_album_outlined,
                density: PrismControlDensity.compact,
                onPressed: () => _menu('album', e),
              ),
              PrismButton(
                label: tr(context, 'Share', 'Compartir'),
                icon: Icons.ios_share,
                density: PrismControlDensity.compact,
                onPressed: () => _menu('share', e),
              ),
              PrismButton(
                label: tr(context, 'Copy reference', 'Copiar referencia'),
                icon: Icons.link,
                density: PrismControlDensity.compact,
                onPressed: () => copyText(context, e.src),
              ),
            ],
          ),
          _section(context, tr(context, 'Details', 'Detalles')),
          PrismListRow(
            dense: true,
            leading: const Icon(Icons.drive_file_rename_outline),
            title: Text(tr(context, 'Name', 'Nombre')),
            subtitle: Text(e.displayName),
            onTap: () async {
              final t = await mediaAskText(
                context,
                title: tr(context, 'Rename', 'Renombrar'),
                initial: e.displayName,
              );
              if (t != null && t.trim().isNotEmpty)
                await a.rename(e.src, t.trim());
            },
          ),
          PrismListRow(
            dense: true,
            leading: Icon(mediaIcon(e)),
            title: Text(tr(context, 'Type', 'Tipo')),
            subtitle: Text(
              e.cls == e.detected
                  ? '${e.cls.label(es)} · ${tr(context, 'detected', 'detectado')}'
                  : '${e.cls.label(es)} · ${tr(context, 'set by you', 'elegido por ti')}',
            ),
            onTap: () async {
              final c = await mediaChoose<MediaClass?>(
                context,
                title: tr(context, 'Classify as', 'Clasificar como'),
                selected: e.cls,
                options: [
                  (
                    null,
                    tr(
                      context,
                      'Automatic (${e.detected.label(es)})',
                      'Automático (${e.detected.label(es)})',
                    ),
                    Icons.auto_awesome_outlined,
                  ),
                  for (final c in MediaClass.values) (c, c.label(es), null),
                ],
              );
              if (!context.mounted) return;
              await a.setClass(e.src, c);
            },
          ),
          PrismListRow(
            dense: true,
            leading: const Icon(Icons.notes_outlined),
            title: Text(tr(context, 'Description', 'Descripción')),
            subtitle: Text(
              e.description.isEmpty
                  ? tr(context, 'Add a description', 'Añadir descripción')
                  : e.description,
            ),
            onTap: () async {
              final t = await mediaAskText(
                context,
                title: tr(context, 'Description', 'Descripción'),
                initial: e.description,
                maxLines: 5,
              );
              if (t != null) await a.setDescription(e.src, t.trim());
            },
          ),
          if (e.isVisual)
            PrismListRow(
              dense: true,
              leading: const Icon(Icons.accessibility_new),
              title: Text(tr(context, 'Alt text', 'Texto alternativo')),
              subtitle: Text(
                e.alt.isEmpty
                    ? tr(
                        context,
                        'Describe the image for screen readers',
                        'Describe la imagen para lectores de pantalla',
                      )
                    : e.alt,
              ),
              onTap: () async {
                final t = await mediaAskText(
                  context,
                  title: tr(context, 'Alt text', 'Texto alternativo'),
                  initial: e.alt,
                  maxLines: 3,
                );
                if (t != null) await a.setAlt(e.src, t.trim());
              },
            ),
          PrismListRow(
            dense: true,
            leading: const Icon(Icons.sell_outlined),
            title: Text(tr(context, 'Tags', 'Etiquetas')),
            subtitle: Text(
              e.tags.isEmpty
                  ? tr(context, 'No tags', 'Sin etiquetas')
                  : e.tags.map((t) => '#$t').join('  '),
            ),
            onTap: () async {
              final t = await mediaAskText(
                context,
                title: tr(context, 'Tags', 'Etiquetas'),
                initial: e.tags.join(', '),
                hint: 'cozy, art',
              );
              if (t != null) await a.setTags(e.src, parseTagInput(t));
            },
          ),
          PrismListRow(
            dense: true,
            leading: const Icon(Icons.person_outline),
            title: Text(tr(context, 'Belongs to', 'Pertenece a')),
            subtitle: Text(
              e.owners.isEmpty
                  ? tr(context, 'Shared system media', 'Medio del sistema')
                  : [
                      for (final m in members)
                        if (e.owners.contains(m.id)) m.name,
                    ].join(', '),
            ),
            onTap: () async {
              final r = await mediaPickMembers(context, ref, initial: e.owners);
              if (r != null) await a.setOwners(e.src, r);
            },
          ),
          // Rating and colour label.
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(
              children: [
                for (var i = 1; i <= 5; i++)
                  GestureDetector(
                    onTap: () => a.setRating(e.src, e.rating == i ? 0 : i),
                    child: Padding(
                      padding: const EdgeInsets.only(right: 2),
                      child: Icon(
                        i <= e.rating ? Icons.star : Icons.star_border,
                        color: Colors.amber,
                        size: 26,
                        semanticLabel: tr(context, '$i stars', '$i estrellas'),
                      ),
                    ),
                  ),
                const Spacer(),
                for (var i = 0; i < mediaColorLabels.length; i++)
                  GestureDetector(
                    onTap: () =>
                        a.setColor(e.src, e.colorLabel == i ? null : i),
                    child: Container(
                      width: 22,
                      height: 22,
                      margin: const EdgeInsets.only(left: 4),
                      decoration: BoxDecoration(
                        color: Color(mediaColorLabels[i]),
                        shape: BoxShape.circle,
                        border: e.colorLabel == i
                            ? Border.all(
                                color: theme.colorScheme.onSurface,
                                width: 2,
                              )
                            : null,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          PrismSwitchRow(
            title: tr(context, 'Private', 'Privado'),
            subtitle: tr(
              context,
              'Excluded from exports unless you include private media, and never shared to Social.',
              'Excluido de exportaciones salvo que incluyas lo privado, y nunca compartido en Social.',
            ),
            value: e.isPrivate,
            onChanged: (v) => a.setPrivate(e.src, v),
          ),
          _customFields(context, e),
          _section(context, tr(context, 'File', 'Archivo')),
          _kv(
            context,
            tr(context, 'Stored in', 'Guardado en'),
            _sourceLabel(context, e.source),
          ),
          if (e.name.isNotEmpty)
            _kv(
              context,
              tr(context, 'Original name', 'Nombre original'),
              e.name,
            ),
          if (e.mime.isNotEmpty)
            _kv(context, tr(context, 'Format', 'Formato'), e.mime),
          if (e.sizeBytes > 0)
            _kv(
              context,
              tr(context, 'Size', 'Tamaño'),
              formatBytes(e.sizeBytes),
            ),
          if (e.width > 0)
            _kv(
              context,
              tr(context, 'Dimensions', 'Dimensiones'),
              '${e.width} × ${e.height}',
            ),
          if (e.durationMs > 0)
            _kv(
              context,
              tr(context, 'Duration', 'Duración'),
              Duration(milliseconds: e.durationMs).toString().split('.').first,
            ),
          _kv(
            context,
            tr(context, 'Added', 'Añadido'),
            _date(context, e.addedAt),
          ),
          if (e.editedAt != null)
            _kv(
              context,
              tr(context, 'Edited', 'Editado'),
              _date(context, e.editedAt!),
            ),
          if (e.usedAt != null)
            _kv(
              context,
              tr(context, 'Last used', 'Último uso'),
              _date(context, e.usedAt!),
            ),
          if (e.hash != null)
            _kv(context, 'SHA-256', '${e.hash!.substring(0, 16)}…'),
          _kv(context, tr(context, 'Reference', 'Referencia'), e.src),
          _section(context, tr(context, 'Albums', 'Álbumes')),
          if (albums.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                tr(context, 'Not in any album.', 'No está en ningún álbum.'),
                style: theme.textTheme.bodySmall,
              ),
            )
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final al in albums)
                  PrismChip(
                    label: al.name,
                    selected: false,
                    avatar: const Icon(Icons.photo_album_outlined, size: 16),
                    onTap: () => openAlbum(context, al.id),
                  ),
              ],
            ),
          _section(context, tr(context, 'Used in', 'Usado en')),
          if (usageLoading && uses.isEmpty)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Center(child: PrismLoadingState(size: 28)),
            )
          else if (uses.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                tr(
                  context,
                  'Not used anywhere yet. Deleting it won\'t affect anything else.',
                  'Aún no se usa en ningún sitio. Eliminarlo no afecta a nada más.',
                ),
                style: theme.textTheme.bodySmall,
              ),
            )
          else
            for (final u in uses)
              PrismListRow(
                dense: true,
                leading: Icon(_useIcon(u.kind)),
                title: Text(usageLabel(context, u)),
                subtitle: Text(featureLabelForKind(context, u.kind)),
                showChevron: true,
                onTap: () => openMediaUse(context, ref, u),
              ),
        ],
      ),
    );
  }

  Widget _customFields(BuildContext context, MediaEntry e) {
    final a = ref.read(mediaHubActionsProvider);
    final custom = e.custom;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final kv in custom.entries)
          PrismListRow(
            dense: true,
            leading: const Icon(Icons.label_outline),
            title: Text(kv.key),
            subtitle: Text(kv.value),
            trailing: PrismIconButton(
              icon: Icons.close,
              size: 32,
              tooltip: tr(context, 'Remove', 'Quitar'),
              onPressed: () => a.setCustom(e.src, {...custom}..remove(kv.key)),
            ),
            onTap: () async {
              final v = await mediaAskText(
                context,
                title: kv.key,
                initial: kv.value,
              );
              if (v != null) await a.setCustom(e.src, {...custom, kv.key: v});
            },
          ),
        PrismListRow(
          dense: true,
          leading: const Icon(Icons.add),
          title: Text(tr(context, 'Add custom field', 'Añadir campo')),
          onTap: () async {
            final k = await mediaAskText(
              context,
              title: tr(context, 'Field name', 'Nombre del campo'),
              hint: tr(context, 'Artist', 'Artista'),
            );
            if (k == null || k.trim().isEmpty || !context.mounted) return;
            final v = await mediaAskText(context, title: k.trim());
            if (v == null) return;
            await a.setCustom(e.src, {...custom, k.trim(): v});
          },
        ),
      ],
    );
  }

  Future<void> _fullscreen(MediaEntry e) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (ctx) => Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            Positioned.fill(
              child: InteractiveViewer(
                maxScale: 6,
                child: Center(
                  child: MediaThumb(
                    entry: e,
                    size: 2000,
                    radius: 0,
                    fit: BoxFit.contain,
                    showType: false,
                  ),
                ),
              ),
            ),
            SafeArea(
              child: PrismIconButton(
                icon: Icons.close,
                color: Colors.white,
                tooltip: tr(ctx, 'Close', 'Cerrar'),
                onPressed: () => Navigator.of(ctx).pop(),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Future<void> _menu(String v, MediaEntry e) async {
    final a = ref.read(mediaHubActionsProvider);
    switch (v) {
      case 'edit':
        await openImageEditor(context, ref, e);
      case 'album':
        final id = await pickAlbum(context, ref);
        if (id != null) await a.addToAlbum(id, [e.src]);
      case 'share':
        await shareMedia(context, ref, [e]);
      case 'poster':
        final r = await pickFromLibrary(
          context,
          ref,
          title: tr(context, 'Thumbnail', 'Miniatura'),
          groups: {MediaGroup.images},
        );
        if (r != null && r.isNotEmpty)
          await a.setField(e.src, 'poster', r.first);
      case 'replace':
        final r = await pickFromLibrary(
          context,
          ref,
          title: tr(context, 'Replace with', 'Reemplazar por'),
        );
        if (r == null || r.isEmpty || r.first == e.src) return;
        final n = await a.replaceReferences(e.src, r.first);
        if (mounted) {
          PrismToast.show(
            context,
            message: tr(context, 'Updated $n places', 'Actualizados $n sitios'),
          );
        }
      case 'restore':
        await a.restore(e.src);
      case 'archive':
        await a.archive(e.src, !e.archived);
      case 'delete':
        await safeDeleteMedia(context, ref, [e]);
        if (mounted && ref.read(mediaEntryProvider(e.src)) == null)
          Navigator.of(context).pop();
    }
  }
}

IconData _useIcon(String kind) {
  if (kind.startsWith('member')) return Icons.person_outline;
  if (kind.startsWith('chat')) return Icons.chat_bubble_outline;
  if (kind.startsWith('library')) return Icons.local_offer_outlined;
  if (kind.startsWith('journal')) return Icons.book_outlined;
  if (kind.startsWith('scrapbook')) return Icons.collections_bookmark_outlined;
  if (kind.startsWith('emoji')) return Icons.emoji_emotions_outlined;
  return Icons.open_in_new;
}

/// Goes to the place a file is used.
Future<void> openMediaUse(
  BuildContext context,
  WidgetRef ref,
  MediaUse u,
) async {
  final id = u.recordId;
  if (id.startsWith('member:')) {
    await context.push(AppRoutePaths.member(id.substring(7)));
    return;
  }
  if (id.startsWith('msg:')) {
    final m = await ref
        .read(chatMessageRepositoryProvider)
        .getMessageById(id.substring(4));
    if (m == null || !context.mounted) return;
    await context.push(AppRoutePaths.chatConversation(m.conversationId));
    return;
  }
  if (id.startsWith('lib:')) {
    await context.push(AppRoutePaths.settingsMedia);
    return;
  }
  final info = ref.read(recordCatalogProvider)['rec:$id'];
  if (info != null) {
    await openRecord(context, ref, info);
    return;
  }
  if (context.mounted) {
    PrismToast.show(
      context,
      message: tr(
        context,
        'That item can\'t be opened from here.',
        'Ese elemento no se puede abrir desde aquí.',
      ),
    );
  }
}

String _sourceLabel(BuildContext context, MediaSource s) => switch (s) {
  MediaSource.image => tr(
    context,
    'Prism images (synced)',
    'Imágenes de Prism (sincronizadas)',
  ),
  MediaSource.library => tr(
    context,
    'Encrypted image library',
    'Biblioteca cifrada',
  ),
  MediaSource.chat => tr(
    context,
    'Encrypted chat attachments',
    'Adjuntos de chat cifrados',
  ),
  MediaSource.video => tr(
    context,
    'Videos on this device',
    'Videos en este dispositivo',
  ),
  MediaSource.audio => tr(
    context,
    'Audio on this device',
    'Audio en este dispositivo',
  ),
  MediaSource.file => tr(
    context,
    'Files on this device',
    'Archivos en este dispositivo',
  ),
  MediaSource.avatar => tr(context, 'Alter profile picture', 'Foto de perfil'),
  MediaSource.banner => tr(context, 'Alter banner', 'Banner de alter'),
};

String _date(BuildContext context, DateTime d) =>
    MaterialLocalizations.of(context).formatMediumDate(d.toLocal()) +
    ' · ${TimeOfDay.fromDateTime(d.toLocal()).format(context)}';

Widget _section(BuildContext context, String t) => Padding(
  padding: const EdgeInsets.fromLTRB(4, 22, 4, 6),
  child: Text(t, style: Theme.of(context).textTheme.titleMedium),
);

Widget _kv(BuildContext context, String k, String v) => Padding(
  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: 120,
        child: Text(k, style: Theme.of(context).textTheme.bodySmall),
      ),
      Expanded(
        child: SelectableText(v, style: Theme.of(context).textTheme.bodyMedium),
      ),
    ],
  ),
);

Widget _notice(BuildContext context, IconData i, String t) => Container(
  padding: const EdgeInsets.all(12),
  decoration: BoxDecoration(
    color: Theme.of(context).colorScheme.errorContainer.withValues(alpha: 0.4),
    borderRadius: BorderRadius.circular(12),
  ),
  child: Row(
    children: [
      Icon(i, size: 18),
      const SizedBox(width: 8),
      Expanded(child: Text(t)),
    ],
  ),
);
