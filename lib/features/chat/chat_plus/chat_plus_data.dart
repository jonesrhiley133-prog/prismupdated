import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:prism_plurality/domain/models/chat_message.dart';
import 'package:prism_plurality/domain/models/conversation.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/media_hub/emoji_data.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';

/// Extra chat data kept beside (never inside) the existing message and
/// conversation tables, so existing messages and their sync are untouched.
abstract final class ChatPlusKind {
  /// Per message (field `msg`): pinned, saved, bookmark, attachments,
  /// forwarded-from, sender correction, expiry.
  static const msg = 'chatplus.msg';

  /// Per conversation (field `conv`): folder, pin, favourite, hide, tags,
  /// notes, icon, banner, default sender, locks, appearance override.
  static const conv = 'chatplus.conv';
  static const folder = 'chatplus.folder';
  static const settings = 'chatplus.settings';
  static const preset = 'chatplus.preset';
}

// ── Message extras ───────────────────────────────────────────────────────────

@immutable
class MessageExtras {
  const MessageExtras(this.record);
  final TrackerRecord record;
  String get messageId => record.str('msg') ?? '';
  String get conversationId => record.str('conv') ?? '';
  bool get pinned => record.flag('pinned');
  bool get saved => record.flag('saved');
  String? get bookmark => record.str('bookmark');
  List<String> get attachments => record.strings('media');
  String? get forwardedFrom => record.str('fwd');
  DateTime? get expiresAt => DateTime.tryParse(record.str('expires') ?? '');
  String? get originalAuthorId => record.str('origAuthor');
  DateTime? get authorChangedAt =>
      DateTime.tryParse(record.str('authorChangedAt') ?? '');
  DateTime? get pinnedAt => DateTime.tryParse(record.str('pinnedAt') ?? '');
  bool get expired {
    final e = expiresAt;
    return e != null && DateTime.now().isAfter(e);
  }
}

final messageExtrasProvider = Provider<Map<String, MessageExtras>>((ref) {
  final rows =
      ref.watch(trackerKindProvider(ChatPlusKind.msg)).value ?? const [];
  return {
    for (final r in rows)
      if (r.str('msg') case final id?) id: MessageExtras(r),
  };
});

final messageExtrasForProvider = Provider.family<MessageExtras?, String>(
  (ref, id) => ref.watch(messageExtrasProvider.select((m) => m[id])),
);

// ── Conversation extras ──────────────────────────────────────────────────────

enum ConvSort { activity, name, manual, unread }

@immutable
class ConversationExtras {
  const ConversationExtras(this.record);
  final TrackerRecord record;
  String get conversationId => record.str('conv') ?? '';
  String? get folderId => record.str('folder');
  bool get pinned => record.isPinned;
  bool get favorite => record.flag('fav');
  bool get hidden => record.flag('hidden');
  bool get locked => record.flag('locked');
  List<String> get tags => record.tags;
  String get notes => record.body ?? '';
  String? get customName => record.str('name');
  String? get icon => record.str('icon');
  String? get banner => record.str('banner');
  String? get defaultSender => record.str('sender');
  bool get lockSender => record.flag('lockSender');
  String? get lastSender => record.str('lastSender');
  String? get presetId => record.str('preset');
  int get manualOrder => record.sortOrder;
  DateTime? get mutedUntil => DateTime.tryParse(record.str('mutedUntil') ?? '');
  bool get notifyMentionsOnly => record.flag('mentionsOnly');
  Map<String, dynamic> get appearance {
    final a = record.fields['look'];
    return a is Map<String, dynamic> ? a : const {};
  }
}

final conversationExtrasProvider = Provider<Map<String, ConversationExtras>>((
  ref,
) {
  final rows =
      ref.watch(trackerKindProvider(ChatPlusKind.conv)).value ?? const [];
  return {
    for (final r in rows)
      if (r.str('conv') case final id?) id: ConversationExtras(r),
  };
});

final conversationExtrasForProvider =
    Provider.family<ConversationExtras?, String>(
      (ref, id) => ref.watch(conversationExtrasProvider.select((m) => m[id])),
    );

