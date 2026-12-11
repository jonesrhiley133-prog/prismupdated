import 'package:go_router/go_router.dart';

import 'package:prism_plurality/features/links/models/record_ref.dart';
import 'package:prism_plurality/features/links/widgets/related_records.dart';
import 'package:prism_plurality/core/router/app_routes.dart';
import 'package:prism_plurality/features/polls/hub/poll_card.dart';
import 'package:prism_plurality/features/polls/hub/poll_data.dart';
import 'package:prism_plurality/features/polls/hub/poll_discussion.dart';
import 'package:prism_plurality/features/polls/hub/poll_model.dart';
import 'package:prism_plurality/features/polls/hub/poll_pages.dart';
import 'package:prism_plurality/features/polls/hub/poll_results.dart';
import 'package:prism_plurality/features/polls/hub/poll_studio.dart';
import 'package:prism_plurality/features/polls/hub/poll_vote.dart';
import 'package:prism_plurality/features/polls/hub/poll_widgets.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

enum PollDetailTab { overview, vote, results, discussion, participants, activity, settings }

/// One poll: overview, voting, results, discussion and management.
class PollDetailScreen extends ConsumerStatefulWidget {
  const PollDetailScreen({super.key, required this.pollId, this.initialTab});
  final String pollId;
  final String? initialTab;

  @override
  ConsumerState<PollDetailScreen> createState() => _PollDetailScreenState();
}

class _PollDetailScreenState extends ConsumerState<PollDetailScreen> {
  PollDetailTab? _tab;

