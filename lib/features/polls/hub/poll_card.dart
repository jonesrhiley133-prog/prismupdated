import 'dart:async';

import 'package:go_router/go_router.dart';

import 'package:prism_plurality/core/router/app_routes.dart';
import 'package:prism_plurality/features/chat/providers/chat_providers.dart';
import 'package:prism_plurality/features/polls/hub/poll_data.dart';
import 'package:prism_plurality/features/polls/hub/poll_model.dart';
import 'package:prism_plurality/features/polls/hub/poll_results.dart';
import 'package:prism_plurality/features/polls/hub/poll_studio.dart';
import 'package:prism_plurality/features/polls/hub/poll_vote.dart';
import 'package:prism_plurality/features/polls/hub/poll_widgets.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

String categoryName(BuildContext context, PollCategory c) => tr(context, c.en, c.es);

/// A poll in the hub, drawn in any of the display modes.
class PollCard extends ConsumerWidget {
  const PollCard({super.key, required this.pollId, required this.layout});
  final String pollId;
  final PollLayout layout;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(pollViewProvider(pollId));
    if (p == null) return const SizedBox.shrink();
    final s = ref.watch(pollSettingsProvider);
    final now = pollNow(ref);
    final cats = ref.watch(pollCategoryListProvider);
    final cat = categoryById(cats, p.meta.category);
    final me = ref.watch(pollIdentityProvider);
    final theme = Theme.of(context);
    final fields = s.cardFields;
    bool show(String f) => fields.contains(f);
    final voted = memberHasVoted(p, me);
    final radius = pollRadius(s);
    final tint = s.useCategoryColors && cat != null ? Color(cat.color) : null;
    final pad = switch (s.cardSize) {
      'compact' => 10.0,
      'roomy' => 18.0,
      _ => 14.0,
    };

    void open() => context.push(AppRoutePaths.poll(p.id));
    void menu() => showPollMenu(context, ref, p);

    final status = show(CardField.status) ? PollStatusBadge(poll: p, now: now, style: s.statusStyle) : null;
    final title = Text(
      p.title,
      maxLines: layout == PollLayout.compact || layout == PollLayout.minimal ? 2 : 3,
      overflow: TextOverflow.ellipsis,
      style: (layout == PollLayout.compact || layout == PollLayout.minimal ? theme.textTheme.titleSmall : theme.textTheme.titleMedium)
          ?.copyWith(fontWeight: FontWeight.w700),
    );

    final meta = _metaLine(context, ref, p, s, now, cat, show, voted);
    final semantics = [
      p.title,
      statusLook(context, p, now).label,
      tr(context, '${p.voters.length} voted', '${p.voters.length} votos'),
      if (voted) tr(context, 'You voted', 'Ya votaste'),
    ].join('. ');

    Widget surface(Widget child) => Semantics(
      container: true,
      label: semantics,
      child: GestureDetector(
        onLongPress: menu,
        child: PrismSurface(
          padding: EdgeInsets.all(pad),
          borderRadius: radius,
          tone: s.cardBackground == 'accent' ? PrismSurfaceTone.accent : PrismSurfaceTone.subtle,
          accentColor: tint,
          fillColor: s.cardBackground == 'tinted' && tint != null ? tint.withValues(alpha: 0.07) : null,
          onTap: open,
          child: child,
        ),
      ),
    );

    final menuButton = PrismIconButton(icon: PhosphorIcons.dotsThreeVertical(), tooltip: tr(context, 'Poll actions', 'Acciones'), size: 34, onPressed: menu);

