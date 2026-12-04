import 'dart:math' as math;

import 'package:prism_plurality/domain/models/poll_option.dart';
import 'package:prism_plurality/features/polls/hub/poll_data.dart';
import 'package:prism_plurality/features/polls/hub/poll_model.dart';
import 'package:prism_plurality/features/polls/hub/poll_widgets.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Results for any poll format, with a switchable chart where it applies.
class PollResultsView extends ConsumerStatefulWidget {
  const PollResultsView({super.key, required this.pollId, this.compact = false});
  final String pollId;
  final bool compact;

  @override
  ConsumerState<PollResultsView> createState() => _PollResultsViewState();
}

class _PollResultsViewState extends ConsumerState<PollResultsView> {
  String? _chart;

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(pollViewProvider(widget.pollId));
    if (p == null) return const SizedBox.shrink();
    final s = ref.watch(pollSettingsProvider);
    final now = pollNow(ref);
    final me = ref.watch(pollIdentityProvider);
    final theme = Theme.of(context);
    if (!canSeeResults(p, me, now)) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(children: [
          Icon(PhosphorIcons.eyeSlash(), size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              p.meta.results == ResultsVisibility.afterClose
                  ? tr(context, 'Results are hidden until the poll closes.', 'Los resultados están ocultos hasta que cierre.')
                  : tr(context, 'Results are hidden until you vote.', 'Los resultados están ocultos hasta que votes.'),
            ),
          ),
        ]),
      );
    }
    final outcome = computeOutcome(p);
    if (p.voters.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(tr(context, 'No votes yet.', 'Aún no hay votos.'), style: theme.textTheme.bodyMedium),
      );
    }
    final chartable = p.spec.engine == PollEngine.choice;
    final chart = _chart ?? s.chart;
    final body = switch (p.spec.engine) {
      PollEngine.choice => _choiceResults(p, outcome, s, chart),
      PollEngine.perOption => _perOptionResults(p, outcome, s),
      PollEngine.single => _singleResults(p),
      PollEngine.tournament => BracketView(pollId: p.id, showCurrent: true),
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (!widget.compact) ...[_OutcomeSummary(poll: p, outcome: outcome), const SizedBox(height: 12)],
      if (chartable && !widget.compact)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: PrismSegmentedControl<String>(
            segments: [
              PrismSegment(value: 'bars', label: tr(context, 'Bars', 'Barras')),
              PrismSegment(value: 'columns', label: tr(context, 'Columns', 'Columnas')),
              PrismSegment(value: 'donut', label: tr(context, 'Donut', 'Anillo')),
              if (p.format == PollFormats.date) PrismSegment(value: 'calendar', label: tr(context, 'Calendar', 'Calendario')),
            ],
            selected: chart,
            onChanged: (v) => setState(() => _chart = v),
          ),
        ),
      body,
      if (!widget.compact) ...[
        const SizedBox(height: 10),
        Semantics(
          label: textSummary(context, p, outcome),
          child: ExcludeSemantics(
            child: Text(textSummary(context, p, outcome), style: theme.textTheme.bodySmall),
          ),
        ),
      ],
    ]);
  }

  // ── Choice ──

  Widget _choiceResults(PollView p, PollOutcome o, PollSettings s, String chart) {
    final ordered = [...o.tallies]..sort((a, b) => a.option.sortOrder.compareTo(b.option.sortOrder));
    final abstain = p.abstainOption;
    if (chart == 'calendar' && p.format == PollFormats.date) return _DateCalendar(poll: p, outcome: o);
    if (chart == 'donut') return _Donut(poll: p, tallies: ordered, outcome: o);
    if (chart == 'columns') return _Columns(poll: p, tallies: ordered, outcome: o, settings: s);
    if (p.format == PollFormats.agreement || p.format == PollFormats.consensus) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _StackedBar(poll: p, tallies: ordered, outcome: o),
        const SizedBox(height: 10),
        ..._bars(p, ordered, o, s),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ..._bars(p, ordered, o, s),
      if (abstain != null)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(tr(context, 'Abstained: ${o.abstentions}', 'Abstenciones: ${o.abstentions}'), style: Theme.of(context).textTheme.labelMedium),
        ),
      if (p.multi)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            tr(
              context,
              'Bars show the share of the ${o.totalVoters} voters who picked each option. Of all ${o.totalSelections} selections, the top option got ${o.tallies.isEmpty ? 0 : (o.selectionShare(o.tallies.first) * 100).round()}%.',
              'Las barras muestran el porcentaje de los ${o.totalVoters} votantes que eligió cada opción. De las ${o.totalSelections} selecciones, la primera obtuvo un ${o.tallies.isEmpty ? 0 : (o.selectionShare(o.tallies.first) * 100).round()}%.',
            ),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ..._otherAnswers(p),
    ]);
  }

  List<Widget> _bars(PollView p, List<OptionTally> ordered, PollOutcome o, PollSettings s) => [
    for (final t in ordered)
      Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: ResultBar(
          label: optionLabel(context, p, t.option),
          value: o.voterShare(t),
          trailing: '${(o.voterShare(t) * 100).round()}% (${t.voters})',
          color: optionColor(context, p, t.option, s),
          leading: OptionLeading(poll: p, option: t.option, size: 26),
          winner: o.winners.contains(t),
          style: s.barStyle,
          duration: pollAnim(context, s),
        ),
      ),
  ];

  List<Widget> _otherAnswers(PollView p) {
    final other = p.options.where((o) => o.isOtherOption).firstOrNull;
    final texts = [for (final v in other?.votes ?? const []) voteBody(v.responseText) ?? ''].where((t) => t.trim().isNotEmpty).toList();
    if (texts.isEmpty) return const [];
    return [
      const SizedBox(height: 8),
      Text(tr(context, '“Other” answers', 'Respuestas en “Otra”'), style: Theme.of(context).textTheme.labelLarge),
      for (final t in texts) Padding(padding: const EdgeInsets.only(top: 4), child: Text('• $t')),
    ];
  }

  // ── Per option ──

  Widget _perOptionResults(PollView p, PollOutcome o, PollSettings s) {
    final theme = Theme.of(context);
    switch (p.spec.prefix) {
      case 'rank':
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, t) in o.tallies.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: PrismSurface(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(children: [
                  SizedBox(width: 28, child: Text('${i + 1}', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
                  OptionLeading(poll: p, option: t.option, size: 26),
                  const SizedBox(width: 6),
                  Expanded(child: Text(optionLabel(context, p, t.option))),
                  Text(
                    tr(context, '${t.score.round()} pts · avg #${t.average?.toStringAsFixed(1) ?? '—'}', '${t.score.round()} pts · media #${t.average?.toStringAsFixed(1) ?? '—'}'),
                    style: theme.textTheme.labelMedium,
                  ),
                ]),
              ),
            ),
          Text(tr(context, 'Points: first place earns the most (Borda count).', 'Puntos: el primer puesto suma más (recuento Borda).'), style: theme.textTheme.bodySmall),
        ]);
      case 'rating':
        final stars = (p.meta.config['stars'] as num?)?.toInt() ?? 5;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final t in o.tallies)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(child: Text(optionLabel(context, p, t.option), style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600))),
                  Icon(PhosphorIcons.star(PhosphorIconsStyle.fill), size: 14, color: theme.colorScheme.primary),
                  const SizedBox(width: 4),
                  Text(t.average == null ? '—' : '${t.average!.toStringAsFixed(1)} / $stars · ${t.voters}', style: theme.textTheme.labelMedium),
                ]),
                const SizedBox(height: 4),
                _Distribution(counts: [for (var n = stars; n >= 1; n--) (tr(context, '$n★', '$n★'), t.extra['$n'] ?? 0)]),
              ]),
            ),
        ]);
      case 'points':
        final total = o.tallies.fold<double>(0, (a, t) => a + t.score);
        return Column(children: [
          for (final t in o.tallies)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: ResultBar(
                label: optionLabel(context, p, t.option),
                value: total == 0 ? 0 : t.score / total,
                trailing: tr(context, '${t.score.round()} pts', '${t.score.round()} pts'),
                color: optionColor(context, p, t.option, s),
                winner: o.winners.contains(t),
                style: s.barStyle,
              ),
            ),
        ]);
      case 'avail':
        return _Heatmap(poll: p, outcome: o);
      default:
        final cols = p.spec.prefix == 'col' ? [for (final x in (p.meta.config['columns'] as List? ?? const [])) '$x'] : null;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final t in [...o.tallies]..sort((a, b) => a.option.sortOrder.compareTo(b.option.sortOrder)))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(optionLabel(context, p, t.option), style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                _Distribution(counts: [
                  for (final (i, c) in (cols ?? p.meta.option(t.option.id).choices).indexed) (c, t.extra['$i'] ?? 0),
                ]),
              ]),
            ),
        ]);
    }
  }

  // ── Single answer ──

  Widget _singleResults(PollView p) {
    final theme = Theme.of(context);
    switch (p.format) {
      case PollFormats.slider:
        final n = numberSummary(p);
        final unit = p.meta.config['unit'] as String? ?? '';
        String f(double? x) => x == null ? '—' : '${x == x.roundToDouble() ? x.round() : x.toStringAsFixed(1)}$unit';
        final lo = (p.meta.config['min'] as num?)?.toDouble() ?? 0;
        final hi = (p.meta.config['max'] as num?)?.toDouble() ?? 10;
        const buckets = 10;
        final counts = List.filled(buckets, 0);
        for (final v in n.values) {
          final i = hi == lo ? 0 : (((v - lo) / (hi - lo)) * buckets).floor().clamp(0, buckets - 1);
          counts[i]++;
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Wrap(spacing: 8, runSpacing: 8, children: [
            PollChipLabel(label: tr(context, 'Average ${f(n.mean)}', 'Media ${f(n.mean)}'), icon: PhosphorIcons.equals()),
            PollChipLabel(label: tr(context, 'Median ${f(n.median)}', 'Mediana ${f(n.median)}'), icon: PhosphorIcons.chartLine()),
            PollChipLabel(label: tr(context, 'Range ${f(n.min)}–${f(n.max)}', 'Rango ${f(n.min)}–${f(n.max)}'), icon: PhosphorIcons.arrowsHorizontal()),
            PollChipLabel(label: tr(context, '${n.count} answers', '${n.count} respuestas'), icon: PhosphorIcons.users()),
          ]),
          const SizedBox(height: 10),
          SizedBox(height: 80, child: _Histogram(counts: counts)),
        ]);
      case PollFormats.questionnaire:
        final qs = questionsOf(p);
        final answers = questionnaireAnswers(p);
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tr(context, '${answers.length} responses', '${answers.length} respuestas'), style: theme.textTheme.labelLarge),
          const SizedBox(height: 8),
          for (final (i, q) in qs.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('${i + 1}. ${q.text}', style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                if (q.kind == 'text')
                  for (final a in answers)
                    if ('${a['$i'] ?? ''}'.trim().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text('• ${a['$i']}'))
                    else const SizedBox.shrink()
                else if (q.kind == 'scale')
                  _Distribution(counts: [for (var n = q.min; n <= q.max; n++) ('$n', answers.where((a) => a['$i'] == n).length)])
                else
                  _Distribution(counts: [
                    for (final (ci, c) in q.effectiveChoices.indexed)
                      (q.kind == 'yesno' ? tr(context, c, ci == 0 ? 'Sí' : 'No') : c, answers.where((a) => a['$i'] == ci || (a['$i'] is List && (a['$i'] as List).contains(ci))).length),
                  ]),
              ]),
            ),
        ]);
      default:
        final answers = writtenAnswers(p);
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tr(context, '${answers.length} answers', '${answers.length} respuestas'), style: theme.textTheme.labelLarge),
          const SizedBox(height: 6),
          for (final a in answers)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: PrismSurface(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(answerText(a)),
                  if (!p.isAnonymous && !isHashedVoter(a.memberId)) ...[const SizedBox(height: 6), PollMemberTag(memberId: a.memberId, size: 16)],
                ]),
              ),
            ),
        ]);
    }
  }
}

