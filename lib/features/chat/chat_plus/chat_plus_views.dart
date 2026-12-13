import 'package:prism_plurality/shared/widgets/section_switcher.dart';
import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:prism_plurality/core/database/database_providers.dart';
import 'package:prism_plurality/domain/models/models.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_plus_data.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_index_view.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_integrations.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_studio_data.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_studio_view.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_threads_view.dart';
import 'package:prism_plurality/features/chat/models/conversation_permissions.dart';
import 'package:prism_plurality/features/chat/navigation/open_chat_conversation.dart';
import 'package:prism_plurality/features/chat/providers/chat_providers.dart';
import 'package:prism_plurality/features/chat/providers/chat_search_providers.dart';
import 'package:prism_plurality/features/media_hub/emoji_data.dart';
import 'package:prism_plurality/features/media_hub/views/media_widgets.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Asks an open conversation to scroll to (and highlight) a message. The
/// conversation screen listens and loads older pages until it is found.
final chatJumpRequestProvider =
    NotifierProvider.family<ChatJumpRequest, String?, String>(
      ChatJumpRequest.new,
    );

class ChatJumpRequest extends Notifier<String?> {
  ChatJumpRequest(this.conversationId);
  final String conversationId;
  @override
  String? build() => null;
  void jump(String messageId) => state = messageId;
  void clear() => state = null;
}

/// Session toggle: show conversations the user hid from the list.
final showHiddenChatsProvider = NotifierProvider<_ShowHidden, bool>(
  _ShowHidden.new,
);

class _ShowHidden extends Notifier<bool> {
  @override
  bool build() => false;
  void toggle() => state = !state;
}

/// Pinned conversations first, then favorites; otherwise keeps the order.
List<Conversation> orderConversations(
  List<Conversation> list,
  Map<String, ConversationExtras> extras,
) {
  int rank(Conversation c) {
    final x = extras[c.id];
    if (x == null) return 2;
    if (x.pinned) return 0;
    if (x.favorite) return 1;
    return 2;
  }

  final indexed = [for (var i = 0; i < list.length; i++) (i, list[i])];
  indexed.sort((a, b) {
    final r = rank(a.$2).compareTo(rank(b.$2));
    return r != 0 ? r : a.$1.compareTo(b.$1);
  });
  return [for (final e in indexed) e.$2];
}

String _fmt(DateTime d) {
  final l = d.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${l.year}-${two(l.month)}-${two(l.day)} ${two(l.hour)}:${two(l.minute)}';
}

Map<String, String> _memberNames(WidgetRef ref) => {
  for (final m in ref.read(activeMemberListProvider).value ?? const <Member>[])
    m.id: m.name,
};

String conversationLabel(
  Conversation c,
  Map<String, String> names, {
  bool es = false,
}) {
  final t = c.title?.trim();
  if (t != null && t.isNotEmpty) {
    return c.emoji == null ? t : '${c.emoji} $t';
  }
  final people = [
    for (final id in c.participantIds)
      if (names[id] case final n?) n,
  ];
  if (people.isEmpty) return es ? 'Conversación' : 'Conversation';
  return people.take(4).join(', ');
}

/// Deletes messages whose disappearing time has passed. Only messages the
/// user explicitly set to expire are touched.
Future<int> sweepExpiredMessages(WidgetRef ref) async {
  final expired = [
    for (final x in ref.read(messageExtrasProvider).values)
      if (x.expired) x,
  ];
  var n = 0;
  final notifier = ref.read(chatNotifierProvider.notifier);
  final t = ref.read(trackerNotifierProvider.notifier);
  for (final x in expired) {
    try {
      await notifier.deleteMessage(x.messageId);
      await t.delete(x.record.id, children: false);
      n++;
    } catch (_) {
      // Lacking permission (for example a different viewer): leave it.
    }
  }
  return n;
}

// ── Message "More" sheet ─────────────────────────────────────────────────────

/// Extra message actions, reached from the existing context menu.
Future<void> showMessageMoreSheet(
  BuildContext context,
  WidgetRef ref, {
  required ChatMessage message,
  required ConversationPermissions permissions,
}) {
  return PrismSheet.show<void>(
    context: context,
    title: tr(context, 'Message', 'Mensaje'),
    builder: (ctx) => _MessageMoreBody(
      message: message,
      permissions: permissions,
      outerContext: context,
    ),
  );
}

class _MessageMoreBody extends ConsumerWidget {
  const _MessageMoreBody({
    required this.message,
    required this.permissions,
    required this.outerContext,
  });
  final ChatMessage message;
  final ConversationPermissions permissions;
  final BuildContext outerContext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final x = ref.watch(messageExtrasForProvider(message.id));
    final a = ref.read(chatPlusActionsProvider);
    final pinned = x?.pinned ?? false;
    final saved = x?.saved ?? false;
    final canExpire = permissions.canDeleteMessage(message.authorId);
    void done() => Navigator.of(context).pop();