    switch (layout) {
      case PollLayout.minimal:
        return surface(Row(children: [
          Expanded(child: title),
          const SizedBox(width: 8),
          Text(
            voted ? tr(context, 'Voted', 'Votada') : statusLook(context, p, now).label,
            style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ]));
      case PollLayout.compact:
        return surface(Row(children: [
          if (s.showCovers && show(CardField.cover)) ...[PollCover(poll: p, category: cat, width: 44, height: 44, radius: radius * 0.6), const SizedBox(width: 12)],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              title,
              const SizedBox(height: 4),
              meta,
            ]),
          ),
          ?status,
          menuButton,
        ]));
      case PollLayout.cover:
        return surface(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (s.showCovers) ...[
            LayoutBuilder(builder: (context, c) => PollCover(poll: p, category: cat, width: c.maxWidth, height: 140, radius: radius * 0.8)),
            const SizedBox(height: 10),
          ],
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: title), ?status, menuButton]),
          if (show(CardField.description) && (p.description ?? '').isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(p.description!, maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
          ],
          const SizedBox(height: 8),
          meta,
        ]));
      default:
        final expanded = layout == PollLayout.expanded;
        final coverLeft = s.showCovers && show(CardField.cover) && s.coverPosition == 'left';
        final coverTop = s.showCovers && show(CardField.cover) && s.coverPosition == 'top' && p.meta.cover != null;
        return surface(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (coverTop) ...[
            LayoutBuilder(builder: (context, c) => PollCover(poll: p, category: cat, width: c.maxWidth, height: 120, radius: radius * 0.8)),
            const SizedBox(height: 10),
          ],
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (coverLeft) ...[PollCover(poll: p, category: cat, width: 76, height: 76, radius: radius * 0.75), const SizedBox(width: 12)],
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Wrap(spacing: 6, runSpacing: 4, children: [
                  ?status,
                  if (show(CardField.type)) PollChipLabel(label: tr(context, p.spec.en, p.spec.es), icon: pollFormatIcon(p.format)),
                  if (show(CardField.category) && cat != null) PollChipLabel(label: categoryName(context, cat), emoji: cat.emoji, icon: cat.icon, color: Color(cat.color)),
                  if (p.meta.pinned) PollChipLabel(label: tr(context, 'Pinned', 'Fijada'), icon: PhosphorIcons.pushPin()),
                ]),
                const SizedBox(height: 6),
                title,
                if (show(CardField.description) && (p.description ?? '').isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(p.description!, maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
                ],
                if (show(CardField.creator) && p.meta.creator != null) ...[const SizedBox(height: 6), PollMemberTag(memberId: p.meta.creator!, size: 18)],
              ]),
            ),
            menuButton,
          ]),
          if (show(CardField.tags) && p.meta.tags.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 4, children: [for (final t in p.meta.tags) PollChipLabel(label: '#$t')]),
          ],
          if (expanded && show(CardField.options)) ...[
            const SizedBox(height: 10),
            PollVotePanel(pollId: p.id, compact: true),
          ] else if (show(CardField.leading)) ...[
            const SizedBox(height: 8),
            _LeadingLine(poll: p),
          ],
          const SizedBox(height: 10),
          meta,
          if (show(CardField.reactions) && p.reactionCount > 0) ...[
            const SizedBox(height: 8),
            PollReactionRow(pollId: p.id, dense: true),
          ],
        ]));
    }
  }

  Widget _metaLine(BuildContext context, WidgetRef ref, PollView p, PollSettings s, DateTime now, PollCategory? cat, bool Function(String) show, bool voted) {
    final eligible = eligibleMembers(p, ref.watch(audienceContextProvider));
    final items = <Widget>[
      if (show(CardField.votes)) PollMetaItem(icon: PhosphorIcons.users(), text: '${p.voters.length}', semantics: tr(context, '${p.voters.length} voted', '${p.voters.length} votaron')),
      if (show(CardField.participation))
        PollMetaItem(
          icon: PhosphorIcons.chartPieSlice(),
          text: '${p.voters.length}/${(eligible ?? ref.watch(audienceContextProvider).memberIds).length}',
          semantics: tr(context, 'Participation', 'Participación'),
        ),
      if (show(CardField.options) && layout != PollLayout.expanded && p.spec.engine != PollEngine.single)
        PollMetaItem(icon: PhosphorIcons.listBullets(), text: tr(context, '${p.choices.length} options', '${p.choices.length} opciones')),
      if (show(CardField.comments) && p.commentCount > 0) PollMetaItem(icon: PhosphorIcons.chatCircle(), text: '${p.commentCount}', semantics: tr(context, '${p.commentCount} comments', '${p.commentCount} comentarios')),
      if (show(CardField.reactions) && layout != PollLayout.expanded && layout != PollLayout.standard && p.reactionCount > 0)
        PollMetaItem(icon: PhosphorIcons.smiley(), text: '${p.reactionCount}'),
      if (show(CardField.remaining) && p.isOpen(now) && p.closesAt != null) PollMetaItem(icon: PhosphorIcons.timer(), text: countdown(context, p.closesAt!.difference(now))),
      if (show(CardField.remaining) && p.status(now) == PollStatus.scheduled && p.opensAt != null)
        PollMetaItem(icon: PhosphorIcons.calendarPlus(), text: tr(context, 'Opens ${fmtDayTime(context, p.opensAt!)}', 'Abre ${fmtDayTime(context, p.opensAt!)}')),
      if (show(CardField.closes) && p.closesAt != null) PollMetaItem(icon: PhosphorIcons.calendarX(), text: fmtDayTime(context, p.closesAt!)),
      if (show(CardField.created)) PollMetaItem(icon: PhosphorIcons.clock(), text: fmtShortDay(context, p.poll.createdAt)),
      if (show(CardField.anonymous) && p.isAnonymous) PollMetaItem(icon: PhosphorIcons.eyeSlash(), text: tr(context, 'Anonymous', 'Anónima')),
      if (show(CardField.eligibility) && p.meta.audienceMode != AudienceMode.all)
        PollMetaItem(icon: PhosphorIcons.userCircleGear(), text: tr(context, '${eligible?.length ?? 0} can vote', '${eligible?.length ?? 0} pueden votar')),
      if (show(CardField.media) && p.meta.attachments.isNotEmpty) PollMetaItem(icon: PhosphorIcons.paperclip(), text: '${p.meta.attachments.length}'),
      if (p.meta.repeat != null) PollMetaItem(icon: PhosphorIcons.repeat(), text: tr(context, repeatLabel(p.meta.repeat).$1, repeatLabel(p.meta.repeat).$2)),
      if (show(CardField.myStatus))
        voted
            ? PollMetaItem(icon: PhosphorIcons.checkCircle(PhosphorIconsStyle.fill), text: tr(context, 'Voted', 'Votaste'))
            : p.isOpen(now) && pollVoter(ref, p).eligible
            ? PollMetaItem(icon: PhosphorIcons.circleDashed(), text: tr(context, 'Not voted', 'Sin votar'))
            : const SizedBox.shrink(),
    ];
    return Wrap(spacing: 12, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: items);
  }
}

