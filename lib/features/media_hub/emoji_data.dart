import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/social/services/social_data.dart';
import 'package:prism_plurality/features/social/services/social_media.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';

/// Record kinds for custom emojis and stickers. The image of each emoji is
/// an ordinary Media Library image, referenced (never copied).
abstract final class EmojiKind {
  static const emoji = 'emoji.custom';
  static const pack = 'emoji.pack';
  static const settings = 'emoji.settings';
}

/// Where an emoji can be used.
enum EmojiScope {
  system('Everyone in the system', 'Todo el sistema'),
  alter('Personal (alter)', 'Personal (alter)'),
  subsystem('Subsystem', 'Subsistema'),
  conversation('One conversation', 'Una conversación'),
  shared('Shared conversation', 'Conversación compartida'),
  private('Private', 'Privado');

  const EmojiScope(this.en, this.es);
  final String en;
  final String es;
  String label(bool spanish) => spanish ? es : en;
}

const emojiCategories = <(String, String, String)>[
  ('expressions', 'Expressions', 'Expresiones'),
  ('reactions', 'Reactions', 'Reacciones'),
  ('animals', 'Animals', 'Animales'),
  ('food', 'Food', 'Comida'),
  ('objects', 'Objects', 'Objetos'),
  ('aesthetic', 'Aesthetic', 'Estética'),
  ('pixel', 'Pixel art', 'Pixel art'),
  ('system', 'System-specific', 'Del sistema'),
  ('alter', 'Alter-specific', 'De un alter'),
  ('seasonal', 'Seasonal', 'De temporada'),
  ('animated', 'Animated', 'Animados'),
  ('text', 'Text-based', 'De texto'),
  ('misc', 'Miscellaneous', 'Varios'),
];

String emojiCategoryLabel(String id, bool spanish) {
  for (final c in emojiCategories) {
    if (c.$1 == id) return spanish ? c.$3 : c.$2;
  }
  return id;
}

/// A custom emoji or sticker.
@immutable
class CustomEmoji {
  const CustomEmoji(this.record);
  final TrackerRecord record;

  /// Stable id; messages refer to this, so renaming never breaks them.
  String get id => record.id;
  String get name => record.title.isEmpty ? shortcode : record.title;
  String get shortcode => record.str('code') ?? 'emoji';
  String get image => record.str('img') ?? '';
  bool get animated => record.flag('animated');
  bool get isSticker => record.flag('sticker');
  String get category => record.str('cat') ?? 'misc';
  List<String> get tags => record.tags;
  List<String> get aliases => record.strings('aliases');
  String? get creator => record.memberId;
  List<String> get owners => record.strings('owners');
  String? get packId => record.parentId;
  EmojiScope get scope =>
      EmojiScope.values.asNameMap()[record.str('scope')] ?? EmojiScope.system;
  String? get subsystemId => record.str('subsystem');
  String? get conversationId => record.str('conv');
  bool get favorite => record.isPinned;
  String get description => record.body ?? '';

  /// Sticker display size in logical pixels.
  double get stickerSize => (record.integer('size') ?? 140).toDouble();

  /// The text inserted into a message for this emoji.
  String get token =>
      isSticker ? '<sticker:$shortcode:$id>' : '<:$shortcode:$id>';

  /// Whether this emoji may be used by [memberId] in [conversationId].
  bool availableTo({String? memberId, String? conversationId}) {
    switch (scope) {
      case EmojiScope.system:
        return true;
      case EmojiScope.alter:
      case EmojiScope.private:
        if (memberId == null) return true;
        return owners.isEmpty
            ? creator == null || creator == memberId
            : owners.contains(memberId);
      case EmojiScope.subsystem:
        return memberId == null || owners.isEmpty || owners.contains(memberId);
      case EmojiScope.conversation:
      case EmojiScope.shared:
        return conversationId == null || this.conversationId == conversationId;
    }
  }