    return ListView(
      shrinkWrap: true,
      children: [
        PrismListRow(
          leading: Icon(pinned ? Icons.push_pin : Icons.push_pin_outlined),
          title: Text(
            pinned
                ? tr(context, 'Unpin from conversation', 'Desfijar')
                : tr(
                    context,
                    'Pin in conversation',
                    'Fijar en la conversación',
                  ),
          ),
          onTap: () {
            unawaited(a.setPinned(message, !pinned));
            done();
          },
        ),
        PrismListRow(
          leading: Icon(saved ? Icons.bookmark_remove : Icons.bookmark_add),
          title: Text(
            saved
                ? tr(context, 'Remove from saved', 'Quitar de guardados')
                : tr(context, 'Save message', 'Guardar mensaje'),
          ),
          onTap: () {
            unawaited(a.setSaved(message, !saved));
            done();
          },
        ),
        PrismListRow(
          leading: const Icon(Icons.label_outline),
          title: Text(tr(context, 'Bookmark', 'Marcador')),
          subtitle: x?.bookmark == null ? null : Text(x!.bookmark!),
          onTap: () async {
            done();
            final label = await mediaAskText(
              outerContext,
              title: tr(
                outerContext,
                'Bookmark label',
                'Etiqueta del marcador',
              ),
              initial: x?.bookmark ?? '',
              hint: tr(
                outerContext,
                'Leave empty to remove',
                'Déjalo vacío para quitarlo',
              ),
            );
            if (label == null) return;
            await a.setBookmark(
              message,
              label.trim().isEmpty ? null : label.trim(),
            );
          },
        ),
        PrismListRow(
          leading: const Icon(Icons.forward),
          title: Text(tr(context, 'Forward', 'Reenviar')),
          onTap: () {
            done();
            unawaited(forwardMessage(outerContext, ref, message));
          },
        ),
        if (message.content.trim().isNotEmpty && !message.isSystemMessage)
          PrismListRow(
            leading: const Icon(Icons.save_alt),
            title: Text(tr(context, 'Save to Prism…', 'Guardar en Prism…')),
            subtitle: Text(
              tr(
                context,
                'Notes, Journal, Calendar or Dictionary',
                'Notas, Diario, Calendario o Diccionario',
              ),
            ),
            onTap: () {
              done();
              unawaited(saveMessageToPrism(outerContext, ref, message));
            },
          ),
        ...threadMoreRows(
          context,
          ref,
          message: message,
          permissions: permissions,
          outer: outerContext,
        ),
        if (canExpire)
          PrismListRow(
            leading: const Icon(Icons.timer_outlined),
            title: Text(tr(context, 'Disappear after…', 'Desaparecer tras…')),
            subtitle: x?.expiresAt == null
                ? null
                : Text(
                    '${tr(context, 'Deletes', 'Se elimina')} ${_fmt(x!.expiresAt!)}',
                  ),
            onTap: () async {
              done();
              await _pickExpiry(outerContext, ref, message, x?.expiresAt);
            },
          ),
        PrismListRow(
          leading: const Icon(Icons.info_outline),
          title: Text(tr(context, 'Message info', 'Información del mensaje')),
          onTap: () {
            done();
            unawaited(showMessageInfo(outerContext, ref, message));
          },
        ),
      ],
    );
  }
}

Future<void> _pickExpiry(
  BuildContext context,
  WidgetRef ref,
  ChatMessage m,
  DateTime? current,
) async {
  final choice = await mediaChoose<int>(
    context,
    title: tr(context, 'Disappear after', 'Desaparecer tras'),
    options: [
      (0, tr(context, 'Never', 'Nunca'), Icons.block),
      (60, tr(context, '1 hour', '1 hora'), null),
      (60 * 24, tr(context, '1 day', '1 día'), null),
      (60 * 24 * 7, tr(context, '1 week', '1 semana'), null),
      (60 * 24 * 30, tr(context, '30 days', '30 días'), null),
    ],
  );
  if (choice == null || !context.mounted) return;
  if (choice > 0) {
    final ok = await PrismDialog.confirm(
      context: context,
      title: tr(context, 'Delete this message later?', '¿Eliminar luego?'),
      message: tr(
        context,
        'The message will be permanently deleted from this device when the time passes.',
        'El mensaje se eliminará de forma permanente de este dispositivo cuando pase el tiempo.',
      ),
      confirmLabel: tr(context, 'Set timer', 'Programar'),
    );
    if (!ok) return;
  }
  await ref
      .read(chatPlusActionsProvider)
      .setExpiry(
        m,
        choice == 0 ? null : DateTime.now().add(Duration(minutes: choice)),
      );
}

/// Sends a copy of [m] to another conversation the viewer can write in.
Future<void> forwardMessage(
  BuildContext context,
  WidgetRef ref,
  ChatMessage m,
) async {
  final convs = (ref.read(conversationsProvider).value ?? const [])
      .where((c) => !c.archivedForEveryone)
      .toList();
  final names = _memberNames(ref);
  final es = tr(context, 'en', 'es') == 'es';
  final target = await mediaChoose<String>(
    context,
    title: tr(context, 'Forward to', 'Reenviar a'),
    options: [
      for (final c in convs)
        (
          c.id,
          conversationLabel(c, names, es: es),
          c.isDirectMessage ? Icons.person_outline : Icons.forum_outlined,
        ),
    ],
  );
  if (target == null || !context.mounted) return;
  final author = ref.read(speakingAsProvider) ?? m.authorId;
  if (author == null) {
    PrismToast.error(
      context,
      message: tr(context, 'Choose who is speaking first', 'Elige quién habla'),
    );
    return;
  }
  try {
    final atts = await ref
        .read(mediaAttachmentRepositoryProvider)
        .getForMessage(m.id);
    final id = await ref
        .read(chatNotifierProvider.notifier)
        .sendMessage(
          conversationId: target,
          content: m.content,
          authorId: author,
        );
    final a = ref.read(chatPlusActionsProvider);
    await a.markForwarded(id, target, m.id);
    final libMedia = ref.read(messageExtrasProvider)[m.id]?.attachments;
    if (libMedia != null && libMedia.isNotEmpty) {
      await a.setAttachments(id, target, libMedia);
    }
    if (!context.mounted) return;
    PrismToast.show(
      context,
      message: atts.isEmpty
          ? tr(context, 'Forwarded', 'Reenviado')
          : tr(
              context,
              'Forwarded the text. Encrypted attachments stay in the original message.',
              'Se reenvió el texto. Los adjuntos cifrados quedan en el mensaje original.',
            ),
    );
  } catch (e) {
    if (context.mounted) PrismToast.error(context, message: '$e');
  }
}