  PollDetailTab _initial(PollView p, DateTime now) {
    String? q = widget.initialTab;
    if (q == null && ModalRoute.of(context)?.settings is Page<Object?>) {
      try {
        q = GoRouterState.of(context).uri.queryParameters['tab'];
      } catch (_) {}
    }
    final named = PollDetailTab.values.where((t) => t.name == q).firstOrNull;
    if (named != null) return named;
    final me = ref.read(pollIdentityProvider);
    return p.isOpen(now) && !memberHasVoted(p, me) ? PollDetailTab.vote : PollDetailTab.overview;
  }

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(pollViewProvider(widget.pollId));
    final loading = ref.watch(pollsLoadingProvider);
    if (p == null) {
      return PrismPageScaffold(
        topBar: PrismTopBar(title: tr(context, 'Poll', 'Encuesta')),
        body: Center(child: loading ? const PrismLoadingState() : Text(tr(context, 'This poll isn’t available. It may have been deleted.', 'Esta encuesta no está disponible. Puede que se haya eliminado.'))),
      );
    }
    final now = pollNow(ref);
    final tab = _tab ??= _initial(p, now);
    final theme = Theme.of(context);
    final cat = categoryById(ref.watch(pollCategoryListProvider), p.meta.category);
    final s = ref.watch(pollSettingsProvider);
    final tabs = [
      (PollDetailTab.overview, PhosphorIcons.info(), tr(context, 'Overview', 'Resumen')),
      (PollDetailTab.vote, PhosphorIcons.checkSquare(), tr(context, 'Vote', 'Votar')),
      (PollDetailTab.results, PhosphorIcons.chartBar(), tr(context, 'Results', 'Resultados')),
      (PollDetailTab.discussion, PhosphorIcons.chatsCircle(), tr(context, 'Discussion', 'Debate') + (p.commentCount > 0 ? ' · ${p.commentCount}' : '')),
      (PollDetailTab.participants, PhosphorIcons.users(), tr(context, 'Participants', 'Participantes')),
      (PollDetailTab.activity, PhosphorIcons.clockCounterClockwise(), tr(context, 'Activity', 'Actividad')),
      (PollDetailTab.settings, PhosphorIcons.gear(), tr(context, 'Settings', 'Ajustes')),
    ];
    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: tr(context, 'Poll', 'Encuesta'),
        actions: [
          PrismTopBarAction(icon: PhosphorIcons.dotsThreeVertical(), tooltip: tr(context, 'Poll actions', 'Acciones'), onPressed: () => showPollMenu(context, ref, p)),
        ],
      ),
      topBarMaxWidth: PrismTokens.contentMaxWidth,
      bodyPadding: EdgeInsets.zero,
      body: ClampedBody(
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, 8, 16, NavBarInset.of(context) + 32),
          children: [
            if (p.meta.cover != null && s.showCovers) ...[
              LayoutBuilder(builder: (context, c) => PollCover(poll: p, category: cat, width: c.maxWidth, height: 160, radius: pollRadius(s))),
              const SizedBox(height: 12),
            ],
            Wrap(spacing: 6, runSpacing: 4, children: [
              PollStatusBadge(poll: p, now: now, style: 'pill'),
              PollChipLabel(label: tr(context, p.spec.en, p.spec.es), icon: pollFormatIcon(p.format)),
              if (cat != null) PollChipLabel(label: categoryName(context, cat), emoji: cat.emoji, icon: cat.icon, color: Color(cat.color)),
              if (p.isAnonymous) PollChipLabel(label: tr(context, 'Anonymous', 'Anónima'), icon: PhosphorIcons.eyeSlash()),
              if (p.meta.decision != null) PollChipLabel(label: tr(context, DecisionStatus.label(p.meta.decision!).$1, DecisionStatus.label(p.meta.decision!).$2), icon: PhosphorIcons.gavel()),
            ]),
            const SizedBox(height: 8),
            Semantics(header: true, child: Text(p.title, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800))),
            const SizedBox(height: 6),
            Wrap(spacing: 12, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              if (p.meta.creator != null) PollMemberTag(memberId: p.meta.creator!, size: 18),
              PollMetaItem(icon: PhosphorIcons.clock(), text: fmtDate(context, p.poll.createdAt)),
              PollMetaItem(icon: PhosphorIcons.users(), text: tr(context, '${p.voters.length} voted', '${p.voters.length} votaron')),
              if (p.isOpen(now) && p.closesAt != null) PollMetaItem(icon: PhosphorIcons.timer(), text: countdown(context, p.closesAt!.difference(now))),
              if (p.status(now) == PollStatus.scheduled && p.opensAt != null) PollMetaItem(icon: PhosphorIcons.calendarPlus(), text: tr(context, 'Opens ${fmtDayTime(context, p.opensAt!)}', 'Abre ${fmtDayTime(context, p.opensAt!)}')),
            ]),
            const SizedBox(height: 14),
            SizedBox(
              height: 40,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                for (final (t, icon, label) in tabs)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: PrismChip(label: label, avatar: Icon(icon, size: 16), selected: t == tab, onTap: () => setState(() => _tab = t)),
                  ),
              ]),
            ),
            const SizedBox(height: 14),
            AnimatedSwitcher(
              duration: pollAnim(context, s),
              child: KeyedSubtree(
                key: ValueKey(tab),
                child: switch (tab) {
                  PollDetailTab.overview => _Overview(poll: p, onTab: (t) => setState(() => _tab = t)),
                  PollDetailTab.vote => PollVotePanel(pollId: p.id),
                  PollDetailTab.results => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    PollResultsView(pollId: p.id),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: PrismButton(label: tr(context, 'Export results', 'Exportar resultados'), icon: PhosphorIcons.export(), onPressed: () => showPollExport(context, ref, only: [p])),
                    ),
                  ]),
                  PollDetailTab.discussion => PollDiscussion(pollId: p.id),
                  PollDetailTab.participants => _Participants(poll: p),
                  PollDetailTab.activity => _Activity(poll: p),
                  PollDetailTab.settings => _Manage(poll: p),
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Overview extends ConsumerWidget {
  const _Overview({required this.poll, required this.onTab});
  final PollView poll;
  final ValueChanged<PollDetailTab> onTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = poll;
    final theme = Theme.of(context);
    final now = pollNow(ref);
    final me = ref.watch(pollIdentityProvider);
    final voted = memberHasVoted(p, me);
    final eligible = canVote(p, ref.watch(audienceContextProvider), me);
    final polls = ref.watch(pollViewsProvider);
    final followUps = polls.where((x) => x.meta.followUpOf == p.id).toList();
    final related = [for (final id in p.meta.related) ?polls.where((x) => x.id == id).firstOrNull];
    final previous = polls.where((x) => x.id == p.meta.str('previous')).firstOrNull;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if ((p.description ?? '').isNotEmpty) ...[Text(p.description!, style: theme.textTheme.bodyLarge), const SizedBox(height: 12)],
      if (p.meta.attachments.isNotEmpty) ...[
        SizedBox(
          height: 110,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (final a in p.meta.attachments)
              Padding(padding: const EdgeInsets.only(right: 8), child: ClipRRect(borderRadius: BorderRadius.circular(12), child: PrismMediaView(id: a, width: 140, height: 110))),
          ]),
        ),
        const SizedBox(height: 12),
      ],
      if (p.meta.tags.isNotEmpty) ...[Wrap(spacing: 6, runSpacing: 4, children: [for (final t in p.meta.tags) PollChipLabel(label: '#$t')]), const SizedBox(height: 12)],
      PrismSurface(
        padding: const EdgeInsets.all(12),
        onTap: () => onTab(p.isOpen(now) && eligible && !voted ? PollDetailTab.vote : PollDetailTab.results),
        child: Row(children: [
          Icon(voted ? PhosphorIcons.checkCircle(PhosphorIconsStyle.fill) : PhosphorIcons.circleDashed(), color: theme.colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              voted
                  ? tr(context, 'You’ve voted.', 'Ya votaste.')
                  : !p.isOpen(now)
                  ? tr(context, 'This poll isn’t taking votes.', 'Esta encuesta no acepta votos.')
                  : eligible
                  ? tr(context, 'Your vote is waiting.', 'Tu voto está pendiente.')
                  : tr(context, 'You aren’t in this poll’s audience.', 'No estás entre quienes votan.'),
              style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          Icon(PhosphorIcons.caretRight(), size: 16),
        ]),
      ),
      const SizedBox(height: 12),
      PollResultsView(pollId: p.id, compact: true),
      const SizedBox(height: 16),
      PollSectionTitle(tr(context, 'Reactions', 'Reacciones'), icon: PhosphorIcons.smiley()),
      PollReactionRow(pollId: p.id),
      const SizedBox(height: 16),
      _DecisionPanel(poll: p),
      if (previous != null || related.isNotEmpty || followUps.isNotEmpty || p.meta.followUpOf != null) ...[
        const SizedBox(height: 16),
        PollSectionTitle(tr(context, 'Linked polls', 'Encuestas vinculadas'), icon: PhosphorIcons.link()),
        if (p.meta.followUpOf case final id?)
          if (polls.where((x) => x.id == id).firstOrNull case final src?) _LinkRow(poll: src, label: tr(context, 'Follow-up of', 'Seguimiento de')),
        if (previous != null) _LinkRow(poll: previous, label: tr(context, 'Previous round', 'Ronda anterior')),
        for (final r in related)
          if (r.id != p.meta.followUpOf && r.id != previous?.id) _LinkRow(poll: r, label: tr(context, 'Related', 'Relacionada')),
        for (final f in followUps) _LinkRow(poll: f, label: tr(context, 'Follow-up', 'Seguimiento')),
      ],
      // Links to journal entries, events, habits and other Prism records.
      RelatedRecordsSection(self: RecordRef(RecordRef.poll, p.id)),
    ]);
  }
}