/// Plain-language results for screen readers and the page footer.
String textSummary(BuildContext context, PollView p, PollOutcome o) {
  final parts = <String>[];
  parts.add(tr(context, '${o.totalVoters} voted.', 'Votaron ${o.totalVoters}.'));
  if (o.leader != null) {
    parts.add(tr(context, 'Leading: ${optionLabel(context, p, o.leader!.option)}.', 'En cabeza: ${optionLabel(context, p, o.leader!.option)}.'));
  } else if (o.tied) {
    parts.add(tr(context, 'Tied: ${o.winners.map((w) => optionLabel(context, p, w.option)).join(', ')}.', 'Empate: ${o.winners.map((w) => optionLabel(context, p, w.option)).join(', ')}.'));
  }
  if (o.runnerUp != null) parts.add(tr(context, 'Runner-up: ${optionLabel(context, p, o.runnerUp!.option)}.', 'Segunda: ${optionLabel(context, p, o.runnerUp!.option)}.'));
  if (o.abstentions > 0) parts.add(tr(context, '${o.abstentions} abstained.', '${o.abstentions} se abstuvieron.'));
  if (p.spec.engine == PollEngine.choice) {
    for (final t in o.tallies) {
      parts.add('${optionLabel(context, p, t.option)}: ${t.voters} (${(o.voterShare(t) * 100).round()}%)');
    }
  }
  return parts.join(' ');
}

