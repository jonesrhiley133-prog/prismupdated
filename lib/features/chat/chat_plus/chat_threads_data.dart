import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:prism_plurality/domain/models/models.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_plus_data.dart';
import 'package:prism_plurality/features/chat/providers/chat_providers.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';

abstract final class ChatThreadKind {
  /// Private notes on a message. Kept in the person's own Prism data and
  /// never sent to other online participants.
  static const annotation = 'chatplus.annot';

  /// Named message collections.
  static const collection = 'chatplus.coll';
}

// ── Threads ──────────────────────────────────────────────────────────────────

/// Threads built from reply chains: every reply belongs to the thread of the
/// message it ultimately answers. Built from the loaded page; since replies
/// are always newer than what they answer, a loaded root has all its replies
/// loaded too.
@immutable
class ThreadIndex {
  const ThreadIndex(this.rootOf, this.replies);

  /// Message id → root id, for messages that are replies.
  final Map<String, String> rootOf;

  /// Root id → replies in order (oldest first).
  final Map<String, List<ChatMessage>> replies;

  int count(String id) => replies[id]?.length ?? 0;
  String rootFor(String id) => rootOf[id] ?? id;

  static const empty = ThreadIndex({}, {});

  static ThreadIndex build(List<ChatMessage> messages) {
    final byId = {for (final m in messages) m.id: m};
    final rootOf = <String, String>{};
    String root(ChatMessage m) {
      final cached = rootOf[m.id];
      if (cached != null) return cached;
      var cur = m;
      final seen = <String>{m.id};
      while (true) {
        final p = cur.replyToId;
        if (p == null) break;
        final parent = byId[p];
        if (parent == null) {
          // The parent is older than the loaded page; it is the root.
          rootOf[m.id] = p;
          return p;
        }
        if (!seen.add(parent.id)) break;
        cur = parent;
      }
      if (cur.id != m.id) rootOf[m.id] = cur.id;
      return cur.id;
    }

    final replies = <String, List<ChatMessage>>{};
    for (final m in messages) {
      if (m.replyToId == null || m.isSystemMessage) continue;
      replies.putIfAbsent(root(m), () => []).add(m);
    }
    for (final l in replies.values) {
      l.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    }
    return ThreadIndex(rootOf, replies);
  }
}

final threadIndexProvider = Provider.autoDispose.family<ThreadIndex, String>((
  ref,
  conversationId,
) {
  final msgs = ref.watch(messagesProvider(conversationId)).value;
  return msgs == null ? ThreadIndex.empty : ThreadIndex.build(msgs);
});

/// Which thread is open beside the conversation on wide screens.
class OpenThreadNotifier extends Notifier<String?> {
  OpenThreadNotifier(this.conversationId);
  final String conversationId;
  @override
  String? build() => null;
  void open(String? rootId) => state = rootId;
}

final openThreadProvider = NotifierProvider.autoDispose
    .family<OpenThreadNotifier, String?, String>(OpenThreadNotifier.new);

// ── Acknowledgments ──────────────────────────────────────────────────────────

/// Manual acknowledgments: who tapped "Acknowledge" and when. Nothing here is
/// inferred from opening or scrolling.
Map<String, DateTime> acksOf(MessageExtras? x) {
  final raw = x?.record.fields['acks'];
  if (raw is! Map) return const {};
  return {
    for (final e in raw.entries)
      if (DateTime.tryParse('${e.value}') case final t?) '${e.key}': t,
  };
}

bool ackRequested(MessageExtras? x) => x?.record.flag('ackReq') ?? false;

DateTime? reminderAt(MessageExtras? x) =>
    DateTime.tryParse(x?.record.str('remindAt') ?? '');
String? reminderNote(MessageExtras? x) => x?.record.str('remindNote');

// ── Annotations ──────────────────────────────────────────────────────────────

@immutable
class Annotation {
  const Annotation(this.record);
  final TrackerRecord record;
  String get id => record.id;
  String get messageId => record.str('msg') ?? '';
  String get conversationId => record.str('conv') ?? '';
  String? get authorId => record.memberId;
  String get text => record.body ?? '';
  DateTime get at => record.modifiedAt;
}

final annotationsProvider = Provider<Map<String, List<Annotation>>>((ref) {
  final rows =
      ref.watch(trackerKindProvider(ChatThreadKind.annotation)).value ??
      const [];
  final out = <String, List<Annotation>>{};
  for (final r in rows) {
    final a = Annotation(r);
    out.putIfAbsent(a.messageId, () => []).add(a);
  }
  for (final l in out.values) {
    l.sort((a, b) => a.at.compareTo(b.at));
  }
  return out;
});

final annotationsForProvider = Provider.family<List<Annotation>, String>(
  (ref, id) => ref.watch(annotationsProvider.select((m) => m[id] ?? const [])),
);

// ── Collections ──────────────────────────────────────────────────────────────

@immutable
class MessageRef {
  const MessageRef(this.messageId, this.conversationId, this.addedAt);
  final String messageId;
  final String conversationId;
  final DateTime addedAt;
  Map<String, Object?> toJson() => {
    'msg': messageId,
    'conv': conversationId,
    'at': addedAt.toIso8601String(),
  };
  static MessageRef? fromJson(Object? o) {
    if (o is! Map) return null;
    final m = o['msg'], c = o['conv'];
    if (m is! String || c is! String) return null;
    return MessageRef(m, c, DateTime.tryParse('${o['at']}') ?? DateTime(2000));
  }
}

