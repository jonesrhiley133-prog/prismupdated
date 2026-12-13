import 'package:prism_plurality/shared/widgets/section_switcher.dart';
import 'dart:async';

import 'package:prism_plurality/core/database/database_providers.dart';
import 'package:prism_plurality/domain/models/models.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_plus_data.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_plus_views.dart'
    show conversationLabel;
import 'package:prism_plurality/features/chat/chat_plus/chat_studio_data.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_threads_data.dart';
import 'package:prism_plurality/features/chat/models/conversation_permissions.dart';
import 'package:prism_plurality/features/chat/navigation/open_chat_conversation.dart';
import 'package:prism_plurality/features/chat/providers/chat_providers.dart';
import 'package:prism_plurality/features/chat/widgets/message_bubble.dart';
import 'package:prism_plurality/features/media_hub/emoji_data.dart';
import 'package:prism_plurality/features/media_hub/views/media_widgets.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

String _when(BuildContext context, DateTime t) {
  final l = MaterialLocalizations.of(context);
  return '${l.formatShortDate(t)} ${l.formatTimeOfDay(TimeOfDay.fromDateTime(t))}';
}

Map<String, String> _names(WidgetRef ref) => {
  for (final m in ref.watch(allMembersProvider).value ?? const <Member>[])
    m.id: m.name,
};

// ── Thread panel host ────────────────────────────────────────────────────────

