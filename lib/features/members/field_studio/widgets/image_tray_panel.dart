import 'package:flutter/foundation.dart';

import 'package:prism_plurality/features/settings/providers/settings_providers.dart';
import 'package:prism_plurality/features/chat/providers/media_state_providers.dart';
import 'package:prism_plurality/features/chat/widgets/media/image_viewer.dart';
import 'package:prism_plurality/features/members/field_studio/providers/field_studio_controller.dart';
import 'package:prism_plurality/features/members/field_studio/services/studio_image_import.dart';
import 'package:prism_plurality/features/members/field_studio/widgets/assign_sheet.dart';
import 'package:prism_plurality/features/members/field_studio/widgets/studio_common.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/utils/haptics.dart';
import 'package:prism_plurality/shared/widgets/prism_image_crop_options.dart';

/// Payload carried when tray images are dragged onto a field.
class StudioImageDrag {
  const StudioImageDrag(this.trayIds);
  final List<String> trayIds;
}

/// Import entry point shared by the tray header, the empty state and field
/// cards' "Quick add". Returns the ids of the images that were added.
Future<List<String>> _runStudioImport(
  BuildContext context,
  WidgetRef ref,
  _ImportChoice choice,
) async {
  final controller = ref.read(fieldStudioControllerProvider.notifier);
  final before = {
    for (final t in ref.read(fieldStudioControllerProvider).tray) t.id,
  };
  if (choice == _ImportChoice.library) {
    final picked = await showLibraryMultiPicker(context, ref);
    controller.importLibrary(picked);
  } else {
    final source = switch (choice) {
      _ImportChoice.gallery => StudioImportSource.gallery,
      _ImportChoice.files => StudioImportSource.files,
      _ImportChoice.camera => StudioImportSource.camera,
      _ => StudioImportSource.clipboard,
    };
    final images = await pickStudioImages(context, ref, source);
    controller.importBytes(images);
  }
  return [
    for (final t in ref.read(fieldStudioControllerProvider).tray)
      if (!before.contains(t.id)) t.id,
  ];
}

enum _ImportChoice { gallery, files, camera, clipboard, library }

/// The import menu (Photos / Files / Camera / Paste / Prism library).
class StudioImportMenu extends ConsumerWidget {
  const StudioImportMenu({super.key, this.onImported, this.icon});

  /// Called with the ids of newly imported images.
  final ValueChanged<List<String>>? onImported;
  final IconData? icon;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final platform = ref.watch(targetPlatformProvider);
    final isDesktop =
        platform == TargetPlatform.macOS ||
        platform == TargetPlatform.windows ||
        platform == TargetPlatform.linux;
    return PrismPopupMenu<_ImportChoice>(
      icon: icon ?? AppIcons.add,
      tooltip: tr(context, 'Import images', 'Importar imágenes'),
      width: 240,
      items: [
        PrismMenuItem(
          value: _ImportChoice.gallery,
          label: tr(context, 'Photos (select many)', 'Fotos (varias)'),
          icon: AppIcons.photoLibrary,
        ),
        PrismMenuItem(
          value: _ImportChoice.files,
          label: tr(context, 'Files (select many)', 'Archivos (varios)'),
          icon: AppIcons.fileUploadOutlined,
        ),
        if (!isDesktop && !kIsWeb)
          PrismMenuItem(
            value: _ImportChoice.camera,
            label: tr(context, 'Camera', 'Cámara'),
            icon: AppIcons.cameraAlt,
          ),
        PrismMenuItem(
          value: _ImportChoice.clipboard,
          label: tr(context, 'Paste from clipboard', 'Pegar del portapapeles'),
          icon: AppIcons.paste,
        ),
        PrismMenuItem(
          value: _ImportChoice.library,
          label: tr(
            context,
            'Prism library & existing fields',
            'Biblioteca y campos existentes',
          ),
          icon: AppIcons.navMedia,
        ),
      ],
      onSelected: (choice) async {
        final added = await _runStudioImport(context, ref, choice);
        onImported?.call(added);
      },
    );
  }
}