/// "Leading: X" (or the winner) when results are visible.
class _LeadingLine extends ConsumerWidget {
  const _LeadingLine({required this.poll});
  final PollView poll;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = pollNow(ref);
    if (poll.voters.isEmpty || !canSeeResults(poll, ref.watch(pollIdentityProvider), now)) return const SizedBox.shrink();
    if (poll.spec.engine == PollEngine.single) return const SizedBox.shrink();
    final o = computeOutcome(poll);
    if (poll.spec.engine == PollEngine.tournament) {
      final c = tournamentChampion(poll);
      if (c == null) return const SizedBox.shrink();
      final name = poll.options.where((x) => x.id == c).firstOrNull?.text ?? '';
      return PollMetaItem(icon: PhosphorIcons.trophy(), text: tr(context, 'Champion: $name', 'Campeona: $name'));
    }
    final finished = poll.isFinished(now);
    if (o.tied) {
      return PollMetaItem(icon: PhosphorIcons.equals(), text: tr(context, 'Tied: ', 'Empate: ') + o.winners.map((w) => optionLabel(context, poll, w.option)).join(' · '));
    }
    if (o.leader == null) return const SizedBox.shrink();
    final label = optionLabel(context, poll, o.leader!.option);
    return PollMetaItem(icon: PhosphorIcons.crown(), text: finished ? tr(context, 'Winner: $label', 'Ganadora: $label') : tr(context, 'Leading: $label', 'En cabeza: $label'));
  }
}

const pollReactionEmoji = ['👍', '❤️', '🎉', '😂', '🤔', '😮', '😢', '👀'];

