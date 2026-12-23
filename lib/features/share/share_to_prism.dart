import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'package:prism_plurality/core/router/app_router.dart'
    show appRootNavigatorKey;
import 'package:prism_plurality/domain/models/conversation.dart';
import 'package:prism_plurality/features/boards/providers/board_posts_providers.dart';
import 'package:prism_plurality/features/chat/providers/chat_providers.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/journal/jx/jx_data.dart';
import 'package:prism_plurality/features/social/models/social.dart';
import 'package:prism_plurality/features/social/services/social_actions.dart';
import 'package:prism_plurality/shared/social_embed/social_embed_card.dart';
import 'package:prism_plurality/shared/social_embed/social_link.dart';
import 'package:prism_plurality/shared/social_embed/social_link_service.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/member_dropdown.dart';

/// Where a shared link can be posted.
enum ShareDestination { board, journal, story, blog, chat }

/// The text saved with a shared link: the caption, then the link on its
/// own line (where every Prism surface turns it into a playable card).
String sharedBody(String caption, String url) {
  final c = caption.trim();
  return c.isEmpty ? url : '$c\n\n$url';
}

/// Posts a shared [url] as [author] to [dest]. Returns a short "Posted to
/// …" description.
Future<void> postSharedLink(
  WidgetRef ref, {
  required ShareDestination dest,
  required String url,
  required String author,
  String caption = '',
  String? title,
  String? boardFor,
  String? conversationId,
}) async {
  final body = sharedBody(caption, url);
  switch (dest) {
    case ShareDestination.board:
      await ref
          .read(memberBoardPostNotifierProvider.notifier)
          .createPost(
            targetMemberId: boardFor,
            authorId: author,
            audience: 'public',
            title: title,
            body: body,
          );
    case ShareDestination.journal:
      await ref
          .read(jxActionsProvider)
          .createEntry(title: title ?? '', body: body, authors: [author]);
    case ShareDestination.story:
      await ref
          .read(socialActionsProvider)
          .postStory(
            actor: author,
            slides: [
              StorySlide(
                link: url,
                text: caption.trim(),
                align: 'top',
                textSize: 22,
                background: 0xFF3B1E6E,
                background2: 0xFFB04A8C,
                durationMs: 15000,
              ),
            ],
          );
    case ShareDestination.blog:
      await ref
          .read(socialActionsProvider)
          .createPost(actor: author, title: title ?? '', body: body);
    case ShareDestination.chat:
      if (conversationId == null) throw StateError('Pick a chat first');
      await ref
          .read(chatNotifierProvider.notifier)
          .sendMessage(
            conversationId: conversationId,
            content: body,
            authorId: author,
          );
  }
}

/// Opens the "Share to Prism" sheet for whatever was shared ([text] holds
/// the link, usually with some words around it).
Future<void> showShareToPrism(
  BuildContext context, {
  required String text,
  String? subject,
}) async {
  final url = firstLink(text) ?? (subject == null ? null : firstLink(subject));
  if (url == null) {
    PrismToast.show(
      context,
      message: tr(
        context,
        'There was no link in what was shared.',
        'No había ningún enlace en lo compartido.',
      ),
    );
    return;
  }
  // Words shared along with the link become the starting caption, minus the
  // link itself and boilerplate like "Check out this video".
  var words = text.replaceAll(url, '').trim();
  if (RegExp(
    r'^(check out|watch|look at|see)\b.{0,40}$',
    caseSensitive: false,
  ).hasMatch(words))
    words = '';
  await PrismSheet.showFullScreen<void>(
    context: context,
    builder: (_, scroll) =>
        ShareToPrismSheet(url: url, caption: words, scroll: scroll),
  );
}

class ShareToPrismSheet extends ConsumerStatefulWidget {
  const ShareToPrismSheet({
    super.key,
    required this.url,
    this.caption = '',
    this.scroll,
  });

  final String url;
  final String caption;
  final ScrollController? scroll;

  @override
  ConsumerState<ShareToPrismSheet> createState() => _ShareToPrismSheetState();
}

