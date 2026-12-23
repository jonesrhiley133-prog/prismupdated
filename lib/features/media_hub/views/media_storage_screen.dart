import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/media_hub/media_data.dart';
import 'package:prism_plurality/features/media_hub/views/media_item_screen.dart';
import 'package:prism_plurality/features/media_hub/views/media_ops.dart';
import 'package:prism_plurality/features/media_hub/views/media_widgets.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Measured sizes of Prism's media folders on this device.
class DiskUsage {
  const DiskUsage(this.folders, this.temp);
  final Map<String, int> folders;
  final int temp;
}

Future<int> _dirSize(String path) async {
  final d = Directory(path);
  if (!await d.exists()) return 0;
  var total = 0;
  await for (final f in d.list(recursive: true, followLinks: false)) {
    if (f is File) {
      try {
        total += await f.length();
      } catch (_) {}
    }
  }
  return total;
}

final diskUsageProvider = FutureProvider.autoDispose<DiskUsage?>((ref) async {
  if (kIsWeb) return null;
  final support = (await getApplicationSupportDirectory()).path;
  final temp = (await getTemporaryDirectory()).path;
  final out = <String, int>{};
  for (final f in const [
    'social_videos',
    'prism_audio',
    mediaFilesFolder,
    'prism_originals',
  ]) {
    out[f] = await _dirSize(p.join(support, f));
  }
  return DiskUsage(out, await _dirSize(temp));
});

/// Media & Storage: what is stored, what can be cleaned up, and how media
/// is kept, backed up and exported. Nothing here deletes an original
/// without the user confirming it.
class MediaStorageScreen extends ConsumerWidget {
  const MediaStorageScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final es = isSpanish(context);
    final entries = ref.watch(mediaEntriesProvider);
    final live = [
      for (final e in entries)
        if (!e.isDeleted) e,
    ];
    final s = ref.watch(mediaHubSettingsProvider);
    final a = ref.read(mediaHubActionsProvider);
    final byGroup = storageByGroup(live);
    final total = byGroup.values.fold<int>(0, (x, y) => x + y);
    final dups = findDuplicates(live);
    final used = ref.watch(usedMediaSrcsProvider);
    final usageReady = ref.watch(mediaUsageProvider).hasValue;
    final unused = live
        .where(
          (e) =>
              !used.contains(e.src) &&
              e.source != MediaSource.avatar &&
              e.source != MediaSource.banner,
        )
        .toList();
    final large = live.where((e) => e.sizeBytes > 5 * 1024 * 1024).toList()
      ..sort((x, y) => y.sizeBytes.compareTo(x.sizeBytes));
    final trash = entries.where((e) => e.isDeleted).toList();
    final trashBytes = trash.fold<int>(0, (x, e) => x + e.sizeBytes);
    final broken = _brokenRefs(ref);
    final disk = ref.watch(diskUsageProvider);

    const groupColors = {
      MediaGroup.images: 0xFF3A86FF,
      MediaGroup.videos: 0xFFFF4D6D,
      MediaGroup.audio: 0xFF2EC4B6,
      MediaGroup.documents: 0xFFFF9F1C,
      MediaGroup.emojis: 0xFFFFD60A,
      MediaGroup.stickers: 0xFF8338EC,
      MediaGroup.chat: 0xFF06D6A0,
      MediaGroup.other: 0xFF8D99AE,
    };
    String groupLabel(MediaGroup g) => switch (g) {
      MediaGroup.images => tr(context, 'Images', 'Imágenes'),
      MediaGroup.videos => tr(context, 'Videos', 'Videos'),
      MediaGroup.audio => tr(context, 'Audio & music', 'Audio y música'),
      MediaGroup.documents => tr(context, 'Documents', 'Documentos'),
      MediaGroup.emojis => tr(context, 'Emojis', 'Emojis'),
      MediaGroup.stickers => tr(context, 'Stickers', 'Stickers'),
      MediaGroup.chat => tr(context, 'Chat attachments', 'Adjuntos de chat'),
      MediaGroup.other => tr(context, 'Other', 'Otros'),
    };

