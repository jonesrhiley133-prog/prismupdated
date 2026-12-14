import 'dart:io';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import 'package:prism_plurality/core/clipboard/app_clipboard.dart';
import 'package:prism_plurality/shared/l10n/tr.dart';
import 'package:prism_plurality/shared/widgets/prism_image_crop_options.dart';
import 'package:prism_plurality/shared/widgets/prism_image_crop_screen.dart';
import 'package:prism_plurality/shared/widgets/prism_toast.dart';

typedef ImportedImage = ({Uint8List bytes, String name});

/// Device import sources for the Studio's tray. Every source supports picking
/// many images in one go (camera excepted), so the system picker never has to
/// be reopened per image.
enum StudioImportSource { gallery, files, camera, clipboard }

const _imageExtensions = ['gif', 'heic', 'heif', 'jpeg', 'jpg', 'png', 'webp'];

Future<List<ImportedImage>> pickStudioImages(
  BuildContext context,
  WidgetRef ref,
  StudioImportSource source,
) async {
  try {
    switch (source) {
      case StudioImportSource.gallery:
        // Raw passthrough (no maxWidth/quality): the library pipeline compresses
        // once on save and keeps GIF animation / PNG transparency intact.
        final picked = await ImagePicker().pickMultiImage();
        return [
          for (final x in picked) (bytes: await x.readAsBytes(), name: x.name),
        ];
      case StudioImportSource.camera:
        final x = await ImagePicker().pickImage(source: ImageSource.camera);
        if (x == null) return const [];
        return [(bytes: await x.readAsBytes(), name: x.name)];
      case StudioImportSource.files:
        final result = await FilePicker.pickFiles(
          type: FileType.custom,
          allowedExtensions: _imageExtensions,
          allowMultiple: true,
          // Bytes-mode only on web; elsewhere read from the path so large
          // multi-picks don't serialize every file through the plugin channel.
          withData: kIsWeb,
          lockParentWindow: !kIsWeb && Platform.isWindows,
        );
        if (result == null) return const [];
        final out = <ImportedImage>[];
        for (final f in result.files) {
          final bytes =
              f.bytes ??
              (f.path != null ? await File(f.path!).readAsBytes() : null);
          if (bytes != null && bytes.isNotEmpty) {
            out.add((bytes: bytes, name: f.name));
          }
        }
        return out;
      case StudioImportSource.clipboard:
        final data = await ref.read(appClipboardReaderProvider).readImage();
        if (data == null || data.bytes.isEmpty) {
          if (context.mounted) {
            PrismToast.show(
              context,
              message: tr(
                context,
                'No image on the clipboard',
                'No hay ninguna imagen en el portapapeles',
              ),
            );
          }
          return const [];
        }
        return [(bytes: data.bytes, name: 'pasted')];
    }
  } catch (e) {
    if (context.mounted) PrismToast.error(context, message: '$e');
    return const [];
  }
}

/// Crops [bytes] with Prism's shared cropper (the same screen avatars, banners
/// and scrapbook use) and returns PNG bytes, or null when cancelled.
Future<Uint8List?> cropWithPrismCropper(
  BuildContext context,
  Uint8List bytes, {
  PrismCropRatio ratio = PrismCropRatio.freeform,
}) async {
  final image = await showPrismImageCropperFor(
    context,
    bytes: bytes,
    title: tr(context, 'Crop image', 'Recortar imagen'),
    doneLabel: tr(context, 'Done', 'Listo'),
    cancelLabel: tr(context, 'Cancel', 'Cancelar'),
    options: PrismImageCropOptions(initialRatio: ratio),
  );
  if (image == null) return null;
  try {
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data?.buffer.asUint8List();
  } finally {
    image.dispose();
  }
}
