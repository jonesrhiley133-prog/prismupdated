import 'dart:convert';

import 'package:prism_plurality/features/chat/providers/klipy_providers.dart';
import 'package:prism_plurality/features/chat/widgets/gif_picker_sheet.dart';
import 'package:prism_plurality/features/chat/widgets/media/gif_bubble.dart';
import 'package:prism_plurality/features/polls/hub/poll_card.dart';
import 'package:prism_plurality/features/polls/hub/poll_data.dart';
import 'package:prism_plurality/features/polls/hub/poll_model.dart';
import 'package:prism_plurality/features/polls/hub/poll_widgets.dart';
import 'package:prism_plurality/features/polls/providers/poll_providers.dart';
import 'package:prism_plurality/features/scrapbook/scrap_sticker_picker.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Whether [me] may post in [p]'s discussion, and why not.
({bool ok, String? reason}) canComment(BuildContext context, PollView p, String? me, AudienceContext audience, DateTime now) {
  if (!p.meta.discussion) return (ok: false, reason: tr(context, 'Discussion is turned off for this poll.', 'El debate está desactivado.'));
  if (p.meta.lockOnClose && p.isFinished(now)) return (ok: false, reason: tr(context, 'Discussion closed with the poll.', 'El debate se cerró con la encuesta.'));
  if (me == null) return (ok: false, reason: tr(context, 'Add a headmate to join in.', 'Añade un headmate para participar.'));
  switch (p.meta.commentAccess) {
    case 'voters':
      if (!memberHasVoted(p, me)) return (ok: false, reason: tr(context, 'Only people who voted can comment.', 'Solo comenta quien votó.'));
    case 'eligible':
      if (!canVote(p, audience, me)) return (ok: false, reason: tr(context, 'Only people who can vote can comment.', 'Solo comenta quien puede votar.'));
  }
  return (ok: true, reason: null);
}

/// The discussion thread for a poll.
class PollDiscussion extends ConsumerStatefulWidget {
  const PollDiscussion({super.key, required this.pollId});
  final String pollId;
  @override
  ConsumerState<PollDiscussion> createState() => _PollDiscussionState();
}

class _PollDiscussionState extends ConsumerState<PollDiscussion> {
  String _sort = 'oldest';
  TrackerRecord? _replyTo;
  TrackerRecord? _quote;
  TrackerRecord? _editing;
  String? _option;
  String? _image;
  Map<String, Object?>? _gif;
  StickerChoice? _sticker;
  bool _anon = false;
  bool _busy = false;
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _reset() {
    _text.clear();
    _replyTo = null;
    _quote = null;
    _editing = null;
    _option = null;
    _image = null;
    _gif = null;
    _sticker = null;
  }