  bool matches(String query) {
    final q = query.toLowerCase().replaceAll(':', '').trim();
    if (q.isEmpty) return true;
    return shortcode.contains(q) ||
        name.toLowerCase().contains(q) ||
        aliases.any((a) => a.toLowerCase().contains(q)) ||
        tags.any((t) => t.toLowerCase().contains(q));
  }
}

/// A pack of emojis or stickers.
@immutable
class EmojiPack {
  const EmojiPack(this.record);
  final TrackerRecord record;
  String get id => record.id;
  String get name => record.title.isEmpty ? 'Pack' : record.title;
  String get description => record.body ?? '';
  String? get cover => record.str('cover');
  String? get icon => record.str('icon');
  int? get color => record.integer('color');
  String? get creator => record.memberId;
  List<String> get categories => record.strings('cats');
  List<String> get owners => record.strings('owners');
  List<String> get order => record.strings('order');
  bool get enabled => record.str('enabled') != 'false';
  bool get isStickerPack => record.str('type') == 'sticker';
  EmojiScope get visibility =>
      EmojiScope.values.asNameMap()[record.str('scope')] ?? EmojiScope.system;
  int get sortOrder => record.sortOrder;
}

final customEmojisProvider = Provider<List<CustomEmoji>>((ref) {
  final rows =
      ref.watch(trackerKindProvider(EmojiKind.emoji)).value ?? const [];
  return [for (final r in rows) CustomEmoji(r)]
    ..sort((a, b) => a.shortcode.compareTo(b.shortcode));
});

final customEmojiByIdProvider = Provider<Map<String, CustomEmoji>>((ref) {
  return {for (final e in ref.watch(customEmojisProvider)) e.id: e};
});

final emojiPacksProvider = Provider<List<EmojiPack>>((ref) {
  final rows = ref.watch(trackerKindProvider(EmojiKind.pack)).value ?? const [];
  return [for (final r in rows) EmojiPack(r)]
    ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
});

/// Emojis (not stickers) whose pack is enabled, in pack order.
List<CustomEmoji> visibleEmojis(
  List<CustomEmoji> all,
  List<EmojiPack> packs, {
  bool stickers = false,
  String? memberId,
  String? conversationId,
}) {
  final disabled = {
    for (final p in packs)
      if (!p.enabled) p.id,
  };
  return [
    for (final e in all)
      if (e.isSticker == stickers &&
          !disabled.contains(e.packId) &&
          e.availableTo(memberId: memberId, conversationId: conversationId))
        e,
  ];
}

// ── Message tokens ──────────────────────────────────────────────────────────

/// `<:code:uuid>` (emoji) and `<sticker:code:uuid>` (sticker).
final customEmojiTokenRe = RegExp(
  r'<(sticker)?:([a-z0-9_]{2,32}):([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})>',
);

bool hasCustomEmojiTokens(String s) =>
    s.contains('<:') || s.contains('<sticker:');

/// Whether [content] is only custom emoji tokens and whitespace (shown
/// large, like Unicode emoji-only messages).
bool isCustomEmojiOnly(String content) {
  final t = content.trim();
  if (t.isEmpty || !hasCustomEmojiTokens(t)) return false;
  return t.replaceAll(customEmojiTokenRe, '').trim().isEmpty;
}

int customEmojiCount(String content) =>
    customEmojiTokenRe.allMatches(content).length;

/// A sticker message is exactly one sticker token.
({String code, String id})? stickerOf(String content) {
  final m = customEmojiTokenRe.matchAsPrefix(content.trim());
  if (m == null || m.group(1) == null) return null;
  if (m.end != content.trim().length) return null;
  return (code: m.group(2)!, id: m.group(3)!);
}

/// Replaces tokens with `:code:` for previews, copying and notifications.
String plainCustomEmoji(String content) => content
    .replaceFirst(_cardTokenLine, '')
    .replaceAllMapped(customEmojiTokenRe, (m) => ':${m.group(2)}:');

