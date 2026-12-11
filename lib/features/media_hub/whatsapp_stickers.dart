import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;

import 'package:prism_plurality/features/media_hub/emoji_data.dart';
import 'package:prism_plurality/features/social/services/social_media.dart';

// ── WhatsApp sticker packs ───────────────────────────────────────────────
//
// Accepted:
//  • .wastickers files (a zip with title.txt, author.txt, a tray icon and
//    the .webp stickers), as made by sticker-maker apps.
//  • .zip files holding the same, or WhatsApp's own pack layout
//    (contents.json + one folder per pack), or just .webp/.png stickers.
//  • Loose .webp / .png sticker files (for example from WhatsApp's
//    "WhatsApp Stickers" media folder). They become one pack.

@immutable
class WaSticker {
  const WaSticker({required this.name, required this.bytes, this.emojis = const []});
  final String name;
  final Uint8List bytes;
  final List<String> emojis;

  /// Animated WebP (has an ANIM chunk).
  bool get animated => isAnimatedWebp(bytes);
}

@immutable
class WaStickerPack {
  const WaStickerPack({required this.name, this.author, this.tray, required this.stickers});
  final String name;
  final String? author;
  final Uint8List? tray;
  final List<WaSticker> stickers;
}

bool isAnimatedWebp(Uint8List b) {
  if (b.length < 30 || ascii.decode(b.sublist(0, 4), allowInvalid: true) != 'RIFF' || ascii.decode(b.sublist(8, 12), allowInvalid: true) != 'WEBP') return false;
  // VP8X header: flags byte at 20, animation bit 0x02.
  if (ascii.decode(b.sublist(12, 16), allowInvalid: true) == 'VP8X') return b[20] & 0x02 != 0;
  return false;
}

bool _isZip(Uint8List b) => b.length > 4 && b[0] == 0x50 && b[1] == 0x4b && b[2] == 0x03 && b[3] == 0x04;
bool _isWebp(Uint8List b) => b.length > 12 && ascii.decode(b.sublist(0, 4), allowInvalid: true) == 'RIFF' && ascii.decode(b.sublist(8, 12), allowInvalid: true) == 'WEBP';
bool _isPng(Uint8List b) => b.length > 8 && b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4e && b[3] == 0x47;
bool _isImage(Uint8List b) => _isWebp(b) || _isPng(b);

String _base(String path) {
  final s = path.replaceAll('\\', '/');
  final name = s.substring(s.lastIndexOf('/') + 1);
  final dot = name.lastIndexOf('.');
  return dot > 0 ? name.substring(0, dot) : name;
}

String _dir(String path) {
  final s = path.replaceAll('\\', '/');
  final i = s.lastIndexOf('/');
  return i < 0 ? '' : s.substring(0, i + 1);
}

String _packName(String fileName) {
  final b = _base(fileName).replaceAll(RegExp(r'[_-]+'), ' ').trim();
  return b.isEmpty ? 'WhatsApp stickers' : b;
}

/// Reads WhatsApp sticker packs from picked files. Files that aren't
/// stickers are skipped. Throws [FormatException] when nothing usable was
/// found.
List<WaStickerPack> parseWhatsAppStickers(List<({String name, Uint8List bytes})> files) {
  final packs = <WaStickerPack>[];
  final loose = <WaSticker>[];
  for (final f in files) {
    if (_isZip(f.bytes)) {
      packs.addAll(_fromZip(f.bytes, f.name, depth: 0));
    } else if (_isImage(f.bytes)) {
      loose.add(WaSticker(name: _base(f.name), bytes: f.bytes));
    }
  }
  if (loose.isNotEmpty) {
    packs.add(WaStickerPack(name: files.length == 1 ? _packName(files.first.name) : 'WhatsApp stickers', stickers: loose));
  }
  packs.removeWhere((p) => p.stickers.isEmpty);
  if (packs.isEmpty) throw const FormatException('No WhatsApp stickers found');
  return packs;
}