    Future<void> openList(
      String title,
      List<MediaEntry> list, {
      String? hint,
    }) => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _EntryListScreen(
          title: title,
          srcs: [for (final e in list) e.src],
          hint: hint,
        ),
      ),
    );

    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: tr(context, 'Media & storage', 'Medios y almacenamiento'),
        showBackButton: true,
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 4, 16, NavBarInset.of(context) + 32),
        children: [
          // Measured breakdown as one stacked bar.
          Text(formatBytes(total), style: theme.textTheme.headlineSmall),
          Text(
            tr(
              context,
              '${live.length} items in your library, measured from the stored files',
              '${live.length} elementos, medidos a partir de los archivos guardados',
            ),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 14,
              child: Row(
                children: [
                  if (total == 0)
                    Expanded(
                      child: ColoredBox(
                        color: lookFillOf(context, theme.colorScheme.surfaceContainerHighest),
                      ),
                    ),
                  for (final g in MediaGroup.values)
                    if (byGroup[g]! > 0)
                      Expanded(
                        flex: (byGroup[g]! * 1000 ~/ (total == 0 ? 1 : total))
                            .clamp(1, 1000),
                        child: ColoredBox(color: Color(groupColors[g]!)),
                      ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              for (final g in MediaGroup.values)
                if (byGroup[g]! > 0)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: Color(groupColors[g]!),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${groupLabel(g)} ${formatBytes(byGroup[g]!)}',
                        style: theme.textTheme.labelSmall,
                      ),
                    ],
                  ),
            ],
          ),
          const SizedBox(height: 8),
          disk.when(
            data: (d) => d == null
                ? const SizedBox.shrink()
                : Text(
                    tr(
                      context,
                      'On this device: videos ${formatBytes(d.folders['social_videos']!)}, audio ${formatBytes(d.folders['prism_audio']!)}, files ${formatBytes(d.folders[mediaFilesFolder]!)}, crop originals ${formatBytes(d.folders['prism_originals']!)}, temporary ${formatBytes(d.temp)}.',
                      'En este dispositivo: videos ${formatBytes(d.folders['social_videos']!)}, audio ${formatBytes(d.folders['prism_audio']!)}, archivos ${formatBytes(d.folders[mediaFilesFolder]!)}, originales ${formatBytes(d.folders['prism_originals']!)}, temporales ${formatBytes(d.temp)}.',
                    ),
                    style: theme.textTheme.bodySmall,
                  ),
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
          ),
          if (s.storageLimitMb > 0 && total > s.storageLimitMb * 1024 * 1024)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                tr(
                  context,
                  'Over your ${s.storageLimitMb} MB limit. Review large or unused files below.',
                  'Superas tu límite de ${s.storageLimitMb} MB. Revisa los archivos grandes o sin usar.',
                ),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),

          _h(context, tr(context, 'Clean up', 'Limpieza')),
          PrismListRow(
            leading: const Icon(Icons.content_copy_outlined),
            title: Text(tr(context, 'Duplicates', 'Duplicados')),
            subtitle: Text(
              dups.isEmpty
                  ? tr(
                      context,
                      'No identical files found (matched by content hash)',
                      'Sin archivos idénticos (por hash de contenido)',
                    )
                  : tr(
                      context,
                      '${dups.length} groups of identical files',
                      '${dups.length} grupos de archivos idénticos',
                    ),
            ),
            showChevron: dups.isNotEmpty,
            onTap: dups.isEmpty
                ? null
                : () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const _DuplicatesScreen(),
                    ),
                  ),
          ),
          PrismListRow(
            leading: const Icon(Icons.sd_card_alert_outlined),
            title: Text(tr(context, 'Large files', 'Archivos grandes')),
            subtitle: Text(
              tr(
                context,
                '${large.length} over 5 MB',
                '${large.length} de más de 5 MB',
              ),
            ),
            showChevron: large.isNotEmpty,
            onTap: large.isEmpty
                ? null
                : () => openList(
                    tr(context, 'Large files', 'Archivos grandes'),
                    large,
                  ),
          ),
          PrismListRow(
            leading: const Icon(Icons.link_off),
            title: Text(tr(context, 'Unused media', 'Medios sin usar')),
            subtitle: Text(
              usageReady
                  ? tr(
                      context,
                      '${unused.length} not used in any feature',
                      '${unused.length} sin usar en ninguna función',
                    )
                  : tr(
                      context,
                      'Checking where files are used…',
                      'Comprobando dónde se usan…',
                    ),
            ),
            showChevron: unused.isNotEmpty,
            onTap: unused.isEmpty || !usageReady
                ? null
                : () => openList(
                    tr(context, 'Unused media', 'Sin usar'),
                    unused,
                    hint: tr(
                      context,
                      'Nothing in Prism refers to these. They stay unless you delete them.',
                      'Nada en Prism los usa. Se quedan salvo que los elimines.',
                    ),
                  ),
          ),
          PrismListRow(
            leading: const Icon(Icons.broken_image_outlined),
            title: Text(tr(context, 'Broken references', 'Referencias rotas')),
            subtitle: Text(
              broken.isEmpty
                  ? tr(
                      context,
                      'Every referenced file is present',
                      'Todos los archivos referenciados están presentes',
                    )
                  : tr(
                      context,
                      '${broken.length} files are referenced but missing on this device',
                      '${broken.length} archivos referenciados faltan en este dispositivo',
                    ),
            ),
            showChevron: broken.isNotEmpty,
            onTap: broken.isEmpty
                ? null
                : () => _brokenSheet(context, ref, broken),
          ),
          PrismListRow(
            leading: const Icon(Icons.delete_sweep_outlined),
            title: Text(
              tr(context, 'Recently deleted', 'Eliminados recientemente'),
            ),
            subtitle: Text(
              tr(
                context,
                '${trash.length} items · ${formatBytes(trashBytes)}',
                '${trash.length} elementos · ${formatBytes(trashBytes)}',
              ),
            ),
            trailing: trash.isEmpty
                ? null
                : PrismButton(
                    label: tr(context, 'Empty', 'Vaciar'),
                    tone: PrismButtonTone.destructive,
                    density: PrismControlDensity.compact,
                    onPressed: () async {
                      final ok = await PrismDialog.confirm(
                        context: context,
                        title: tr(
                          context,
                          'Permanently delete ${trash.length} items?',
                          '¿Eliminar ${trash.length} elementos definitivamente?',
                        ),
                        message: tr(
                          context,
                          'This can\'t be undone.',
                          'No se puede deshacer.',
                        ),
                        confirmLabel: tr(
                          context,
                          'Delete forever',
                          'Eliminar para siempre',
                        ),
                        destructive: true,
                      );
                      if (!ok) return;
                      var n = 0;
                      for (final e in trash) {
                        if (await a.purge(e.src)) n++;
                      }
                      if (context.mounted)
                        PrismToast.show(
                          context,
                          message: tr(context, 'Deleted $n', 'Eliminados $n'),
                        );
                    },
                  ),
          ),
          PrismListRow(
            leading: const Icon(Icons.cleaning_services_outlined),
            title: Text(
              tr(
                context,
                'Clear temporary files',
                'Borrar archivos temporales',
              ),
            ),
            subtitle: Text(
              tr(
                context,
                'Export bundles, playback copies and other temporary files. Your media isn\'t affected.',
                'Paquetes de exportación, copias de reproducción y otros temporales. Tus medios no se ven afectados.',
              ),
            ),
            onTap: () async {
              final freed = await _clearTemp();
              ref.invalidate(diskUsageProvider);
              if (context.mounted)
                PrismToast.show(
                  context,
                  message: tr(
                    context,
                    'Freed ${formatBytes(freed)}',
                    'Liberado ${formatBytes(freed)}',
                  ),
                );
            },
          ),
          PrismListRow(
            leading: const Icon(Icons.refresh),
            title: Text(
              tr(context, 'Regenerate thumbnails', 'Regenerar miniaturas'),
            ),
            subtitle: Text(
              tr(
                context,
                'Clears decoded previews in memory so they are rebuilt from the files.',
                'Borra las vistas previas decodificadas para reconstruirlas desde los archivos.',
              ),
            ),
            onTap: () {
              PaintingBinding.instance.imageCache
                ..clear()
                ..clearLiveImages();
              ref.invalidate(localMediaFilesProvider);
              PrismToast.show(
                context,
                message: tr(
                  context,
                  'Thumbnails will be rebuilt',
                  'Se reconstruirán las miniaturas',
                ),
              );
            },
          ),

          _h(context, tr(context, 'Keeping media', 'Conservación')),
          PrismSelect<int>(
            labelText: tr(
              context,
              'Keep deleted items for',
              'Conservar eliminados durante',
            ),
            value: s.retentionDays,
            items: [
              for (final d in const [7, 14, 30, 60, 90])
                PrismSelectItem(
                  value: d,
                  label: tr(context, '$d days', '$d días'),
                ),
              PrismSelectItem(
                value: 0,
                label: tr(context, 'Until I empty it', 'Hasta que lo vacíe'),
              ),
            ],
            onChanged: (v) => a.saveSettings({'retention': v ?? 30}),
          ),
          const SizedBox(height: 10),
          PrismSelect<int>(
            labelText: tr(context, 'Library size warning', 'Aviso de tamaño'),
            value: s.storageLimitMb,
            items: [
              PrismSelectItem(
                value: 0,
                label: tr(context, 'No limit', 'Sin límite'),
              ),
              for (final m in const [250, 500, 1024, 2048, 5120])
                PrismSelectItem(
                  value: m,
                  label: m >= 1024 ? '${m ~/ 1024} GB' : '$m MB',
                ),
            ],
            onChanged: (v) => a.saveSettings({'limitMb': v ?? 0}),
          ),
          const SizedBox(height: 10),
          PrismSelect<String>(
            labelText: tr(
              context,
              'Download quality for shared media',
              'Calidad de descarga',
            ),
            value: s.downloadQuality,
            items: [
              PrismSelectItem(
                value: 'original',
                label: tr(context, 'Original', 'Original'),
              ),
              PrismSelectItem(
                value: 'wifi',
                label: tr(
                  context,
                  'Original on Wi-Fi only',
                  'Original solo con Wi-Fi',
                ),
              ),
              PrismSelectItem(
                value: 'saver',
                label: tr(
                  context,
                  'Data saver (previews first)',
                  'Ahorro de datos',
                ),
              ),
            ],
            onChanged: (v) => a.saveSettings({'dlQuality': v ?? 'original'}),
          ),
          PrismSwitchRow(
            title: tr(
              context,
              'Save picked files to the library',
              'Guardar archivos elegidos en la biblioteca',
            ),
            subtitle: tr(
              context,
              'When off, files picked for one feature stay attached to it but don\'t appear under Recently added.',
              'Si está desactivado, no aparecen en Añadidos recientemente.',
            ),
            value: s.saveImports,
            onChanged: (v) => a.saveSettings({'saveImports': v}),
          ),
          PrismSwitchRow(
            title: tr(
              context,
              'Keep media on this device only',
              'Mantener medios solo en este dispositivo',
            ),
            subtitle: tr(
              context,
              'Excludes media files from cloud backups. Metadata and albums still back up.',
              'Excluye los archivos de las copias en la nube. Los metadatos y álbumes sí se copian.',
            ),
            value: s.localOnly,
            onChanged: (v) => a.saveSettings({'localOnly': v}),
          ),

          _h(
            context,
            tr(context, 'Backups & exports', 'Copias y exportaciones'),
          ),
          PrismSwitchRow(
            title: tr(
              context,
              'Include chat attachments',
              'Incluir adjuntos de chat',
            ),
            value: s.backupChat,
            onChanged: (v) => a.saveSettings({'backupChat': v}),
          ),
          PrismSwitchRow(
            title: tr(
              context,
              'Include private media',
              'Incluir medios privados',
            ),
            value: s.backupPrivate,
            onChanged: (v) => a.saveSettings({'backupPrivate': v}),
          ),
          PrismSwitchRow(
            title: tr(context, 'Include documents', 'Incluir documentos'),
            subtitle: tr(
              context,
              'Turn off to keep sensitive documents out of exports.',
              'Desactívalo para dejar fuera documentos sensibles.',
            ),
            value: s.backupDocs,
            onChanged: (v) => a.saveSettings({'backupDocs': v}),
          ),
          PrismListRow(
            leading: const Icon(Icons.archive_outlined),
            title: Text(
              tr(
                context,
                'Export whole library',
                'Exportar toda la biblioteca',
              ),
            ),
            subtitle: Text(
              tr(
                context,
                'A ZIP of your files plus a metadata file with albums, tags and descriptions.',
                'Un ZIP con tus archivos y un archivo de metadatos con álbumes, etiquetas y descripciones.',
              ),
            ),
            onTap: () => shareMedia(
              context,
              ref,
              exportableEntries(ref, live),
              zipName: 'prism-library',
              withMetadata: true,
              albums: ref.read(mediaAlbumsProvider),
            ),
          ),
          PrismListRow(
            leading: const Icon(Icons.person_outline),
            title: Text(
              tr(
                context,
                'Export an alter\'s library',
                'Exportar la biblioteca de un alter',
              ),
            ),
            onTap: () async {
              final members =
                  ref.read(userVisibleMembersProvider).value ??
                  const <Member>[];
              final id = await mediaChoose<String>(
                context,
                title: tr(context, 'Whose library?', '¿De quién?'),
                options: [
                  for (final m in members) (m.id, m.name, Icons.person_outline),
                ],
              );
              if (id == null || !context.mounted) return;
              final name = members.firstWhere((m) => m.id == id).name;
              await shareMedia(
                context,
                ref,
                exportableEntries(
                  ref,
                  live.where((e) => e.owners.contains(id)).toList(),
                ),
                zipName: 'prism-$name',
                withMetadata: true,
              );
            },
          ),
          PrismListRow(
            leading: const Icon(Icons.photo_album_outlined),
            title: Text(tr(context, 'Export an album', 'Exportar un álbum')),
            onTap: () async {
              final albums = ref.read(mediaAlbumsProvider);
              final id = await mediaChoose<String>(
                context,
                title: tr(context, 'Which album?', '¿Qué álbum?'),
                options: [
                  for (final al in albums)
                    (al.id, al.name, Icons.photo_album_outlined),
                ],
              );
              if (id == null || !context.mounted) return;
              final al = albums.firstWhere((x) => x.id == id);
              await shareMedia(
                context,
                ref,
                exportableEntries(
                  ref,
                  albumEntries(al, ref.read(mediaBySrcProvider)),
                ),
                zipName: al.name,
                withMetadata: true,
                albums: [al],
              );
            },
          ),
          const SizedBox(height: 12),
          Text(
            es
                ? 'Prism nunca elimina originales automáticamente. Solo se eliminan definitivamente los elementos que tú pusiste en Eliminados, cuando pasa el plazo que elijas.'
                : 'Prism never deletes originals on its own. Only items you moved to Recently deleted are removed for good, after the period you choose.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// Applies the backup toggles to an export.
List<MediaEntry> exportableEntries(WidgetRef ref, List<MediaEntry> list) {
  final s = ref.read(mediaHubSettingsProvider);
  return [
    for (final e in list)
      if ((s.backupChat || e.source != MediaSource.chat) &&
          (s.backupPrivate || !e.isPrivate) &&
          (s.backupDocs || e.cls != MediaClass.document))
        e,
  ];
}

/// File references used somewhere that have no file on this device.
List<String> _brokenRefs(WidgetRef ref) {
  final usage =
      ref.watch(mediaUsageProvider).value ?? const <String, List<MediaUse>>{};
  final files = ref.watch(localMediaFilesProvider);
  if (!files.hasValue) return const [];
  final bySrc = ref.watch(mediaBySrcProvider);
  return [
    for (final k in usage.keys)
      if ((k.startsWith('video:') ||
              k.startsWith('audio:') ||
              k.startsWith('file:')) &&
          !bySrc.containsKey(k))
        k,
  ];
}

Future<void> _brokenSheet(
  BuildContext context,
  WidgetRef ref,
  List<String> broken,
) {
  return PrismSheet.show<void>(
    context: context,
    title: tr(context, 'Missing files', 'Archivos que faltan'),
    builder: (ctx) => Consumer(
      builder: (ctx, ref, _) {
        final usage = ref.watch(mediaUsageProvider).value ?? const {};
        return ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(0, 0, 0, 16),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                tr(
                  ctx,
                  'These were added on another device or removed outside Prism. Re-add the file there, replace it with something from your library, or remove the reference.',
                  'Se añadieron en otro dispositivo o se quitaron fuera de Prism. Vuelve a añadirlos, reemplázalos o quita la referencia.',
                ),
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
            ),
            for (final src in broken)
              PrismListRow(
                leading: const Icon(Icons.broken_image_outlined),
                title: Text(src, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(
                  [
                    for (final u in usage[src] ?? const <MediaUse>[])
                      usageLabel(ctx, u),
                  ].join(', '),
                ),
                trailing: PrismPopupMenu<String>(
                  icon: Icons.more_vert,
                  items: [
                    PrismMenuItem(
                      value: 'replace',
                      label: tr(ctx, 'Replace with…', 'Reemplazar por…'),
                      icon: Icons.swap_horiz,
                    ),
                    PrismMenuItem(
                      value: 'remove',
                      label: tr(ctx, 'Remove references', 'Quitar referencias'),
                      icon: Icons.link_off,
                      destructive: true,
                    ),
                  ],
                  onSelected: (v) async {
                    final a = ref.read(mediaHubActionsProvider);
                    if (v == 'replace') {
                      final r = await pickFromLibrary(
                        ctx,
                        ref,
                        title: tr(ctx, 'Replace with', 'Reemplazar por'),
                      );
                      if (r != null && r.isNotEmpty)
                        await a.replaceReferences(src, r.first);
                    } else {
                      final ids = {
                        for (final u in usage[src] ?? const <MediaUse>[])
                          u.recordId,
                      };
                      await a.removeReferences(src, ids);
                    }
                  },
                ),
              ),
          ],
        );
      },
    ),
  );
}