@immutable
class ChatFolder {
  const ChatFolder(this.record);
  final TrackerRecord record;
  String get id => record.id;
  String get name => record.title;
  String? get icon => record.str('icon');
  int? get color => record.integer('color');
  bool get isPrivate => record.isPrivate;
  int get order => record.sortOrder;
}

final chatFoldersProvider = Provider<List<ChatFolder>>((ref) {
  final rows =
      ref.watch(trackerKindProvider(ChatPlusKind.folder)).value ?? const [];
  return [for (final r in rows) ChatFolder(r)]
    ..sort((a, b) => a.order.compareTo(b.order));
});

const suggestedChatFolders = <(String, String, String)>[
  ('🏠', 'Internal conversations', 'Conversaciones internas'),
  ('👥', 'Group discussions', 'Debates en grupo'),
  ('💬', 'Personal conversations', 'Conversaciones personales'),
  ('⭐', 'Important', 'Importantes'),
  ('📓', 'Journaling', 'Diario'),
  ('🗓️', 'Planning', 'Planificación'),
  ('🎨', 'Shared interests', 'Intereses compartidos'),
  ('📦', 'Archived', 'Archivadas'),
];

// ── Settings ─────────────────────────────────────────────────────────────────

/// All chat preferences in one synced record. Every default matches how chat
/// behaved before these settings existed.
@immutable
class ChatPlusSettings {
  const ChatPlusSettings(this.f);
  final Map<String, dynamic> f;

  bool _b(String k, bool d) => f[k] is bool ? f[k] as bool : d;
  num _n(String k, num d) => f[k] is num ? f[k] as num : d;
  String _s(String k, String d) => f[k] is String ? f[k] as String : d;

  // Messaging.
  bool get enterToSend => _b('enterSend', false);
  bool get confirmAttachments => _b('confirmAttach', false);
  bool get autoDrafts => _b('drafts', true);
  bool get groupMessages => _b('group', true);
  bool get linkPreviews => _b('linkPreviews', true);
  bool get markdown => _b('markdown', true);
  String get defaultReaction => _s('defaultReaction', '❤️');
  bool get doubleTapReact => _b('doubleTap', false);
  bool get confirmDelete => _b('confirmDelete', true);
  bool get autoScroll => _b('autoScroll', true);
  int get collapseAfterLines => _n('collapse', 0).toInt();
  bool get showFormattingButton => _b('fmtButton', true);
  bool get rememberSender => _b('rememberSender', true);
  bool get historicalIdentity => _b('historical', false);

  /// Keep a separate unsent draft for each sender in a conversation.
  bool get senderDrafts => _b('senderDrafts', false);

  // Media.
  bool get saveReceived => _b('saveReceived', false);
  bool get saveSent => _b('saveSent', false);
  bool get wifiOnlyDownloads => _b('wifiOnly', false);
  String get imageQuality => _s('imgQuality', 'standard');
  String get videoQuality => _s('vidQuality', 'standard');
  bool get gifAutoplay => _b('gifAutoplay', true);
  bool get animatedEmojiAutoplay => _b('emojiAutoplay', true);
  bool get videoAutoplay => _b('videoAutoplay', false);
  int get cacheLimitMb => _n('cacheMb', 0).toInt();
  int get maxAttachmentMb => _n('maxAttachMb', 25).toInt();

  // Notifications.
  bool get notifyMentions => _b('nMentions', true);
  bool get notifyReplies => _b('nReplies', true);
  bool get notifyReactions => _b('nReactions', false);
  bool get notificationPreviews => _b('nPreview', true);
  bool get groupNotifications => _b('nGroup', true);
  bool get suppressOpenConversation => _b('nSuppressOpen', true);

  // Privacy.
  bool get lockConversations => _b('lockConvs', false);
  bool get hideNotificationContent => _b('hideContent', false);
  bool get protectSensitive => _b('protectSensitive', false);
  bool get exportNeedsAuth => _b('exportAuth', false);

  // Appearance (global); null means "Prism default".
  Map<String, dynamic> get appearance {
    final a = f['look'];
    return a is Map<String, dynamic> ? a : const {};
  }

  String? get presetId => f['preset'] as String?;