/// Interactive card messages start with this line; their plain fallback
/// text follows it (see chat_cards_data.dart).
final _cardTokenLine = RegExp(r'^<card:[a-z_]+:[0-9a-f-]{36}>\n?');

/// Replaces typed `:code:` with tokens for known emojis (when automatic
/// conversion is on). Leaves unknown codes alone.
String convertShortcodes(String content, List<CustomEmoji> emojis) {
  if (!content.contains(':')) return content;
  final byCode = {for (final e in emojis) e.shortcode: e};
  return content.replaceAllMapped(
    RegExp(r'(?<![<:\w]):([a-z0-9_]{2,32}):(?![\w>])'),
    (m) => byCode[m.group(1)]?.token ?? m.group(0)!,
  );
}

// ── Shortcodes ──────────────────────────────────────────────────────────────

final shortcodeRe = RegExp(r'^[a-z0-9_]{2,32}$');

/// Turns any name into a valid shortcode suggestion.
String suggestShortcode(String name) {
  var s = name
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9_]+'), '_')
      .replaceAll(RegExp(r'_+'), '_')
      .replaceAll(RegExp(r'^_|_$'), '');
  if (s.length < 2) s = 'emoji_${s.isEmpty ? 'x' : s}';
  return s.length > 32 ? s.substring(0, 32) : s;
}

/// Returns an error message, or null when [code] is valid and free in the
/// scope. System-wide emojis conflict with every scope; personal and
/// conversation emojis only with others of the same owner or conversation.
String? validateShortcode(
  String code,
  List<CustomEmoji> existing, {
  String? exceptId,
  EmojiScope scope = EmojiScope.system,
  List<String> owners = const [],
  String? conversationId,
  bool spanish = false,
}) {
  if (!shortcodeRe.hasMatch(code)) {
    return spanish
        ? 'Usa de 2 a 32 letras minúsculas, números o _.'
        : 'Use 2–32 lowercase letters, numbers or _.';
  }
  for (final e in existing) {
    if (e.id == exceptId || e.shortcode != code) continue;
    final overlap =
        scope == EmojiScope.system ||
        e.scope == EmojiScope.system ||
        (e.scope == scope &&
            switch (scope) {
              EmojiScope.conversation ||
              EmojiScope.shared => e.conversationId == conversationId,
              EmojiScope.alter || EmojiScope.private || EmojiScope.subsystem =>
                owners.isEmpty ||
                    e.owners.isEmpty ||
                    owners.any(e.owners.contains),
              EmojiScope.system => true,
            });
    if (overlap) {
      return spanish
          ? ':$code: ya existe en este ámbito.'
          : ':$code: is already used in this scope.';
    }
  }
  return null;
}

// ── Settings ────────────────────────────────────────────────────────────────

@immutable
class EmojiSettings {
  const EmojiSettings(this.f);
  final Map<String, dynamic> f;

  bool get prioritizeSender => f['prioritize'] != false;
  bool get animate => f['animate'] != false;
  bool get autoConvert => f['convert'] != false;
  bool get autocomplete => f['autocomplete'] != false;
  int get density => (f['density'] as num?)?.toInt() ?? 7;
  List<String> get recent => [
    for (final x in (f['recent'] as List?) ?? []) '$x',
  ];
  Map<String, int> get frequency {
    final m = f['freq'];
    if (m is! Map) return const {};
    return {for (final e in m.entries) '${e.key}': (e.value as num).toInt()};
  }

  /// Quick reactions: Unicode emoji or custom tokens.
  List<String>? get quickReactions {
    final q = f['quick'];
    return q is List ? [for (final x in q) '$x'] : null;
  }

  /// Favourite emoji per conversation (tokens or Unicode).
  List<String> favoritesFor(String conversationId) {
    final m = f['convFav'];
    if (m is! Map) return const [];
    final l = m[conversationId];
    return l is List ? [for (final x in l) '$x'] : const [];
  }
}

