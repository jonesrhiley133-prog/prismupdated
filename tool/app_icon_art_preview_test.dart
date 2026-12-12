// Renders every drawn app icon (the permanent designs, the plurality
// designs and the seasonal library) to PNG files.
// Run with: flutter test tool/app_icon_art_preview_test.dart
// Output: build/icon_art/<id>.png (432 px, full bleed, for launcher art).
// Then run tool/generate_launcher_icons.py to build the Android resources.
// ICON_ONLY=<comma separated ids or prefixes> renders just those.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_plurality/core/app_icon/icon_art.dart';
import 'package:prism_plurality/core/app_icon/icon_catalog.dart';

void main() {
  testWidgets('render icon art', (t) async {
    await t.runAsync(() async {
      final codec = await ui.instantiateImageCodec(
        File('assets/icon_layers/Prism-Logo-Foreground.png').readAsBytesSync(),
        targetWidth: 512,
      );
      final logo = (await codec.getNextFrame()).image;
      final out = Directory(
        Platform.environment['ICON_OUT'] ?? 'build/icon_art',
      )..createSync(recursive: true);
      final only = (Platform.environment['ICON_ONLY'] ?? '')
          .split(',')
          .where((x) => x.isNotEmpty)
          .toList();
      final size = int.tryParse(Platform.environment['ICON_SIZE'] ?? '') ?? 432;
      final all = [
        ...permanentIconDesigns,
        ...pluralIconDesigns,
        ...allSeasonalIconDesigns,
      ];
      for (final d in all) {
        if (only.isNotEmpty && !only.any(d.id.startsWith)) continue;
        final img = await renderIconArtImage(d.art, size, logo: logo);
        final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
        File(
          '${out.path}/${d.id}.png',
        ).writeAsBytesSync(bytes!.buffer.asUint8List());
        img.dispose();
      }
      File('${out.path}/_ids.txt').writeAsStringSync(
        [
          for (final d in all)
            '${d.id}|${d.group}|${d.en}',
        ].join('\n'),
      );
    });
  });
}
