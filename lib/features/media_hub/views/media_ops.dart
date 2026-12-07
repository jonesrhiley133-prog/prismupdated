import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:prism_plurality/features/media_hub/media_data.dart';
import 'package:prism_plurality/features/media_hub/views/media_widgets.dart';
import 'package:prism_plurality/features/social/services/social_media.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// What the user can add to the library.
enum MediaImportKind { photos, camera, video, audio, record, files }

/// Imports into the library. Returns the new references.
Future<List<String>> importMedia(
  BuildContext context,
  WidgetRef ref,
  MediaImportKind kind, {
  String? owner,
}) async {
  final out = <String>[];
  final actions = ref.read(mediaHubActionsProvider);
  switch (kind) {
    case MediaImportKind.photos:
      out.addAll(await PrismMedia.pickImages(ref, owner: owner));
    case MediaImportKind.camera:
      final id = await PrismMedia.pickImage(ref, camera: true, owner: owner);
      if (id != null) out.add(id);
    case MediaImportKind.video:
      final r = await PrismMedia.pickVideoResult(ref);
      if (r.id != null) {
        out.add(r.id!);
        ref.invalidate(localMediaFilesProvider);
      } else if (r.error != null && context.mounted) {
        PrismToast.error(
          context,
          message: switch (r.error) {
            'tooLarge' => tr(
              context,
              'That video is too large (200 MB max).',
              'El video es demasiado grande (máx. 200 MB).',
            ),
            'format' => tr(
              context,
              'That video format isn\'t supported.',
              'Ese formato de video no es compatible.',
            ),
            'unsupported' => tr(
              context,
              'Videos can\'t be stored here.',
              'Aquí no se pueden guardar videos.',
            ),
            _ => tr(context, 'Couldn\'t add that video.', 'No se pudo añadir.'),
          },
        );
      }
    case MediaImportKind.audio:
      final id = await PrismMedia.pickAudio();
      if (id != null) {
        out.add(id);
        ref.invalidate(localMediaFilesProvider);
      }
    case MediaImportKind.record:
      final id = await PrismMedia.recordAudio(context);
      if (id != null) {
        out.add(id);
        ref.invalidate(localMediaFilesProvider);
      }
    case MediaImportKind.files:
      final res = await FilePicker.pickFiles(
        allowMultiple: true,
        withData: false,
      );
      for (final f in res?.files ?? const <PlatformFile>[]) {
        final path = f.path;
        if (path == null) continue;
        // Images go through the shared image store (cropping optional) so
        // they sync like every other image; anything else is kept as a file.
        final lower = f.name.toLowerCase();
        if (isImageFileName(lower) && !lower.endsWith('.svg')) {
          final bytes = await File(path).readAsBytes();
          final src = await ref
              .read(socialMediaStoreProvider)
              .addImage(bytes, owner: owner);
          if (src != null) out.add(src);
        } else if (lower.endsWith('.svg')) {
          final text = await File(path).readAsString();
          if (!isSafeSvg(text)) {
            if (context.mounted) {
              PrismToast.error(
                context,
                message: tr(
                  context,
                  '${f.name} contains scripts or external links and was skipped.',
                  '${f.name} contiene scripts o enlaces externos y se omitió.',
                ),
              );
            }
            continue;
          }
          final src = await actions.importFile(path, originalName: f.name);
          if (src != null) out.add(src);
        } else {
          final src = await actions.importFile(path, originalName: f.name);
          if (src != null) out.add(src);
        }
      }
  }
  if (owner != null) {
    for (final s in out) {
      await actions.setOwners(s, [owner]);
    }
  }
  return out;
}

/// Rejects SVGs that could run code or load remote content.
bool isSafeSvg(String svg) {
  final l = svg.toLowerCase();
  const banned = [
    '<script',
    'javascript:',
    'onload=',
    'onerror=',
    'onclick=',
    'onmouseover=',
    '<foreignobject',
    '<iframe',
    '<embed',
    '<object',
    'xlink:href="http',
    "xlink:href='http",
    'href="http',
    "href='http",
    '@import',
  ];
  return !banned.any(l.contains) && l.contains('<svg');
}

String _safeName(String s) {
  final c = s.replaceAll(RegExp(r'[^\w\- .]+'), '_').trim();
  return c.isEmpty ? 'media' : (c.length > 60 ? c.substring(0, 60) : c);
}

