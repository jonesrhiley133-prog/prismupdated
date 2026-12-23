import 'dart:math' as math;

import 'package:prism_plurality/shared/ui_kit.dart';

/// Tracker kinds for the wardrobe.
abstract final class WardrobeKind {
  /// One piece of clothing or accessory.
  static const piece = 'wardrobe.piece';

  /// A saved outfit: a set of pieces.
  static const outfit = 'wardrobe.outfit';
}

/// Piece categories: (key, English, Spanish, emoji).
const wardrobeCategories = <(String, String, String, String)>[
  ('top', 'Tops', 'Partes de arriba', '👕'),
  ('bottom', 'Bottoms', 'Partes de abajo', '👖'),
  ('dress', 'Dresses & one-pieces', 'Vestidos y monos', '👗'),
  ('outer', 'Jackets & hoodies', 'Chaquetas y sudaderas', '🧥'),
  ('shoes', 'Shoes', 'Calzado', '👟'),
  ('accessory', 'Accessories', 'Accesorios', '🧢'),
  ('sleep', 'Sleepwear', 'Ropa de dormir', '🩳'),
  ('other', 'Other', 'Otro', '🧦'),
];

/// Occasions an outfit is for: (key, English, Spanish).
const wardrobeOccasions = <(String, String, String)>[
  ('everyday', 'Everyday', 'Diario'),
  ('work', 'Work or school', 'Trabajo o clase'),
  ('out', 'Going out', 'Salir'),
  ('home', 'At home', 'En casa'),
  ('sleep', 'Sleep', 'Dormir'),
  ('special', 'Special', 'Especial'),
];

class WardrobePiece {
  const WardrobePiece(this.record);
  final TrackerRecord record;
  String get id => record.id;
  String get name => record.title.trim().isEmpty ? '?' : record.title.trim();
  String get category => record.str('category') ?? 'other';
  String? get photo => record.str('photo');

  /// Who likes or owns it. Empty = everyone.
  List<String> get members => record.strings('members');

  /// A comfort piece, for hard days.
  bool get comfort => record.flag('comfort');
  String? get note => record.body?.trim().isEmpty ?? true ? null : record.body!.trim();
  DateTime? get lastWorn {
    final v = record.integer('worn');
    return v == null ? null : DateTime.fromMillisecondsSinceEpoch(v);
  }

  bool isFor(String? member) => member == null || members.isEmpty || members.contains(member);
}

class WardrobeOutfit {
  const WardrobeOutfit(this.record);
  final TrackerRecord record;
  String get id => record.id;
  String get name => record.title.trim().isEmpty ? '?' : record.title.trim();
  List<String> get pieces => record.strings('pieces');
  String? get photo => record.str('photo');
  List<String> get members => record.strings('members');
  List<String> get occasions => record.strings('occasions');
  bool get comfort => record.flag('comfort');
  String? get note => record.body?.trim().isEmpty ?? true ? null : record.body!.trim();
  DateTime? get lastWorn {
    final v = record.integer('worn');
    return v == null ? null : DateTime.fromMillisecondsSinceEpoch(v);
  }

  bool isFor(String? member) => member == null || members.isEmpty || members.contains(member);
}

List<TrackerRecord> _kind(Ref ref, String k) => ref.watch(trackerKindProvider(k)).value ?? const <TrackerRecord>[];

final wardrobePiecesProvider = Provider<List<WardrobePiece>>(
  (ref) => [for (final r in _kind(ref, WardrobeKind.piece)) WardrobePiece(r)]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())),
);

final wardrobeOutfitsProvider = Provider<List<WardrobeOutfit>>(
  (ref) => [for (final r in _kind(ref, WardrobeKind.outfit)) WardrobeOutfit(r)]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())),
);

/// Saved outfits to suggest for [member]: theirs (or everyone's), comfort
/// ones first on a [hardDay], then the ones worn longest ago. Outfits for
/// sleep only come up when [occasion] is sleep.
///
/// With an [occasion], outfits tagged for it (or untagged ones if none are).
List<WardrobeOutfit> suggestOutfits(List<WardrobeOutfit> outfits, String? member, {bool hardDay = false, String? occasion}) {
  final forThem = [for (final o in outfits) if (o.isFor(member)) o];
  // With an occasion: outfits tagged for it, or untagged ones if none are.
  // Without: everything except sleep-only outfits.
  final tagged = occasion == null ? const <WardrobeOutfit>[] : [for (final o in forThem) if (o.occasions.contains(occasion)) o];
  final mine = occasion == null
      ? [for (final o in forThem) if (!(o.occasions.length == 1 && o.occasions.first == 'sleep')) o]
      : tagged.isNotEmpty
      ? tagged
      : [for (final o in forThem) if (o.occasions.isEmpty) o];
  int byWorn(WardrobeOutfit a, WardrobeOutfit b) {
    final x = a.lastWorn, y = b.lastWorn;
    if (x == null && y == null) return 0;
    if (x == null) return -1;
    if (y == null) return 1;
    return x.compareTo(y);
  }

  // Someone's own outfits before shared ones.
  int own(WardrobeOutfit o) => member != null && o.members.contains(member) ? 0 : 1;
  return mine..sort((a, b) {
    if (hardDay && a.comfort != b.comfort) return a.comfort ? -1 : 1;
    final o = own(a).compareTo(own(b));
    if (o != 0) return o;
    return byWorn(a, b);
  });
}

/// Puts an outfit together from [member]'s pieces: a dress, or a top and
/// bottom, plus shoes and maybe a jacket or accessory. Comfort pieces are
/// preferred on a [hardDay]. Returns piece ids, or empty if there's not
/// enough to make one.
List<String> composeOutfit(List<WardrobePiece> pieces, String? member, {bool hardDay = false, math.Random? random}) {
  final r = random ?? math.Random();
  final mine = [for (final p in pieces) if (p.isFor(member) && p.category != 'sleep') p];
  WardrobePiece? pick(String category) {
    final options = [for (final p in mine) if (p.category == category) p];
    if (options.isEmpty) return null;
    if (hardDay && options.any((p) => p.comfort)) options.retainWhere((p) => p.comfort);
    // Lean towards what hasn't been worn lately.
    options.sort((a, b) => (a.lastWorn?.millisecondsSinceEpoch ?? 0).compareTo(b.lastWorn?.millisecondsSinceEpoch ?? 0));
    final half = math.max(1, (options.length / 2).ceil());
    return options[r.nextInt(half)];
  }

  final dress = pick('dress');
  final top = pick('top');
  final bottom = pick('bottom');
  final out = <WardrobePiece>[];
  final useDress = dress != null && (top == null || bottom == null || r.nextBool());
  if (useDress) {
    out.add(dress);
  } else if (top != null && bottom != null) {
    out.addAll([top, bottom]);
  } else {
    return const [];
  }
  for (final c in ['shoes', 'outer', 'accessory']) {
    final p = pick(c);
    if (p != null && (c == 'shoes' || r.nextDouble() < (hardDay && c == 'outer' ? 0.8 : 0.5))) out.add(p);
  }
  return [for (final p in out) p.id];
}