class _LinkRow extends StatelessWidget {
  const _LinkRow({required this.poll, required this.label});
  final PollView poll;
  final String label;
  @override
  Widget build(BuildContext context) => PrismListRow(
    leading: Icon(pollFormatIcon(poll.format)),
    title: Text(poll.title),
    subtitle: Text(label),
    onTap: () => context.push(AppRoutePaths.poll(poll.id)),
  );
}

/// Decision status, notes, tasks and review date.
class _DecisionPanel extends ConsumerWidget {
  const _DecisionPanel({required this.poll});
  final PollView poll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = poll;
    final a = ref.read(pollActionsProvider);
    final theme = Theme.of(context);
    final tasks = [
      for (final t in (p.meta.record?.fields['decisionTasks'] as List? ?? const []))
        if (t is Map) Map<String, dynamic>.from(t),
    ];
    final review = DateTime.tryParse(p.meta.str('reviewAt') ?? '');
    final note = p.meta.str('decisionNote');
    final decided = p.options.where((o) => o.id == p.meta.str('decidedOption')).firstOrNull;
    void saveTasks(List<Map<String, dynamic>> l) => a.setDecision(p, {'decisionTasks': l.isEmpty ? null : l});
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      PollSectionTitle(tr(context, 'Decision', 'Decisión'), icon: PhosphorIcons.gavel()),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final d in DecisionStatus.all)
          PrismChip(
            label: tr(context, DecisionStatus.label(d).$1, DecisionStatus.label(d).$2),
            selected: p.meta.decision == d,
            onTap: () => a.setDecision(p, {'decision': p.meta.decision == d ? null : d, 'decisionAt': DateTime.now().toUtc().toIso8601String()}),
          ),
      ]),
      const SizedBox(height: 10),
      if (p.spec.engine != PollEngine.single)
        PrismListRow(
          leading: Icon(PhosphorIcons.flag()),
          title: Text(tr(context, 'Decided option', 'Opción elegida')),
          subtitle: Text(decided == null ? tr(context, 'Not set', 'Sin fijar') : optionLabel(context, p, decided)),
          onTap: () => showPollActionSheet(context, title: tr(context, 'Decided option', 'Opción elegida'), actions: [
            PollAction(PhosphorIcons.x(), tr(context, 'None', 'Ninguna'), () => a.setDecision(p, {'decidedOption': null})),
            for (final o in p.choices) PollAction(PhosphorIcons.flag(), optionLabel(context, p, o), () => a.setDecision(p, {'decidedOption': o.id})),
          ]),
        ),
      PrismListRow(
        leading: Icon(PhosphorIcons.notePencil()),
        title: Text(tr(context, 'Notes', 'Notas')),
        subtitle: Text(note ?? tr(context, 'Add context, reasons or next steps', 'Añade contexto, motivos o próximos pasos'), maxLines: 4, overflow: TextOverflow.ellipsis),
        onTap: () async {
          final t = await askPollText(context, tr(context, 'Decision notes', 'Notas de la decisión'), initial: note ?? '', maxLines: 6);
          if (t != null) await a.setDecision(p, {'decisionNote': t.isEmpty ? null : t});
        },
      ),
      PrismListRow(
        leading: Icon(PhosphorIcons.alarm()),
        title: Text(tr(context, 'Review on', 'Revisar el')),
        subtitle: Text(review == null ? tr(context, 'No review date', 'Sin fecha de revisión') : fmtDate(context, review.toLocal())),
        trailing: review == null ? null : PrismIconButton(icon: PhosphorIcons.x(), tooltip: tr(context, 'Clear', 'Quitar'), onPressed: () => a.setDecision(p, {'reviewAt': null})),
        onTap: () async {
          final d = await showPrismDatePicker(context: context, initialDate: review ?? DateTime.now().add(const Duration(days: 30)), firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 3650)));
          if (d != null) await a.setDecision(p, {'reviewAt': DateTime(d.year, d.month, d.day, 9).toUtc().toIso8601String()});
        },
      ),
      const SizedBox(height: 6),
      Text(tr(context, 'Tasks', 'Tareas'), style: theme.textTheme.labelLarge),
      for (final (i, t) in tasks.indexed)
        Row(children: [
          Checkbox(value: t['done'] == true, onChanged: (v) => saveTasks([...tasks]..[i] = {...t, 'done': v == true})),
          Expanded(child: Text('${t['t']}', style: t['done'] == true ? const TextStyle(decoration: TextDecoration.lineThrough) : null)),
          PrismIconButton(icon: PhosphorIcons.x(), size: 30, tooltip: tr(context, 'Remove task', 'Quitar tarea'), onPressed: () => saveTasks([...tasks]..removeAt(i))),
        ]),
      Align(
        alignment: Alignment.centerLeft,
        child: PrismButton(
          label: tr(context, 'Add task', 'Añadir tarea'),
          icon: PhosphorIcons.plus(),
          density: PrismControlDensity.compact,
          onPressed: () async {
            final t = await askPollText(context, tr(context, 'Task', 'Tarea'));
            if (t != null && t.isNotEmpty) saveTasks([...tasks, {'t': t, 'done': false}]);
          },
        ),
      ),
      const SizedBox(height: 8),
      Align(
        alignment: Alignment.centerLeft,
        child: PrismButton(
          label: tr(context, 'Start a follow-up poll', 'Crear encuesta de seguimiento'),
          icon: PhosphorIcons.arrowBendDownRight(),
          onPressed: () => createPollFlow(context, spec: a.followUpSpec(p, spanish: Localizations.maybeLocaleOf(context)?.languageCode == 'es')),
        ),
      ),
    ]);
  }
}

