import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

import 'package:prism_plurality/features/media_hub/whatsapp_stickers.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

List<WaStickerPack> _parse(List<({String name, Uint8List bytes})> files) =>
    parseWhatsAppStickers(files);

/// Picks WhatsApp sticker packs (.wastickers, .zip or loose .webp files) and
/// adds them as Prism sticker packs. Returns how many stickers were added.
Future<int> importWhatsAppStickersFlow(
  BuildContext context,
  WidgetRef ref, {
  String? creator,
}) async {
  final res = await FilePicker.pickFiles(
    type: FileType.any,
    allowMultiple: true,
    withData: true,
  );
  if (res == null || res.files.isEmpty || !context.mounted) return 0;
  final files = [
    for (final f in res.files)
      if (f.bytes != null) (name: f.name, bytes: f.bytes!),
  ];
  List<WaStickerPack> packs;
  try {
    packs = kIsWeb ? _parse(files) : await compute(_parse, files);
  } on FormatException {
    if (context.mounted) {
      PrismToast.error(
        context,
        message: tr(
          context,
          'No WhatsApp stickers found. Choose a .wastickers or .zip pack, or .webp sticker files.',
          'No se encontraron stickers de WhatsApp. Elige un paquete .wastickers o .zip, o archivos .webp.',
        ),
      );
    }
    return 0;
  }
  if (!context.mounted) return 0;
  final progress = ValueNotifier<(int, int)>((0, 0));
  final nav = Navigator.of(context, rootNavigator: true);
  var open = true;
  unawaited(
    PrismDialog.show<void>(
      context: context,
      title: tr(context, 'Importing stickers', 'Importando stickers'),
      barrierDismissible: false,
      builder: (ctx) => ValueListenableBuilder<(int, int)>(
        valueListenable: progress,
        builder: (ctx, v, _) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LinearProgressIndicator(value: v.$2 == 0 ? null : v.$1 / v.$2),
            const SizedBox(height: 12),
            Text('${v.$1} / ${v.$2}'),
          ],
        ),
      ),
    ).whenComplete(() => open = false),
  );
  var n = 0;
  try {
    n = await importWhatsAppStickerPacks(
      ref.read,
      packs,
      creator: creator,
      onProgress: (d, t) => progress.value = (d, t),
    );
  } finally {
    if (open) nav.pop();
    progress.dispose();
  }
  if (context.mounted) {
    PrismToast.show(
      context,
      message: tr(
        context,
        'Added $n stickers in ${packs.length} pack${packs.length == 1 ? '' : 's'}',
        'Se añadieron $n stickers en ${packs.length} paquete${packs.length == 1 ? '' : 's'}',
      ),
    );
  }
  return n;
}