Future<int> _clearTemp() async {
  if (kIsWeb) return 0;
  final dir = await getTemporaryDirectory();
  var freed = 0;
  await for (final f in dir.list(followLinks: false)) {
    final name = p.basename(f.path);
    // Only Prism's own temporary files.
    if (!name.startsWith('prism')) continue;
    try {
      if (f is File) {
        freed += await f.length();
        await f.delete();
      } else if (f is Directory) {
        freed += await _dirSize(f.path);
        await f.delete(recursive: true);
      }
    } catch (_) {}
  }
  return freed;
}

Widget _h(BuildContext context, String t) => Padding(
  padding: const EdgeInsets.fromLTRB(4, 24, 4, 6),
  child: Text(t, style: Theme.of(context).textTheme.titleMedium),
);

class _EntryListScreen extends ConsumerWidget {
  const _EntryListScreen({required this.title, required this.srcs, this.hint});
  final String title;
  final List<String> srcs;
  final String? hint;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final by = ref.watch(mediaBySrcProvider);
    final list = [
      for (final s in srcs) ?by[s],
    ].where((e) => !e.isDeleted).toList();
    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: title,
        showBackButton: true,
        actions: [
          if (list.isNotEmpty)
            PrismTopBarAction(
              icon: Icons.delete_outline,
              tooltip: tr(
                context,
                'Review and delete all',
                'Revisar y eliminar todo',
              ),
              onPressed: () => safeDeleteMedia(context, ref, list),
            ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.only(bottom: NavBarInset.of(context) + 24),
        children: [
          if (hint != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(hint!, style: Theme.of(context).textTheme.bodySmall),
            ),
          for (final e in list)
            PrismListRow(
              leading: SizedBox(
                width: 48,
                height: 48,
                child: MediaThumb(entry: e, size: 48, radius: 8),
              ),
              title: Text(
                e.displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                '${e.cls.label(isSpanish(context))} · ${formatBytes(e.sizeBytes)}',
              ),
              onTap: () => openMediaItem(context, e.src),
            ),
        ],
      ),
    );
  }
}