  /// Per-sender looks, layered over the conversation's look for messages
  /// that sender wrote.
  Map<String, dynamic> get senderLooks {
    final a = f['senderLooks'];
    return a is Map ? a.map((k, v) => MapEntry('$k', v)) : const {};
  }

  Map<String, dynamic>? senderLook(String memberId) {
    final l = senderLooks[memberId];
    return l is Map && l.isNotEmpty ? l.map((k, v) => MapEntry('$k', v)) : null;
  }
}

final chatPlusSettingsProvider = Provider<ChatPlusSettings>((ref) {
  final rows =
      ref.watch(trackerKindProvider(ChatPlusKind.settings)).value ?? const [];
  return ChatPlusSettings(rows.isEmpty ? const {} : rows.first.fields);
});

// ── Appearance ───────────────────────────────────────────────────────────────

/// Optional chat appearance. An empty map means Prism's default look; each
/// key overrides one aspect only.
@immutable
class ChatLook {
  const ChatLook(this.f);
  final Map<String, dynamic> f;

  bool get isDefault => f.isEmpty;
  int? _c(String k) => (f[k] as num?)?.toInt();
  double? _d(String k) => (f[k] as num?)?.toDouble();

  int? get incomingColor => _c('inColor');
  int? get outgoingColor => _c('outColor');
  bool get alterColors => f['alterColors'] == true;
  double? get bubbleOpacity => _d('opacity');
  double? get bubbleRadius => _d('radius');
  double? get borderWidth => _d('border');
  double? get padding => _d('padding');
  double? get maxWidthFraction => _d('width');
  double? get spacing => _d('spacing');
  double? get fontSize => _d('fontSize');
  double? get lineHeight => _d('lineHeight');
  int? get fontWeight => _c('fontWeight');
  double? get letterSpacing => _d('letterSpacing');

  /// False turns off message entrance animations (Quiet rooms set this).
  bool? get animations => f['anim'] as bool?;
  String? get fontFamily => f['font'] as String?;
  double? get avatarSize => _d('avatar');
  String? get avatarShape => f['avatarShape'] as String?;
  bool? get showAvatars => f['showAvatars'] as bool?;
  bool? get showTimestamps => f['timestamps'] as bool?;
  bool? get showNames => f['names'] as bool?;
  // Background.
  String? get bgType => f['bgType'] as String?; // color|gradient|image|pattern
  int? get bgColor => _c('bgColor');
  int? get bgColor2 => _c('bgColor2');
  String? get bgImage => f['bgImage'] as String?;
  double? get bgBlur => _d('bgBlur');
  double? get bgDim => _d('bgDim');
  double? get bgOpacity => _d('bgOpacity');
  String? get bgFit => f['bgFit'] as String?;
  String? get pattern => f['pattern'] as String?;
  // Composer.
  double? get composerRadius => _d('cRadius');
  String? get placeholder => f['placeholder'] as String?;
  bool? get showAttach => f['cAttach'] as bool?;
  bool? get showEmoji => f['cEmoji'] as bool?;
  bool? get showVoice => f['cVoice'] as bool?;

  /// Layers [over] on top of this look.
  ChatLook merge(ChatLook over) => ChatLook({...f, ...over.f});
}