class _OutcomeSummary extends ConsumerWidget {
  const _OutcomeSummary({required this.poll, required this.outcome});
  final PollView poll;
  final PollOutcome outcome;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = poll;
    final o = outcome;
    final theme = Theme.of(context);
    final eligible = eligibleMembers(p, ref.watch(audienceContextProvider)) ?? ref.watch(audienceContextProvider).memberIds;
    final finished = p.isFinished(pollNow(ref));
    String label(OptionTally t) => optionLabel(context, p, t.option);
    final rows = <(IconData, String, String)>[
      if (o.leader != null) (PhosphorIcons.crown(), finished ? tr(context, 'Winner', 'Ganadora') : tr(context, 'Leading', 'En cabeza'), label(o.leader!)),
      if (o.tied) (PhosphorIcons.equals(), tr(context, 'Tied', 'Empate'), o.winners.map(label).join(' · ')),
      if (o.runnerUp != null) (PhosphorIcons.medal(), tr(context, 'Runner-up', 'Segunda'), label(o.runnerUp!)),
      (PhosphorIcons.users(), tr(context, 'Participation', 'Participación'), eligible.isEmpty ? '${o.totalVoters}' : '${o.totalVoters} / ${eligible.length}'),
      if (p.abstainOption != null) (PhosphorIcons.handPalm(), tr(context, 'Abstentions', 'Abstenciones'), '${o.abstentions}'),
      if (o.quorumMet != null) (PhosphorIcons.usersThree(), tr(context, 'Minimum participation (${p.meta.quorum})', 'Participación mínima (${p.meta.quorum})'), o.quorumMet! ? tr(context, 'Reached', 'Alcanzada') : tr(context, 'Not reached', 'No alcanzada')),
      if (o.thresholdMet != null) (PhosphorIcons.target(), tr(context, 'Passing threshold (${p.meta.threshold!.round()}%)', 'Umbral (${p.meta.threshold!.round()}%)'), o.thresholdMet! ? tr(context, 'Met', 'Superado') : tr(context, 'Not met', 'No superado')),
      if (o.passed != null && p.format == PollFormats.consensus) (PhosphorIcons.handshake(), tr(context, 'Consensus', 'Consenso'), o.passed! ? tr(context, 'Reached — no blocks', 'Alcanzado: sin bloqueos') : tr(context, 'Not reached', 'No alcanzado')),
      if (o.tied && p.meta.tie == TieRule.revote) (PhosphorIcons.arrowsClockwise(), tr(context, 'Tie rule', 'Regla de empate'), tr(context, 'Needs another vote', 'Necesita otra votación')),
      if (o.tied && p.meta.tie == TieRule.creator) (PhosphorIcons.userFocus(), tr(context, 'Tie rule', 'Regla de empate'), tr(context, 'The creator decides', 'Decide quien la creó')),
      if (p.meta.decision != null) (PhosphorIcons.gavel(), tr(context, 'Decision', 'Decisión'), tr(context, DecisionStatus.label(p.meta.decision!).$1, DecisionStatus.label(p.meta.decision!).$2)),
    ];
    return PrismSurface(
      padding: const EdgeInsets.all(12),
      child: Column(children: [
        for (final (icon, k, v) in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(children: [
              Icon(icon, size: 16, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(child: Text(k, style: theme.textTheme.bodyMedium)),
              Flexible(child: Text(v, textAlign: TextAlign.end, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700))),
            ]),
          ),
      ]),
    );
  }
}