  Future<void> _send(PollView p, String me) async {
    final text = _text.text.trim();
    if (text.isEmpty && _image == null && _gif == null && _sticker == null) return;
    setState(() => _busy = true);
    final a = ref.read(pollActionsProvider);
    try {
      if (_editing != null) {
        await a.editComment(_editing!, text);
      } else {
        await a.addComment(
          p,
          text: text,
          author: me,
          replyTo: _replyTo == null ? null : (_replyTo!.str('replyTo') ?? _replyTo!.id),
          quote: _quote?.id,
          optionRef: _option,
          image: _image,
          gif: _gif == null ? null : jsonEncode(_gif),
          sticker: _sticker?.id,
          stickerMedia: _sticker?.media,
          anonymous: _anon,
        );
      }
      setState(_reset);
    } catch (e) {
      if (mounted) PrismToast.error(context, message: '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _mention() async {
    final ids = await pickPollMembers(context, ref, title: tr(context, 'Mention', 'Mencionar'), single: true);
    final id = ids?.firstOrNull;
    if (id == null) return;
    final t = _text.text;
    final sel = _text.selection.isValid ? _text.selection.baseOffset : t.length;
    final insert = '@[$id] ';
    _text.value = TextEditingValue(text: t.replaceRange(sel, sel, insert), selection: TextSelection.collapsed(offset: sel + insert.length));
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(pollViewProvider(widget.pollId));
    if (p == null) return const SizedBox.shrink();
    final me = ref.watch(pollIdentityProvider);
    final now = pollNow(ref);
    final access = canComment(context, p, me, ref.watch(audienceContextProvider), now);
    final all = [for (final c in ref.watch(pollCommentsProvider)) if (c.parentId == p.id) c];
    final roots = [for (final c in all) if (c.str('replyTo') == null) c];
    int score(TrackerRecord c) => (c.fields['reactions'] as Map? ?? const {}).values.fold<int>(0, (s, l) => s + ((l as List?)?.length ?? 0));
    roots.sort((a, b) {
      final pin = (b.flag('pinned') ? 1 : 0) - (a.flag('pinned') ? 1 : 0);
      if (pin != 0) return pin;
      return switch (_sort) {
        'newest' => b.createdAt.compareTo(a.createdAt),
        'top' => score(b).compareTo(score(a)),
        _ => a.createdAt.compareTo(b.createdAt),
      };
    });
    final replies = <String, List<TrackerRecord>>{};
    for (final c in all) {
      final r = c.str('replyTo');
      if (r != null) (replies[r] ??= []).add(c);
    }
    for (final l in replies.values) {
      l.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    }
    final byId = {for (final c in all) c.id: c};
    final creator = me != null && p.meta.creator == me;
    final theme = Theme.of(context);

    Widget item(TrackerRecord c, {bool reply = false}) => _CommentTile(
      poll: p,
      comment: c,
      quoted: byId[c.str('quote')],
      me: me,
      isCreator: creator,
      reply: reply,
      onReply: access.ok ? () => setState(() => _replyTo = c) : null,
      onQuote: access.ok ? () => setState(() => _quote = c) : null,
      onEdit: () => setState(() {
        _editing = c;
        _text.text = c.title;
      }),
    );

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(end: 6),
          child: Builder(builder: (context) {
            final n = all.where((c) => !c.flag('deleted')).length;
            return Text(tr(context, n == 1 ? '1 comment' : '$n comments', n == 1 ? '1 comentario' : '$n comentarios'), style: theme.textTheme.labelLarge);
          }),
        ),
        for (final (v, en, es) in [('oldest', 'Oldest', 'Antiguos'), ('newest', 'Newest', 'Recientes'), ('top', 'Most reactions', 'Más reacciones')])
          PrismChip(label: tr(context, en, es), selected: _sort == v, onTap: () => setState(() => _sort = v)),
      ]),
      const SizedBox(height: 10),
      if (access.ok && me != null) _composer(p, me) else if (access.reason != null) PrismSurface(padding: const EdgeInsets.all(12), child: Text(access.reason!)),
      const SizedBox(height: 12),
      if (roots.isEmpty) Padding(padding: const EdgeInsets.all(16), child: Text(tr(context, 'No comments yet.', 'Aún no hay comentarios.'), textAlign: TextAlign.center)),
      for (final c in roots) ...[
        item(c),
        for (final r in replies[c.id] ?? const <TrackerRecord>[]) Padding(padding: const EdgeInsets.only(left: 28), child: item(r, reply: true)),
      ],
    ]);
  }

  Widget _composer(PollView p, String me) {
    final theme = Theme.of(context);
    final anonAllowed = p.meta.anonComments || p.isAnonymous;
    final forcedAnon = p.isAnonymous;
    final member = ref.watch(pollMemberMapProvider)[me];
    final opt = p.options.where((o) => o.id == _option).firstOrNull;
    return PrismSurface(
      padding: const EdgeInsets.all(10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (_replyTo != null || _quote != null || _editing != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(children: [
              Icon(_editing != null ? PhosphorIcons.pencilSimple() : _quote != null ? PhosphorIcons.quotes() : PhosphorIcons.arrowBendUpLeft(), size: 16),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _editing != null
                      ? tr(context, 'Editing your comment', 'Editando tu comentario')
                      : _quote != null
                      ? tr(context, 'Quoting: ${mentionText(ref, _quote!.title)}', 'Citando: ${mentionText(ref, _quote!.title)}')
                      : tr(context, 'Replying', 'Respondiendo'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium,
                ),
              ),
              PrismIconButton(icon: PhosphorIcons.x(), size: 28, tooltip: tr(context, 'Cancel', 'Cancelar'), onPressed: () => setState(_reset)),
            ]),
          ),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          if (!forcedAnon && !_anon && member != null) ...[
            Tooltip(message: tr(context, 'Posting as ${pollMemberName(ref, member)}', 'Publicando como ${pollMemberName(ref, member)}'), child: PollAvatar(member: member, size: 28)),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: PrismTextField(
              controller: _text,
              hintText: forcedAnon || _anon ? tr(context, 'Comment anonymously…', 'Comenta de forma anónima…') : tr(context, 'Add to the discussion…', 'Participa en el debate…'),
              minLines: 1,
              maxLines: 6,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(width: 6),
          PrismIconButton(icon: PhosphorIcons.paperPlaneRight(), tooltip: tr(context, 'Send', 'Enviar'), enabled: !_busy, onPressed: () => _send(p, me)),
        ]),
        if (_editing == null) ...[
          const SizedBox(height: 6),
          Wrap(spacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: [
            PrismIconButton(icon: PhosphorIcons.at(), size: 34, tooltip: tr(context, 'Mention a headmate', 'Mencionar'), onPressed: _mention),
            if (p.spec.engine != PollEngine.single)
              PrismIconButton(
                icon: PhosphorIcons.listBullets(),
                size: 34,
                tooltip: tr(context, 'Refer to an option', 'Citar una opción'),
                onPressed: () async {
                  String? picked;
                  await showPollActionSheet(context, title: tr(context, 'Refer to an option', 'Citar una opción'), actions: [
                    for (final o in p.choices) PollAction(PhosphorIcons.listBullets(), optionLabel(context, p, o), () => picked = o.id),
                  ]);
                  if (picked != null) setState(() => _option = picked);
                },
              ),
            PrismIconButton(
              icon: PhosphorIcons.image(),
              size: 34,
              tooltip: tr(context, 'Add a picture', 'Añadir imagen'),
              onPressed: () async {
                final id = await PrismMedia.pickImage(ref);
                if (id != null) setState(() => _image = id);
              },
            ),
            PrismIconButton(
              icon: PhosphorIcons.gif(),
              size: 34,
              tooltip: tr(context, 'Add a GIF', 'Añadir GIF'),
              onPressed: () async {
                final g = await GifPickerSheet.show(context);
                if (g != null) setState(() => _gif = {'src': g.mp4Url, 'prev': g.previewUrl, 'w': g.width, 'h': g.height, 'd': g.contentDescription});
              },
            ),
            PrismIconButton(
              icon: PhosphorIcons.sticker(),
              size: 34,
              tooltip: tr(context, 'Add a sticker', 'Añadir sticker'),
              onPressed: () async {
                final s = await showScrapStickerPicker(context);
                if (s != null) setState(() => _sticker = s);
              },
            ),
            if (anonAllowed && !forcedAnon)
              PrismChip(label: tr(context, 'Anonymous', 'Anónimo'), avatar: Icon(PhosphorIcons.eyeSlash(), size: 14), selected: _anon, onTap: () => setState(() => _anon = !_anon)),
            if (!forcedAnon && !_anon)
              PrismChip(
                label: tr(context, 'Post as…', 'Publicar como…'),
                avatar: Icon(PhosphorIcons.userSwitch(), size: 14),
                selected: false,
                onTap: () async {
                  final ids = await pickPollMembers(context, ref, title: tr(context, 'Post as', 'Publicar como'), selected: [me], single: true);
                  final id = ids?.firstOrNull;
                  if (id != null) ref.read(votingAsProvider.notifier).setMember(id);
                },
              ),
          ]),
        ],
        if (opt != null || _image != null || _gif != null || _sticker != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(spacing: 6, runSpacing: 6, children: [
              if (opt != null) PrismChip(label: optionLabel(context, p, opt), avatar: Icon(PhosphorIcons.x(), size: 14), selected: true, onTap: () => setState(() => _option = null)),
              if (_image != null) PrismChip(label: tr(context, 'Picture', 'Imagen'), avatar: Icon(PhosphorIcons.x(), size: 14), selected: true, onTap: () => setState(() => _image = null)),
              if (_gif != null) PrismChip(label: 'GIF', avatar: Icon(PhosphorIcons.x(), size: 14), selected: true, onTap: () => setState(() => _gif = null)),
              if (_sticker != null) PrismChip(label: tr(context, 'Sticker', 'Sticker'), avatar: Icon(PhosphorIcons.x(), size: 14), selected: true, onTap: () => setState(() => _sticker = null)),
            ]),
          ),
        if (forcedAnon)
          Padding(padding: const EdgeInsets.only(top: 6), child: Text(tr(context, 'Comments here are always anonymous.', 'Aquí los comentarios siempre son anónimos.'), style: theme.textTheme.bodySmall)),
      ]),
    );
  }
}