/// Who can vote and who has. Anonymous polls only show counts.
class _Participants extends ConsumerWidget {
  const _Participants({required this.poll});
  final PollView poll;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = poll;
    final ctx = ref.watch(audienceContextProvider);
    final eligible = eligibleMembers(p, ctx) ?? ctx.memberIds;
    final members = ref.watch(pollMemberMapProvider);
    final theme = Theme.of(context);
    final now = pollNow(ref);
    final me = ref.watch(pollIdentityProvider);
    final showChoices = canSeeResults(p, me, now);
    if (p.isAnonymous) {
      return PrismSurface(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr(context, '${p.voters.length} of ${eligible.length} have voted.', 'Han votado ${p.voters.length} de ${eligible.length}.'), style: theme.textTheme.titleMedium),
          const SizedBox(height: 6),
          Text(tr(context, 'This poll is anonymous: no one can see who voted or what they chose.', 'Esta encuesta es anónima: nadie puede ver quién votó ni qué eligió.')),
        ]),
      );
    }
    final voted = <String>[];
    final waiting = <String>[];
    for (final id in eligible) {
      (p.hasVoted(voterKey(p, id)) ? voted : waiting).add(id);
    }
    final anonVotes = p.voters.where(isHashedVoter).length;
    final outside = p.voters.where((k) => !isHashedVoter(k) && !eligible.contains(k)).toList();
    String choice(String id) {
      final vs = p.votesBy(id);
      return vs.map((v) {
        final o = p.options.firstWhere((o) => o.votes.contains(v));
        final body = voteBody(v.responseText);
        return p.spec.engine == PollEngine.choice ? optionLabel(context, p, o) : (body == null ? optionLabel(context, p, o) : '${p.spec.engine == PollEngine.single ? '' : '${optionLabel(context, p, o)}: '}$body');
      }).join(' · ');
    }

    Widget person(String id, {bool showVote = false}) {
      final m = members[id];
      return PrismListRow(
        leading: m == null ? Icon(PhosphorIcons.userCircle()) : PollAvatar(member: m, size: 30),
        title: Text((m == null ? null : pollMemberName(ref, m)) ?? tr(context, 'Removed headmate', 'Headmate eliminado')),
        subtitle: showVote && showChoices ? Text(choice(id), maxLines: 2, overflow: TextOverflow.ellipsis) : null,
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      PollSectionTitle(tr(context, 'Voted (${voted.length + outside.length})', 'Han votado (${voted.length + outside.length})'), icon: PhosphorIcons.checkCircle()),
      for (final id in [...voted, ...outside]) person(id, showVote: true),
      if (anonVotes > 0) Padding(padding: const EdgeInsets.all(8), child: Text(tr(context, '$anonVotes voted anonymously.', '$anonVotes votaron de forma anónima.'))),
      if (!showChoices && voted.isNotEmpty) Padding(padding: const EdgeInsets.all(8), child: Text(tr(context, 'Choices appear when results are visible.', 'Las elecciones se ven cuando los resultados sean visibles.'), style: theme.textTheme.bodySmall)),
      const SizedBox(height: 12),
      PollSectionTitle(tr(context, 'Not voted yet (${waiting.length})', 'Aún sin votar (${waiting.length})'), icon: PhosphorIcons.circleDashed()),
      if (waiting.isEmpty) Padding(padding: const EdgeInsets.all(8), child: Text(tr(context, 'Everyone has voted.', 'Todos han votado.'))),
      for (final id in waiting) person(id),
      if (p.meta.optionalAnonymity && waiting.isNotEmpty)
        Padding(padding: const EdgeInsets.all(8), child: Text(tr(context, 'Some of these may have voted anonymously.', 'Puede que algunos hayan votado de forma anónima.'), style: theme.textTheme.bodySmall)),
    ]);
  }
}