class _ShareToPrismSheetState extends ConsumerState<ShareToPrismSheet> {
  late final TextEditingController _caption = TextEditingController(
    text: widget.caption,
  );
  ShareDestination _dest = ShareDestination.board;
  String? _author;
  String? _boardFor;
  String? _chat;
  bool _busy = false;

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  String _destLabel(ShareDestination d) => switch (d) {
    ShareDestination.board => tr(context, 'Board', 'Tablero'),
    ShareDestination.journal => tr(context, 'Journal', 'Diario'),
    ShareDestination.story => tr(context, 'Story', 'Historia'),
    ShareDestination.blog => tr(context, 'Blog post', 'Entrada de blog'),
    ShareDestination.chat => tr(context, 'Chat', 'Chat'),
  };

  IconData _destIcon(ShareDestination d) => switch (d) {
    ShareDestination.board => PhosphorIcons.pushPin(),
    ShareDestination.journal => PhosphorIcons.bookOpenText(),
    ShareDestination.story => PhosphorIcons.circleDashed(),
    ShareDestination.blog => PhosphorIcons.article(),
    ShareDestination.chat => PhosphorIcons.chatsCircle(),
  };

  String _chatName(Conversation c) {
    if (c.title != null && c.title!.trim().isNotEmpty)
      return '${c.emoji ?? '💬'} ${c.title!.trim()}';
    return tr(context, '💬 Untitled chat', '💬 Chat sin título');
  }