/// Built-in presets. "Prism Default" is empty, i.e. the current look.
const chatLookPresets = <(String, String, String, Map<String, Object>)>[
  ('default', 'Prism Default', 'Predeterminado de Prism', {}),
  (
    'minimal',
    'Minimal',
    'Minimalista',
    {'border': 0, 'radius': 10, 'showAvatars': false, 'spacing': 2},
  ),
  (
    'compact',
    'Compact',
    'Compacto',
    {'padding': 6, 'spacing': 1, 'fontSize': 14, 'avatar': 26},
  ),
  (
    'spacious',
    'Spacious',
    'Amplio',
    {'padding': 14, 'spacing': 10, 'lineHeight': 1.45},
  ),
  (
    'classic',
    'Classic Messenger',
    'Mensajería clásica',
    {'radius': 20, 'inColor': 0xFFE9E9EB, 'outColor': 0xFF0A84FF},
  ),
  (
    'pastel',
    'Soft Pastel',
    'Pastel suave',
    {'inColor': 0xFFFDE2F3, 'outColor': 0xFFD7E9FF, 'radius': 18},
  ),
  (
    'mono',
    'Monochrome',
    'Monocromo',
    {'inColor': 0xFFEDEDED, 'outColor': 0xFF2B2B2B, 'alterColors': false},
  ),
  (
    'pixel',
    'Pixel',
    'Píxel',
    {'radius': 0, 'border': 2, 'font': 'g:Press Start 2P', 'fontSize': 11},
  ),
  (
    'notebook',
    'Notebook',
    'Cuaderno',
    {
      'radius': 4,
      'border': 1,
      'bgType': 'pattern',
      'pattern': 'lines',
      'font': 'g:Patrick Hand',
    },
  ),
  (
    'contrast',
    'High Contrast',
    'Alto contraste',
    {
      'inColor': 0xFFFFFFFF,
      'outColor': 0xFF000000,
      'border': 2,
      'fontWeight': 600,
    },
  ),
  (
    'text',
    'Text Focused',
    'Centrado en el texto',
    {'showAvatars': false, 'border': 0, 'opacity': 0.0, 'width': 0.95},
  ),
  (
    'cozy',
    'Cozy',
    'Acogedor',
    {
      'inColor': 0xFFF6E7D8,
      'outColor': 0xFFE8D5C0,
      'radius': 22,
      'font': 'g:Nunito',
    },
  ),
  (
    'transparent',
    'Transparent',
    'Transparente',
    {'opacity': 0.35, 'border': 1},
  ),
  (
    'retro',
    'Retro Messenger',
    'Mensajería retro',
    {
      'radius': 6,
      'border': 1,
      'inColor': 0xFFFFFFE0,
      'outColor': 0xFFDDE8FF,
      'font': 'g:IBM Plex Mono',
      'fontSize': 13.5,
    },
  ),
  (
    'botanical',
    'Botanical',
    'Botánico',
    {
      'inColor': 0xFFE4EFDD,
      'outColor': 0xFFCFE3C6,
      'radius': 20,
      'font': 'g:Lora',
      'bgType': 'color',
      'bgColor': 0xFFF3F7EE,
    },
  ),
  (
    'space',
    'Space',
    'Espacio',
    {
      'inColor': 0xFF1E2140,
      'outColor': 0xFF34306B,
      'radius': 16,
      'bgType': 'gradient',
      'bgColor': 0xFF0B0D1F,
      'bgColor2': 0xFF241B4B,
    },
  ),
  (
    'academia',
    'Dark Academia',
    'Dark Academia',
    {
      'inColor': 0xFF3B2F2A,
      'outColor': 0xFF4A3A2E,
      'radius': 6,
      'border': 1,
      'font': 'g:EB Garamond',
      'fontSize': 16.5,
      'bgType': 'color',
      'bgColor': 0xFF231B17,
    },
  ),
  (
    'cottage',
    'Cottagecore',
    'Cottagecore',
    {
      'inColor': 0xFFFFF3E6,
      'outColor': 0xFFF7DCD0,
      'radius': 24,
      'font': 'g:Caveat',
      'fontSize': 19,
      'bgType': 'pattern',
      'pattern': 'dots',
    },
  ),
  (
    'alters',
    'Personalized Alter Colors',
    'Colores de cada alter',
    {'alterColors': true},
  ),
];

@immutable
class ChatPreset {
  const ChatPreset(this.id, this.name, this.look, {this.record});
  final String id;
  final String name;
  final ChatLook look;
  final TrackerRecord? record;
  bool get builtIn => record == null;
}

final chatPresetsProvider = Provider.family<List<ChatPreset>, bool>((
  ref,
  spanish,
) {
  final custom =
      ref.watch(trackerKindProvider(ChatPlusKind.preset)).value ?? const [];
  return [
    for (final p in chatLookPresets)
      ChatPreset(p.$1, spanish ? p.$3 : p.$2, ChatLook(p.$4)),
    for (final r in custom)
      ChatPreset(r.id, r.title, ChatLook(_lookOf(r)), record: r),
  ];
});

