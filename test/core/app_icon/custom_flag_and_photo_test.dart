import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:prism_plurality/core/app_icon/icon_art.dart';
import 'package:prism_plurality/core/app_icon/icon_scenes.dart';

void main() {
  group('custom flags', () {
    test('colours round-trip through the id', () {
      final id = customFlagId([0xFFFF0000, 0xFF00FF00, 0xFF0000FF], triangle: 0xFF111111);
      expect(id, 'custom:FF0000-00FF00-0000FF~111111');
      final f = prideFlagById(id)!;
      expect(f.stripes, [0xFFFF0000, 0xFF00FF00, 0xFF0000FF]);
      expect(customFlagTriangle(f), 0xFF111111);
    });

    test('bad ids are rejected', () {
      expect(prideFlagById('custom:'), isNull);
      expect(prideFlagById('custom:XYZ123'), isNull);
      expect(prideFlagById('custom:FF0000~12'), isNull);
    });

    test('a design with a custom flag survives saving', () {
      final id = customFlagId([0xFFFFFFFF, 0xFF000000]);
      final art = IconArt(bg: 'linear', fg: 'prism', c1: 1, c2: 2, c3: 3, flag: id, scene: 'flag.$id');
      final back = IconArt.fromJson(art.toJson());
      expect(back.flag, id);
      expect(back.scene, 'flag.$id');
    });
  });

  group('own picture', () {
    final jpg = Uint8List.fromList(
      img.encodeJpg(img.Image(width: 8, height: 8)..clear(img.ColorRgb8(200, 30, 30))),
    );

    test('survives saving', () {
      final art = IconArt(bg: 'linear', fg: 'prism', c1: 1, c2: 2, c3: 3, photo: jpg, photoPrism: true);
      final back = IconArt.fromJson(art.toJson());
      expect(back.photo, jpg);
      expect(back.photoPrism, isTrue);
      expect(IconArt.fromJson({...art.toJson(), 'photo': '%%%'}).photo, isNull);
    });

    test('is drawn as the icon', () async {
      final art = IconArt(bg: 'solid', fg: 'prism', c1: 0xFF0000FF, c2: 0xFF0000FF, c3: 3, photo: jpg);
      final image = await renderIconArtImage(art, 64);
      final data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
      final mid = (32 * 64 + 32) * 4;
      expect(data.getUint8(mid), greaterThan(150)); // red picture, not the blue background
      expect(data.getUint8(mid + 2), lessThan(100));
    });
  });
}