/// Paste an image from the clipboard into the tray (Ctrl/Cmd+V).
Future<void> pasteIntoTray(BuildContext context, WidgetRef ref) async {
  await _runStudioImport(context, ref, _ImportChoice.clipboard);
}

/// Right panel: the import tray.
class ImageTrayPanel extends ConsumerWidget {
  const ImageTrayPanel({super.key, this.compact = false});

  /// Horizontal strip mode for the mobile bottom tray.
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final state = ref.watch(fieldStudioControllerProvider);
    final controller = ref.read(fieldStudioControllerProvider.notifier);
    final tray = state.tray;
    final selected = state.selectedTray;
    final unassigned = state.unassignedTray.length;

    final header = Padding(
      padding: EdgeInsets.fromLTRB(12, compact ? 4 : 12, 4, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              tray.isEmpty
                  ? tr(context, 'Image tray', 'Bandeja de imágenes')
                  : tr(
                      context,
                      '${tray.length} images · ${selected.length} selected'
                          '${unassigned > 0 ? ' · $unassigned unassigned' : ''}',
                      '${tray.length} imágenes · ${selected.length} sel.'
                          '${unassigned > 0 ? ' · $unassigned sin asignar' : ''}',
                    ),
              style: theme.textTheme.titleSmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (tray.isNotEmpty)
            PrismPopupMenu<String>(
              icon: AppIcons.checkBoxOutlined,
              tooltip: tr(context, 'Selection', 'Selección'),
              width: 220,
              items: [
                PrismMenuItem(
                  value: 'all',
                  label: tr(context, 'Select all', 'Seleccionar todo'),
                  icon: AppIcons.copyAll,
                ),
                PrismMenuItem(
                  value: 'unassigned',
                  label: tr(context, 'Select unassigned', 'Sin asignar'),
                  icon: AppIcons.pendingOutlined,
                ),
                PrismMenuItem(
                  value: 'none',
                  label: tr(context, 'Deselect all', 'Deseleccionar'),
                  icon: AppIcons.clear,
                ),
              ],
              onSelected: (v) => switch (v) {
                'all' => controller.selectAllTray(),
                'unassigned' => controller.selectUnassignedTray(),
                _ => controller.clearTraySelection(),
              },
            ),
          const StudioImportMenu(),
        ],
      ),
    );

    final actions = selected.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                PrismButton(
                  label: tr(context, 'Assign…', 'Asignar…'),
                  icon: AppIcons.arrowForward,
                  tone: PrismButtonTone.filled,
                  density: PrismControlDensity.compact,
                  onPressed: () => showAssignSheet(context, selected),
                ),
                PrismButton(
                  label: tr(context, 'Crop', 'Recortar'),
                  icon: AppIcons.contentCut,
                  density: PrismControlDensity.compact,
                  onPressed: () => _cropMany(context, ref, selected),
                ),
                PrismButton(
                  label: tr(context, 'Remove', 'Quitar'),
                  icon: AppIcons.deleteOutline,
                  density: PrismControlDensity.compact,
                  onPressed: () => _remove(context, ref, selected),
                ),
              ],
            ),
          );

    if (tray.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
        children: [
          header,
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Text(
              tr(
                context,
                'Import as many images as you like, then drag them onto fields '
                    'or use Assign. Nothing is saved until you press Save.',
                'Importa todas las imágenes que quieras y arrástralas a los '
                    'campos o usa Asignar. Nada se guarda hasta pulsar Guardar.',
              ),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      );
    }

    if (compact) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          SizedBox(
            height: 76,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: tray.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (context, i) => SizedBox.square(
                dimension: 72,
                child: _TrayTile(image: tray[i]),
              ),
            ),
          ),
          const SizedBox(height: 6),
          actions,
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        actions,
        Expanded(
          // Virtualized grid: hundreds of images only build what is visible.
          child: GridView.builder(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 110,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
            ),
            itemCount: tray.length,
            itemBuilder: (context, i) => _TrayTile(image: tray[i]),
          ),
        ),
      ],
    );
  }
}