/// Timestamps, edits, author corrections and other details of a message.
Future<void> showMessageInfo(
  BuildContext context,
  WidgetRef ref,
  ChatMessage m,
) async {
  final names = _memberNames(ref);
  final atts = await ref
      .read(mediaAttachmentRepositoryProvider)
      .getForMessage(m.id);
  if (!context.mounted) return;
  final x = ref.read(messageExtrasProvider)[m.id];
  String name(String? id) =>
      id == null ? '—' : (names[id] ?? tr(context, 'Unknown', 'Desconocido'));
  Widget row(String k, String v) =>
      PrismListRow(dense: true, title: Text(k), subtitle: Text(v));
  await PrismSheet.show<void>(
    context: context,
    title: tr(context, 'Message info', 'Información del mensaje'),
    builder: (ctx) => ListView(
      shrinkWrap: true,
      children: [
        row(tr(ctx, 'Sent', 'Enviado'), _fmt(m.timestamp)),
        row(tr(ctx, 'Author', 'Autor'), name(m.authorId)),
        if (m.editedAt != null)
          row(tr(ctx, 'Edited', 'Editado'), _fmt(m.editedAt!)),
        if (x?.originalAuthorId != null && x!.originalAuthorId != m.authorId)
          row(
            tr(ctx, 'Originally sent as', 'Enviado originalmente como'),
            '${name(x.originalAuthorId)}'
            '${x.authorChangedAt == null ? '' : ' · ${tr(ctx, 'changed', 'cambiado')} ${_fmt(x.authorChangedAt!)}'}',
          ),
        if (x?.forwardedFrom != null)
          row(tr(ctx, 'Forwarded', 'Reenviado'), tr(ctx, 'Yes', 'Sí')),
        if (x?.pinned ?? false)
          row(
            tr(ctx, 'Pinned', 'Fijado'),
            x!.pinnedAt == null ? tr(ctx, 'Yes', 'Sí') : _fmt(x.pinnedAt!),
          ),
        if (x?.saved ?? false)
          row(tr(ctx, 'Saved', 'Guardado'), tr(ctx, 'Yes', 'Sí')),
        if (x?.bookmark != null)
          row(tr(ctx, 'Bookmark', 'Marcador'), x!.bookmark!),
        if (x?.expiresAt != null)
          row(tr(ctx, 'Disappears', 'Desaparece'), _fmt(x!.expiresAt!)),
        if (m.replyToId != null)
          row(tr(ctx, 'Reply to', 'Respuesta a'), name(m.replyToAuthorId)),
        row(
          tr(ctx, 'Reactions', 'Reacciones'),
          m.reactions.isEmpty
              ? '0'
              : m.reactions.map((r) => plainCustomEmoji(r.emoji)).join(' '),
        ),
        if (atts.isNotEmpty)
          row(
            tr(ctx, 'Attachments', 'Adjuntos'),
            atts
                .map((a) => '${a.mediaType} · ${_size(a.sizeBytes)}')
                .join('\n'),
          ),
        row(
          tr(ctx, 'Characters', 'Caracteres'),
          '${plainCustomEmoji(m.content).length}',
        ),
      ],
    ),
  );
}

String _size(int b) {
  if (b < 1024) return '$b B';
  if (b < 1024 * 1024) return '${(b / 1024).toStringAsFixed(1)} KB';
  return '${(b / 1024 / 1024).toStringAsFixed(1)} MB';
}

// ── Conversation info additions ──────────────────────────────────────────────

/// Rows added to the conversation info sheet: organising, collections of
/// messages, shared content, notes and export.
class ConversationExtrasSection extends ConsumerWidget {
  const ConversationExtrasSection({super.key, required this.conversation});
  final Conversation conversation;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = conversation.id;
    final cx = ref.watch(conversationExtrasForProvider(id));
    final extras = ref
        .watch(messageExtrasProvider)
        .values
        .where((x) => x.conversationId == id);
    final pinned = extras.where((x) => x.pinned).length;
    final saved = extras.where((x) => x.saved).length;
    final marks = extras.where((x) => x.bookmark != null).length;
    final a = ref.read(chatPlusActionsProvider);
    final theme = Theme.of(context);

    Widget header(String t) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
      child: Text(
        t,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );

    final studio = ref.watch(convStudioProvider(id));
    final es = Localizations.localeOf(context).languageCode == 'es';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header(tr(context, 'Studio', 'Estudio')),
        PrismListRow(
          leading: const Icon(Icons.tune),
          title: Text(
            tr(context, 'Conversation Studio', 'Estudio de conversación'),
          ),
          subtitle: Text(
            '${es ? studio.type.es : studio.type.en} · ${tr(context, 'details, tools, look, templates', 'detalles, herramientas, aspecto, plantillas')}',
          ),
          showChevron: true,
          onTap: () => openConversationStudio(context, id),
        ),
        PrismListRow(
          leading: const Icon(Icons.manage_search),
          title: Text(
            tr(context, 'Conversation index', 'Índice de la conversación'),
          ),
          subtitle: Text(
            tr(
              context,
              'Browse by date, person, type and marks',
              'Explora por fecha, persona, tipo y marcas',
            ),
          ),
          showChevron: true,
          onTap: () async {
            final msg = await openConversationIndex(context, id);
            if (msg == null || !context.mounted) return;
            Navigator.of(context).maybePop();
            ref.read(chatJumpRequestProvider(id).notifier).jump(msg);
          },
        ),
        header(tr(context, 'Organise', 'Organizar')),
        PrismSwitchRow(
          title: tr(context, 'Pin to top of list', 'Fijar arriba en la lista'),
          value: cx?.pinned ?? false,
          onChanged: (v) => a.setConvPinned(id, v),
        ),
        PrismSwitchRow(
          title: tr(context, 'Favorite', 'Favorita'),
          value: cx?.favorite ?? false,
          onChanged: (v) => a.setConvField(id, 'fav', v),
        ),
        PrismSwitchRow(
          title: tr(context, 'Hide from list', 'Ocultar de la lista'),
          subtitle: tr(
            context,
            'Show it again from the chat menu: Show hidden chats',
            'Vuelve a verla desde el menú del chat: Mostrar chats ocultos',
          ),
          value: cx?.hidden ?? false,
          onChanged: (v) => a.setConvField(id, 'hidden', v),
        ),
        PrismListRow(
          leading: const Icon(Icons.sticky_note_2_outlined),
          title: Text(tr(context, 'Notes', 'Notas')),
          subtitle: (cx?.notes.isNotEmpty ?? false)
              ? Text(cx!.notes, maxLines: 2, overflow: TextOverflow.ellipsis)
              : null,
          showChevron: true,
          onTap: () async {
            final v = await mediaAskText(
              context,
              title: tr(
                context,
                'Conversation notes',
                'Notas de la conversación',
              ),
              initial: cx?.notes ?? '',
              maxLines: 6,
            );
            if (v != null) await a.setConvNotes(id, v.trim());
          },
        ),
        header(tr(context, 'Messages', 'Mensajes')),
        PrismListRow(
          leading: const Icon(Icons.push_pin_outlined),
          title: Text(tr(context, 'Pinned messages', 'Mensajes fijados')),
          trailing: Text('$pinned'),
          showChevron: true,
          onTap: () =>
              showMessageCollection(context, ref, id, MessageCollection.pinned),
        ),
        PrismListRow(
          leading: const Icon(Icons.bookmark_outline),
          title: Text(tr(context, 'Saved messages', 'Mensajes guardados')),
          trailing: Text('$saved'),
          showChevron: true,
          onTap: () =>
              showMessageCollection(context, ref, id, MessageCollection.saved),
        ),
        PrismListRow(
          leading: const Icon(Icons.label_outline),
          title: Text(tr(context, 'Bookmarks', 'Marcadores')),
          trailing: Text('$marks'),
          showChevron: true,
          onTap: () => showMessageCollection(
            context,
            ref,
            id,
            MessageCollection.bookmarks,
          ),
        ),
        header(tr(context, 'Shared', 'Compartido')),
        PrismListRow(
          leading: const Icon(Icons.perm_media_outlined),
          title: Text(
            tr(context, 'Media, files and voice', 'Multimedia, archivos y voz'),
          ),
          showChevron: true,
          onTap: () => showSharedMedia(context, ref, id),
        ),
        PrismListRow(
          leading: const Icon(Icons.link),
          title: Text(tr(context, 'Links', 'Enlaces')),
          showChevron: true,
          onTap: () => showSharedLinks(context, ref, id),
        ),
        header(tr(context, 'Data', 'Datos')),
        PrismListRow(
          leading: const Icon(Icons.ios_share),
          title: Text(
            tr(context, 'Export conversation', 'Exportar conversación'),
          ),
          subtitle: Text(
            tr(
              context,
              'Text, Markdown, HTML or JSON',
              'Texto, Markdown, HTML o JSON',
            ),
          ),
          showChevron: true,
          onTap: () => exportConversationFlow(context, ref, conversation),
        ),
      ],
    );
  }
}

enum MessageCollection { pinned, saved, bookmarks }

Future<List<ChatMessage>> _allMessages(WidgetRef ref, String convId) async {
  final list = await ref
      .read(chatMessageRepositoryProvider)
      .getMessagesForConversation(convId);
  return [...list]..sort((a, b) => a.timestamp.compareTo(b.timestamp));
}

Future<void> showMessageCollection(
  BuildContext context,
  WidgetRef ref,
  String convId,
  MessageCollection kind,
) async {
  final xs = ref
      .read(messageExtrasProvider)
      .values
      .where(
        (x) =>
            x.conversationId == convId &&
            switch (kind) {
              MessageCollection.pinned => x.pinned,
              MessageCollection.saved => x.saved,
              MessageCollection.bookmarks => x.bookmark != null,
            },
      )
      .toList();
  final repo = ref.read(chatMessageRepositoryProvider);
  final msgs = <(MessageExtras, ChatMessage)>[];
  for (final x in xs) {
    final m = await repo.getMessageById(x.messageId);
    if (m != null) msgs.add((x, m));
  }
  msgs.sort((a, b) => b.$2.timestamp.compareTo(a.$2.timestamp));
  if (!context.mounted) return;
  final names = _memberNames(ref);
  await PrismSheet.show<void>(
    context: context,
    title: switch (kind) {
      MessageCollection.pinned => tr(
        context,
        'Pinned messages',
        'Mensajes fijados',
      ),
      MessageCollection.saved => tr(
        context,
        'Saved messages',
        'Mensajes guardados',
      ),
      MessageCollection.bookmarks => tr(context, 'Bookmarks', 'Marcadores'),
    },
    builder: (ctx) => msgs.isEmpty
        ? Padding(
            padding: const EdgeInsets.all(24),
            child: EmptyState(
              icon: const Icon(Icons.inbox_outlined),
              title: tr(ctx, 'Nothing here yet', 'Nada por aquí aún'),
              subtitle: tr(
                ctx,
                'Use “More…” on a message to add it.',
                'Usa «Más…» en un mensaje para añadirlo.',
              ),
            ),
          )
        : ListView(
            shrinkWrap: true,
            children: [
              for (final (x, m) in msgs)
                PrismListRow(
                  title: Text(
                    kind == MessageCollection.bookmarks
                        ? x.bookmark!
                        : (names[m.authorId] ?? '—'),
                  ),
                  subtitle: Text(
                    '${_fmt(m.timestamp)} · ${plainCustomEmoji(m.content)}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: PrismIconButton(
                    icon: Icons.close,
                    tooltip: tr(ctx, 'Remove', 'Quitar'),
                    onPressed: () {
                      final a = ref.read(chatPlusActionsProvider);
                      unawaited(switch (kind) {
                        MessageCollection.pinned => a.setPinned(m, false),
                        MessageCollection.saved => a.setSaved(m, false),
                        MessageCollection.bookmarks => a.setBookmark(m, null),
                      });
                      Navigator.of(ctx).pop();
                    },
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    Navigator.of(context).maybePop();
                    ref
                        .read(chatJumpRequestProvider(convId).notifier)
                        .jump(m.id);
                  },
                ),
            ],
          ),
  );
}

final _linkRe = RegExp(r'https?://[^\s)>\]]+', caseSensitive: false);