final emojiSettingsProvider = Provider<EmojiSettings>((ref) {
  final rows =
      ref.watch(trackerKindProvider(EmojiKind.settings)).value ?? const [];
  return EmojiSettings(rows.isEmpty ? const {} : rows.first.fields);
});

/// Most-used emoji (custom tokens and Unicode), most frequent first.
List<String> frequentEmoji(EmojiSettings s, {int max = 24}) {
  final e = s.frequency.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  return [for (final x in e.take(max)) x.key];
}

// ── Actions ─────────────────────────────────────────────────────────────────

class EmojiActions {
  EmojiActions(this.ref);
  final Ref ref;
  TrackerNotifier get _t => ref.read(trackerNotifierProvider.notifier);

  Future<TrackerRecord> createEmoji({
    required String name,
    required String shortcode,
    required String image,
    bool sticker = false,
    bool animated = false,
    String category = 'misc',
    List<String> tags = const [],
    List<String> aliases = const [],
    String? creator,
    List<String> owners = const [],
    String? packId,
    EmojiScope scope = EmojiScope.system,
    String? conversationId,
    int? stickerSize,
  }) {
    return _t.create(
      kind: EmojiKind.emoji,
      title: name,
      parentId: packId,
      memberId: creator,
      tags: tags,
      isPrivate: scope == EmojiScope.private,
      fields: {
        'code': shortcode,
        'img': image,
        if (sticker) 'sticker': true,
        if (animated) 'animated': true,
        'cat': category,
        'aliases': aliases,
        'owners': owners,
        'scope': scope.name,
        'conv': ?conversationId,
        'size': ?stickerSize,
      },
    );
  }

  Future<void> save(TrackerRecord r) => _t.save(r);
  Future<void> delete(String id) => _t.delete(id, children: false);

  Future<void> setFavorite(CustomEmoji e, bool v) =>
      _t.save(e.record.copyWith(isPinned: v));

  /// Turns a sticker into an emoji or back; the image is shared, not copied.
  Future<TrackerRecord> duplicateAs(CustomEmoji e, {required bool sticker}) {
    final existing = ref.read(customEmojisProvider);
    var code = e.shortcode;
    var n = 2;
    while (validateShortcode(code, existing) != null) {
      code = '${e.shortcode}_$n';
      n++;
    }
    return createEmoji(
      name: e.name,
      shortcode: code,
      image: e.image,
      sticker: sticker,
      animated: e.animated,
      category: e.category,
      tags: e.tags,
      creator: e.creator,
      owners: e.owners,
      scope: e.scope,
    );
  }

  Future<TrackerRecord> createPack({
    required String name,
    String description = '',
    bool stickers = false,
    int? color,
    String? icon,
    String? creator,
  }) {
    final n = ref.read(emojiPacksProvider).length;
    return _t.create(
      kind: EmojiKind.pack,
      title: name,
      body: description,
      memberId: creator,
      sortOrder: n,
      fields: {if (stickers) 'type': 'sticker', 'color': ?color, 'icon': ?icon},
    );
  }

  Future<void> setPackEnabled(EmojiPack p, bool v) =>
      _t.save(p.record.withFields({...p.record.fields, 'enabled': '$v'}));

  Future<void> deletePack(String id, {bool withEmojis = false}) async {
    if (withEmojis) {
      await _t.delete(id);
      return;
    }
    for (final e in ref.read(customEmojisProvider)) {
      if (e.packId == id) await _t.save(e.record.copyWith(parentId: null));
    }
    await _t.delete(id, children: false);
  }

  Future<void> saveSettings(Map<String, Object?> changes) async {
    final rows =
        ref.read(trackerKindProvider(EmojiKind.settings)).value ?? const [];
    if (rows.isEmpty) {
      await _t.create(kind: EmojiKind.settings, fields: changes);
    } else {
      final r = rows.first;
      await _t.save(r.withFields({...r.fields, ...changes}));
    }
  }