Map<String, dynamic> _lookOf(TrackerRecord r) {
  final a = r.fields['look'];
  return a is Map<String, dynamic> ? a : const {};
}

ChatLook _presetLook(Ref ref, String? id) {
  if (id == null) return const ChatLook({});
  for (final p in chatLookPresets) {
    if (p.$1 == id) return ChatLook(p.$4);
  }
  for (final r
      in ref.watch(trackerKindProvider(ChatPlusKind.preset)).value ??
          const []) {
    if (r.id == id) return ChatLook(_lookOf(r));
  }
  return const ChatLook({});
}

/// The effective look for a conversation: global preset, global tweaks,
/// then the conversation's preset and tweaks. Per-alter colours are applied
/// by the bubble when [ChatLook.alterColors] is on.
final chatLookProvider = Provider.family<ChatLook, String?>((ref, convId) {
  final s = ref.watch(chatPlusSettingsProvider);
  var look = _presetLook(ref, s.presetId).merge(ChatLook(s.appearance));
  if (convId != null) {
    final c = ref.watch(conversationExtrasForProvider(convId));
    if (c != null) {
      look = look
          .merge(_presetLook(ref, c.presetId))
          .merge(ChatLook(c.appearance));
      // Quiet rooms never animate messages, whatever the look says.
      if (c.record.str('type') == 'quiet') {
        look = look.merge(const ChatLook({'anim': false}));
      }
    }
  }
  return look;
});

// ── Actions ──────────────────────────────────────────────────────────────────

class ChatPlusActions {
  ChatPlusActions(this.ref);
  final Ref ref;
  TrackerNotifier get _t => ref.read(trackerNotifierProvider.notifier);

  Future<void> _editMsg(
    String messageId,
    String conversationId,
    Map<String, Object?> changes,
  ) async {
    final r = ref.read(messageExtrasProvider)[messageId]?.record;
    if (r == null) {
      await _t.create(
        kind: ChatPlusKind.msg,
        fields: {'msg': messageId, 'conv': conversationId, ...changes},
      );
    } else {
      await _t.save(r.withFields({...r.fields, ...changes}));
    }
  }

  Future<void> setPinned(ChatMessage m, bool v) => _editMsg(
    m.id,
    m.conversationId,
    {'pinned': v, 'pinnedAt': v ? DateTime.now().toIso8601String() : null},
  );
  Future<void> setSaved(ChatMessage m, bool v) =>
      _editMsg(m.id, m.conversationId, {'saved': v});
  Future<void> setBookmark(ChatMessage m, String? label) =>
      _editMsg(m.id, m.conversationId, {'bookmark': label});
  Future<void> setExpiry(ChatMessage m, DateTime? at) =>
      _editMsg(m.id, m.conversationId, {'expires': at?.toIso8601String()});
  Future<void> setAttachments(
    String messageId,
    String convId,
    List<String> srcs,
  ) => _editMsg(messageId, convId, {'media': srcs});
  Future<void> markForwarded(
    String messageId,
    String convId,
    String fromMessageId,
  ) => _editMsg(messageId, convId, {'fwd': fromMessageId});

  /// Records the first author before a correction, so the change is shown.
  Future<void> noteAuthorChange(ChatMessage m) async {
    final existing = ref.read(messageExtrasProvider)[m.id];
    await _editMsg(m.id, m.conversationId, {
      'origAuthor': existing?.originalAuthorId ?? m.authorId,
      'authorChangedAt': DateTime.now().toIso8601String(),
    });
  }

  Future<void> editConversation(
    String conversationId,
    TrackerRecord Function(TrackerRecord r) change,
  ) async {
    var r = ref.read(conversationExtrasProvider)[conversationId]?.record;
    r ??= await _t.create(
      kind: ChatPlusKind.conv,
      fields: {'conv': conversationId},
    );
    await _t.save(change(r));
  }