/// Tells message bubbles whether threads open beside the conversation
/// (wide layouts) or as a full-screen sheet.
class ThreadPanelScope extends InheritedWidget {
  const ThreadPanelScope({
    super.key,
    required this.sideBySide,
    required super.child,
  });
  final bool sideBySide;
  static bool sideBySideOf(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<ThreadPanelScope>()?.sideBySide ??
      false;
  @override
  bool updateShouldNotify(ThreadPanelScope old) => old.sideBySide != sideBySide;
}

/// Marks bubbles drawn inside a thread so they don't offer the thread again.
class _InThread extends InheritedWidget {
  const _InThread({required super.child});
  static bool of(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<_InThread>() != null;
  @override
  bool updateShouldNotify(_InThread old) => false;
}

/// Opens the thread a message belongs to.
Future<void> openThread(
  BuildContext context,
  WidgetRef ref, {
  required ChatMessage message,
  required ConversationPermissions permissions,
}) async {
  final convId = message.conversationId;
  final root = ref.read(threadIndexProvider(convId)).rootFor(message.id);
  if (ThreadPanelScope.sideBySideOf(context)) {
    ref.read(openThreadProvider(convId).notifier).open(root);
    return;
  }
  await PrismSheet.showFullScreen<void>(
    context: context,
    builder: (ctx, scroll) => ThreadView(
      conversationId: convId,
      rootId: root,
      permissions: permissions,
      scroll: scroll,
      onClose: () => Navigator.of(ctx).pop(),
    ),
  );
}

final _messageByIdProvider = FutureProvider.autoDispose
    .family<ChatMessage?, String>(
      (ref, id) => ref.read(chatMessageRepositoryProvider).getMessageById(id),
    );

/// A thread: the first message, its replies, and a reply box.
class ThreadView extends ConsumerStatefulWidget {
  const ThreadView({
    super.key,
    required this.conversationId,
    required this.rootId,
    required this.permissions,
    this.scroll,
    this.onClose,
  });
  final String conversationId;
  final String rootId;
  final ConversationPermissions permissions;
  final ScrollController? scroll;
  final VoidCallback? onClose;
  @override
  ConsumerState<ThreadView> createState() => _ThreadViewState();
}

class _ThreadViewState extends ConsumerState<ThreadView> {
  final _text = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send(ChatMessage root) async {
    final text = _text.text.trim();
    final author = ref.read(speakingAsProvider);
    if (text.isEmpty || author == null || _sending) return;
    setState(() => _sending = true);
    try {
      await ref
          .read(chatThreadActionsProvider)
          .replyInThread(root: root, text: text, authorId: author);
      _text.clear();
    } catch (e) {
      if (mounted) {
        PrismToast.error(
          context,
          message: tr(context, 'Couldn’t send: $e', 'No se pudo enviar: $e'),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loaded = ref.watch(messagesProvider(widget.conversationId)).value;
    final fromPage = loaded?.where((m) => m.id == widget.rootId).firstOrNull;
    final root =
        fromPage ?? ref.watch(_messageByIdProvider(widget.rootId)).value;
    final replies = ref.watch(
      threadIndexProvider(
        widget.conversationId,
      ).select((t) => t.replies[widget.rootId] ?? const <ChatMessage>[]),
    );
    final ids = {
      for (final m in [?root, ...replies])
        if (m.authorId != null) m.authorId!,
    };
    final authors = {
      for (final m in ref.watch(allMembersProvider).value ?? const <Member>[])
        if (ids.contains(m.id)) m.id: m,
    };
    final msgAuthors = {
      for (final m in [?root, ...replies]) m.id: m.authorId,
    };
    final speaking = ref.watch(speakingAsProvider);
    final canSend = widget.permissions.canSendMessages && speaking != null;
    final theme = Theme.of(context);

    return _InThread(
      child: Column(
        children: [
          PrismSheetTopBar(
            title: tr(context, 'Thread', 'Hilo'),
            leading: widget.onClose == null
                ? null
                : PrismIconButton(
                    icon: Icons.close,
                    tooltip: tr(context, 'Close', 'Cerrar'),
                    onPressed: widget.onClose!,
                  ),
          ),
          Expanded(
            child: root == null
                ? (fromPage == null &&
                          ref.watch(_messageByIdProvider(widget.rootId))
                              is AsyncLoading)
                      ? const PrismLoadingState()
                      : EmptyState(
                          icon: const Icon(Icons.forum_outlined),
                          title: tr(
                            context,
                            'Message not available',
                            'Mensaje no disponible',
                          ),
                          subtitle: tr(
                            context,
                            'The first message of this thread was deleted.',
                            'El primer mensaje de este hilo se eliminó.',
                          ),
                        )
                : ListView(
                    controller: widget.scroll,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    children: [
                      MessageBubble(
                        message: root,
                        showAuthorInfo: true,
                        permissions: widget.permissions,
                        authorMap: authors,
                        messageAuthorMap: msgAuthors,
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                        child: Row(
                          children: [
                            Text(
                              replies.isEmpty
                                  ? tr(
                                      context,
                                      'No replies yet',
                                      'Sin respuestas',
                                    )
                                  : tr(
                                      context,
                                      '${replies.length} ${replies.length == 1 ? 'reply' : 'replies'}',
                                      '${replies.length} ${replies.length == 1 ? 'respuesta' : 'respuestas'}',
                                    ),
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Expanded(child: Divider()),
                          ],
                        ),
                      ),
                      for (final (i, m) in replies.indexed)
                        MessageBubble(
                          message: m,
                          showAuthorInfo:
                              i == 0 || replies[i - 1].authorId != m.authorId,
                          permissions: widget.permissions,
                          authorMap: authors,
                          messageAuthorMap: msgAuthors,
                        ),
                    ],
                  ),
          ),
          if (root != null)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: PrismTextField(
                        controller: _text,
                        enabled: canSend,
                        hintText: canSend
                            ? tr(
                                context,
                                'Reply in thread',
                                'Responder en el hilo',
                              )
                            : tr(
                                context,
                                'Choose who is speaking to reply',
                                'Elige quién habla para responder',
                              ),
                        maxLines: 4,
                        minLines: 1,
                      ),
                    ),
                    const SizedBox(width: 4),
                    PrismIconButton(
                      icon: Icons.send,
                      tooltip: tr(context, 'Send', 'Enviar'),
                      enabled: canSend && !_sending,
                      onPressed: () => _send(root),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The side panel shown beside the conversation on wide layouts.
class ThreadSidePanel extends ConsumerWidget {
  const ThreadSidePanel({
    super.key,
    required this.conversationId,
    required this.permissions,
  });
  final String conversationId;
  final ConversationPermissions permissions;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final root = ref.watch(openThreadProvider(conversationId));
    if (root == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Container(
      width: 380,
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(left: BorderSide(color: theme.dividerColor)),
      ),
      child: ThreadView(
        key: ValueKey(root),
        conversationId: conversationId,
        rootId: root,
        permissions: permissions,
        onClose: () =>
            ref.read(openThreadProvider(conversationId).notifier).open(null),
      ),
    );
  }
}

// ── Footer under a bubble ────────────────────────────────────────────────────

/// Small, quiet line under a message: thread replies, acknowledgments, a
/// private-note marker and a reminder marker. Draws nothing when unused.
class MessageFooterExtras extends ConsumerWidget {
  const MessageFooterExtras({
    super.key,
    required this.message,
    required this.permissions,
    required this.color,
  });
  final ChatMessage message;
  final ConversationPermissions permissions;
  final Color color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inThread = _InThread.of(context);
    final replies = inThread
        ? 0
        : ref.watch(
            threadIndexProvider(message.conversationId).select(
              (t) => t.rootOf.containsKey(message.id) ? 0 : t.count(message.id),
            ),
          );
    final x = ref.watch(messageExtrasForProvider(message.id));
    final acks = acksOf(x);
    final askAck = ackRequested(x);
    final notes = ref.watch(
      annotationsForProvider(message.id).select((l) => l.length),
    );
    final remind = reminderAt(x);
    final remindActive =
        remind != null && !(x?.record.flag('remindDone') ?? false);
    if (replies == 0 &&
        acks.isEmpty &&
        !askAck &&
        notes == 0 &&
        !remindActive) {
      return const SizedBox.shrink();
    }
    final me = ref.watch(speakingAsProvider);
    final names = _names(ref);
    final style = Theme.of(context).textTheme.labelMedium?.copyWith(
      color: color.withValues(alpha: 0.75),
      fontSize: 12,
    );
    Widget chip(IconData icon, String label, VoidCallback? onTap, String sem) =>
        Semantics(
          button: onTap != null,
          label: sem,
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 14, color: style?.color),
                  const SizedBox(width: 4),
                  Text(label, style: style),
                ],
              ),
            ),
          ),
        );
    final ackNames = [for (final id in acks.keys) names[id] ?? '—'];
    final canAck =
        askAck &&
        me != null &&
        me != message.authorId &&
        !acks.containsKey(me) &&
        permissions.canReact;

    return Padding(
      padding: const EdgeInsets.only(top: 4, right: 8),
      child: Wrap(
        spacing: 10,
        runSpacing: 2,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (replies > 0)
            chip(
              Icons.forum_outlined,
              tr(
                context,
                '$replies ${replies == 1 ? 'reply' : 'replies'}',
                '$replies ${replies == 1 ? 'respuesta' : 'respuestas'}',
              ),
              () => openThread(
                context,
                ref,
                message: message,
                permissions: permissions,
              ),
              tr(context, 'Open thread', 'Abrir hilo'),
            ),
          if (acks.isNotEmpty)
            chip(
              Icons.done_all,
              tr(
                context,
                'Acknowledged by ${ackNames.join(', ')}',
                'Confirmado por ${ackNames.join(', ')}',
              ),
              () => showAcknowledgments(context, ref, message),
              tr(context, 'Acknowledgments', 'Confirmaciones'),
            ),
          if (canAck)
            PrismButton(
              label: tr(context, 'Acknowledge', 'Confirmar'),
              icon: Icons.check,
              tone: PrismButtonTone.subtle,
              density: PrismControlDensity.compact,
              onPressed: () => ref
                  .read(chatThreadActionsProvider)
                  .setAcknowledged(message, me, true),
            )
          else if (askAck && acks.isEmpty)
            chip(
              Icons.pending_outlined,
              tr(context, 'Acknowledgment requested', 'Se pidió confirmación'),
              null,
              tr(context, 'Acknowledgment requested', 'Se pidió confirmación'),
            ),
          if (notes > 0)
            chip(
              Icons.sticky_note_2_outlined,
              notes == 1
                  ? tr(context, 'Private note', 'Nota privada')
                  : tr(
                      context,
                      '$notes private notes',
                      '$notes notas privadas',
                    ),
              () => showAnnotations(context, ref, message),
              tr(context, 'Private notes', 'Notas privadas'),
            ),
          if (remindActive)
            chip(
              Icons.alarm,
              _when(context, remind),
              () => pickMessageReminder(context, ref, message),
              tr(context, 'Reminder', 'Recordatorio'),
            ),
        ],
      ),
    );
  }
}

// ── Acknowledgments ──────────────────────────────────────────────────────────

Future<void> showAcknowledgments(
  BuildContext context,
  WidgetRef ref,
  ChatMessage message,
) => PrismSheet.show<void>(
  context: context,
  title: tr(context, 'Acknowledgments', 'Confirmaciones'),
  builder: (ctx) => Consumer(
    builder: (ctx, ref, _) {
      final acks = acksOf(ref.watch(messageExtrasForProvider(message.id)));
      final names = _names(ref);
      return ListView(
        shrinkWrap: true,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(
              tr(
                ctx,
                'Only people who tapped Acknowledge are listed. Prism doesn’t track who has seen a message.',
                'Solo aparece quien tocó Confirmar. Prism no registra quién ha visto un mensaje.',
              ),
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
          ),
          for (final e
              in acks.entries.toList()
                ..sort((a, b) => a.value.compareTo(b.value)))
            PrismListRow(
              leading: const Icon(Icons.done_all),
              title: Text(names[e.key] ?? '—'),
              subtitle: Text(_when(ctx, e.value)),
            ),
        ],
      );
    },
  ),
);

// ── Private notes ────────────────────────────────────────────────────────────

Future<void> showAnnotations(
  BuildContext context,
  WidgetRef ref,
  ChatMessage message,
) => PrismSheet.show<void>(
  context: context,
  title: tr(context, 'Private notes', 'Notas privadas'),
  builder: (ctx) => _AnnotationsBody(message: message, outer: context),
);

class _AnnotationsBody extends ConsumerWidget {
  const _AnnotationsBody({required this.message, required this.outer});
  final ChatMessage message;
  final BuildContext outer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notes = ref.watch(annotationsForProvider(message.id));
    final names = _names(ref);
    final a = ref.read(chatThreadActionsProvider);
    Future<void> write([Annotation? existing]) async {
      final text = await mediaAskText(
        outer,
        title: existing == null
            ? tr(outer, 'New private note', 'Nueva nota privada')
            : tr(outer, 'Edit note', 'Editar nota'),
        initial: existing?.text ?? '',
        maxLines: 6,
      );
      if (text == null || text.trim().isEmpty) return;
      existing == null
          ? await a.addAnnotation(message, text, ref.read(speakingAsProvider))
          : await a.editAnnotation(existing, text);
    }