@immutable
class MessageCollection {
  const MessageCollection(this.record);
  final TrackerRecord record;
  String get id => record.id;
  String get name => record.title;
  String? get emoji => record.str('emoji');
  String get description => record.body ?? '';
  List<MessageRef> get items => [
    for (final o in (record.fields['items'] as List?) ?? const [])
      if (MessageRef.fromJson(o) case final r?) r,
  ];
  bool contains(String messageId) => items.any((r) => r.messageId == messageId);
}

final messageCollectionsProvider = Provider<List<MessageCollection>>((ref) {
  final rows =
      ref.watch(trackerKindProvider(ChatThreadKind.collection)).value ??
      const [];
  return [for (final r in rows) MessageCollection(r)]
    ..sort((a, b) => a.record.sortOrder.compareTo(b.record.sortOrder));
});

// ── Actions ──────────────────────────────────────────────────────────────────

class ChatThreadActions {
  ChatThreadActions(this.ref);
  final Ref ref;
  TrackerNotifier get _t => ref.read(trackerNotifierProvider.notifier);
  ChatPlusActions get _a => ref.read(chatPlusActionsProvider);

  Future<void> _edit(ChatMessage m, Map<String, Object?> changes) async {
    final r = ref.read(messageExtrasProvider)[m.id]?.record;
    if (r == null) {
      await _t.create(
        kind: ChatPlusKind.msg,
        fields: {'msg': m.id, 'conv': m.conversationId, ...changes},
      );
    } else {
      await _t.save(r.withFields({...r.fields, ...changes}));
    }
  }

  Future<void> setAcknowledged(ChatMessage m, String memberId, bool on) {
    final x = ref.read(messageExtrasProvider)[m.id];
    final acks = {
      for (final e in acksOf(x).entries) e.key: e.value.toIso8601String(),
    };
    on
        ? acks[memberId] = DateTime.now().toIso8601String()
        : acks.remove(memberId);
    return _edit(m, {'acks': acks});
  }

  Future<void> setAckRequested(ChatMessage m, bool on) =>
      _edit(m, {'ackReq': on ? true : null});

  Future<void> setReminder(ChatMessage m, DateTime? at, {String? note}) =>
      _edit(m, {
        'remindAt': at?.toIso8601String(),
        'remindNote': (note == null || note.trim().isEmpty)
            ? null
            : note.trim(),
        'remindDone': null,
      });

  Future<void> completeReminder(ChatMessage m) =>
      _edit(m, {'remindDone': true});

  Future<void> addAnnotation(ChatMessage m, String text, String? memberId) =>
      _t.create(
        kind: ChatThreadKind.annotation,
        body: text.trim(),
        memberId: memberId,
        isPrivate: true,
        fields: {'msg': m.id, 'conv': m.conversationId},
      );

  Future<void> editAnnotation(Annotation a, String text) =>
      _t.save(a.record.copyWith(body: text.trim()));

  Future<void> deleteAnnotation(Annotation a) =>
      _t.delete(a.id, children: false);

  Future<TrackerRecord> createCollection(String name, {String? emoji}) =>
      _t.create(
        kind: ChatThreadKind.collection,
        title: name.trim(),
        isPrivate: true,
        sortOrder: ref.read(messageCollectionsProvider).length,
        fields: {'emoji': ?emoji, 'items': const []},
      );

  Future<void> renameCollection(
    MessageCollection c,
    String name, {
    String? emoji,
  }) => _t.save(
    c.record.copyWith(title: name.trim()).withFields({
      ...c.record.fields,
      'emoji': emoji,
    }),
  );

  Future<void> deleteCollection(MessageCollection c) =>
      _t.delete(c.id, children: false);

  Future<void> toggleInCollection(MessageCollection c, ChatMessage m) {
    final items = c.items;
    final has = items.any((r) => r.messageId == m.id);
    final next = has
        ? [
            for (final r in items)
              if (r.messageId != m.id) r,
          ]
        : [...items, MessageRef(m.id, m.conversationId, DateTime.now())];
    return _t.save(
      c.record.withFields({
        ...c.record.fields,
        'items': [for (final r in next) r.toJson()],
      }),
    );
  }

  Future<void> removeFromCollection(MessageCollection c, String messageId) =>
      _t.save(
        c.record.withFields({
          ...c.record.fields,
          'items': [
            for (final r in c.items)
              if (r.messageId != messageId) r.toJson(),
          ],
        }),
      );

  /// Sends a reply into a thread; it also appears in the conversation, like
  /// any reply.
  Future<String> replyInThread({
    required ChatMessage root,
    required String text,
    required String authorId,
  }) async {
    final id = await ref
        .read(chatNotifierProvider.notifier)
        .sendMessage(
          conversationId: root.conversationId,
          content: text,
          authorId: authorId,
          replyToId: root.id,
          replyToAuthorId: root.authorId,
          replyToContent: root.content,
        );
    await _a.rememberSender(root.conversationId, authorId);
    return id;
  }
}

final chatThreadActionsProvider = Provider<ChatThreadActions>(
  ChatThreadActions.new,
);

/// Pending message reminders, soonest first.
final messageRemindersProvider = Provider<List<MessageExtras>>((ref) {
  final all = ref.watch(messageExtrasProvider).values;
  return [
    for (final x in all)
      if (reminderAt(x) != null) x,
  ]..sort((a, b) => reminderAt(a)!.compareTo(reminderAt(b)!));
});
