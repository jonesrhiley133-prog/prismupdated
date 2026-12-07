import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:prism_plurality/core/database/database_providers.dart';
import 'package:prism_plurality/domain/models/chat_message.dart';
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_plus_data.dart';
import 'package:prism_plurality/features/chat/models/search_result.dart';
import 'package:prism_plurality/features/media_hub/emoji_data.dart';
import 'package:prism_plurality/features/chat/providers/chat_providers.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';

class ChatSearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';
  void set(String value) => state = value;
}

final chatSearchQueryProvider =
    NotifierProvider<ChatSearchQueryNotifier, String>(
      ChatSearchQueryNotifier.new,
    );

class ChatSearchFilterNotifier extends Notifier<ChatSearchFilter> {
  @override
  ChatSearchFilter build() => const ChatSearchFilter();
  void set(ChatSearchFilter f) => state = f;
  void clear() => state = const ChatSearchFilter();
}

/// Extra search filters (author, conversation, dates, attachments, pinned…).
/// Text lives in [chatSearchQueryProvider]; this holds everything else.
final chatSearchFilterProvider =
    NotifierProvider<ChatSearchFilterNotifier, ChatSearchFilter>(
      ChatSearchFilterNotifier.new,
    );

final chatSearchResultsProvider =
    FutureProvider.autoDispose<List<MessageSearchResult>>((ref) async {
      final query = ref.watch(chatSearchQueryProvider);
      final filter = ref.watch(chatSearchFilterProvider);
      if (!filter.isEmpty) {
        return _filteredSearch(ref, filter.copyWith(text: query));
      }
      if (query.length < 3) return [];

      final repo = ref.watch(chatMessageRepositoryProvider);
      final convRepo = ref.watch(conversationRepositoryProvider);
      final memberRepo = ref.watch(memberRepositoryProvider);
      final speakingAs = ref.watch(speakingAsProvider);
      final speakingAsMember = ref.watch(currentChatViewerProvider);
      final preferDisplayName = ref.watch(memberNamePreferDisplayProvider);

      if (speakingAs == null) return [];

      final raw = await repo.searchMessages(query, limit: 50);
      if (raw.isEmpty) return [];

      // Batch-fetch conversations and members in a single query each.
      final convIds = raw.map((r) => r.conversationId).toSet();
      final authorIds = raw.map((r) => r.authorId).whereType<String>().toSet();

      final convs = convIds.isNotEmpty
          ? await convRepo.getConversationsByIds(convIds.toList())
          : const [];
      final convMap = {for (final c in convs) c.id: c};

      final members = authorIds.isNotEmpty
          ? await memberRepo.getMembersByIds(authorIds.toList())
          : <Member>[];
      final memberMap = {
        for (final m in members)
          if (!m.isDeleted) m.id: m,
      };

      final results = <MessageSearchResult>[];
      for (final r in raw) {
        final conv = convMap[r.conversationId];
        if (conv == null) continue;

        final permissions = conversationPermissionsForViewer(
          conv,
          speakingAsMemberId: speakingAs,
          speakingAsMember: speakingAsMember,
        );
        if (!permissions.canView) continue;

        final author = r.authorId != null ? memberMap[r.authorId] : null;

        results.add(
          MessageSearchResult(
            messageId: r.messageId,
            conversationId: r.conversationId,
            snippet: r.snippet,
            timestamp: r.timestamp,
            authorId: r.authorId,
            authorName: author?.effectiveName(
              preferDisplayName: preferDisplayName,
            ),
            authorEmoji: author?.emoji,
            authorAvatarData: author?.avatarImageData,
            authorCustomColorEnabled: author?.customColorEnabled,
            authorCustomColorHex: author?.customColorHex,
            conversationTitle: conv.title,
            conversationEmoji: conv.emoji,
          ),
        );
        if (results.length >= 30) break;
      }
      return results;
    });

const _needsAttachmentTypes = {
  AttachmentFilter.image,
  AttachmentFilter.gif,
  AttachmentFilter.audio,
  AttachmentFilter.video,
};

/// Scans messages in memory when structured filters are set. Results respect
/// the viewer's conversation permissions just like text search.
Future<List<MessageSearchResult>> _filteredSearch(
  Ref ref,
  ChatSearchFilter filter,
) async {
  final speakingAs = ref.watch(speakingAsProvider);
  if (speakingAs == null) return [];
  final speakingAsMember = ref.watch(currentChatViewerProvider);
  final preferDisplayName = ref.watch(memberNamePreferDisplayProvider);
  final extras = ref.watch(messageExtrasProvider);
  final repo = ref.watch(chatMessageRepositoryProvider);
  final convRepo = ref.watch(conversationRepositoryProvider);
  final memberRepo = ref.watch(memberRepositoryProvider);

  final types = <String, Set<String>>{};
  if (filter.voice || _needsAttachmentTypes.contains(filter.attachment)) {
    final media = await ref
        .read(mediaAttachmentRepositoryProvider)
        .watchAllChatMedia()
        .first;
    for (final a in media) {
      (types[a.messageId] ??= {}).add(a.mediaType);
    }
  }

  final List<ChatMessage> pool;
  if (filter.conversationId != null) {
    pool = await repo.getMessagesForConversation(filter.conversationId!);
  } else {
    pool = await repo.getAllMessages();
  }
  final matches = [
    for (final m in pool)
      if (!m.isSystemMessage &&
          messageMatches(
            m,
            filter,
            extras: extras[m.id],
            attachmentTypes: types[m.id] ?? const {},
          ))
        m,
  ]..sort((a, b) => b.timestamp.compareTo(a.timestamp));
  if (matches.isEmpty) return [];

  final convs = await convRepo.getConversationsByIds(
    matches.map((m) => m.conversationId).toSet().toList(),
  );
  final convMap = {for (final c in convs) c.id: c};
  final authorIds = matches.map((m) => m.authorId).whereType<String>().toSet();
  final members = authorIds.isEmpty
      ? <Member>[]
      : await memberRepo.getMembersByIds(authorIds.toList());
  final memberMap = {
    for (final m in members)
      if (!m.isDeleted) m.id: m,
  };

  final results = <MessageSearchResult>[];
  for (final m in matches) {
    final conv = convMap[m.conversationId];
    if (conv == null) continue;
    final permissions = conversationPermissionsForViewer(
      conv,
      speakingAsMemberId: speakingAs,
      speakingAsMember: speakingAsMember,
    );
    if (!permissions.canView) continue;
    final author = m.authorId != null ? memberMap[m.authorId] : null;
    var text = plainCustomEmoji(m.content).replaceAll('\n', ' ');
    if (text.length > 160) text = '${text.substring(0, 160)}…';
    results.add(
      MessageSearchResult(
        messageId: m.id,
        conversationId: m.conversationId,
        snippet: text,
        timestamp: m.timestamp,
        authorId: m.authorId,
        authorName: author?.effectiveName(preferDisplayName: preferDisplayName),
        authorEmoji: author?.emoji,
        authorAvatarData: author?.avatarImageData,
        authorCustomColorEnabled: author?.customColorEnabled,
        authorCustomColorHex: author?.customColorHex,
        conversationTitle: conv.title,
        conversationEmoji: conv.emoji,
      ),
    );
    if (results.length >= 100) break;
  }
  return results;
}