String extensionFor(MediaEntry e) {
  final n = e.name.toLowerCase();
  if (n.contains('.')) return '.${n.split('.').last}';
  final m = e.mime;
  if (m.contains('png')) return '.png';
  if (m.contains('gif')) return '.gif';
  if (m.contains('webp')) return '.webp';
  if (m.startsWith('audio/')) return '.m4a';
  if (m.startsWith('video/')) return '.mp4';
  final s = e.src;
  if (s.contains('.')) return '.${s.split('.').last}';
  return '.jpg';
}

/// Shares files via the system sheet; several files go as one ZIP with an
/// optional metadata file.
Future<void> shareMedia(
  BuildContext context,
  WidgetRef ref,
  List<MediaEntry> entries, {
  String zipName = 'prism-media',
  bool withMetadata = false,
  List<MediaAlbum> albums = const [],
}) async {
  if (entries.isEmpty) return;
  final dir = await getTemporaryDirectory();
  final files = <(String, Uint8List)>[];
  var missing = 0;
  final used = <String>{};
  for (final e in entries) {
    final bytes = await loadMediaBytes(ref, e);
    if (bytes == null) {
      missing++;
      continue;
    }
    var name = '${_safeName(e.displayName)}${extensionFor(e)}';
    var i = 2;
    while (!used.add(name)) {
      name = '${_safeName(e.displayName)} ($i)${extensionFor(e)}';
      i++;
    }
    files.add((name, bytes));
  }
  if (files.isEmpty) {
    if (context.mounted) {
      PrismToast.error(
        context,
        message: tr(
          context,
          'None of those files are on this device.',
          'Ninguno de esos archivos está en este dispositivo.',
        ),
      );
    }
    return;
  }
  final List<XFile> share;
  if (files.length == 1 && !withMetadata) {
    final f = File(p.join(dir.path, files.single.$1));
    await f.writeAsBytes(files.single.$2);
    share = [XFile(f.path)];
  } else {
    final arc = Archive();
    for (final f in files) {
      arc.addFile(ArchiveFile(f.$1, f.$2.length, f.$2));
    }
    if (withMetadata) {
      final meta = exportLibraryMetadata(entries, albums, const []);
      final b = Uint8List.fromList(meta.codeUnits);
      arc.addFile(ArchiveFile('prism-media.json', b.length, b));
    }
    final zip = ZipEncoder().encode(arc);
    final f = File(p.join(dir.path, '${_safeName(zipName)}.zip'));
    await f.writeAsBytes(zip);
    share = [XFile(f.path)];
  }
  try {
    await SharePlus.instance.share(ShareParams(files: share, subject: zipName));
  } catch (_) {}
  if (missing > 0 && context.mounted) {
    PrismToast.show(
      context,
      message: tr(
        context,
        '$missing file(s) weren\'t on this device.',
        '$missing archivo(s) no estaban en este dispositivo.',
      ),
    );
  }
}