Future<void> showSharedLinks(
  BuildContext context,
  WidgetRef ref,
  String convId,
) async {
  final msgs = await _allMessages(ref, convId);
  final links = <(String, ChatMessage)>[
    for (final m in msgs.reversed)
      for (final l in _linkRe.allMatches(m.content)) (l.group(0)!, m),
  ];
  if (!context.mounted) return;
  await PrismSheet.show<void>(
    context: context,
    title: tr(context, 'Links', 'Enlaces'),
    builder: (ctx) => links.isEmpty
        ? Padding(
            padding: const EdgeInsets.all(24),
            child: EmptyState(
              icon: const Icon(Icons.link_off),
              title: tr(ctx, 'No links shared', 'No hay enlaces'),
              subtitle: tr(
                ctx,
                'Links sent here will be listed.',
                'Aquí aparecerán los enlaces enviados.',
              ),
            ),
          )
        : ListView(
            shrinkWrap: true,
            children: [
              for (final (url, m) in links)
                PrismListRow(
                  leading: const Icon(Icons.link),
                  title: Text(
                    url,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(_fmt(m.timestamp)),
                  trailing: PrismIconButton(
                    icon: Icons.copy,
                    tooltip: tr(ctx, 'Copy', 'Copiar'),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: url));
                      PrismToast.show(
                        ctx,
                        message: tr(ctx, 'Copied', 'Copiado'),
                      );
                    },
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    Navigator.of(context).maybePop();
                    ref
                        .read(chatJumpRequestProvider(convId).notifier)
                        .jump(m.id);
                  },
                ),
            ],
          ),
  );
}

Future<void> showSharedMedia(
  BuildContext context,
  WidgetRef ref,
  String convId,
) async {
  final msgs = await _allMessages(ref, convId);
  final repo = ref.read(mediaAttachmentRepositoryProvider);
  final items = <(MediaAttachment, ChatMessage)>[];
  for (final m in msgs.reversed) {
    for (final a in await repo.getForMessage(m.id)) {
      items.add((a, m));
    }
  }
  if (!context.mounted) return;
  var filter = 'all';
  IconData icon(String t) => switch (t) {
    'image' => Icons.image_outlined,
    'gif' => Icons.gif_box_outlined,
    'voice' => Icons.mic_none,
    'video' => Icons.videocam_outlined,
    _ => Icons.insert_drive_file_outlined,
  };
  final types = {for (final (a, _) in items) a.mediaType};
  await PrismSheet.show<void>(
    context: context,
    title: tr(context, 'Shared media', 'Multimedia compartida'),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final shown = [
          for (final it in items)
            if (filter == 'all' || it.$1.mediaType == filter) it,
        ];
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (types.length > 1)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final t in ['all', ...types])
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: PrismChip(
                          label: t == 'all' ? tr(ctx, 'All', 'Todo') : t,
                          selected: filter == t,
                          onTap: () => set(() => filter = t),
                        ),
                      ),
                  ],
                ),
              ),
            if (shown.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: EmptyState(
                  icon: const Icon(Icons.perm_media_outlined),
                  title: tr(ctx, 'Nothing shared yet', 'Nada compartido aún'),
                  subtitle: tr(
                    ctx,
                    'Photos, voice notes and files sent here will be listed.',
                    'Aquí aparecerán fotos, notas de voz y archivos.',
                  ),
                ),
              )
            else
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final (a, m) in shown)
                      PrismListRow(
                        leading: Icon(icon(a.mediaType)),
                        title: Text(
                          '${a.mediaType} · ${_size(a.sizeBytes)}'
                          '${a.durationMs > 0 ? ' · ${(a.durationMs / 1000).round()}s' : ''}',
                        ),
                        subtitle: Text(_fmt(m.timestamp)),
                        showChevron: true,
                        onTap: () {
                          Navigator.of(ctx).pop();
                          Navigator.of(context).maybePop();
                          ref
                              .read(chatJumpRequestProvider(convId).notifier)
                              .jump(m.id);
                        },
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    ),
  );
}

Future<void> exportConversationFlow(
  BuildContext context,
  WidgetRef ref,
  Conversation c,
) async {
  final format = await mediaChoose<ChatExportFormat>(
    context,
    title: tr(context, 'Export as', 'Exportar como'),
    options: [
      (
        ChatExportFormat.text,
        tr(context, 'Plain text', 'Texto plano'),
        Icons.notes,
      ),
      (ChatExportFormat.markdown, 'Markdown', Icons.tag),
      (ChatExportFormat.html, 'HTML', Icons.html),
      (
        ChatExportFormat.json,
        tr(context, 'Prism archive (JSON)', 'Archivo de Prism (JSON)'),
        Icons.data_object,
      ),
    ],
  );
  if (format == null || !context.mounted) return;
  final ok = await PrismDialog.confirm(
    context: context,
    title: tr(
      context,
      'Export this conversation?',
      '¿Exportar la conversación?',
    ),
    message: tr(
      context,
      'The export is not encrypted. Anyone with the file can read these messages.',
      'La exportación no está cifrada. Cualquiera con el archivo puede leer estos mensajes.',
    ),
    confirmLabel: tr(context, 'Export', 'Exportar'),
  );
  if (!ok) return;
  final msgs = await _allMessages(ref, c.id);
  final text = exportConversation(
    c,
    msgs,
    _memberNames(ref),
    format,
    extras: ref.read(messageExtrasProvider),
  );
  final ext = switch (format) {
    ChatExportFormat.json => 'json',
    ChatExportFormat.text => 'txt',
    ChatExportFormat.markdown => 'md',
    ChatExportFormat.html => 'html',
  };
  final dir = await getTemporaryDirectory();
  final safe = (c.title ?? 'conversation').replaceAll(
    RegExp(r'[^\w\- ]+'),
    '_',
  );
  final f = File(p.join(dir.path, 'prism-chat-$safe.$ext'));
  await f.writeAsString(text);
  await SharePlus.instance.share(
    ShareParams(files: [XFile(f.path)], subject: c.title),
  );
}

// ── Search filters ───────────────────────────────────────────────────────────

