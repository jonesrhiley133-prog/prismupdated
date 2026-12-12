import 'dart:math' as math;

import 'package:prism_plurality/features/polls/hub/poll_card.dart';
import 'package:prism_plurality/features/polls/hub/poll_data.dart';
import 'package:prism_plurality/features/polls/hub/poll_model.dart';
import 'package:prism_plurality/features/polls/hub/poll_widgets.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Polls analytics. Aggregates only — no rankings of headmates.
class PollStatsScreen extends ConsumerStatefulWidget {
  const PollStatsScreen({super.key});
  @override
  ConsumerState<PollStatsScreen> createState() => _PollStatsScreenState();
}

class _PollStatsScreenState extends ConsumerState<PollStatsScreen> {
  int _days = 30;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final from = _days == 0 ? DateTime(1970) : now.subtract(Duration(days: _days));
    final all = ref.watch(pollViewsProvider);
    final polls = all.where((p) => !p.poll.createdAt.isBefore(from)).toList();
    final audience = ref.watch(audienceContextProvider);
    final me = ref.watch(pollIdentityProvider);
    final cats = ref.watch(pollCategoryListProvider);
    final theme = Theme.of(context);

    final votes = [for (final p in all) for (final v in p.allVotes) if (!v.votedAt.isBefore(from)) v];
    final rates = [
      for (final p in polls)
        if ((eligibleMembers(p, audience) ?? audience.memberIds).isNotEmpty) p.voters.length / (eligibleMembers(p, audience) ?? audience.memberIds).length,
    ];
    final avgRate = rates.isEmpty ? null : rates.reduce((a, b) => a + b) / rates.length;
    final finished = [for (final p in polls) if (p.finishedAt(now) != null) p];
    final durations = [for (final p in finished) p.finishedAt(now)!.difference(p.opensAt ?? p.poll.createdAt).inMinutes];
    final avgHours = durations.isEmpty ? null : durations.reduce((a, b) => a + b) / durations.length / 60;
    final comments = ref.watch(pollCommentsProvider).where((c) => !c.createdAt.isBefore(from)).length;

    Map<String, int> count(Iterable<String?> xs) {
      final m = <String, int>{};
      for (final x in xs) {
        if (x != null) m[x] = (m[x] ?? 0) + 1;
      }
      return Map.fromEntries(m.entries.toList()..sort((a, b) => b.value.compareTo(a.value)));
    }

    final types = count(polls.map((p) => p.format));
    final categories = count(polls.map((p) => p.meta.category));
    final decisions = count(polls.map((p) => p.meta.decision));
    final status = count(polls.map((p) => pollStatusId(p, now)));

    // Weekly activity (last 12 weeks, or the chosen window).
    final weeks = _days == 0 ? 12 : math.max(1, math.min(12, (_days / 7).ceil()));
    final start = DateTime(now.year, now.month, now.day).subtract(Duration(days: weeks * 7 - 1));
    final created = List.filled(weeks, 0);
    final cast = List.filled(weeks, 0);
    for (final p in all) {
      final i = p.poll.createdAt.difference(start).inDays ~/ 7;
      if (i >= 0 && i < weeks) created[i]++;
    }
    for (final p in all) {
      for (final v in p.allVotes) {
        final i = v.votedAt.difference(start).inDays ~/ 7;
        if (i >= 0 && i < weeks) cast[i]++;
      }
    }

    // Your own participation (only you see this, never compared with others).
    final mineEligible = [for (final p in polls) if (canVote(p, audience, me)) p];
    final mineVoted = mineEligible.where((p) => memberHasVoted(p, me)).length;
    final mineCreated = polls.where((p) => me != null && p.meta.creator == me).length;
    final memberName = me == null ? null : ref.watch(pollNamesProvider)[me];

