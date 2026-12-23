import 'package:prism_plurality/shared/ui_kit.dart';

/// Tracker kinds for Lost & found.
abstract final class LostKind {
  /// A thing that gets put down and looked for (keys, meds, a charger…).
  static const item = 'lost.item';

  /// One time it was put somewhere (or found somewhere): where, by whom,
  /// when, with an optional photo. Child of an item.
  static const spot = 'lost.spot';
}

/// Quick picks when adding something new: (emoji, English, Spanish).
const lostCommonItems = <(String, String, String)>[
  ('🔑', 'Keys', 'Llaves'),
  ('👛', 'Wallet', 'Cartera'),
  ('💊', 'Meds', 'Medicinas'),
  ('🔌', 'Charger', 'Cargador'),
  ('🎧', 'Headphones', 'Auriculares'),
  ('👓', 'Glasses', 'Gafas'),
  ('🪪', 'ID card', 'Documento'),
  ('🎒', 'Bag', 'Bolso'),
  ('📓', 'Notebook', 'Cuaderno'),
  ('🧸', 'Comfort item', 'Objeto de consuelo'),
];

const lostEmojis = ['📦', '🔑', '👛', '💊', '🔌', '🎧', '👓', '🪪', '🎒', '📓', '🧸', '📱', '💻', '🧥', '👟', '🧴', '🖊️', '🪙', '💍', '🧶'];

class LostItem {
  const LostItem(this.record);
  final TrackerRecord record;
  String get id => record.id;
  String get name => record.title.trim().isEmpty ? '?' : record.title.trim();
  String get emoji => record.str('emoji') ?? '📦';

  /// Marked as "can't find it".
  bool get missing => record.flag('missing');

  /// Media id of a photo of the thing itself.
  String? get photo => record.str('photo');
  DateTime get added => record.createdAt.toLocal();
}

class LostSpot {
  const LostSpot(this.record);
  final TrackerRecord record;
  String get id => record.id;
  String get itemId => record.parentId ?? '';

  /// Where it was left, e.g. "blue bag, front pocket".
  String get place => record.title.trim();
  String? get note => record.body?.trim().isEmpty ?? true ? null : record.body!.trim();

  /// Media id of a photo of where it is.
  String? get photo => record.str('photo');

  /// Who put it there (or found it there).
  String? get by => record.memberId;

  /// True when this entry records finding it after it was missing.
  bool get found => record.flag('found');
  DateTime get at => (record.occurredAt ?? record.createdAt).toLocal();
}

List<TrackerRecord> _kind(Ref ref, String k) => ref.watch(trackerKindProvider(k)).value ?? const <TrackerRecord>[];

/// Every spot, newest first.
final lostSpotsProvider = Provider<List<LostSpot>>(
  (ref) => [for (final r in _kind(ref, LostKind.spot)) LostSpot(r)]..sort((a, b) => b.at.compareTo(a.at)),
);

/// Item id → its spots, newest first.
final lostSpotsByItemProvider = Provider<Map<String, List<LostSpot>>>((ref) {
  final out = <String, List<LostSpot>>{};
  for (final s in ref.watch(lostSpotsProvider)) {
    out.putIfAbsent(s.itemId, () => []).add(s);
  }
  return out;
});

/// Items, missing ones first, then the most recently moved.
final lostItemsProvider = Provider<List<LostItem>>((ref) {
  final spots = ref.watch(lostSpotsByItemProvider);
  final items = [for (final r in _kind(ref, LostKind.item)) LostItem(r)];
  DateTime last(LostItem i) => spots[i.id]?.first.at ?? i.added;
  return items..sort((a, b) {
    if (a.missing != b.missing) return a.missing ? -1 : 1;
    return last(b).compareTo(last(a));
  });
});

/// Items matching [query] by name, where they are or were, notes, or who
/// put them there ([names] maps member ids to names). Blank shows all.
List<LostItem> searchLost(
  List<LostItem> items,
  Map<String, List<LostSpot>> spots,
  String query, {
  Map<String, String> names = const {},
}) {
  final words = query.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return items;
  bool hit(LostItem i) {
    final hay = StringBuffer(i.name.toLowerCase());
    for (final s in spots[i.id] ?? const <LostSpot>[]) {
      hay
        ..write(' ')
        ..write(s.place.toLowerCase())
        ..write(' ')
        ..write((s.note ?? '').toLowerCase())
        ..write(' ')
        ..write((names[s.by] ?? '').toLowerCase());
    }
    final text = hay.toString();
    return words.every(text.contains);
  }

  // Name matches first.
  final hits = items.where(hit).toList();
  final byName = [for (final i in hits) if (words.every(i.name.toLowerCase().contains)) i];
  return [...byName, ...hits.where((i) => !byName.contains(i))];
}

/// Places used before, most used first, for one-tap picking.
List<String> knownLostPlaces(List<LostSpot> spots, {int max = 12}) {
  final count = <String, int>{};
  final shown = <String, String>{};
  for (final s in spots) {
    final k = s.place.toLowerCase();
    if (k.isEmpty) continue;
    count[k] = (count[k] ?? 0) + 1;
    shown.putIfAbsent(k, () => s.place);
  }
  final keys = count.keys.toList()..sort((a, b) => count[b]!.compareTo(count[a]!));
  return [for (final k in keys.take(max)) shown[k]!];
}