String _attachmentLabel(BuildContext context, AttachmentFilter a) =>
    switch (a) {
      AttachmentFilter.any => tr(context, 'Any', 'Cualquiera'),
      AttachmentFilter.image => tr(context, 'Images', 'Imágenes'),
      AttachmentFilter.video => tr(context, 'Videos', 'Vídeos'),
      AttachmentFilter.audio => tr(context, 'Audio and voice', 'Audio y voz'),
      AttachmentFilter.document => tr(context, 'Documents', 'Documentos'),
      AttachmentFilter.gif => 'GIF',
      AttachmentFilter.sticker => tr(context, 'Stickers', 'Stickers'),
      AttachmentFilter.link => tr(context, 'Links', 'Enlaces'),
    };

/// Short labels for the active filters, shown as chips under the search bar.
List<String> describeSearchFilter(
  BuildContext context,
  WidgetRef ref,
  ChatSearchFilter f,
) {
  final names = _memberNames(ref);
  final convs = ref.read(conversationMapProvider);
  final es = tr(context, 'en', 'es') == 'es';
  String day(DateTime d) => _fmt(d).substring(0, 10);
  return [
    for (final a in f.authorIds) names[a] ?? '—',
    if (f.conversationId != null)
      convs[f.conversationId] == null
          ? tr(context, 'Conversation', 'Conversación')
          : conversationLabel(convs[f.conversationId]!, names, es: es),
    if (f.from != null) '${tr(context, 'From', 'Desde')} ${day(f.from!)}',
    if (f.to != null) '${tr(context, 'To', 'Hasta')} ${day(f.to!)}',
    if (f.attachment != AttachmentFilter.any)
      _attachmentLabel(context, f.attachment),
    if (f.pinned) tr(context, 'Pinned', 'Fijados'),
    if (f.saved) tr(context, 'Saved', 'Guardados'),
    if (f.edited) tr(context, 'Edited', 'Editados'),
    if (f.hasLink) tr(context, 'Has link', 'Con enlace'),
    if (f.voice) tr(context, 'Voice', 'Voz'),
    if (f.emoji != null) plainCustomEmoji(f.emoji!),
    if (f.mentionsOf != null)
      '@${names[f.mentionsOf] ?? tr(context, 'someone', 'alguien')}',
  ];
}

/// Sheet for structured search filters; applies on close.
Future<void> showChatSearchFilters(BuildContext context, WidgetRef ref) async {
  var f = ref.read(chatSearchFilterProvider);
  final members = ref.read(activeMemberListProvider).value ?? const <Member>[];
  final names = _memberNames(ref);
  final convs = ref.read(conversationsProvider).value ?? const <Conversation>[];
  final es = tr(context, 'en', 'es') == 'es';

  Future<DateTime?> pickDay(BuildContext ctx, DateTime? initial) =>
      showPrismDatePicker(
        context: ctx,
        initialDate: initial ?? DateTime.now(),
        firstDate: DateTime(2000),
        lastDate: DateTime.now().add(const Duration(days: 1)),
      );

  await PrismSheet.show<void>(
    context: context,
    title: tr(context, 'Search filters', 'Filtros de búsqueda'),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        void update(ChatSearchFilter n) {
          set(() => f = n);
          ref.read(chatSearchFilterProvider.notifier).set(n);
        }

        return ListView(
          shrinkWrap: true,
          children: [
            PrismSelect<String>(
              labelText: tr(ctx, 'Sent by', 'Enviado por'),
              value: f.authorIds.isEmpty ? '' : f.authorIds.first,
              items: [
                PrismSelectItem(
                  value: '',
                  label: tr(ctx, 'Anyone', 'Cualquiera'),
                ),
                for (final m in members)
                  PrismSelectItem(value: m.id, label: m.name),
              ],
              onChanged: (v) => update(
                f.copyWith(authorIds: v == null || v.isEmpty ? {} : {v}),
              ),
            ),
            const SizedBox(height: 12),
            PrismSelect<String>(
              labelText: tr(ctx, 'Conversation', 'Conversación'),
              value: f.conversationId ?? '',
              items: [
                PrismSelectItem(value: '', label: tr(ctx, 'All', 'Todas')),
                for (final c in convs)
                  PrismSelectItem(
                    value: c.id,
                    label: conversationLabel(c, names, es: es),
                  ),
              ],
              onChanged: (v) => update(
                f.copyWith(conversationId: v == null || v.isEmpty ? null : v),
              ),
            ),
            const SizedBox(height: 12),
            PrismSelect<String>(
              labelText: tr(ctx, 'Mentions', 'Menciones'),
              value: f.mentionsOf ?? '',
              items: [
                PrismSelectItem(value: '', label: tr(ctx, 'Any', 'Cualquiera')),
                for (final m in members)
                  PrismSelectItem(value: m.id, label: '@${m.name}'),
              ],
              onChanged: (v) => update(
                f.copyWith(mentionsOf: v == null || v.isEmpty ? null : v),
              ),
            ),
            const SizedBox(height: 12),
            PrismSelect<AttachmentFilter>(
              labelText: tr(ctx, 'Contains', 'Contiene'),
              value: f.attachment,
              items: [
                for (final a in AttachmentFilter.values)
                  PrismSelectItem(value: a, label: _attachmentLabel(ctx, a)),
              ],
              onChanged: (v) =>
                  update(f.copyWith(attachment: v ?? AttachmentFilter.any)),
            ),
            const SizedBox(height: 8),
            PrismListRow(
              leading: const Icon(Icons.event),
              title: Text(tr(ctx, 'From date', 'Desde')),
              subtitle: Text(
                f.from == null
                    ? tr(ctx, 'Any', 'Cualquiera')
                    : _fmt(f.from!).substring(0, 10),
              ),
              trailing: f.from == null
                  ? null
                  : PrismIconButton(
                      icon: Icons.close,
                      tooltip: tr(ctx, 'Clear', 'Quitar'),
                      onPressed: () => update(f.copyWith(from: null)),
                    ),
              onTap: () async {
                final d = await pickDay(ctx, f.from);
                if (d != null) update(f.copyWith(from: d));
              },
            ),
            PrismListRow(
              leading: const Icon(Icons.event_available),
              title: Text(tr(ctx, 'To date', 'Hasta')),
              subtitle: Text(
                f.to == null
                    ? tr(ctx, 'Any', 'Cualquiera')
                    : _fmt(f.to!).substring(0, 10),
              ),
              trailing: f.to == null
                  ? null
                  : PrismIconButton(
                      icon: Icons.close,
                      tooltip: tr(ctx, 'Clear', 'Quitar'),
                      onPressed: () => update(f.copyWith(to: null)),
                    ),
              onTap: () async {
                final d = await pickDay(ctx, f.to);
                if (d != null) {
                  update(
                    f.copyWith(
                      to: DateTime(d.year, d.month, d.day, 23, 59, 59),
                    ),
                  );
                }
              },
            ),
            PrismSwitchRow(
              title: tr(ctx, 'Pinned only', 'Solo fijados'),
              value: f.pinned,
              onChanged: (v) => update(f.copyWith(pinned: v)),
            ),
            PrismSwitchRow(
              title: tr(ctx, 'Saved only', 'Solo guardados'),
              value: f.saved,
              onChanged: (v) => update(f.copyWith(saved: v)),
            ),
            PrismSwitchRow(
              title: tr(ctx, 'Edited only', 'Solo editados'),
              value: f.edited,
              onChanged: (v) => update(f.copyWith(edited: v)),
            ),
            PrismSwitchRow(
              title: tr(ctx, 'Has a link', 'Con enlace'),
              value: f.hasLink,
              onChanged: (v) => update(f.copyWith(hasLink: v)),
            ),
            PrismSwitchRow(
              title: tr(ctx, 'Voice messages', 'Mensajes de voz'),
              value: f.voice,
              onChanged: (v) => update(f.copyWith(voice: v)),
            ),
            const SizedBox(height: 12),
            PrismButton(
              label: tr(ctx, 'Reset', 'Restablecer'),
              tone: PrismButtonTone.subtle,
              onPressed: () => update(const ChatSearchFilter()),
            ),
          ],
        );
      },
    ),
  );
}