  /// Records a use for Recently/Frequently used.
  Future<void> noteUse(String emoji) async {
    final s = ref.read(emojiSettingsProvider);
    final recent = [
      emoji,
      ...s.recent.where((x) => x != emoji),
    ].take(36).toList();
    final freq = {...s.frequency};
    freq[emoji] = (freq[emoji] ?? 0) + 1;
    // Keep the table small.
    if (freq.length > 200) {
      final keep =
          (freq.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
              .take(150);
      freq
        ..clear()
        ..addEntries(keep);
    }
    await saveSettings({'recent': recent, 'freq': freq});
  }

  Future<void> toggleConversationFavorite(
    String conversationId,
    String emoji,
  ) async {
    final s = ref.read(emojiSettingsProvider);
    final m = <String, Object?>{
      ...?(s.f['convFav'] as Map?)?.cast<String, Object?>(),
    };
    final list = [...s.favoritesFor(conversationId)];
    list.contains(emoji) ? list.remove(emoji) : list.add(emoji);
    m[conversationId] = list;
    await saveSettings({'convFav': m});
  }

  /// Exports a pack (with images) as JSON for sharing or backup.
  String exportPack(EmojiPack pack) {
    final emojis = [
      for (final e in ref.read(customEmojisProvider))
        if (e.packId == pack.id) e,
    ];
    final media = ref.read(socialDataProvider).mediaRecords;
    return jsonEncode({
      'format': 'prism-emoji-pack',
      'version': 1,
      'name': pack.name,
      'description': pack.description,
      'stickers': pack.isStickerPack,
      'color': pack.color,
      'emojis': [
        for (final e in emojis)
          {
            'name': e.name,
            'code': e.shortcode,
            'cat': e.category,
            'tags': e.tags,
            'aliases': e.aliases,
            'animated': e.animated,
            'sticker': e.isSticker,
            'data': media[e.image]?.str('data'),
          },
      ],
    });
  }

  /// Imports a pack exported by [exportPack]. Shortcodes that clash get a
  /// number added. Returns how many emojis were added.
  Future<int> importPack(String json, {String? creator}) async {
    final o = jsonDecode(json);
    if (o is! Map || o['format'] != 'prism-emoji-pack') {
      throw const FormatException('Not a Prism emoji pack');
    }
    final pack = await createPack(
      name: '${o['name'] ?? 'Imported pack'}',
      description: '${o['description'] ?? ''}',
      stickers: o['stickers'] == true,
      color: (o['color'] as num?)?.toInt(),
      creator: creator,
    );
    var n = 0;
    final store = ref.read(socialMediaStoreProvider);
    for (final raw in (o['emojis'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final data = raw['data'];
      if (data is! String || data.isEmpty) continue;
      final Uint8List bytes;
      try {
        bytes = base64Decode(data);
      } on FormatException {
        continue;
      }
      final img = await store.addImage(bytes);
      if (img == null) continue;
      final existing = ref.read(customEmojisProvider);
      final base = suggestShortcode('${raw['code'] ?? raw['name'] ?? 'emoji'}');
      var code = base;
      var i = 2;
      while (validateShortcode(code, existing) != null) {
        code = '${base.length > 28 ? base.substring(0, 28) : base}_$i';
        i++;
      }
      await createEmoji(
        name: '${raw['name'] ?? code}',
        shortcode: code,
        image: img,
        sticker: raw['sticker'] == true,
        animated: raw['animated'] == true,
        category: '${raw['cat'] ?? 'misc'}',
        tags: [for (final t in (raw['tags'] as List?) ?? const []) '$t'],
        aliases: [for (final t in (raw['aliases'] as List?) ?? const []) '$t'],
        creator: creator,
        packId: pack.id,
      );
      n++;
    }
    return n;
  }
}

final emojiActionsProvider = Provider<EmojiActions>(EmojiActions.new);