/// Safe deletion: shows where the file is used and offers every option.
/// [albumId] adds "Remove from this album only".
Future<void> safeDeleteMedia(
  BuildContext context,
  WidgetRef ref,
  List<MediaEntry> entries, {
  String? albumId,
}) async {
  if (entries.isEmpty) return;
  final usage = ref.read(mediaUsageProvider).value ?? const {};
  final uses = <MediaUse>[
    for (final e in entries)
      ...?usage[e.src]?.where((u) => u.kind != 'library.tag'),
  ];
  final actions = ref.read(mediaHubActionsProvider);
  final es = isSpanish(context);
  final options = <(String, String, IconData?)>[
    if (albumId != null)
      (
        'album',
        es ? 'Quitar solo de este álbum' : 'Remove from this album only',
        Icons.playlist_remove,
      ),
    if (uses.isNotEmpty && entries.length == 1)
      (
        'refs',
        es ? 'Quitar de lugares elegidos' : 'Remove selected references',
        Icons.link_off,
      ),
    if (uses.isNotEmpty && entries.length == 1)
      (
        'replace',
        es ? 'Reemplazar por otro archivo' : 'Replace with another file',
        Icons.swap_horiz,
      ),
    ('archive', es ? 'Archivar' : 'Archive', Icons.archive_outlined),
    (
      'trash',
      es ? 'Mover a Eliminados recientemente' : 'Move to Recently Deleted',
      Icons.delete_outline,
    ),
    (
      'purge',
      es ? 'Eliminar para siempre…' : 'Delete permanently…',
      Icons.delete_forever_outlined,
    ),
  ];
  final choice = await PrismSheet.show<String>(
    context: context,
    title: entries.length == 1
        ? entries.single.displayName
        : tr(context, '${entries.length} files', '${entries.length} archivos'),
    builder: (ctx) => ListView(
      shrinkWrap: true,
      children: [
        if (uses.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Text(
              tr(
                ctx,
                'Used in ${uses.length} place(s): ${uses.take(4).map((u) => usageLabel(ctx, u)).join(', ')}${uses.length > 4 ? '…' : ''}',
                'Se usa en ${uses.length} lugar(es): ${uses.take(4).map((u) => usageLabel(ctx, u)).join(', ')}${uses.length > 4 ? '…' : ''}',
              ),
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
          ),
        for (final o in options)
          PrismListRow(
            leading: Icon(
              o.$3,
              color: o.$1 == 'purge' ? Theme.of(ctx).colorScheme.error : null,
            ),
            title: Text(o.$2),
            onTap: () => Navigator.of(ctx).pop(o.$1),
          ),
      ],
    ),
  );
  if (choice == null || !context.mounted) return;
  final srcs = [for (final e in entries) e.src];
  switch (choice) {
    case 'album':
      await actions.removeFromAlbum(albumId!, srcs);
    case 'archive':
      await actions.bulk(srcs, (s) => actions.archive(s, true));
    case 'trash':
      await actions.bulk(srcs, actions.softDelete);
      if (context.mounted) {
        final days = ref.read(mediaHubSettingsProvider).retentionDays;
        PrismToast.show(
          context,
          message: tr(
            context,
            'Moved to Recently Deleted${days > 0 ? ' (kept $days days)' : ''}.',
            'Movido a Eliminados recientemente${days > 0 ? ' ($days días)' : ''}.',
          ),
        );
      }
    case 'refs':
      final picked = await _pickUses(context, uses);
      if (picked == null || picked.isEmpty) return;
      final n = await actions.removeReferences(srcs.single, picked);
      if (context.mounted) {
        PrismToast.show(
          context,
          message: tr(
            context,
            'Removed from $n place(s).',
            'Quitado de $n lugar(es).',
          ),
        );
      }
    case 'replace':
      final repl = await pickFromLibrary(
        context,
        ref,
        title: tr(context, 'Replace with…', 'Reemplazar por…'),
      );
      if (repl == null || repl.isEmpty) return;
      final n = await actions.replaceReferences(srcs.single, repl.single);
      if (context.mounted) {
        PrismToast.show(
          context,
          message: tr(
            context,
            'Replaced in $n place(s).',
            'Reemplazado en $n lugar(es).',
          ),
        );
      }
    case 'purge':
      final ok = await PrismDialog.confirm(
        context: context,
        title: tr(context, 'Delete permanently?', '¿Eliminar para siempre?'),
        message: uses.isEmpty
            ? tr(context, 'This can\'t be undone.', 'No se puede deshacer.')
            : tr(
                context,
                'It is still used in ${uses.length} place(s), which will show a missing file. This can\'t be undone.',
                'Aún se usa en ${uses.length} lugar(es), que mostrarán un archivo faltante. No se puede deshacer.',
              ),
        confirmLabel: tr(context, 'Delete', 'Eliminar'),
        destructive: true,
      );
      if (!ok) return;
      var n = 0;
      for (final s in srcs) {
        if (await actions.purge(s)) n++;
      }
      if (context.mounted) {
        PrismToast.show(
          context,
          message: n == srcs.length
              ? tr(context, 'Deleted.', 'Eliminado.')
              : tr(
                  context,
                  'Deleted $n of ${srcs.length}. Profile pictures are removed from the alter\'s profile.',
                  'Eliminados $n de ${srcs.length}. Las fotos de perfil se quitan desde el perfil.',
                ),
        );
      }
  }
}

Future<Set<String>?> _pickUses(BuildContext context, List<MediaUse> uses) {
  final chosen = <String>{};
  final editable = [
    for (final u in uses)
      if (!u.recordId.contains(':')) u,
  ];
  return PrismSheet.show<Set<String>>(
    context: context,
    title: tr(context, 'Remove from…', 'Quitar de…'),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (editable.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                tr(
                  ctx,
                  'These places (profile pictures and chat messages) are changed from their own screens.',
                  'Estos lugares se cambian desde sus propias pantallas.',
                ),
              ),
            ),
          for (final u in editable)
            PrismListRow(
              title: Text(usageLabel(ctx, u)),
              trailing: Icon(
                chosen.contains(u.recordId)
                    ? Icons.check_box
                    : Icons.check_box_outline_blank,
              ),
              onTap: () => set(
                () => chosen.contains(u.recordId)
                    ? chosen.remove(u.recordId)
                    : chosen.add(u.recordId),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: PrismButton(
              label: tr(ctx, 'Remove', 'Quitar'),
              tone: PrismButtonTone.destructive,
              expanded: true,
              onPressed: () => Navigator.of(ctx).pop(chosen),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Human label for a use ("Scrapbook · Summer page").
String usageLabel(BuildContext context, MediaUse u) {
  final section = switch (u.kind) {
    'member.avatar' => tr(context, 'Profile picture', 'Foto de perfil'),
    'member.banner' => tr(context, 'Profile banner', 'Banner de perfil'),
    'chat.message' => tr(context, 'Chat message', 'Mensaje de chat'),
    'library.tag' => tr(context, 'Library tag', 'Etiqueta'),
    _ => featureLabelForKind(context, u.kind),
  };
  final t = u.title.trim();
  return t.isEmpty ? section : '$section · $t';
}

String featureLabelForKind(BuildContext context, String kind) {
  final s = kind.contains('.') ? kind.substring(0, kind.indexOf('.')) : kind;
  final es = isSpanish(context);
  const map = <String, (String, String)>{
    'member': ('Alter profile', 'Perfil de alter'),
    'scrap': ('Scrapbook', 'Álbum de recortes'),
    'journal': ('Journal', 'Diario'),
    'note': ('Notes', 'Notas'),
    'rel': ('Relationships', 'Relaciones'),
    'school': ('School Life', 'Vida escolar'),
    'health': ('Health', 'Salud'),
    'loc': ('Locations', 'Ubicaciones'),
    'habit': ('Habits', 'Hábitos'),
    'yume': ('Yumeship Organizer', 'Organizador Yumeship'),
    'companion': ('Companions', 'Compañeros'),
    'wallet': ('IDs', 'Identificaciones'),
    'id': ('IDs', 'Identificaciones'),
    'subsystem': ('Subsystems', 'Subsistemas'),
    'contact': ('Contacts', 'Contactos'),
    'group': ('Groups', 'Grupos'),
    'appearance': ('Appearance', 'Apariencia'),
    'decor': ('Appearance', 'Apariencia'),
    'social': ('Prism Social', 'Prism Social'),
    'passport': ('Passport', 'Pasaporte'),
    'cozy': ('Cozy Corner', 'Rincón acogedor'),
    'emoji': ('Custom emoji', 'Emoji personalizado'),
    'chatplus': ('Chat', 'Chat'),
    'cal': ('Calendar', 'Calendario'),
    'event': ('Calendar', 'Calendario'),
    'board': ('Bulletin Board', 'Tablón'),
    'dream': ('Dreams', 'Sueños'),
    'intro': ('Intro cards', 'Tarjetas'),
    'flag': ('Flags', 'Banderas'),
  };
  final v = map[s];
  if (v != null) return es ? v.$2 : v.$1;
  return s.isEmpty ? kind : '${s[0].toUpperCase()}${s.substring(1)}';
}

/// Opens the universal picker in library-only mode. Registered by the
/// picker file to avoid an import cycle.
Future<List<String>?> Function(
  BuildContext context,
  WidgetRef ref, {
  String? title,
  bool multiple,
  Set<MediaGroup>? groups,
})
pickFromLibrary = (context, ref, {title, multiple = false, groups}) async =>
    null;

/// Copies text to the clipboard with a toast.
Future<void> copyText(BuildContext context, String text) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) {
    PrismToast.show(context, message: tr(context, 'Copied', 'Copiado'));
  }
}