/// Emoji reactions on a poll. Anonymous polls show counts only.
class PollReactionRow extends ConsumerWidget {
  const PollReactionRow({super.key, required this.pollId, this.dense = false});
  final String pollId;
  final bool dense;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(pollViewProvider(pollId));
    if (p == null) return const SizedBox.shrink();
    final me = ref.watch(pollIdentityProvider);
    final mine = me == null ? null : (p.isAnonymous ? voterKey(p, me) : me);
    final r = p.meta.reactions;
    final theme = Theme.of(context);
    return Wrap(spacing: 6, runSpacing: 6, children: [
      for (final e in (dense ? r.keys : {...r.keys, ...pollReactionEmoji}))
        Semantics(
          button: true,
          selected: mine != null && (r[e]?.contains(mine) ?? false),
          label: '$e ${r[e]?.length ?? 0}',
          excludeSemantics: true,
          child: InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: me == null ? null : () => ref.read(pollActionsProvider).react(p, e, me),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                color: mine != null && (r[e]?.contains(mine) ?? false) ? theme.colorScheme.primary.withValues(alpha: 0.18) : theme.colorScheme.onSurface.withValues(alpha: 0.05),
                border: Border.all(color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5)),
              ),
              child: Text((r[e]?.length ?? 0) > 0 ? '$e ${r[e]!.length}' : e, style: theme.textTheme.labelMedium),
            ),
          ),
        ),
    ]);
  }
}

/// Every action a poll offers, as a sheet.
Future<void> showPollMenu(BuildContext context, WidgetRef ref, PollView p) {
  final a = ref.read(pollActionsProvider);
  final now = DateTime.now();
  final me = ref.read(pollIdentityProvider);
  final spanish = Localizations.maybeLocaleOf(context)?.languageCode == 'es';
  final saved = p.meta.savedBy.contains(me ?? '_');
  final closedMsg = tr(context, 'Poll closed', 'Encuesta cerrada');
  final trashMsg = tr(context, 'Moved to trash', 'Movida a la papelera');
  Future<void> run(Future<void> Function() f, String done) async {
    try {
      await f();
      if (context.mounted) PrismToast.success(context, message: done);
    } catch (e) {
      if (context.mounted) PrismToast.error(context, message: '$e');
    }
  }

  return showPollActionSheet(context, title: p.title, actions: [
    if (p.isOpen(now)) PollAction(PhosphorIcons.checkSquare(), tr(context, 'Vote', 'Votar'), () => context.push(AppRoutePaths.poll(p.id))),
    PollAction(PhosphorIcons.chartBar(), tr(context, 'View results', 'Ver resultados'), () => showPollResultsSheet(context, p)),
    PollAction(PhosphorIcons.chatCircle(), tr(context, 'Discussion', 'Debate'), () => context.push('${AppRoutePaths.poll(p.id)}?tab=discussion')),
    PollAction(PhosphorIcons.smiley(), tr(context, 'React', 'Reaccionar'), () => showPollReactSheet(context, p)),
    PollAction(saved ? PhosphorIcons.bookmarkSimple(PhosphorIconsStyle.fill) : PhosphorIcons.bookmarkSimple(), saved ? tr(context, 'Remove from saved', 'Quitar de guardadas') : tr(context, 'Save', 'Guardar'),
        () => run(() => a.toggleSaved(p, me), saved ? tr(context, 'Removed from saved', 'Quitada') : tr(context, 'Saved', 'Guardada'))),
    PollAction(PhosphorIcons.pushPin(), p.meta.pinned ? tr(context, 'Unpin', 'Desfijar') : tr(context, 'Pin to top', 'Fijar arriba'),
        () => run(() => a.setPinned(p, !p.meta.pinned), p.meta.pinned ? tr(context, 'Unpinned', 'Desfijada') : tr(context, 'Pinned', 'Fijada'))),
    PollAction(PhosphorIcons.folderSimplePlus(), tr(context, 'Add to collection', 'Añadir a colección'), () => pickPollCollections(context, ref, p)),
    PollAction(PhosphorIcons.shareNetwork(), tr(context, 'Share in Chat', 'Compartir en Chat'), () => sharePollToChat(context, ref, p)),
    PollAction(PhosphorIcons.copy(), tr(context, 'Duplicate', 'Duplicar'), () => run(() => a.duplicate(p, spanish: spanish), tr(context, 'Copy created', 'Copia creada'))),
    PollAction(PhosphorIcons.pencilSimple(), tr(context, 'Edit', 'Editar'), () => showPollStudio(context, editing: p)),
    PollAction(PhosphorIcons.bookmarks(), tr(context, 'Save as template', 'Guardar como plantilla'), () => run(() => a.saveTemplate(PollSpec.fromPoll(p)..creator = null), tr(context, 'Template saved', 'Plantilla guardada'))),
    PollAction(PhosphorIcons.arrowBendDownRight(), tr(context, 'Start a follow-up poll', 'Crear seguimiento'), () => showPollStudio(context, spec: a.followUpSpec(p, spanish: spanish))),
    if (p.status(now) == PollStatus.scheduled) PollAction(PhosphorIcons.play(), tr(context, 'Open now', 'Abrir ahora'), () => run(() => a.openNow(p), tr(context, 'Poll opened', 'Encuesta abierta'))),
    if (p.isOpen(now)) PollAction(PhosphorIcons.lockSimple(), tr(context, 'Close poll', 'Cerrar encuesta'), () async {
      if (await PrismDialog.confirm(context: context, title: tr(context, 'Close this poll?', '¿Cerrar la encuesta?'), message: tr(context, 'No one will be able to vote until it’s reopened.', 'Nadie podrá votar hasta que se reabra.'), confirmLabel: tr(context, 'Close', 'Cerrar'))) {
        await run(() => a.closePoll(p), closedMsg);
      }
    }),
    if (p.isFinished(now)) PollAction(PhosphorIcons.lockSimpleOpen(), tr(context, 'Reopen', 'Reabrir'), () => run(() => a.reopen(p), tr(context, 'Poll reopened', 'Encuesta reabierta'))),
    PollAction(PhosphorIcons.archive(), p.meta.archived ? tr(context, 'Unarchive', 'Desarchivar') : tr(context, 'Archive', 'Archivar'),
        () => run(() => a.setArchived(p, !p.meta.archived), p.meta.archived ? tr(context, 'Restored', 'Restaurada') : tr(context, 'Archived', 'Archivada'))),
    PollAction(PhosphorIcons.trash(), tr(context, 'Delete', 'Eliminar'), destructive: true, () async {
      if (await PrismDialog.confirm(
        context: context,
        title: tr(context, 'Move this poll to the trash?', '¿Mover la encuesta a la papelera?'),
        message: tr(context, 'It moves to Polls › Trash, where you can restore it.', 'Irá a Encuestas › Papelera, donde puedes recuperarla.'),
        confirmLabel: tr(context, 'Delete', 'Eliminar'),
        destructive: true,
      )) {
        await run(() => a.deletePoll(p), trashMsg);
      }
    }),
  ]);
}