/// Labelled count bars (rating distributions, matrix rows, questions).
class _Distribution extends StatelessWidget {
  const _Distribution({required this.counts});
  final List<(String, int)> counts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = counts.fold<int>(0, (a, c) => a + c.$2);
    return Column(children: [
      for (final (label, n) in counts)
        Padding(
          padding: const EdgeInsets.only(bottom: 3),
          child: Row(children: [
            SizedBox(width: 92, child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.labelMedium)),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(value: total == 0 ? 0 : n / total, minHeight: 8, backgroundColor: theme.colorScheme.onSurface.withValues(alpha: 0.07)),
              ),
            ),
            SizedBox(width: 36, child: Text('$n', textAlign: TextAlign.end, style: theme.textTheme.labelMedium)),
          ]),
        ),
    ]);
  }
}

class _Histogram extends StatelessWidget {
  const _Histogram({required this.counts});
  final List<int> counts;
  @override
  Widget build(BuildContext context) {
    final top = counts.fold(0, math.max);
    final c = Theme.of(context).colorScheme.primary;
    return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      for (final n in counts)
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: FractionallySizedBox(
              heightFactor: top == 0 ? 0.02 : math.max(0.02, n / top),
              alignment: Alignment.bottomCenter,
              child: Container(decoration: BoxDecoration(color: c.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(3))),
            ),
          ),
        ),
    ]);
  }
}