  Future<void> setConvField(String id, String key, Object? value) =>
      editConversation(id, (r) => r.withFields({...r.fields, key: value}));
  Future<void> setConvPinned(String id, bool v) =>
      editConversation(id, (r) => r.copyWith(isPinned: v));
  Future<void> setConvNotes(String id, String notes) =>
      editConversation(id, (r) => r.copyWith(body: notes));
  Future<void> setConvTags(String id, List<String> tags) =>
      editConversation(id, (r) => r.copyWith(tags: tags));
  Future<void> setConvOrder(String id, int order) =>
      editConversation(id, (r) => r.copyWith(sortOrder: order));

  Future<void> rememberSender(String conversationId, String memberId) async {
    final c = ref.read(conversationExtrasProvider)[conversationId];
    if (c?.lastSender == memberId) return;
    await setConvField(conversationId, 'lastSender', memberId);
  }

  Future<TrackerRecord> createFolder(String name, {String? icon, int? color}) =>
      _t.create(
        kind: ChatPlusKind.folder,
        title: name,
        sortOrder: ref.read(chatFoldersProvider).length,
        fields: {'icon': ?icon, 'color': ?color},
      );
  Future<void> saveFolder(TrackerRecord r) => _t.save(r);
  Future<void> deleteFolder(String id) async {
    for (final c in ref.read(conversationExtrasProvider).values) {
      if (c.folderId == id)
        await setConvField(c.conversationId, 'folder', null);
    }
    await _t.delete(id, children: false);
  }

  Future<void> saveSettings(Map<String, Object?> changes) async {
    final rows =
        ref.read(trackerKindProvider(ChatPlusKind.settings)).value ?? const [];
    if (rows.isEmpty) {
      await _t.create(kind: ChatPlusKind.settings, fields: changes);
    } else {
      final r = rows.first;
      await _t.save(r.withFields({...r.fields, ...changes}));
    }
  }

  Future<void> setGlobalLook(Map<String, Object?> look) =>
      saveSettings({'look': look});

  Future<void> setGlobalPreset(String? id) => saveSettings({'preset': id});

  Future<void> setSenderLook(String memberId, Map<String, Object?>? look) {
    final all = {...ref.read(chatPlusSettingsProvider).senderLooks};
    if (look == null || look.isEmpty) {
      all.remove(memberId);
    } else {
      all[memberId] = look;
    }
    return saveSettings({'senderLooks': all});
  }

  Future<TrackerRecord> savePreset(String name, Map<String, Object?> look) =>
      _t.create(kind: ChatPlusKind.preset, title: name, fields: {'look': look});
  Future<void> renamePreset(TrackerRecord r, String name) =>
      _t.save(r.copyWith(title: name));
  Future<void> deletePreset(String id) => _t.delete(id, children: false);

  String exportPreset(ChatPreset p) => jsonEncode({
    'format': 'prism-chat-look',
    'version': 1,
    'name': p.name,
    'look': p.look.f,
  });

  Future<TrackerRecord> importPreset(String json) {
    final o = jsonDecode(json);
    if (o is! Map || o['format'] != 'prism-chat-look' || o['look'] is! Map) {
      throw const FormatException('Not a Prism chat appearance');
    }
    return savePreset(
      '${o['name'] ?? 'Imported'}',
      (o['look'] as Map).cast<String, Object?>(),
    );
  }
}

final chatPlusActionsProvider = Provider<ChatPlusActions>(ChatPlusActions.new);

// ── Search ───────────────────────────────────────────────────────────────────

enum AttachmentFilter { any, image, video, audio, document, gif, sticker, link }

/// Combined filters for message search. All set filters must match.
@immutable
class ChatSearchFilter {
  const ChatSearchFilter({
    this.text = '',
    this.authorIds = const {},
    this.conversationId,
    this.from,
    this.to,
    this.attachment = AttachmentFilter.any,
    this.emoji,
    this.pinned = false,
    this.edited = false,
    this.saved = false,
    this.mentionsOf,
    this.voice = false,
    this.hasLink = false,
  });

  final String text;
  final Set<String> authorIds;
  final String? conversationId;
  final DateTime? from;
  final DateTime? to;
  final AttachmentFilter attachment;
  final String? emoji;
  final bool pinned;
  final bool edited;
  final bool saved;
  final String? mentionsOf;
  final bool voice;
  final bool hasLink;