    return ListView(
      shrinkWrap: true,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Row(
            children: [
              Icon(
                Icons.lock_outline,
                size: 16,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  tr(
                    context,
                    'Notes stay in your own Prism data. They are never sent to other online participants and aren’t included in chat exports.',
                    'Las notas quedan en tus datos de Prism. Nunca se envían a otros participantes en línea ni se incluyen al exportar el chat.',
                  ),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ),
        for (final n in notes)
          PrismListRow(
            leading: const Icon(Icons.sticky_note_2_outlined),
            title: Text(n.text),
            subtitle: Text(
              [
                if (n.authorId != null) names[n.authorId] ?? '—',
                _when(context, n.at),
              ].join(' · '),
            ),
            trailing: PrismPopupMenu<String>(
              icon: Icons.more_vert,
              items: [
                PrismMenuItem(
                  value: 'edit',
                  label: tr(context, 'Edit', 'Editar'),
                  icon: Icons.edit_outlined,
                ),
                PrismMenuItem(
                  value: 'delete',
                  label: tr(context, 'Delete', 'Eliminar'),
                  icon: Icons.delete_outline,
                  destructive: true,
                ),
              ],
              onSelected: (v) async {
                if (v == 'edit') {
                  await write(n);
                } else if (await PrismDialog.confirm(
                  context: outer,
                  title: tr(outer, 'Delete note?', '¿Eliminar nota?'),
                  message: n.text,
                  confirmLabel: tr(outer, 'Delete', 'Eliminar'),
                )) {
                  await a.deleteAnnotation(n);
                }
              },
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: PrismButton(
            label: tr(context, 'Add note', 'Añadir nota'),
            icon: Icons.add,
            onPressed: write,
          ),
        ),
      ],
    );
  }
}

// ── Collections ──────────────────────────────────────────────────────────────

Future<String?> _askCollectionName(
  BuildContext context, {
  String initial = '',
}) => mediaAskText(
  context,
  title: tr(context, 'Collection name', 'Nombre de la colección'),
  initial: initial,
  hint: tr(context, 'e.g. Comforting words', 'p. ej. Palabras de ánimo'),
);

/// Adds a message to, or removes it from, collections.
Future<void> pickMessageCollections(
  BuildContext context,
  WidgetRef ref,
  ChatMessage message,
) => PrismSheet.show<void>(
  context: context,
  title: tr(context, 'Collections', 'Colecciones'),
  builder: (ctx) => Consumer(
    builder: (ctx, ref, _) {
      final cols = ref.watch(messageCollectionsProvider);
      final a = ref.read(chatThreadActionsProvider);
      return ListView(
        shrinkWrap: true,
        children: [
          for (final c in cols)
            PrismListRow(
              leading: Text(
                c.emoji ?? '📁',
                style: const TextStyle(fontSize: 20),
              ),
              title: Text(c.name),
              subtitle: Text(
                tr(
                  ctx,
                  '${c.items.length} messages',
                  '${c.items.length} mensajes',
                ),
              ),
              trailing: Icon(
                c.contains(message.id)
                    ? Icons.check_circle
                    : Icons.radio_button_unchecked,
                color: c.contains(message.id)
                    ? Theme.of(ctx).colorScheme.primary
                    : null,
              ),
              onTap: () => a.toggleInCollection(c, message),
            ),
          PrismListRow(
            leading: const Icon(Icons.add),
            title: Text(tr(ctx, 'New collection', 'Nueva colección')),
            onTap: () async {
              final name = await _askCollectionName(context);
              if (name == null || name.trim().isEmpty) return;
              final r = await a.createCollection(name);
              await a.toggleInCollection(MessageCollection(r), message);
            },
          ),
        ],
      );
    },
  ),
);

/// Collections and reminders in one place.
class MessageCollectionsScreen extends ConsumerStatefulWidget {
  const MessageCollectionsScreen({super.key, this.initialTab = 'collections'});
  final String initialTab;
  @override
  ConsumerState<MessageCollectionsScreen> createState() =>
      _MessageCollectionsScreenState();
}

class _MessageCollectionsScreenState
    extends ConsumerState<MessageCollectionsScreen> {
  late String _tab = widget.initialTab;

  @override
  Widget build(BuildContext context) {
    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: tr(
          context,
          'Collections & reminders',
          'Colecciones y recordatorios',
        ),
        showBackButton: true,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: PrismSegmentedControl<String>(
              segments: [
                PrismSegment(
                  value: 'collections',
                  label: tr(context, 'Collections', 'Colecciones'),
                ),
                PrismSegment(
                  value: 'reminders',
                  label: tr(context, 'Reminders', 'Recordatorios'),
                ),
              ],
              selected: _tab,
              onChanged: (v) => setState(() => _tab = v),
            ),
          ),
          Expanded(
            child: SectionSwitcher(
              id: _tab,
              child: _tab == 'collections'
                  ? const _CollectionsList()
                  : const _RemindersList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _CollectionsList extends ConsumerWidget {
  const _CollectionsList();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cols = ref.watch(messageCollectionsProvider);
    final a = ref.read(chatThreadActionsProvider);
    return ListView(
      padding: EdgeInsets.only(bottom: NavBarInset.of(context) + 16),
      children: [
        if (cols.isEmpty)
          EmptyState(
            icon: const Icon(Icons.collections_bookmark_outlined),
            title: tr(context, 'No collections yet', 'Aún no hay colecciones'),
            subtitle: tr(
              context,
              'Group messages you want to keep together. Long-press a message and choose More… › Add to collection.',
              'Agrupa mensajes que quieras conservar. Mantén pulsado un mensaje y elige Más… › Añadir a colección.',
            ),
          ),
        for (final c in cols)
          PrismListRow(
            leading: Text(
              c.emoji ?? '📁',
              style: const TextStyle(fontSize: 22),
            ),
            title: Text(c.name),
            subtitle: Text(
              tr(
                context,
                '${c.items.length} messages',
                '${c.items.length} mensajes',
              ),
            ),
            showChevron: true,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => _CollectionScreen(collectionId: c.id),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: PrismButton(
            label: tr(context, 'New collection', 'Nueva colección'),
            icon: Icons.add,
            onPressed: () async {
              final name = await _askCollectionName(context);
              if (name != null && name.trim().isNotEmpty) {
                await a.createCollection(name);
              }
            },
          ),
        ),
      ],
    );
  }
}

class _CollectionScreen extends ConsumerWidget {
  const _CollectionScreen({required this.collectionId});
  final String collectionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref
        .watch(messageCollectionsProvider)
        .where((c) => c.id == collectionId)
        .firstOrNull;
    final a = ref.read(chatThreadActionsProvider);
    if (c == null) {
      return PrismPageScaffold(
        topBar: PrismTopBar(
          title: tr(context, 'Collection', 'Colección'),
          showBackButton: true,
        ),
        body: EmptyState(
          icon: const Icon(Icons.collections_bookmark_outlined),
          title: tr(context, 'Collection deleted', 'Colección eliminada'),
          subtitle: tr(
            context,
            'Go back to see the others.',
            'Vuelve para ver las demás.',
          ),
        ),
      );
    }
    final items = c.items.reversed.toList();
    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: '${c.emoji ?? '📁'} ${c.name}',
        showBackButton: true,
        trailing: PrismPopupMenu<String>(
          icon: Icons.more_vert,
          items: [
            PrismMenuItem(
              value: 'rename',
              label: tr(context, 'Rename', 'Renombrar'),
              icon: Icons.edit_outlined,
            ),
            PrismMenuItem(
              value: 'emoji',
              label: tr(context, 'Change emoji', 'Cambiar emoji'),
              icon: Icons.emoji_emotions_outlined,
            ),
            PrismMenuItem(
              value: 'delete',
              label: tr(context, 'Delete collection', 'Eliminar colección'),
              icon: Icons.delete_outline,
              destructive: true,
            ),
          ],
          onSelected: (v) async {
            switch (v) {
              case 'rename':
                final n = await _askCollectionName(context, initial: c.name);
                if (n != null && n.trim().isNotEmpty) {
                  await a.renameCollection(c, n, emoji: c.emoji);
                }
              case 'emoji':
                if (!context.mounted) return;
                final e = await mediaAskText(
                  context,
                  title: tr(context, 'Emoji', 'Emoji'),
                  initial: c.emoji ?? '',
                );
                if (e != null) {
                  await a.renameCollection(
                    c,
                    c.name,
                    emoji: e.trim().isEmpty ? null : e.trim().characters.first,
                  );
                }
              case 'delete':
                if (!context.mounted) return;
                final ok = await PrismDialog.confirm(
                  context: context,
                  title: tr(
                    context,
                    'Delete collection?',
                    '¿Eliminar colección?',
                  ),
                  message: tr(
                    context,
                    'The messages themselves stay in their conversations.',
                    'Los mensajes siguen en sus conversaciones.',
                  ),
                  confirmLabel: tr(context, 'Delete', 'Eliminar'),
                );
                if (ok) {
                  await a.deleteCollection(c);
                  if (context.mounted) Navigator.of(context).pop();
                }
            }
          },
        ),
      ),
      body: items.isEmpty
          ? EmptyState(
              icon: const Icon(Icons.collections_bookmark_outlined),
              title: tr(context, 'Empty collection', 'Colección vacía'),
              subtitle: tr(
                context,
                'Long-press a message and choose More… › Add to collection.',
                'Mantén pulsado un mensaje y elige Más… › Añadir a colección.',
              ),
            )
          : ListView(
              padding: EdgeInsets.only(bottom: NavBarInset.of(context) + 16),
              children: [
                for (final r in items)
                  _MessageRefRow(
                    messageId: r.messageId,
                    conversationId: r.conversationId,
                    trailing: PrismIconButton(
                      icon: Icons.remove_circle_outline,
                      tooltip: tr(context, 'Remove', 'Quitar'),
                      onPressed: () => a.removeFromCollection(c, r.messageId),
                    ),
                  ),
              ],
            ),
    );
  }
}

/// One referenced message, looked up by id; respects conversation access.
class _MessageRefRow extends ConsumerWidget {
  const _MessageRefRow({
    required this.messageId,
    required this.conversationId,
    this.extra,
    this.trailing,
  });
  final String messageId;
  final String conversationId;
  final String? extra;
  final Widget? trailing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final conv = ref.watch(conversationMapProvider)[conversationId];
    final m = ref.watch(_messageByIdProvider(messageId)).value;
    final names = _names(ref);
    final es = tr(context, 'en', 'es') == 'es';
    final perms = conv == null
        ? null
        : conversationPermissionsForViewer(
            conv,
            speakingAsMemberId: ref.watch(speakingAsProvider),
            speakingAsMember: ref.watch(currentChatViewerProvider),
          );
    if (conv == null || m == null || !(perms?.canView ?? false)) {
      return PrismListRow(
        leading: const Icon(Icons.chat_bubble_outline),
        title: Text(
          tr(context, 'Message not available', 'Mensaje no disponible'),
        ),
        subtitle: extra == null ? null : Text(extra!),
        trailing: trailing,
      );
    }
    return PrismListRow(
      leading: const Icon(Icons.chat_bubble_outline),
      title: Text(
        '${names[m.authorId] ?? '—'} · ${conversationLabel(conv, names, es: es)}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        [?extra, plainCustomEmoji(m.content)].join(' · '),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: trailing,
      onTap: () => openChatConversation(
        context,
        ref,
        conversationId: conversationId,
        messageId: messageId,
      ),
    );
  }
}

// ── Reminders ────────────────────────────────────────────────────────────────

/// Sets, changes or removes a reminder on a message.
Future<void> pickMessageReminder(
  BuildContext context,
  WidgetRef ref,
  ChatMessage message,
) async {
  final now = DateTime.now();
  final current = reminderAt(ref.read(messageExtrasForProvider(message.id)));
  DateTime at(int days, int h) =>
      DateTime(now.year, now.month, now.day + days, h);
  final evening = now.hour < 18 ? at(0, 18) : at(1, 18);
  final choice = await mediaChoose<String>(
    context,
    title: tr(context, 'Remind me', 'Recordármelo'),
    options: [
      ('1h', tr(context, 'In 1 hour', 'En 1 hora'), Icons.schedule),
      (
        'evening',
        '${tr(context, 'This evening', 'Esta tarde')} · ${_when(context, evening)}',
        Icons.wb_twilight,
      ),
      (
        'tomorrow',
        '${tr(context, 'Tomorrow morning', 'Mañana por la mañana')} · ${_when(context, at(1, 9))}',
        Icons.wb_sunny_outlined,
      ),
      (
        'week',
        '${tr(context, 'Next week', 'La semana que viene')} · ${_when(context, at(7, 9))}',
        Icons.date_range,
      ),
      (
        'custom',
        tr(context, 'Pick date & time…', 'Elegir fecha y hora…'),
        Icons.edit_calendar,
      ),
      if (current != null)
        (
          'remove',
          tr(context, 'Remove reminder', 'Quitar recordatorio'),
          Icons.alarm_off,
        ),
    ],
  );
  if (choice == null || !context.mounted) return;
  final a = ref.read(chatThreadActionsProvider);
  if (choice == 'remove') {
    await a.setReminder(message, null);
    return;
  }
  DateTime? when = switch (choice) {
    '1h' => now.add(const Duration(hours: 1)),
    'evening' => evening,
    'tomorrow' => at(1, 9),
    'week' => at(7, 9),
    _ => null,
  };
  if (choice == 'custom') {
    final d = await showPrismDatePicker(
      context: context,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 5),
      initialDate: current ?? now,
    );
    if (d == null || !context.mounted) return;
    final t = await showPrismTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(
        current ?? now.add(const Duration(hours: 1)),
      ),
    );
    if (t == null) return;
    when = DateTime(d.year, d.month, d.day, t.hour, t.minute);
    if (!when.isAfter(DateTime.now())) {
      if (context.mounted) {
        PrismToast.error(
          context,
          message: tr(
            context,
            'Pick a time in the future.',
            'Elige una hora futura.',
          ),
        );
      }
      return;
    }
  }
  if (when == null || !context.mounted) return;
  final note = await mediaAskText(
    context,
    title: tr(context, 'Reminder note (optional)', 'Nota (opcional)'),
    hint: tr(
      context,
      'Shown in the notification instead of the message',
      'Se muestra en la notificación en lugar del mensaje',
    ),
    initial: reminderNote(ref.read(messageExtrasForProvider(message.id))) ?? '',
  );
  await a.setReminder(message, when, note: note);
  if (context.mounted) {
    PrismToast.show(
      context,
      message: tr(
        context,
        'Reminder set for ${_when(context, when)}',
        'Recordatorio para ${_when(context, when)}',
      ),
    );
  }
}