List<WaStickerPack> _fromZip(Uint8List bytes, String fileName, {required int depth}) {
  final Archive archive;
  try {
    archive = ZipDecoder().decodeBytes(bytes);
  } catch (_) {
    return const [];
  }
  final entries = <String, Uint8List>{};
  for (final f in archive.files) {
    if (!f.isFile) continue;
    final name = f.name.replaceAll('\\', '/');
    if (name.startsWith('__MACOSX/') || _base(name).startsWith('.')) continue;
    final data = f.readBytes();
    if (data != null) entries[name] = data;
  }

  // WhatsApp's own layout: contents.json describing one or more packs.
  final contentsKey = entries.keys.where((k) => _base(k).toLowerCase() == 'contents' && k.toLowerCase().endsWith('.json')).firstOrNull;
  if (contentsKey != null) {
    final packs = _fromContentsJson(entries, contentsKey);
    if (packs.isNotEmpty) return packs;
  }

  final out = <WaStickerPack>[];
  // Packs nested inside a zip (a zip of .wastickers files).
  if (depth < 2) {
    for (final e in entries.entries) {
      if (_isZip(e.value)) out.addAll(_fromZip(e.value, e.key, depth: depth + 1));
    }
  }

  String? text(String base) {
    final k = entries.keys.where((k) => _base(k).toLowerCase() == base && k.toLowerCase().endsWith('.txt')).firstOrNull;
    if (k == null) return null;
    final t = utf8.decode(entries[k]!, allowMalformed: true).trim();
    return t.isEmpty ? null : t;
  }

  Uint8List? tray;
  final stickers = <WaSticker>[];
  final keys = entries.keys.toList()..sort();
  for (final k in keys) {
    final b = entries[k]!;
    if (!_isImage(b)) continue;
    final base = _base(k).toLowerCase();
    if (tray == null && (base.contains('tray') || base == 'icon') && _isPng(b)) {
      tray = b;
      continue;
    }
    stickers.add(WaSticker(name: _base(k), bytes: b));
  }
  if (stickers.isNotEmpty) {
    out.add(WaStickerPack(name: text('title') ?? _packName(fileName), author: text('author'), tray: tray, stickers: stickers));
  }
  return out;
}

List<WaStickerPack> _fromContentsJson(Map<String, Uint8List> entries, String contentsKey) {
  Object? json;
  try {
    json = jsonDecode(utf8.decode(entries[contentsKey]!, allowMalformed: true));
  } catch (_) {
    return const [];
  }
  final list = json is Map ? json['sticker_packs'] : null;
  if (list is! List) return const [];
  final root = _dir(contentsKey);

  Uint8List? find(String? file, String? folder) {
    if (file == null || file.isEmpty) return null;
    for (final candidate in [
      if (folder != null) '$root$folder/$file',
      '$root$file',
      file,
    ]) {
      final b = entries[candidate];
      if (b != null) return b;
    }
    // Fall back to any entry with that file name.
    final k = entries.keys.where((k) => k.endsWith('/$file') || k == file).firstOrNull;
    return k == null ? null : entries[k];
  }

  final out = <WaStickerPack>[];
  for (final p in list) {
    if (p is! Map) continue;
    final folder = p['identifier']?.toString();
    final stickers = <WaSticker>[];
    for (final s in (p['stickers'] as List?) ?? const []) {
      if (s is! Map) continue;
      final file = s['image_file']?.toString();
      final b = find(file, folder);
      if (b == null || !_isImage(b)) continue;
      stickers.add(WaSticker(name: _base(file!), bytes: b, emojis: [for (final e in (s['emojis'] as List?) ?? const []) '$e']));
    }
    out.add(WaStickerPack(name: '${p['name'] ?? 'WhatsApp stickers'}', author: p['publisher']?.toString(), tray: find(p['tray_image_file']?.toString(), folder), stickers: stickers));
  }
  return out;
}

/// Turns parsed packs into Prism sticker packs. Returns the number of
/// stickers added. [onProgress] gets (done, total).
Future<int> importWhatsAppStickerPacks(
  T Function<T>(ProviderListenable<T> provider) read,
  List<WaStickerPack> packs, {
  String? creator,
  void Function(int done, int total)? onProgress,
}) async {
  final actions = read(emojiActionsProvider);
  final store = read(socialMediaStoreProvider);
  final total = packs.fold<int>(0, (n, p) => n + p.stickers.length);
  var done = 0, added = 0;
  for (final p in packs) {
    final pack = await actions.createPack(
      name: p.name,
      description: p.author == null ? 'Imported from WhatsApp' : 'By ${p.author} · imported from WhatsApp',
      stickers: true,
      creator: creator,
    );
    final tray = p.tray == null ? null : await store.addImage(p.tray!);
    if (tray != null) {
      await actions.save(pack.withFields({...pack.fields, 'cover': tray}));
    }
    for (final s in p.stickers) {
      final img = await store.addImage(s.bytes);
      done++;
      onProgress?.call(done, total);
      if (img == null) continue;
      final existing = read(customEmojisProvider);
      final seed = suggestShortcode('${p.name} ${s.name}');
      final base = seed.isEmpty ? 'sticker' : seed;
      var code = base.length > 28 ? base.substring(0, 28) : base;
      var i = 2;
      while (validateShortcode(code, existing) != null) {
        code = '${base.length > 26 ? base.substring(0, 26) : base}_$i';
        i++;
      }
      await actions.createEmoji(
        name: s.name,
        shortcode: code,
        image: img,
        sticker: true,
        animated: s.animated,
        category: s.animated ? 'animated' : 'misc',
        aliases: s.emojis,
        tags: const ['whatsapp'],
        creator: creator,
        packId: pack.id,
      );
      added++;
    }
  }
  return added;
}