/// A timeline of what happened to a poll. Anonymous votes aren't listed
/// individually (their timing could identify the voter).
class _Activity extends ConsumerWidget {
  const _Activity({required this.poll});
  final PollView poll;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = poll;
    String name(String? id) => id == null ? tr(context, 'Someone', 'Alguien') : ref.watch(pollNamesProvider)[id] ?? tr(context, 'Someone', 'Alguien');
    DateTime? at(String k) => DateTime.tryParse(p.meta.str(k) ?? '')?.toLocal();
    final events = <(DateTime, IconData, String)>[
      (p.poll.createdAt, PhosphorIcons.sparkle(), tr(context, '${name(p.meta.creator)} created the poll', '${name(p.meta.creator)} creó la encuesta')),
      if (p.opensAt != null && !p.opensAt!.isAfter(DateTime.now())) (p.opensAt!, PhosphorIcons.play(), tr(context, 'Voting opened', 'Se abrió la votación')),
      if (at('edited') case final t?) (t, PhosphorIcons.pencilSimple(), tr(context, 'The poll was edited', 'Se editó la encuesta')),
      if (at('closedAt') case final t?) (t, PhosphorIcons.lockSimple(), tr(context, 'The poll was closed', 'Se cerró la encuesta')),
      if (p.meta.closesAtPassed(p) case final t?) (t, PhosphorIcons.hourglassLow(), tr(context, 'Voting time ran out', 'Se acabó el tiempo')),
      if (at('reopenedAt') case final t?) (t, PhosphorIcons.lockSimpleOpen(), tr(context, 'The poll was reopened', 'Se reabrió la encuesta')),
      if (at('decisionAt') case final t? when p.meta.decision != null)
        (t, PhosphorIcons.gavel(), tr(context, 'Decision: ${DecisionStatus.label(p.meta.decision!).$1}', 'Decisión: ${DecisionStatus.label(p.meta.decision!).$2}')),
      if (!p.isAnonymous)
        for (final k in p.voters.where((k) => !isHashedVoter(k)))
          if (p.votesBy(k).map((v) => v.votedAt).fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a) case final t?)
            (t, PhosphorIcons.checkSquare(), tr(context, '${name(k)} voted', '${name(k)} votó')),
      for (final c in ref.watch(pollCommentsProvider))
        if (c.parentId == p.id && !c.flag('deleted'))
          (c.createdAt, PhosphorIcons.chatCircle(), c.flag('anon') || c.memberId == null ? tr(context, 'Anonymous comment', 'Comentario anónimo') : tr(context, '${name(c.memberId)} commented', '${name(c.memberId)} comentó')),
    ]..sort((a, b) => b.$1.compareTo(a.$1));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (p.isAnonymous || p.voters.any(isHashedVoter))
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(tr(context, '${p.voters.length} votes in total. Anonymous votes aren’t listed one by one.', '${p.voters.length} votos en total. Los votos anónimos no se listan uno a uno.'), style: Theme.of(context).textTheme.bodySmall),
        ),
      for (final (t, icon, text) in events) PrismListRow(leading: Icon(icon), title: Text(text), subtitle: Text(fmtDayTime(context, t))),
    ]);
  }
}