  bool get isEmpty =>
      text.trim().isEmpty &&
      authorIds.isEmpty &&
      conversationId == null &&
      from == null &&
      to == null &&
      attachment == AttachmentFilter.any &&
      emoji == null &&
      !pinned &&
      !edited &&
      !saved &&
      mentionsOf == null &&
      !voice &&
      !hasLink;

  ChatSearchFilter copyWith({
    String? text,
    Set<String>? authorIds,
    Object? conversationId = _keep,
    Object? from = _keep,
    Object? to = _keep,
    AttachmentFilter? attachment,
    Object? emoji = _keep,
    bool? pinned,
    bool? edited,
    bool? saved,
    Object? mentionsOf = _keep,
    bool? voice,
    bool? hasLink,
  }) => ChatSearchFilter(
    text: text ?? this.text,
    authorIds: authorIds ?? this.authorIds,
    conversationId: conversationId == _keep
        ? this.conversationId
        : conversationId as String?,
    from: from == _keep ? this.from : from as DateTime?,
    to: to == _keep ? this.to : to as DateTime?,
    attachment: attachment ?? this.attachment,
    emoji: emoji == _keep ? this.emoji : emoji as String?,
    pinned: pinned ?? this.pinned,
    edited: edited ?? this.edited,
    saved: saved ?? this.saved,
    mentionsOf: mentionsOf == _keep ? this.mentionsOf : mentionsOf as String?,
    voice: voice ?? this.voice,
    hasLink: hasLink ?? this.hasLink,
  );
}

const _keep = Object();
final _linkRe = RegExp(r'https?://\S+', caseSensitive: false);

/// Tests one message against [f]. [attachmentTypes] are the media types of
/// the message's attachments (image, gif, voice, video, file).
bool messageMatches(
  ChatMessage m,
  ChatSearchFilter f, {
  MessageExtras? extras,
  Set<String> attachmentTypes = const {},
}) {
  if (f.conversationId != null && m.conversationId != f.conversationId) {
    return false;
  }
  if (f.authorIds.isNotEmpty && !f.authorIds.contains(m.authorId)) return false;
  if (f.from != null && m.timestamp.isBefore(f.from!)) return false;
  if (f.to != null && m.timestamp.isAfter(f.to!)) return false;
  if (f.edited && m.editedAt == null) return false;
  if (f.pinned && !(extras?.pinned ?? false)) return false;
  if (f.saved && !(extras?.saved ?? false)) return false;
  if (f.mentionsOf != null && !m.content.contains('@[${f.mentionsOf}]')) {
    return false;
  }
  if (f.hasLink && !_linkRe.hasMatch(m.content)) return false;
  if (f.voice && !attachmentTypes.contains('voice')) return false;
  if (f.emoji != null &&
      !m.content.contains(f.emoji!) &&
      !m.reactions.any((r) => r.emoji == f.emoji)) {
    return false;
  }
  switch (f.attachment) {
    case AttachmentFilter.any:
      break;
    case AttachmentFilter.sticker:
      if (stickerOf(m.content) == null) return false;
    case AttachmentFilter.link:
      if (!_linkRe.hasMatch(m.content)) return false;
    case AttachmentFilter.image:
      if (!attachmentTypes.contains('image') &&
          !(extras?.attachments.isNotEmpty ?? false)) {
        return false;
      }
    case AttachmentFilter.gif:
      if (!attachmentTypes.contains('gif')) return false;
    case AttachmentFilter.audio:
      if (!attachmentTypes.contains('voice') &&
          !attachmentTypes.contains('audio')) {
        return false;
      }
    case AttachmentFilter.video:
      if (!attachmentTypes.contains('video') &&
          !(extras?.attachments.any((s) => s.startsWith('video:')) ?? false)) {
        return false;
      }
    case AttachmentFilter.document:
      if (!(extras?.attachments.any((s) => s.startsWith('file:')) ?? false)) {
        return false;
      }
  }
  final q = f.text.trim().toLowerCase();
  if (q.isNotEmpty && !plainCustomEmoji(m.content).toLowerCase().contains(q)) {
    return false;
  }
  return true;
}