Future<void> showPollResultsSheet(BuildContext context, PollView p) => PrismSheet.show(
  context: context,
  title: p.title,
  builder: (ctx) => Flexible(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: PollResultsView(pollId: p.id),
    ),
  ),
);

Future<void> showPollReactSheet(BuildContext context, PollView p) => PrismSheet.show(
  context: context,
  title: tr(context, 'React', 'Reaccionar'),
  builder: (ctx) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
    child: PollReactionRow(pollId: p.id),
  ),
);

/// Chooses which collections a poll belongs to.
Future<void> pickPollCollections(BuildContext context, WidgetRef ref, PollView p) async {
  final picked = {...p.meta.collections};
  var done = false;
  await PrismSheet.show(
    context: context,
    title: tr(context, 'Collections', 'Colecciones'),
    builder: (ctx) => Consumer(
      builder: (ctx, ref, _) {
        final cols = ref.watch(pollCollectionsProvider);
        return StatefulBuilder(
          builder: (ctx, set) => Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (cols.isEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(tr(ctx, 'No collections yet.', 'Aún no hay colecciones.'))),
              Flexible(
                child: SingleChildScrollView(
                  child: Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final c in cols)
                      PrismChip(
                        label: collectionPath(cols, c),
                        selected: picked.contains(c.id),
                        onTap: () => set(() => picked.contains(c.id) ? picked.remove(c.id) : picked.add(c.id)),
                      ),
                  ]),
                ),
              ),
              const SizedBox(height: 12),
              Row(children: [
                PrismButton(
                  label: tr(ctx, 'New collection', 'Nueva colección'),
                  icon: PhosphorIcons.plus(),
                  onPressed: () async {
                    final name = await askPollText(ctx, tr(ctx, 'Collection name', 'Nombre de la colección'));
                    if (name == null || name.isEmpty) return;
                    final r = await ref.read(pollActionsProvider).createCollection(name);
                    set(() => picked.add(r.id));
                  },
                ),
                const Spacer(),
                PrismButton(
                  label: tr(ctx, 'Done', 'Listo'),
                  tone: PrismButtonTone.filled,
                  onPressed: () {
                    done = true;
                    Navigator.of(ctx).pop();
                  },
                ),
              ]),
            ]),
          ),
        );
      },
    ),
  );
  if (done) await ref.read(pollActionsProvider).setCollections(p, picked.toList());
}