/// Identical files side by side; keep one and point everything at it.
class _DuplicatesScreen extends ConsumerWidget {
  const _DuplicatesScreen();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groups = findDuplicates([
      for (final e in ref.watch(mediaEntriesProvider))
        if (!e.isDeleted) e,
    ]);
    final usage = ref.watch(mediaUsageProvider).value ?? const {};
    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: tr(context, 'Duplicates', 'Duplicados'),
        showBackButton: true,
      ),
      body: groups.isEmpty
          ? EmptyState(
              icon: const Icon(Icons.check_circle_outline),
              title: tr(context, 'No duplicates', 'Sin duplicados'),
              subtitle: tr(
                context,
                'Every file is stored once.',
                'Cada archivo se guarda una vez.',
              ),
            )
          : ListView(
              padding: EdgeInsets.fromLTRB(
                16,
                4,
                16,
                NavBarInset.of(context) + 24,
              ),
              children: [
                Text(
                  tr(
                    context,
                    'Merging keeps the copy you choose, points every place that used the others at it, and moves the others to Recently deleted.',
                    'Al combinar se conserva la copia elegida, todo pasa a usarla y las demás van a Eliminados.',
                  ),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                for (final g in groups) ...[
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 132,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        for (final e in g)
                          Padding(
                            padding: const EdgeInsets.only(right: 10),
                            child: GestureDetector(
                              onTap: () => openMediaItem(context, e.src),
                              child: SizedBox(
                                width: 96,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SizedBox(
                                      width: 96,
                                      height: 84,
                                      child: MediaThumb(
                                        entry: e,
                                        size: 96,
                                        radius: 10,
                                      ),
                                    ),
                                    Text(
                                      e.displayName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.labelSmall,
                                    ),
                                    Text(
                                      tr(
                                        context,
                                        'Used ${usage[e.src]?.length ?? 0}×',
                                        'Usado ${usage[e.src]?.length ?? 0}×',
                                      ),
                                      style: Theme.of(
                                        context,
                                      ).textTheme.labelSmall,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: PrismButton(
                      label: tr(
                        context,
                        'Keep one & merge',
                        'Conservar uno y combinar',
                      ),
                      icon: Icons.merge_type,
                      density: PrismControlDensity.compact,
                      onPressed: () async {
                        final keep = await mediaChoose<String>(
                          context,
                          title: tr(
                            context,
                            'Which copy to keep?',
                            '¿Qué copia conservar?',
                          ),
                          options: [
                            for (final e in g)
                              (
                                e.src,
                                '${e.displayName} · ${formatBytes(e.sizeBytes)}',
                                Icons.image_outlined,
                              ),
                          ],
                        );
                        if (keep == null) return;
                        final a = ref.read(mediaHubActionsProvider);
                        for (final e in g) {
                          if (e.src == keep) continue;
                          await a.replaceReferences(e.src, keep);
                          for (final al in ref.read(mediaAlbumsProvider)) {
                            if (al.items.contains(e.src)) {
                              await a.addToAlbum(al.id, [keep]);
                              await a.removeFromAlbum(al.id, [e.src]);
                            }
                          }
                          if (e.source != MediaSource.avatar &&
                              e.source != MediaSource.banner)
                            await a.softDelete(e.src);
                        }
                        if (context.mounted)
                          PrismToast.show(
                            context,
                            message: tr(context, 'Merged', 'Combinado'),
                          );
                      },
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}