// ── Export ───────────────────────────────────────────────────────────────────

enum ChatExportFormat { json, text, markdown, html }

/// Renders [messages] (oldest first) in [format]. [names] maps member ids to
/// display names.
String exportConversation(
  Conversation c,
  List<ChatMessage> messages,
  Map<String, String> names,
  ChatExportFormat format, {
  Map<String, MessageExtras> extras = const {},
}) {
  final title = c.title?.trim().isNotEmpty == true
      ? c.title!.trim()
      : 'Conversation';
  String who(ChatMessage m) =>
      m.isSystemMessage ? 'System' : (names[m.authorId] ?? 'Unknown');
  String body(ChatMessage m) => plainCustomEmoji(m.content).replaceAllMapped(
    RegExp(r'@\[([0-9a-f-]{36})\]'),
    (x) => '@${names[x.group(1)] ?? 'someone'}',
  );
  String ts(DateTime d) =>
      d.toIso8601String().substring(0, 16).replaceAll('T', ' ');
  switch (format) {
    case ChatExportFormat.json:
      return const JsonEncoder.withIndent('  ').convert({
        'format': 'prism-conversation',
        'version': 1,
        'conversation': {
          'id': c.id,
          'title': title,
          'description': c.description,
          'participants': [
            for (final p in c.participantIds) {'id': p, 'name': names[p]},
          ],
        },
        'messages': [
          for (final m in messages)
            {
              'id': m.id,
              'author': m.authorId,
              'authorName': who(m),
              'content': m.content,
              'timestamp': m.timestamp.toIso8601String(),
              'editedAt': m.editedAt?.toIso8601String(),
              'replyTo': m.replyToId,
              'system': m.isSystemMessage,
              'reactions': [
                for (final r in m.reactions)
                  {'emoji': r.emoji, 'member': r.memberId},
              ],
              if (extras[m.id] case final x?) ...{
                'pinned': x.pinned,
                'saved': x.saved,
                'attachments': x.attachments,
              },
            },
        ],
      });
    case ChatExportFormat.text:
      final b = StringBuffer('$title\n${'=' * title.length}\n\n');
      for (final m in messages) {
        b.writeln('[${ts(m.timestamp)}] ${who(m)}: ${body(m)}');
      }
      return b.toString();
    case ChatExportFormat.markdown:
      final b = StringBuffer('# $title\n\n');
      String? day;
      for (final m in messages) {
        final d = m.timestamp.toIso8601String().substring(0, 10);
        if (d != day) {
          b.writeln('\n## $d\n');
          day = d;
        }
        b.writeln('**${who(m)}** · ${ts(m.timestamp).substring(11)}  ');
        b.writeln('${body(m)}\n');
      }
      return b.toString();
    case ChatExportFormat.html:
      String esc(String s) => s
          .replaceAll('&', '&amp;')
          .replaceAll('<', '&lt;')
          .replaceAll('>', '&gt;')
          .replaceAll('\n', '<br>');
      final b = StringBuffer(
        '<!doctype html><meta charset="utf-8"><title>${esc(title)}</title>'
        '<style>body{font-family:system-ui,sans-serif;max-width:720px;margin:2em auto;padding:0 1em;line-height:1.5}'
        '.m{margin:.6em 0}.w{font-weight:600}.t{color:#888;font-size:.85em;margin-left:.5em}</style>'
        '<h1>${esc(title)}</h1>',
      );
      for (final m in messages) {
        b.write(
          '<div class="m"><span class="w">${esc(who(m))}</span>'
          '<span class="t">${esc(ts(m.timestamp))}</span><div>${esc(body(m))}</div></div>',
        );
      }
      return b.toString();
  }
}

/// Reads a Prism conversation archive (JSON export). Returns the messages'
/// fields; the caller decides where to put them.
List<Map<String, dynamic>> parseConversationArchive(String json) {
  final o = jsonDecode(json);
  if (o is! Map || o['format'] != 'prism-conversation') {
    throw const FormatException('Not a Prism conversation archive');
  }
  return [
    for (final m in (o['messages'] as List?) ?? const [])
      if (m is Map<String, dynamic>) m,
  ];
}