Future<void> _remove(
  BuildContext context,
  WidgetRef ref,
  List<TrayImage> images,
) async {
  final state = ref.read(fieldStudioControllerProvider);
  final assignedUnsaved = images
      .where((t) => !t.reusesLibrary && state.assignmentCount(t) > 0)
      .length;
  if (assignedUnsaved > 0) {
    final ok = await PrismDialog.confirm(
      context: context,
      title: tr(context, 'Remove from tray?', '¿Quitar de la bandeja?'),
      message: tr(
        context,
        '$assignedUnsaved of these new images are already assigned. Removing '
            'them also removes those pending assignments.',
        '$assignedUnsaved de estas imágenes nuevas ya están asignadas. Al '
            'quitarlas también se quitan esas asignaciones pendientes.',
      ),
      confirmLabel: tr(context, 'Remove', 'Quitar'),
      cancelLabel: tr(context, 'Cancel', 'Cancelar'),
      destructive: true,
    );
    if (!ok) return;
  }
  ref
      .read(fieldStudioControllerProvider.notifier)
      .removeFromTray(images.map((t) => t.id));
}

/// Crops each selected image in turn, starting every cropper at the same
/// ratio so a batch ends up consistent.
Future<void> _cropMany(
  BuildContext context,
  WidgetRef ref,
  List<TrayImage> images,
) async {
  final ratio = await PrismDialog.show<PrismCropRatio>(
    context: context,
    title: tr(context, 'Crop ratio', 'Proporción de recorte'),
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final r in PrismCropRatio.defaults)
          PrismListRow(
            dense: true,
            title: Text(r.label),
            onTap: () => Navigator.of(ctx, rootNavigator: true).pop(r),
          ),
      ],
    ),
  );
  if (ratio == null || !context.mounted) return;
  for (final image in images) {
    if (!context.mounted) return;
    final ok = await cropTrayImage(context, ref, image, ratio: ratio);
    if (!ok) return; // cancelling one stops the batch
  }
}

/// Crops one tray image with Prism's shared cropper. Returns false when the
/// user cancelled.
Future<bool> cropTrayImage(
  BuildContext context,
  WidgetRef ref,
  TrayImage image, {
  PrismCropRatio ratio = PrismCropRatio.freeform,
}) async {
  var source = image.bytes;
  final lib = image.library;
  if (source == null && lib != null) {
    source = await ref.read(
      mediaFileProvider((
        mediaId: lib.mediaId,
        encryptionKeyB64: lib.encryptionKeyB64,
        ciphertextHash: lib.contentHash,
        plaintextHash: lib.plaintextHash,
      )).future,
    );
  }
  if (source == null || !context.mounted) return false;
  final cropped = await cropWithPrismCropper(context, source, ratio: ratio);
  if (cropped == null) return false;
  ref
      .read(fieldStudioControllerProvider.notifier)
      .applyCrop(image.id, cropped, sourceBytes: source);
  return true;
}

/// Single-line text prompt used for captions, tags and field names.
Future<String?> promptStudioText(
  BuildContext context, {
  required String title,
  String initial = '',
  String? hint,
  int maxLines = 1,
}) async {
  final controller = TextEditingController(text: initial);
  final nav = Navigator.of(context, rootNavigator: true);
  try {
    return await PrismDialog.show<String>(
      context: context,
      title: title,
      builder: (_) => PrismTextField(
        controller: controller,
        autofocus: true,
        hintText: hint,
        maxLines: maxLines,
        minLines: 1,
        onSubmitted: maxLines == 1 ? nav.pop : null,
      ),
      actions: [
        PrismButton(
          label: tr(context, 'Cancel', 'Cancelar'),
          tone: PrismButtonTone.outlined,
          onPressed: () => nav.pop(null),
        ),
        PrismButton(
          label: tr(context, 'Done', 'Listo'),
          tone: PrismButtonTone.filled,
          onPressed: () => nav.pop(controller.text),
        ),
      ],
    );
  } finally {
    // Defer disposal past the dialog's exit transition (see
    // MarkdownImageButtonState for the crash this avoids).
    WidgetsBinding.instance.addPostFrameCallback((_) => controller.dispose());
  }
}