extension on PollMeta {
  DateTime? closesAtPassed(PollView p) {
    final c = p.closesAt;
    return c != null && !c.isAfter(DateTime.now()) && !p.poll.isClosed ? c : null;
  }
}

/// Rules summary and management actions.
class _Manage extends ConsumerWidget {
  const _Manage({required this.poll});
  final PollView poll;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = poll;
    final m = p.meta;
    final a = ref.read(pollActionsProvider);
    final now = pollNow(ref);
    String yes(bool v) => v ? tr(context, 'Yes', 'Sí') : tr(context, 'No', 'No');
    final rows = <(String, String)>[
      (tr(context, 'Type', 'Tipo'), tr(context, p.spec.en, p.spec.es)),
      (tr(context, 'Anonymous', 'Anónima'), yes(p.isAnonymous)),
      if (!p.isAnonymous) (tr(context, 'Voters may hide their name', 'Se puede votar en anónimo'), yes(m.optionalAnonymity)),
      if (p.spec.engine == PollEngine.choice) (tr(context, 'Several choices', 'Varias opciones'), yes(p.multi)),
      (tr(context, 'Results shown', 'Resultados visibles'), switch (m.results) {
        ResultsVisibility.afterVote => tr(context, 'After voting', 'Tras votar'),
        ResultsVisibility.afterClose => tr(context, 'After closing', 'Al cerrar'),
        _ => tr(context, 'Always', 'Siempre'),
      }),
      (tr(context, 'Change vote', 'Cambiar voto'), yes(m.allowChange)),
      (tr(context, 'Withdraw vote', 'Retirar voto'), yes(m.allowWithdraw)),
      if (m.quorum != null) (tr(context, 'Minimum participation', 'Participación mínima'), '${m.quorum}'),
      if (m.threshold != null) (tr(context, 'Passing threshold', 'Umbral'), '${m.threshold!.round()}%'),
      if (m.closeAfter != null) (tr(context, 'Closes after', 'Cierra tras'), tr(context, '${m.closeAfter} votes', '${m.closeAfter} votos')),
      if (m.closeWhenAll) (tr(context, 'Closes when everyone votes', 'Cierra cuando todos voten'), yes(true)),
      (tr(context, 'Repeats', 'Se repite'), tr(context, repeatLabel(m.repeat).$1, repeatLabel(m.repeat).$2)),
      (tr(context, 'Discussion', 'Debate'), yes(m.discussion)),
    ];
    Future<void> run(Future<void> Function() f, String done) async {
      try {
        await f();
        if (context.mounted) PrismToast.success(context, message: done);
      } catch (e) {
        if (context.mounted) PrismToast.error(context, message: '$e');
      }
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      PrismSurface(
        padding: const EdgeInsets.all(12),
        child: Column(children: [
          for (final (k, v) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [Expanded(child: Text(k)), Text(v, style: const TextStyle(fontWeight: FontWeight.w700))]),
            ),
        ]),
      ),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [
        PrismButton(label: tr(context, 'Edit poll', 'Editar'), icon: PhosphorIcons.pencilSimple(), onPressed: () => showPollStudio(context, editing: p)),
        if (p.isOpen(now)) PrismButton(label: tr(context, 'Close now', 'Cerrar ya'), icon: PhosphorIcons.lockSimple(), onPressed: () => run(() => a.closePoll(p), tr(context, 'Poll closed', 'Encuesta cerrada'))),
        if (p.isFinished(now)) PrismButton(label: tr(context, 'Reopen', 'Reabrir'), icon: PhosphorIcons.lockSimpleOpen(), onPressed: () => run(() => a.reopen(p), tr(context, 'Poll reopened', 'Encuesta reabierta'))),
        if (p.status(now) == PollStatus.scheduled) PrismButton(label: tr(context, 'Open now', 'Abrir ya'), icon: PhosphorIcons.play(), onPressed: () => run(() => a.openNow(p), tr(context, 'Poll opened', 'Encuesta abierta'))),
        if (p.spec.engine == PollEngine.tournament && p.isOpen(now) && tournamentChampion(p) == null)
          PrismButton(label: tr(context, 'Finish this round', 'Terminar ronda'), icon: PhosphorIcons.trophy(), onPressed: () => run(() => a.advanceTournament(p), tr(context, 'Next round started', 'Siguiente ronda'))),
        PrismButton(
          label: tr(context, 'Clear all votes', 'Borrar votos'),
          icon: PhosphorIcons.eraser(),
          enabled: p.voters.isNotEmpty,
          onPressed: () async {
            final cleared = tr(context, 'Votes cleared', 'Votos borrados');
            if (await PrismDialog.confirm(context: context, title: tr(context, 'Clear every vote?', '¿Borrar todos los votos?'), message: tr(context, 'Everyone will need to vote again. This can’t be undone.', 'Habrá que votar otra vez. No se puede deshacer.'), confirmLabel: tr(context, 'Clear', 'Borrar'), destructive: true)) {
              await run(() => a.clearVotes(p), cleared);
            }
          },
        ),
        PrismButton(label: tr(context, 'More actions', 'Más acciones'), icon: PhosphorIcons.dotsThree(), onPressed: () => showPollMenu(context, ref, p)),
      ]),
    ]);
  }
}