class _RemindersList extends ConsumerWidget {
  const _RemindersList();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(messageRemindersProvider);
    final now = DateTime.now();
    final upcoming = [
      for (final x in list)
        if (reminderAt(x)!.isAfter(now) && !x.record.flag('remindDone')) x,
    ];
    final past = [
      for (final x in list.reversed)
        if (!upcoming.contains(x)) x,
    ];
    final a = ref.read(chatThreadActionsProvider);
    Future<ChatMessage?> msg(MessageExtras x) =>
        ref.read(chatMessageRepositoryProvider).getMessageById(x.messageId);
    Widget row(MessageExtras x, {required bool done}) => _MessageRefRow(
      messageId: x.messageId,
      conversationId: x.conversationId,
      extra: [
        '⏰ ${_when(context, reminderAt(x)!)}',
        ?reminderNote(x),
      ].join(' · '),
      trailing: PrismPopupMenu<String>(
        icon: Icons.more_vert,
        items: [
          if (!done)
            PrismMenuItem(
              value: 'done',
              label: tr(context, 'Mark done', 'Marcar hecho'),
              icon: Icons.check,
            ),
          PrismMenuItem(
            value: 'remove',
            label: tr(context, 'Remove', 'Quitar'),
            icon: Icons.alarm_off,
            destructive: true,
          ),
        ],
        onSelected: (v) async {
          final m = await msg(x);
          if (m == null) return;
          v == 'done'
              ? await a.completeReminder(m)
              : await a.setReminder(m, null);
        },
      ),
    );