class _TrayTile extends ConsumerWidget {
  const _TrayTile({required this.image});

  final TrayImage image;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final state = ref.watch(fieldStudioControllerProvider);
    final controller = ref.read(fieldStudioControllerProvider.notifier);
    final selected = state.selectedTrayIds.contains(image.id);
    final assigned = state.assignmentCount(image);

    final tile = Stack(
      fit: StackFit.expand,
      children: [
        TrayThumb(image: image),
        if (selected)
          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: theme.colorScheme.primary, width: 3),
            ),
          ),
        Positioned(top: 4, left: 4, child: StudioCheckDot(selected: selected)),
        Positioned(top: 2, right: 2, child: _TileMenu(image: image)),
        Positioned(
          left: 4,
          bottom: 4,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (assigned > 0)
                Tooltip(
                  message: tr(
                    context,
                    'Assigned to $assigned field value(s)',
                    'Asignada a $assigned valor(es)',
                  ),
                  child: StudioCountBadge(count: assigned, accent: true),
                )
              else
                Tooltip(
                  message: tr(context, 'Not assigned yet', 'Sin asignar'),
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: theme.colorScheme.surface,
                      border: Border.all(
                        color: theme.colorScheme.outline,
                        width: 2,
                      ),
                    ),
                  ),
                ),
              if (image.reusesLibrary) ...[
                const SizedBox(width: 4),
                Tooltip(
                  message: tr(
                    context,
                    'Already in your library — reused, not copied',
                    'Ya está en tu biblioteca: se reutiliza',
                  ),
                  child: _Pill(icon: AppIcons.navMedia),
                ),
              ],
              if (image.isCropped) ...[
                const SizedBox(width: 4),
                _Pill(icon: AppIcons.contentCut),
              ],
            ],
          ),
        ),
      ],
    );

    final ids = selected ? state.selectedTrayIds.toList() : <String>[image.id];
    final feedback = Material(
      color: Colors.transparent,
      child: SizedBox.square(
        dimension: 72,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Opacity(opacity: 0.85, child: TrayThumb(image: image)),
            if (ids.length > 1)
              Positioned(
                right: 2,
                top: 2,
                child: StudioCountBadge(count: ids.length, accent: true),
              ),
          ],
        ),
      ),
    );
    final tappable = Semantics(
      selected: selected,
      label: image.alt.isEmpty ? image.tag : image.alt,
      child: GestureDetector(
        onTap: () {
          Haptics.selection();
          controller.toggleTrayImage(image.id);
        },
        child: tile,
      ),
    );

    // Desktop drags immediately with the pointer; touch uses long-press so
    // scrolling the tray still works.
    final isTouch = switch (Theme.of(context).platform) {
      TargetPlatform.android || TargetPlatform.iOS => true,
      _ => false,
    };
    return isTouch
        ? LongPressDraggable<StudioImageDrag>(
            data: StudioImageDrag(ids),
            feedback: feedback,
            childWhenDragging: Opacity(opacity: 0.4, child: tile),
            onDragStarted: Haptics.selection,
            child: tappable,
          )
        : Draggable<StudioImageDrag>(
            data: StudioImageDrag(ids),
            feedback: feedback,
            childWhenDragging: Opacity(opacity: 0.4, child: tile),
            child: tappable,
          );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(
      color: Colors.black54,
      borderRadius: BorderRadius.circular(6),
    ),
    child: Icon(icon, size: 11, color: Colors.white),
  );
}