// ── Saved messages & chat storage pages (from Chat settings) ─────────────────

/// Saved, pinned, bookmarked and disappearing messages across every chat the
/// current viewer can see.
class SavedMessagesScreen extends ConsumerStatefulWidget {
  const SavedMessagesScreen({super.key});
  @override
  ConsumerState<SavedMessagesScreen> createState() =>
      _SavedMessagesScreenState();
}

class _SavedMessagesScreenState extends ConsumerState<SavedMessagesScreen> {
  String _tab = 'saved';
  Future<List<(MessageExtras, ChatMessage, Conversation)>>? _load;

  Future<List<(MessageExtras, ChatMessage, Conversation)>> _fetch() async {
    final repo = ref.read(chatMessageRepositoryProvider);
    final convs = ref.read(conversationMapProvider);
    final speakingAs = ref.read(speakingAsProvider);
    final viewer = ref.read(currentChatViewerProvider);
    final out = <(MessageExtras, ChatMessage, Conversation)>[];
    for (final x in ref.read(messageExtrasProvider).values) {
      final c = convs[x.conversationId];
      if (c == null) continue;
      final perms = conversationPermissionsForViewer(
        c,
        speakingAsMemberId: speakingAs,
        speakingAsMember: viewer,
      );
      if (!perms.canView) continue;
      final m = await repo.getMessageById(x.messageId);
      if (m != null) out.add((x, m, c));
    }
    out.sort((a, b) => b.$2.timestamp.compareTo(a.$2.timestamp));
    return out;
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(messageExtrasProvider);
    _load = _fetch();
    final names = _memberNames(ref);
    final es = tr(context, 'en', 'es') == 'es';
    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: tr(context, 'Saved messages', 'Mensajes guardados'),
        showBackButton: true,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: PrismSegmentedControl<String>(
              segments: [
                PrismSegment(
                  value: 'saved',
                  label: tr(context, 'Saved', 'Guardados'),
                ),
                PrismSegment(
                  value: 'pinned',
                  label: tr(context, 'Pinned', 'Fijados'),
                ),
                PrismSegment(
                  value: 'marks',
                  label: tr(context, 'Bookmarks', 'Marcadores'),
                ),
                PrismSegment(
                  value: 'expiring',
                  label: tr(context, 'Timed', 'Temporales'),
                ),
              ],
              selected: _tab,
              onChanged: (v) => setState(() => _tab = v),
            ),
          ),
          Expanded(
            child: SectionSwitcher(
              id: _tab,
              child: FutureBuilder(
                future: _load,
                builder: (context, snap) {
                  if (!snap.hasData) return const PrismLoadingState();
                  final rows = [
                    for (final r in snap.data!)
                      if (switch (_tab) {
                        'saved' => r.$1.saved,
                        'pinned' => r.$1.pinned,
                        'marks' => r.$1.bookmark != null,
                        _ => r.$1.expiresAt != null,
                      })
                        r,
                  ];
                  if (rows.isEmpty) {
                    return EmptyState(
                      icon: const Icon(Icons.bookmark_outline),
                      title: tr(
                        context,
                        'Nothing here yet',
                        'Nada por aquí aún',
                      ),
                      subtitle: tr(
                        context,
                        'Long-press a message and choose More… to save, pin, bookmark or time it.',
                        'Mantén pulsado un mensaje y elige Más… para guardarlo, fijarlo, marcarlo o programarlo.',
                      ),
                    );
                  }
                  return ListView(
                    padding: EdgeInsets.only(
                      bottom: NavBarInset.of(context) + 16,
                    ),
                    children: [
                      for (final (x, m, c) in rows)
                        PrismListRow(
                          title: Text(
                            '${names[m.authorId] ?? '—'} · ${conversationLabel(c, names, es: es)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            [
                              if (_tab == 'marks') x.bookmark!,
                              if (_tab == 'expiring')
                                '${tr(context, 'Deletes', 'Se elimina')} ${_fmt(x.expiresAt!)}',
                              plainCustomEmoji(m.content),
                            ].join(' · '),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          showChevron: true,
                          onTap: () => openChatConversation(
                            context,
                            ref,
                            conversationId: c.id,
                            messageId: m.id,
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// How much space chats use, per conversation, plus export of everything.
class ChatStorageScreen extends ConsumerStatefulWidget {
  const ChatStorageScreen({super.key});
  @override
  ConsumerState<ChatStorageScreen> createState() => _ChatStorageScreenState();
}

class _ChatStorageScreenState extends ConsumerState<ChatStorageScreen> {
  late final Future<_ChatUsage> _usage = _measure();

  Future<_ChatUsage> _measure() async {
    final msgs = await ref.read(chatMessageRepositoryProvider).getAllMessages();
    final media = await ref
        .read(mediaAttachmentRepositoryProvider)
        .watchAllChatMedia()
        .first;
    final convOf = {for (final m in msgs) m.id: m.conversationId};
    final perConv = <String, (int, int, int)>{}; // messages, attachments, bytes
    for (final m in msgs) {
      final v = perConv[m.conversationId] ?? (0, 0, 0);
      perConv[m.conversationId] = (v.$1 + 1, v.$2, v.$3 + m.content.length);
    }
    final byType = <String, int>{};
    for (final a in media) {
      byType[a.mediaType] = (byType[a.mediaType] ?? 0) + a.sizeBytes;
      final cid = convOf[a.messageId];
      if (cid == null) continue;
      final v = perConv[cid] ?? (0, 0, 0);
      perConv[cid] = (v.$1, v.$2 + 1, v.$3 + a.sizeBytes);
    }
    return _ChatUsage(msgs.length, media.length, byType, perConv);
  }

  Future<void> _exportAll() async {
    final ok = await PrismDialog.confirm(
      context: context,
      title: tr(context, 'Export all chats?', '¿Exportar todos los chats?'),
      message: tr(
        context,
        'Creates one unencrypted JSON file with every conversation you can view. Anyone with the file can read it.',
        'Crea un archivo JSON sin cifrar con todas las conversaciones que puedes ver. Cualquiera con el archivo puede leerlo.',
      ),
      confirmLabel: tr(context, 'Export', 'Exportar'),
    );
    if (!ok || !mounted) return;
    final speakingAs = ref.read(speakingAsProvider);
    final viewer = ref.read(currentChatViewerProvider);
    final names = _memberNames(ref);
    final extras = ref.read(messageExtrasProvider);
    final parts = <String>[];
    for (final c
        in ref.read(conversationsProvider).value ?? const <Conversation>[]) {
      final perms = conversationPermissionsForViewer(
        c,
        speakingAsMemberId: speakingAs,
        speakingAsMember: viewer,
      );
      if (!perms.canView) continue;
      final msgs = await _allMessages(ref, c.id);
      parts.add(
        exportConversation(
          c,
          msgs,
          names,
          ChatExportFormat.json,
          extras: extras,
        ),
      );
    }
    final dir = await getTemporaryDirectory();
    final f = File(
      p.join(
        dir.path,
        'prism-chats-${DateTime.now().millisecondsSinceEpoch}.json',
      ),
    );
    await f.writeAsString(
      '{"format":"prism-conversations","version":1,"conversations":[${parts.join(',')}]}',
    );
    await SharePlus.instance.share(ShareParams(files: [XFile(f.path)]));
  }

  @override
  Widget build(BuildContext context) {
    final names = _memberNames(ref);
    final convs = ref.watch(conversationMapProvider);
    final es = tr(context, 'en', 'es') == 'es';
    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: tr(
          context,
          'Chat storage & data',
          'Almacenamiento y datos del chat',
        ),
        showBackButton: true,
      ),
      body: FutureBuilder<_ChatUsage>(
        future: _usage,
        builder: (context, snap) {
          if (!snap.hasData) return const PrismLoadingState();
          final u = snap.data!;
          final total = u.byType.values.fold<int>(0, (a, b) => a + b);
          final rows = u.perConv.entries.toList()
            ..sort((a, b) => b.value.$3.compareTo(a.value.$3));
          return ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              8,
              16,
              NavBarInset.of(context) + 16,
            ),
            children: [
              PrismListRow(
                leading: const Icon(Icons.chat_bubble_outline),
                title: Text(tr(context, 'Messages', 'Mensajes')),
                trailing: Text('${u.messages}'),
              ),
              PrismListRow(
                leading: const Icon(Icons.attach_file),
                title: Text(tr(context, 'Attachments', 'Adjuntos')),
                subtitle: Text(
                  u.byType.entries
                      .map((e) => '${e.key} ${_size(e.value)}')
                      .join(' · '),
                ),
                trailing: Text(_size(total)),
              ),
              const SizedBox(height: 12),
              Text(
                tr(context, 'By conversation', 'Por conversación'),
                style: Theme.of(context).textTheme.titleSmall,
              ),
              for (final e in rows)
                if (convs[e.key] case final c?)
                  PrismListRow(
                    dense: true,
                    title: Text(conversationLabel(c, names, es: es)),
                    subtitle: Text(
                      '${e.value.$1} ${tr(context, 'messages', 'mensajes')} · '
                      '${e.value.$2} ${tr(context, 'attachments', 'adjuntos')}',
                    ),
                    trailing: Text(_size(e.value.$3)),
                    onTap: () => exportConversationFlow(context, ref, c),
                  ),
              const SizedBox(height: 16),
              PrismButton(
                label: tr(
                  context,
                  'Export all chats (JSON)',
                  'Exportar todos los chats (JSON)',
                ),
                icon: Icons.ios_share,
                tone: PrismButtonTone.outlined,
                onPressed: _exportAll,
              ),
              const SizedBox(height: 8),
              Text(
                tr(
                  context,
                  'Tap a conversation to export just that one. Attachments stay encrypted on this device and are not included in exports.',
                  'Toca una conversación para exportar solo esa. Los adjuntos siguen cifrados en este dispositivo y no se incluyen.',
                ),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ChatUsage {
  const _ChatUsage(this.messages, this.attachments, this.byType, this.perConv);
  final int messages;
  final int attachments;
  final Map<String, int> byType;
  final Map<String, (int, int, int)> perConv;
}