/// "Parent › Child" for nested collections.
String collectionPath(List<TrackerRecord> all, TrackerRecord c) {
  final names = <String>[c.title];
  var parent = c.str('parent');
  final seen = {c.id};
  while (parent != null && seen.add(parent)) {
    final r = all.where((x) => x.id == parent).firstOrNull;
    if (r == null) break;
    names.insert(0, r.title);
    parent = r.str('parent');
  }
  return names.join(' › ');
}

/// One-line text prompt used across Polls.
Future<String?> askPollText(BuildContext context, String title, {String initial = '', int maxLines = 1}) async {
  final c = TextEditingController(text: initial);
  String? out;
  await PrismSheet.show(
    context: context,
    title: title,
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(ctx).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        PrismTextField(controller: c, labelText: title, maxLines: maxLines, autofocus: true),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerRight,
          child: PrismButton(
            label: tr(ctx, 'Save', 'Guardar'),
            tone: PrismButtonTone.filled,
            onPressed: () {
              out = c.text.trim();
              Navigator.of(ctx).pop();
            },
          ),
        ),
      ]),
    ),
  );
  c.dispose();
  return out;
}

/// Posts a summary of the poll into a Prism Chat conversation.
Future<void> sharePollToChat(BuildContext context, WidgetRef ref, PollView p) async {
  final author = ref.read(pollIdentityProvider);
  if (author == null) {
    PrismToast.show(context, message: tr(context, 'Add a headmate first.', 'Añade un headmate primero.'));
    return;
  }
  final convs = (ref.read(conversationsProvider).value ?? const []).where((c) => !c.archivedForEveryone).toList();
  if (convs.isEmpty) {
    PrismToast.show(context, message: tr(context, 'There are no chats to share to yet.', 'Aún no hay chats para compartir.'));
    return;
  }
  final lines = [
    '📊 ${p.title}',
    if ((p.description ?? '').isNotEmpty) p.description!,
    if (p.spec.engine != PollEngine.single)
      for (final o in p.choices.take(8)) '• ${optionLabel(context, p, o)}',
    tr(context, 'Vote in Polls.', 'Vota en Encuestas.'),
  ];
  final text = lines.join('\n');
  String? target;
  await PrismSheet.show(
    context: context,
    title: tr(context, 'Share in Chat', 'Compartir en Chat'),
    builder: (ctx) => Flexible(
      child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(8, 0, 8, 16), children: [
        for (final c in convs)
          PrismListRow(
            leading: Text(c.emoji ?? '💬', style: const TextStyle(fontSize: 20)),
            title: Text(c.title ?? tr(ctx, 'Chat', 'Chat')),
            onTap: () {
              target = c.id;
              Navigator.of(ctx).pop();
            },
          ),
      ]),
    ),
  );
  if (target == null) return;
  try {
    await ref.read(chatNotifierProvider.notifier).sendMessage(conversationId: target!, content: text, authorId: author);
    if (context.mounted) PrismToast.success(context, message: tr(context, 'Shared', 'Compartida'));
  } catch (e) {
    if (context.mounted) PrismToast.error(context, message: tr(context, 'Couldn’t share: $e', 'No se pudo compartir: $e'));
  }
}

/// Tiny helper so callers can fire-and-forget without lint noise.
void fire(Future<void> f) => unawaited(f);