    if (list.isEmpty) {
      return EmptyState(
        icon: const Icon(Icons.alarm),
        title: tr(context, 'No reminders', 'Sin recordatorios'),
        subtitle: tr(
          context,
          'Long-press a message and choose More… › Remind me. Reminders are labeled as reminders, never as new messages.',
          'Mantén pulsado un mensaje y elige Más… › Recordármelo. Se muestran como recordatorios, nunca como mensajes nuevos.',
        ),
      );
    }
    final theme = Theme.of(context);
    Widget header(String s) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
      child: Text(
        s,
        style: theme.textTheme.labelLarge?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
    return ListView(
      padding: EdgeInsets.only(bottom: NavBarInset.of(context) + 16),
      children: [
        if (upcoming.isNotEmpty) header(tr(context, 'Upcoming', 'Próximos')),
        for (final x in upcoming) row(x, done: false),
        if (past.isNotEmpty)
          header(tr(context, 'Past or done', 'Pasados o hechos')),
        for (final x in past) row(x, done: true),
      ],
    );
  }
}

// ── "More…" sheet rows ───────────────────────────────────────────────────────

/// Extra rows for the message "More…" sheet.
List<Widget> threadMoreRows(
  BuildContext context,
  WidgetRef ref, {
  required ChatMessage message,
  required ConversationPermissions permissions,
  required BuildContext outer,
}) {
  final x = ref.watch(messageExtrasForProvider(message.id));
  final me = ref.watch(speakingAsProvider);
  final acked = me != null && acksOf(x).containsKey(me);
  final asked = ackRequested(x);
  final a = ref.read(chatThreadActionsProvider);
  final inCols = ref
      .watch(messageCollectionsProvider)
      .where((c) => c.contains(message.id))
      .length;
  final notes = ref.watch(annotationsForProvider(message.id)).length;
  final remind = reminderAt(x);
  final studio = ref.watch(convStudioProvider(message.conversationId));
  void done() => Navigator.of(context).pop();
  void later(Future<void> Function() f) {
    done();
    Future<void>.delayed(Duration.zero, () {
      if (outer.mounted) unawaited(f());
    });
  }

  return [
    if (studio.allows(ConvFeature.threads))
      PrismListRow(
        leading: const Icon(Icons.forum_outlined),
        title: Text(tr(context, 'Open thread', 'Abrir hilo')),
        onTap: () => later(
          () => openThread(
            outer,
            ref,
            message: message,
            permissions: permissions,
          ),
        ),
      ),
    if (me != null && permissions.canReact)
      PrismListRow(
        leading: Icon(acked ? Icons.remove_done : Icons.done_all),
        title: Text(
          acked
              ? tr(
                  context,
                  'Remove my acknowledgment',
                  'Quitar mi confirmación',
                )
              : tr(context, 'Acknowledge', 'Confirmar'),
        ),
        onTap: () {
          unawaited(a.setAcknowledged(message, me, !acked));
          done();
        },
      ),
    if (permissions.canEditMessage(message.authorId))
      PrismListRow(
        leading: Icon(asked ? Icons.pending : Icons.pending_outlined),
        title: Text(
          asked
              ? tr(
                  context,
                  'Stop asking for acknowledgment',
                  'Dejar de pedir confirmación',
                )
              : tr(context, 'Ask for acknowledgment', 'Pedir confirmación'),
        ),
        onTap: () {
          unawaited(a.setAckRequested(message, !asked));
          done();
        },
      ),
    PrismListRow(
      leading: const Icon(Icons.sticky_note_2_outlined),
      title: Text(tr(context, 'Private note', 'Nota privada')),
      subtitle: notes == 0
          ? null
          : Text(tr(context, '$notes saved', '$notes guardadas')),
      onTap: () => later(() => showAnnotations(outer, ref, message)),
    ),
    PrismListRow(
      leading: const Icon(Icons.collections_bookmark_outlined),
      title: Text(tr(context, 'Add to collection', 'Añadir a colección')),
      subtitle: inCols == 0
          ? null
          : Text(tr(context, 'In $inCols', 'En $inCols')),
      onTap: () => later(() => pickMessageCollections(outer, ref, message)),
    ),
    if (studio.allows(ConvFeature.reminders))
      PrismListRow(
        leading: const Icon(Icons.alarm_add),
        title: Text(tr(context, 'Remind me', 'Recordármelo')),
        subtitle: remind == null ? null : Text(_when(context, remind)),
        onTap: () => later(() => pickMessageReminder(outer, ref, message)),
      ),
  ];
}
