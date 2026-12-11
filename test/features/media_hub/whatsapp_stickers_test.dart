import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:prism_plurality/features/chat/widgets/chat_message_text.dart';
import 'package:prism_plurality/features/media_hub/whatsapp_stickers.dart';
import 'package:prism_plurality/features/social/services/social_media.dart';

/// A real 1×1 lossless WebP.
final webp = base64Decode('UklGRhoAAABXRUJQVlA4TA0AAAAvAAAAEAcQERGIiP4HAA==');

/// A fake animated WebP header (VP8X with the animation flag).
Uint8List animatedWebp() {
  final b = Uint8List(40);
  b.setAll(0, ascii.encode('RIFF'));
  b.setAll(8, ascii.encode('WEBPVP8X'));
  b[20] = 0x02;
  return b;
}

final png = Uint8List.fromList([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0, 0, 0, 0]);

Uint8List zip(Map<String, List<int>> files) {
  final a = Archive();
  files.forEach((name, data) => a.addFile(ArchiveFile(name, data.length, data)));
  return Uint8List.fromList(ZipEncoder().encode(a));
}

void main() {
  test('reads a .wastickers file with title, author and tray', () {
    final packs = parseWhatsAppStickers([
      (
        name: 'Cozy cats.wastickers',
        bytes: zip({'title.txt': utf8.encode('Cozy Cats'), 'author.txt': utf8.encode('Moon'), 'tray.png': png, '1.webp': webp, '2.webp': animatedWebp()}),
      ),
    ]);
    expect(packs, hasLength(1));
    final p = packs.single;
    expect(p.name, 'Cozy Cats');
    expect(p.author, 'Moon');
    expect(p.tray, isNotNull);
    expect(p.stickers.map((s) => s.name), ['1', '2']);
    expect(p.stickers.map((s) => s.animated), [false, true]);
  });

  test("reads WhatsApp's contents.json layout with several packs and emoji", () {
    final contents = jsonEncode({
      'sticker_packs': [
        {
          'identifier': 'a',
          'name': 'Pack A',
          'publisher': 'Sun',
          'tray_image_file': 'tray.png',
          'stickers': [
            {'image_file': 'x.webp', 'emojis': ['😀']},
            {'image_file': 'missing.webp'},
          ],
        },
        {
          'identifier': 'b',
          'name': 'Pack B',
          'tray_image_file': 'tray.png',
          'stickers': [
            {'image_file': 'y.webp', 'emojis': []},
          ],
        },
      ],
    });
    final packs = parseWhatsAppStickers([
      (name: 'packs.zip', bytes: zip({'assets/contents.json': utf8.encode(contents), 'assets/a/tray.png': png, 'assets/a/x.webp': webp, 'assets/b/y.webp': webp})),
    ]);
    expect(packs.map((p) => p.name), ['Pack A', 'Pack B']);
    expect(packs.first.stickers.single.emojis, ['😀']);
    expect(packs.first.author, 'Sun');
    expect(packs.first.tray, isNotNull);
  });

  test('loose .webp files become one pack; a zip of .wastickers works; junk is rejected', () {
    final loose = parseWhatsAppStickers([(name: 'a.webp', bytes: webp), (name: 'b.webp', bytes: webp), (name: 'notes.txt', bytes: Uint8List.fromList(utf8.encode('hi')))]);
    expect(loose.single.name, 'WhatsApp stickers');
    expect(loose.single.stickers, hasLength(2));

    final inner = zip({'title.txt': utf8.encode('Inner'), 's.webp': webp});
    final nested = parseWhatsAppStickers([(name: 'all.zip', bytes: zip({'one.wastickers': inner, '__MACOSX/._one': [1, 2]}))]);
    expect(nested.single.name, 'Inner');

    expect(() => parseWhatsAppStickers([(name: 'x.txt', bytes: Uint8List.fromList(utf8.encode('nope')))]), throwsFormatException);
  });

  test('WebP stickers are stored as they are (keeps transparency and animation)', () {
    final r = prepareSocialImage(Uint8List.fromList(webp));
    expect(r, isNotNull);
    expect(r!.mime, 'image/webp');
    expect(r.bytes, webp);
  });

  test('emoji-only messages are detected for bubble-less display', () {
    expect(isEmojiOnlyMessage('😀'), isTrue);
    expect(isEmojiOnlyMessage(' 😀🎉 '), isTrue);
    expect(isEmojiOnlyMessage('<sticker:cat:12345678-1234-1234-1234-123456789abc>'), isTrue);
    expect(isEmojiOnlyMessage('<:cat:12345678-1234-1234-1234-123456789abc> 😀'), isTrue);
    expect(isEmojiOnlyMessage('hi 😀'), isFalse);
    expect(isEmojiOnlyMessage('😀😀😀😀😀😀😀'), isFalse);
    expect(isEmojiOnlyMessage(''), isFalse);
  });
}