  Future<void> _post() async {
    final author = _author ?? ref.read(currentFronterProvider).value?.id;
    if (author == null) {
      PrismToast.show(
        context,
        message: tr(context, 'Choose who is posting.', 'Elige quién publica.'),
      );
      return;
    }
    if (_dest == ShareDestination.chat && _chat == null) {
      PrismToast.show(
        context,
        message: tr(context, 'Choose a chat.', 'Elige un chat.'),
      );
      return;
    }
    setState(() => _busy = true);
    final info = ref.read(resolvedLinkProvider(widget.url)).value?.info;
    final where = _destLabel(_dest);
    try {
      await postSharedLink(
        ref,
        dest: _dest,
        url: widget.url,
        author: author,
        caption: _caption.text,
        title: _dest == ShareDestination.journal ? info?.title : null,
        boardFor: _boardFor,
        conversationId: _chat,
      );
      if (!mounted) return;
      PrismToast.success(
        context,
        message: tr(context, 'Posted to $where', 'Publicado en $where'),
      );
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      PrismToast.error(
        context,
        message: tr(
          context,
          'Couldn’t post that. Try again.',
          'No se pudo publicar. Inténtalo de nuevo.',
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fronter = ref.watch(currentFronterProvider).value?.id;
    final author = _author ?? fronter;
    final chats = [
      for (final c
          in ref.watch(conversationsProvider).value ?? const <Conversation>[])
        if (!c.archivedForEveryone) c,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  tr(context, 'Share to Prism', 'Compartir en Prism'),
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              PrismIconButton(
                icon: PhosphorIcons.x(),
                tooltip: tr(context, 'Cancel', 'Cancelar'),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            controller: widget.scroll,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            children: [
              SocialEmbedCard(url: widget.url, maxPlayerHeight: 440),
              const SizedBox(height: 16),
              MemberDropdown.single(
                value: author,
                onChanged: (v) => setState(() => _author = v),
                label: tr(context, 'Posting as', 'Publicar como'),
                notes: {
                  ?fronter: tr(context, 'Fronting now', 'Al frente ahora'),
                },
              ),
              const SizedBox(height: 12),
              PrismTextField(
                controller: _caption,
                labelText: tr(
                  context,
                  'Say something (optional)',
                  'Di algo (opcional)',
                ),
                minLines: 1,
                maxLines: 5,
              ),
              const SizedBox(height: 16),
              Text(
                tr(context, 'Post it to', 'Publicar en'),
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final d in ShareDestination.values)
                    PrismChip(
                      label: _destLabel(d),
                      avatar: Icon(_destIcon(d), size: 16),
                      selected: _dest == d,
                      onTap: () => setState(() => _dest = d),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              if (_dest == ShareDestination.board)
                MemberDropdown.single(
                  value: _boardFor,
                  onChanged: (v) => setState(() => _boardFor = v),
                  label: tr(context, 'Whose board', 'Tablero de quién'),
                  noneLabel: tr(
                    context,
                    'Everyone (shared board)',
                    'Todos (tablero compartido)',
                  ),
                ),
              if (_dest == ShareDestination.chat)
                chats.isEmpty
                    ? Text(
                        tr(
                          context,
                          'There are no chats yet.',
                          'Todavía no hay chats.',
                        ),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      )
                    : PrismSelect<String>(
                        labelText: tr(context, 'Which chat', 'Qué chat'),
                        value: _chat,
                        items: [
                          for (final c in chats)
                            PrismSelectItem(value: c.id, label: _chatName(c)),
                        ],
                        onChanged: (v) => setState(() => _chat = v),
                      ),
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  switch (_dest) {
                    ShareDestination.board => tr(
                      context,
                      'A post on the board, with the video right in it.',
                      'Una publicación en el tablero, con el video dentro.',
                    ),
                    ShareDestination.journal => tr(
                      context,
                      'A new journal entry you can keep writing in.',
                      'Una nueva entrada de diario para seguir escribiendo.',
                    ),
                    ShareDestination.story => tr(
                      context,
                      'A story slide that plays it; the story pauses while it plays.',
                      'Una historia que lo reproduce; se pausa mientras suena.',
                    ),
                    ShareDestination.blog => tr(
                      context,
                      'A post on the alter’s blog and the system feed.',
                      'Una entrada en el blog del alter y el feed del sistema.',
                    ),
                    ShareDestination.chat => tr(
                      context,
                      'A message in the chat, playable in the conversation.',
                      'Un mensaje en el chat, reproducible en la conversación.',
                    ),
                  },
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: PrismButton(
              label: tr(
                context,
                'Post to ${_destLabel(_dest)}',
                'Publicar en ${_destLabel(_dest)}',
              ),
              icon: PhosphorIcons.paperPlaneTilt(),
              tone: PrismButtonTone.filled,
              expanded: true,
              isLoading: _busy,
              enabled: !_busy && author != null,
              onPressed: _post,
            ),
          ),
        ),
      ],
    );
  }
}

/// Things other apps share into Prism (Android's share menu).
class ShareIntake {
  ShareIntake._();

  static const _channel = MethodChannel('com.prismplural.prism/share');

  static bool get supported => !kIsWeb && Platform.isAndroid;

  /// Reads one shared item from the platform's message.
  static ({String text, String? subject})? read(Object? args) {
    if (args is! Map) return null;
    final text = args['text'];
    final subject = args['subject'];
    if (text is! String || text.trim().isEmpty) return null;
    return (text: text, subject: subject is String ? subject : null);
  }
}

/// Keep alive from the app root: shows the "Share to Prism" sheet when
/// something is shared into Prism.
final shareIntakeListenerProvider = Provider<void>((ref) {
  if (!ShareIntake.supported) return;
  Future<void> present(({String text, String? subject}) s) async {
    // Wait (briefly) for the app's screens to be ready.
    for (var i = 0; i < 40; i++) {
      final ctx = appRootNavigatorKey.currentContext;
      if (ctx != null && ctx.mounted) {
        await showShareToPrism(ctx, text: s.text, subject: s.subject);
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
  }

  ShareIntake._channel.setMethodCallHandler((call) async {
    if (call.method == 'shared') {
      final s = ShareIntake.read(call.arguments);
      if (s != null) unawaited(present(s));
    }
    return null;
  });
  unawaited(() async {
    try {
      final s = ShareIntake.read(
        await ShareIntake._channel.invokeMethod<Object?>('take'),
      );
      if (s != null) await present(s);
    } catch (_) {}
  }());
});