class _Columns extends StatelessWidget {
  const _Columns({required this.poll, required this.tallies, required this.outcome, required this.settings});
  final PollView poll;
  final List<OptionTally> tallies;
  final PollOutcome outcome;
  final PollSettings settings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: 180,
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (final t in tallies)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                Text('${(outcome.voterShare(t) * 100).round()}%', style: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Flexible(
                  child: FractionallySizedBox(
                    heightFactor: math.max(0.02, outcome.voterShare(t)),
                    child: Container(
                      decoration: BoxDecoration(color: optionColor(context, poll, t.option, settings).withValues(alpha: 0.55), borderRadius: BorderRadius.circular(6)),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(optionLabel(context, poll, t.option), maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: theme.textTheme.labelSmall),
              ]),
            ),
          ),
      ]),
    );
  }
}

class _Donut extends StatelessWidget {
  const _Donut({required this.poll, required this.tallies, required this.outcome});
  final PollView poll;
  final List<OptionTally> tallies;
  final PollOutcome outcome;

  @override
  Widget build(BuildContext context) {
    final palette = chartPalette(context);
    final total = tallies.fold<int>(0, (a, t) => a + t.voters);
    final theme = Theme.of(context);
    return Row(children: [
      SizedBox(
        width: 140,
        height: 140,
        child: CustomPaint(
          painter: _DonutPainter([for (final t in tallies) t.voters.toDouble()], palette, theme.colorScheme.onSurface.withValues(alpha: 0.08)),
          child: Center(child: Text('${outcome.totalVoters}', style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800))),
        ),
      ),
      const SizedBox(width: 16),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final (i, t) in tallies.indexed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(children: [
                Container(width: 12, height: 12, decoration: BoxDecoration(color: palette[i % palette.length], shape: i.isEven ? BoxShape.circle : BoxShape.rectangle)),
                const SizedBox(width: 6),
                Expanded(child: Text(optionLabel(context, poll, t.option), maxLines: 1, overflow: TextOverflow.ellipsis)),
                Text(total == 0 ? '0%' : '${(t.voters / total * 100).round()}% (${t.voters})', style: theme.textTheme.labelMedium),
              ]),
            ),
          const SizedBox(height: 4),
          Text(tr(context, 'Slices are shares of all selections.', 'Las porciones son sobre todas las selecciones.'), style: theme.textTheme.bodySmall),
        ]),
      ),
    ]);
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.values, this.colors, this.track);
  final List<double> values;
  final List<Color> colors;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final stroke = size.width * 0.16;
    final r = rect.deflate(stroke / 2);
    final total = values.fold<double>(0, (a, b) => a + b);
    canvas.drawArc(r, 0, math.pi * 2, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = track);
    if (total == 0) return;
    var start = -math.pi / 2;
    for (final (i, v) in values.indexed) {
      if (v == 0) continue;
      final sweep = v / total * math.pi * 2;
      canvas.drawArc(r, start, math.max(0, sweep - 0.03), false, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = colors[i % colors.length]);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) => old.values.join() != values.join();
}