    Widget stat(String label, String value, IconData icon) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        Icon(icon, size: 18, color: theme.colorScheme.primary),
        const SizedBox(width: 10),
        Expanded(child: Text(label)),
        Text(value, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
      ]),
    );

    Widget breakdown(String title, IconData icon, Map<String, int> m, String Function(String) label) {
      final total = m.values.fold<int>(0, (a, b) => a + b);
      return Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          PollSectionTitle(title, icon: icon),
          if (m.isEmpty) Text(tr(context, 'Nothing yet.', 'Nada todavía.')),
          for (final e in m.entries.take(10))
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: ResultBar(label: label(e.key), value: total == 0 ? 0 : e.value / total, trailing: '${e.value}', style: ref.watch(pollSettingsProvider).barStyle),
            ),
        ]),
      );
    }

    return PrismPageScaffold(
      topBar: PrismTopBar(title: tr(context, 'Poll analytics', 'Estadísticas de encuestas')),
      topBarMaxWidth: PrismTokens.contentMaxWidth,
      bodyPadding: EdgeInsets.zero,
      body: ClampedBody(
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, 8, 16, NavBarInset.of(context) + 32),
          children: [
            PrismSegmentedControl<int>(
              segments: [
                PrismSegment(value: 7, label: tr(context, '7 days', '7 días')),
                PrismSegment(value: 30, label: tr(context, '30 days', '30 días')),
                PrismSegment(value: 90, label: tr(context, '90 days', '90 días')),
                PrismSegment(value: 0, label: tr(context, 'All time', 'Todo')),
              ],
              selected: _days,
              onChanged: (v) => setState(() => _days = v),
            ),
            SectionSwitcher(
              id: _days,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 12),
                  PrismSurface(
                    padding: const EdgeInsets.all(14),
                    child: Column(children: [
                      stat(tr(context, 'Polls created', 'Encuestas creadas'), '${polls.length}', PhosphorIcons.chartBar()),
                      stat(tr(context, 'Votes cast', 'Votos emitidos'), '${votes.length}', PhosphorIcons.checkSquare()),
                      stat(tr(context, 'Average participation', 'Participación media'), avgRate == null ? '—' : '${(avgRate * 100).round()}%', PhosphorIcons.usersThree()),
                      stat(tr(context, 'Finished polls', 'Encuestas terminadas'), '${finished.length}', PhosphorIcons.flagCheckered()),
                      stat(tr(context, 'Average time open', 'Tiempo medio abierta'), avgHours == null ? '—' : avgHours < 48 ? tr(context, '${avgHours.toStringAsFixed(1)} h', '${avgHours.toStringAsFixed(1)} h') : tr(context, '${(avgHours / 24).toStringAsFixed(1)} days', '${(avgHours / 24).toStringAsFixed(1)} días'), PhosphorIcons.timer()),
                      stat(tr(context, 'Comments', 'Comentarios'), '$comments', PhosphorIcons.chatCircle()),
                    ]),
                  ),
                  const SizedBox(height: 16),
                  PollSectionTitle(tr(context, 'Weekly activity', 'Actividad semanal'), icon: PhosphorIcons.chartLineUp()),
                  Semantics(
                    label: tr(
                      context,
                      'Weekly activity, oldest first. Polls created: ${created.join(', ')}. Votes: ${cast.join(', ')}.',
                      'Actividad semanal, de más antigua a reciente. Encuestas creadas: ${created.join(', ')}. Votos: ${cast.join(', ')}.',
                    ),
                    excludeSemantics: true,
                    child: SizedBox(height: 140, child: _WeekBars(created: created, votes: cast)),
                  ),
                  const SizedBox(height: 6),
                  Wrap(spacing: 14, children: [
                    PollMetaItem(icon: PhosphorIcons.square(PhosphorIconsStyle.fill), text: tr(context, 'Polls created', 'Encuestas creadas')),
                    PollMetaItem(icon: PhosphorIcons.circle(PhosphorIconsStyle.fill), text: tr(context, 'Votes', 'Votos')),
                  ]),
                  if (me != null) ...[
                    const SizedBox(height: 16),
                    PollSectionTitle(memberName == null ? tr(context, 'Your participation', 'Tu participación') : tr(context, 'Your participation ($memberName)', 'Tu participación ($memberName)'), icon: PhosphorIcons.userCircle()),
                    PrismSurface(
                      padding: const EdgeInsets.all(14),
                      child: Column(children: [
                        stat(tr(context, 'Voted in', 'Votaste en'), '$mineVoted / ${mineEligible.length}', PhosphorIcons.checkCircle()),
                        stat(tr(context, 'Polls you created', 'Encuestas creadas por ti'), '$mineCreated', PhosphorIcons.sparkle()),
                      ]),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(tr(context, 'Only shown for whoever is selected. Headmates are never ranked against each other, and anonymous votes count only as totals.', 'Solo se muestra para quien esté seleccionado. Nunca se compara a los headmates entre sí y los votos anónimos solo cuentan como totales.'), style: theme.textTheme.bodySmall),
                    ),
                  ],
                  breakdown(tr(context, 'Status', 'Estado'), PhosphorIcons.broadcast(), status, (k) => switch (k) {
                    'active' => tr(context, 'Active', 'Activas'),
                    'scheduled' => tr(context, 'Scheduled', 'Programadas'),
                    'closed' => tr(context, 'Closed', 'Cerradas'),
                    'expired' => tr(context, 'Expired', 'Expiradas'),
                    'archived' => tr(context, 'Archived', 'Archivadas'),
                    _ => k,
                  }),
                  breakdown(tr(context, 'Poll types', 'Tipos'), PhosphorIcons.squaresFour(), types, (k) => tr(context, PollFormats.of(k).en, PollFormats.of(k).es)),
                  breakdown(tr(context, 'Categories', 'Categorías'), PhosphorIcons.tag(), categories, (k) {
                    final c = categoryById(cats, k);
                    return c == null ? k : categoryName(context, c);
                  }),
                  breakdown(tr(context, 'Decisions', 'Decisiones'), PhosphorIcons.gavel(), decisions, (k) => tr(context, DecisionStatus.label(k).$1, DecisionStatus.label(k).$2)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WeekBars extends StatelessWidget {
  const _WeekBars({required this.created, required this.votes});
  final List<int> created;
  final List<int> votes;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final top = math.max(1, [...created, ...votes].fold(0, math.max));
    return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      for (var i = 0; i < created.length; i++)
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(
                child: FractionallySizedBox(
                  heightFactor: math.max(0.02, created[i] / top),
                  child: Container(decoration: BoxDecoration(color: cs.primary.withValues(alpha: 0.7), borderRadius: BorderRadius.circular(3))),
                ),
              ),
              const SizedBox(width: 2),
              Expanded(
                child: FractionallySizedBox(
                  heightFactor: math.max(0.02, votes[i] / top),
                  child: Container(decoration: BoxDecoration(color: cs.tertiary.withValues(alpha: 0.7), borderRadius: const BorderRadius.vertical(top: Radius.circular(8)))),
                ),
              ),
            ]),
          ),
        ),
    ]);
  }
}