/// Replaces `@[id]` with `@Name`.
String mentionText(WidgetRef ref, String text) {
  final names = ref.read(pollNamesProvider);
  return text.replaceAllMapped(RegExp(r'@\[([^\]]+)\]'), (m) => '@${names[m.group(1)] ?? '…'}');
}

class _CommentTile extends ConsumerWidget {
  const _CommentTile({
    required this.poll,
    required this.comment,
    required this.quoted,
    required this.me,
    required this.isCreator,
    required this.reply,
    required this.onReply,
    required this.onQuote,
    required this.onEdit,
  });
  final PollView poll;
  final TrackerRecord comment;
  final TrackerRecord? quoted;
  final String? me;
  final bool isCreator;
  final bool reply;
  final VoidCallback? onReply;
  final VoidCallback? onQuote;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = comment;
    final theme = Theme.of(context);
    final anon = c.flag('anon') || c.memberId == null;
    final author = anon ? null : ref.watch(pollMemberMapProvider)[c.memberId];
    final mine = !anon && c.memberId == me;
    final a = ref.read(pollActionsProvider);
    if (c.flag('deleted')) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(tr(context, 'Comment deleted', 'Comentario eliminado'), style: theme.textTheme.bodySmall?.copyWith(fontStyle: FontStyle.italic)),
      );
    }
    final reactions = {
      for (final e in (c.fields['reactions'] as Map? ?? const {}).entries) '${e.key}': [for (final x in (e.value as List? ?? const [])) '$x'],
    };
    final opt = poll.options.where((o) => o.id == c.str('option')).firstOrNull;
    final gif = () {
      final raw = c.str('gif');
      if (raw == null) return null;
      try {
        return Map<String, dynamic>.from(jsonDecode(raw) as Map);
      } catch (_) {
        return null;
      }
    }();
    final names = ref.watch(pollNamesProvider);
    final spans = <InlineSpan>[];
    var last = 0;
    for (final m in RegExp(r'@\[([^\]]+)\]').allMatches(c.title)) {
      spans.add(TextSpan(text: c.title.substring(last, m.start)));
      spans.add(TextSpan(text: '@${names[m.group(1)] ?? '…'}', style: TextStyle(color: theme.colorScheme.primary, fontWeight: FontWeight.w700)));
      last = m.end;
    }
    spans.add(TextSpan(text: c.title.substring(last)));

    void menu() => showPollActionSheet(context, title: tr(context, 'Comment', 'Comentario'), actions: [
      if (onReply != null) PollAction(PhosphorIcons.arrowBendUpLeft(), tr(context, 'Reply', 'Responder'), onReply!),
      if (onQuote != null) PollAction(PhosphorIcons.quotes(), tr(context, 'Quote', 'Citar'), onQuote!),
      if (mine) PollAction(PhosphorIcons.pencilSimple(), tr(context, 'Edit', 'Editar'), onEdit),
      if (isCreator) PollAction(PhosphorIcons.pushPin(), c.flag('pinned') ? tr(context, 'Unpin', 'Desfijar') : tr(context, 'Pin', 'Fijar'), () => a.pinComment(c, !c.flag('pinned'))),
      if (mine || isCreator)
        PollAction(PhosphorIcons.trash(), tr(context, 'Delete', 'Eliminar'), destructive: true, () async {
          if (await PrismDialog.confirm(context: context, title: tr(context, 'Delete this comment?', '¿Eliminar el comentario?'), confirmLabel: tr(context, 'Delete', 'Eliminar'), destructive: true)) await a.deleteComment(c);
        }),
    ]);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GestureDetector(
        onLongPress: menu,
        child: PrismSurface(
          padding: const EdgeInsets.all(12),
          borderColor: c.flag('pinned') ? theme.colorScheme.primary.withValues(alpha: 0.6) : null,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              if (author != null) PollAvatar(member: author, size: reply ? 22 : 26) else CircleAvatar(radius: reply ? 11 : 13, child: Icon(PhosphorIcons.maskHappy(), size: 14)),
              const SizedBox(width: 8),
              Expanded(
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(text: (author == null ? null : names[author.id]) ?? tr(context, 'Anonymous', 'Anónimo'), style: const TextStyle(fontWeight: FontWeight.w700)),
                    TextSpan(text: '  ${fmtDayTime(context, c.createdAt)}', style: theme.textTheme.labelSmall),
                    if (c.str('edited') != null) TextSpan(text: tr(context, ' · edited', ' · editado'), style: theme.textTheme.labelSmall),
                  ]),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (c.flag('pinned')) Icon(PhosphorIcons.pushPin(PhosphorIconsStyle.fill), size: 14, color: theme.colorScheme.primary),
              PrismIconButton(icon: PhosphorIcons.dotsThree(), size: 30, tooltip: tr(context, 'Comment actions', 'Acciones'), onPressed: menu),
            ]),
            if (quoted != null)
              Container(
                margin: const EdgeInsets.only(top: 6),
                padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
                decoration: BoxDecoration(border: Border(left: BorderSide(color: theme.colorScheme.primary, width: 3)), color: theme.colorScheme.onSurface.withValues(alpha: 0.04)),
                child: Text(quoted!.flag('deleted') ? tr(context, 'Comment deleted', 'Comentario eliminado') : mentionText(ref, quoted!.title), maxLines: 3, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
              ),
            if (opt != null) Padding(padding: const EdgeInsets.only(top: 6), child: PollChipLabel(label: optionLabel(context, poll, opt), icon: PhosphorIcons.listBullets())),
            if (c.title.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text.rich(TextSpan(children: spans))),
            if (c.str('image') != null)
              Padding(padding: const EdgeInsets.only(top: 6), child: ClipRRect(borderRadius: BorderRadius.circular(10), child: PrismMediaView(id: c.str('image')!, width: 220, height: 160))),
            if (gif != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: SizedBox(
                  width: 220,
                  child: GifBubble(
                    sourceUrl: '${gif['src']}',
                    previewUrl: '${gif['prev']}',
                    width: (gif['w'] as num?)?.toDouble(),
                    height: (gif['h'] as num?)?.toDouble(),
                    contentDescription: gif['d'] as String?,
                    gifEnabled: ref.watch(gifRenderingEnabledProvider),
                  ),
                ),
              ),
            if (c.str('sticker') != null) Padding(padding: const EdgeInsets.only(top: 6), child: SizedBox(width: 96, height: 96, child: ScrapStickerContent(id: c.str('sticker')!, media: c.str('stickerMedia')))),
            const SizedBox(height: 6),
            Wrap(spacing: 4, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              for (final e in pollReactionEmoji.take(5))
                InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: me == null ? null : () => a.reactComment(c, e, me!),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      color: reactions[e]?.contains(me) ?? false ? theme.colorScheme.primary.withValues(alpha: 0.18) : null,
                    ),
                    child: Text((reactions[e]?.length ?? 0) > 0 ? '$e ${reactions[e]!.length}' : e, style: theme.textTheme.labelMedium?.copyWith(color: (reactions[e]?.isEmpty ?? true) ? theme.colorScheme.onSurfaceVariant : null)),
                  ),
                ),
              if (onReply != null) PrismButton(label: tr(context, 'Reply', 'Responder'), density: PrismControlDensity.compact, onPressed: onReply!),
            ]),
          ]),
        ),
      ),
    );
  }
}