/// Agreement / consensus as one stacked bar with a labelled legend.
class _StackedBar extends StatelessWidget {
  const _StackedBar({required this.poll, required this.tallies, required this.outcome});
  final PollView poll;
  final List<OptionTally> tallies;
  final PollOutcome outcome;

  @override
  Widget build(BuildContext context) {
    final palette = chartPalette(context);
    final total = tallies.fold<int>(0, (a, t) => a + t.voters);
    if (total == 0) return const SizedBox.shrink();
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        height: 22,
        child: Row(children: [
          for (final (i, t) in tallies.indexed)
            if (t.voters > 0)
              Expanded(
                flex: t.voters,
                child: Container(
                  color: palette[i % palette.length].withValues(alpha: 0.75),
                  alignment: Alignment.center,
                  child: Text('${(t.voters / total * 100).round()}%', style: Theme.of(context).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700, color: Colors.black87)),
                ),
              ),
        ]),
      ),
    );
  }
}

/// Availability: slots by yes / maybe / no, best first.
class _Heatmap extends StatelessWidget {
  const _Heatmap({required this.poll, required this.outcome});
  final PollView poll;
  final PollOutcome outcome;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final voters = math.max(1, outcome.totalVoters);
    final slots = [...outcome.tallies]..sort((a, b) => a.option.text.compareTo(b.option.text));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final t in slots)
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Semantics(
            label: tr(context, '${optionLabel(context, poll, t.option)}: ${t.extra['yes'] ?? 0} yes, ${t.extra['maybe'] ?? 0} maybe, ${t.extra['no'] ?? 0} no', '${optionLabel(context, poll, t.option)}: ${t.extra['yes'] ?? 0} sí, ${t.extra['maybe'] ?? 0} quizás, ${t.extra['no'] ?? 0} no'),
            excludeSemantics: true,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: cs.primary.withValues(alpha: 0.08 + 0.5 * (t.score / voters).clamp(0, 1)),
                borderRadius: BorderRadius.circular(10),
                border: outcome.winners.contains(t) ? Border.all(color: cs.primary, width: 1.5) : null,
              ),
              child: Row(children: [
                if (outcome.winners.contains(t)) ...[Icon(PhosphorIcons.crown(), size: 14), const SizedBox(width: 4)],
                Expanded(child: Text(optionLabel(context, poll, t.option), style: theme.textTheme.bodyMedium)),
                PollMetaItem(icon: PhosphorIcons.check(), text: '${t.extra['yes'] ?? 0}'),
                const SizedBox(width: 8),
                PollMetaItem(icon: PhosphorIcons.question(), text: '${t.extra['maybe'] ?? 0}'),
                const SizedBox(width: 8),
                PollMetaItem(icon: PhosphorIcons.x(), text: '${t.extra['no'] ?? 0}'),
              ]),
            ),
          ),
        ),
      Text(tr(context, 'Darker means more people are free.', 'Más oscuro significa más gente libre.'), style: theme.textTheme.bodySmall),
    ]);
  }
}