enum _TileAction { view, caption, rename, crop, restore, assign, remove }

class _TileMenu extends ConsumerWidget {
  const _TileMenu({required this.image});

  final TrayImage image;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(fieldStudioControllerProvider.notifier);
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.black45,
        shape: BoxShape.circle,
      ),
      child: SizedBox.square(
        dimension: 26,
        child: PrismPopupMenu<_TileAction>(
          icon: AppIcons.moreVert,
          tooltip: tr(context, 'Image options', 'Opciones de imagen'),
          width: 220,
          items: [
            PrismMenuItem(
              value: _TileAction.view,
              label: tr(context, 'View fullscreen', 'Ver en pantalla completa'),
              icon: AppIcons.visibilityOutlined,
            ),
            PrismMenuItem(
              value: _TileAction.assign,
              label: tr(context, 'Assign…', 'Asignar…'),
              icon: AppIcons.arrowForward,
            ),
            PrismMenuItem(
              value: _TileAction.caption,
              label: tr(context, 'Caption / alt text', 'Leyenda / texto alt'),
              icon: AppIcons.textFields,
            ),
            if (!image.reusesLibrary)
              PrismMenuItem(
                value: _TileAction.rename,
                label: tr(context, 'Rename tag', 'Renombrar etiqueta'),
                icon: AppIcons.tag,
              ),
            PrismMenuItem(
              value: _TileAction.crop,
              label: tr(context, 'Crop, rotate & flip', 'Recortar y girar'),
              icon: AppIcons.contentCut,
            ),
            if (image.isCropped)
              PrismMenuItem(
                value: _TileAction.restore,
                label: tr(context, 'Restore original', 'Restaurar original'),
                icon: AppIcons.restartAlt,
              ),
            PrismMenuItem(
              value: _TileAction.remove,
              label: tr(context, 'Remove from tray', 'Quitar de la bandeja'),
              icon: AppIcons.deleteOutline,
            ),
          ],
          onSelected: (action) async {
            switch (action) {
              case _TileAction.view:
                await _view(context, ref);
              case _TileAction.assign:
                await showAssignSheet(context, [image]);
              case _TileAction.caption:
                final alt = await promptStudioText(
                  context,
                  title: tr(
                    context,
                    'Caption / alt text',
                    'Leyenda / texto alt',
                  ),
                  initial: image.alt,
                  hint: tr(
                    context,
                    'Describe the image (used for new assignments)',
                    'Describe la imagen (para nuevas asignaciones)',
                  ),
                );
                if (alt != null) controller.setTrayAlt(image.id, alt);
              case _TileAction.rename:
                final tag = await promptStudioText(
                  context,
                  title: tr(context, 'Rename tag', 'Renombrar etiqueta'),
                  initial: image.tag,
                );
                if (tag == null || !context.mounted) return;
                final error = controller.renameTray(image.id, tag);
                if (error != null) PrismToast.error(context, message: error);
              case _TileAction.crop:
                await cropTrayImage(context, ref, image);
              case _TileAction.restore:
                controller.restoreOriginal(image.id);
              case _TileAction.remove:
                await _remove(context, ref, [image]);
            }
          },
        ),
      ),
    );
  }

  Future<void> _view(BuildContext context, WidgetRef ref) async {
    var bytes = image.bytes;
    final lib = image.library;
    if (bytes == null && lib != null) {
      bytes = await ref.read(
        mediaFileProvider((
          mediaId: lib.mediaId,
          encryptionKeyB64: lib.encryptionKeyB64,
          ciphertextHash: lib.contentHash,
          plaintextHash: lib.plaintextHash,
        )).future,
      );
    }
    if (bytes == null || !context.mounted) return;
    ImageViewer.show(
      context,
      imageBytes: bytes,
      caption: image.alt.isEmpty ? image.tag : image.alt,
    );
  }
}