/// Date-poll results laid out on month grids.
class _DateCalendar extends StatelessWidget {
  const _DateCalendar({required this.poll, required this.outcome});
  final PollView poll;
  final PollOutcome outcome;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final byDay = <DateTime, OptionTally>{};
    for (final t in outcome.tallies) {
      final d = DateTime.tryParse(t.option.text);
      if (d != null) byDay[DateTime(d.year, d.month, d.day)] = t;
    }
    if (byDay.isEmpty) return const SizedBox.shrink();
    final months = {for (final d in byDay.keys) DateTime(d.year, d.month)}.toList()..sort();
    final top = byDay.values.fold<int>(0, (m, t) => math.max(m, t.voters));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final m in months) ...[
        Text(fmtDate(context, m).replaceAll(RegExp(r'\d+,?\s*'), '').trim().isEmpty ? '${m.year}-${m.month}' : MaterialLocalizations.of(context).formatMonthYear(m), style: theme.textTheme.labelLarge),
        const SizedBox(height: 6),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 4,
          crossAxisSpacing: 4,
          children: [
            for (var i = 0; i < (DateTime(m.year, m.month).weekday - 1); i++) const SizedBox.shrink(),
            for (var d = 1; d <= DateTime(m.year, m.month + 1, 0).day; d++)
              () {
                final t = byDay[DateTime(m.year, m.month, d)];
                return Container(
                  decoration: BoxDecoration(
                    color: t == null ? null : theme.colorScheme.primary.withValues(alpha: 0.12 + 0.6 * (top == 0 ? 0 : t.voters / top)),
                    borderRadius: BorderRadius.circular(8),
                    border: t != null && outcome.winners.contains(t) ? Border.all(color: theme.colorScheme.primary, width: 1.5) : null,
                  ),
                  alignment: Alignment.center,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text('$d', style: theme.textTheme.labelSmall?.copyWith(color: t == null ? theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5) : null)),
                    if (t != null) Text('${t.voters}', style: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w800)),
                  ]),
                );
              }(),
          ],
        ),
        const SizedBox(height: 10),
      ],
    ]);
  }
}

/// Tournament bracket: finished rounds, then the current round.
class BracketView extends ConsumerWidget {
  const BracketView({super.key, required this.pollId, this.showCurrent = false});
  final String pollId;
  final bool showCurrent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(pollViewProvider(pollId));
    if (p == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final byId = <String, PollOption>{for (final o in p.options) o.id: o};
    final rounds = bracketHistory(p);
    String name(String? id) => id == null ? tr(context, 'bye', 'libre') : byId[id]?.text ?? '—';
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final (i, r) in rounds.indexed)
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: SizedBox(
              width: 170,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(tr(context, 'Round ${i + 1}', 'Ronda ${i + 1}'), style: theme.textTheme.labelLarge),
                const SizedBox(height: 6),
                for (final m in r.matches)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: PrismSurface(
                      padding: const EdgeInsets.all(8),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        for (final (id, v) in [(m.a, m.va), (m.b, m.vb)])
                          Row(children: [
                            if (id == m.winner) Icon(PhosphorIcons.caretRight(PhosphorIconsStyle.fill), size: 12) else const SizedBox(width: 12),
                            Expanded(child: Text(name(id), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: id == m.winner ? FontWeight.w700 : FontWeight.w400))),
                            if (id != null) Text('$v', style: theme.textTheme.labelSmall),
                          ]),
                      ]),
                    ),
                  ),
              ]),
            ),
          ),
        if (showCurrent && tournamentChampion(p) == null)
          SizedBox(
            width: 170,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(tr(context, 'Round ${p.meta.round} (now)', 'Ronda ${p.meta.round} (actual)'), style: theme.textTheme.labelLarge),
              const SizedBox(height: 6),
              for (final m in tournamentMatches(p))
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: PrismSurface(
                    padding: const EdgeInsets.all(8),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      for (final id in [m.$1, m.$2])
                        Row(children: [
                          Expanded(child: Text(name(id), maxLines: 1, overflow: TextOverflow.ellipsis)),
                          if (id != null) Text('${byId[id]?.votes.where((v) => v.responseText == 'round:${p.meta.round}').length ?? 0}', style: theme.textTheme.labelSmall),
                        ]),
                    ]),
                  ),
                ),
            ]),
          ),
        if (tournamentChampion(p) case final c?)
          SizedBox(
            width: 150,
            child: PrismSurface(
              padding: const EdgeInsets.all(10),
              child: Column(children: [
                Icon(PhosphorIcons.trophy(PhosphorIconsStyle.fill), color: theme.colorScheme.primary),
                Text(name(c), textAlign: TextAlign.center, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              ]),
            ),
          ),
      ]),
    );
  }
}
