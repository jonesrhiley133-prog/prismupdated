import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';

import 'package:prism_plurality/domain/models/poll_option.dart';
import 'package:prism_plurality/features/polls/hub/poll_data.dart';
import 'package:prism_plurality/features/polls/hub/poll_model.dart';
import 'package:prism_plurality/features/polls/hub/poll_results.dart';
import 'package:prism_plurality/features/polls/hub/poll_widgets.dart';
import 'package:prism_plurality/features/polls/providers/poll_providers.dart';
import 'package:prism_plurality/features/school/hub/school_widgets.dart' show askText;
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Votes in any poll format. Used inside expanded cards ([compact]) and on
/// the poll page's Vote tab.
class PollVotePanel extends ConsumerStatefulWidget {
  const PollVotePanel({super.key, required this.pollId, this.compact = false});
  final String pollId;
  final bool compact;

  @override
  ConsumerState<PollVotePanel> createState() => _PollVotePanelState();
}

class _PollVotePanelState extends ConsumerState<PollVotePanel> {
  String? _loadedFor;
  int _loadedVotes = -1;
  Set<String> _sel = {};
  final _other = TextEditingController();
  final _reason = TextEditingController();
  final _text = TextEditingController();
  Map<String, String> _values = {};
  List<String> _order = [];
  double? _slider;
  Map<String, dynamic> _answers = {};
  bool _anon = false;
  bool _busy = false;
  bool _editing = false;

  @override
  void dispose() {
    _other.dispose();
    _reason.dispose();
    _text.dispose();
    super.dispose();
  }

  /// Loads the member's current answers into the form.
  void _load(PollView p, String? member) {
    final mine = member == null ? const <PollVoteRef>[] : memberVotes(p, member);
    final sig = mine.map((v) => v.voteId).join();
    if (_loadedFor == '$member' && _loadedVotes == sig.hashCode) return;
    _loadedFor = '$member';
    _loadedVotes = sig.hashCode;
    _editing = false;
    _sel = {for (final v in mine) v.option.id};
    final other = mine.where((v) => v.option.isOtherOption).firstOrNull;
    _other.text = voteBody(other?.response) ?? '';
    _reason.text = mine.map((v) => voteReason(v.response)).whereType<String>().firstOrNull ?? '';
    final prefix = p.spec.prefix;
    _values = {
      if (prefix != null && p.spec.engine == PollEngine.perOption)
        for (final v in mine) v.option.id: ?responseValue(voteBody(v.response), prefix),
    };
    final counted = _counted(p);
    if (prefix == 'rank') {
      final ranked = [...counted]..sort((a, b) {
        final ra = int.tryParse(_values[a.id] ?? '') ?? 999;
        final rb = int.tryParse(_values[b.id] ?? '') ?? 999;
        return ra.compareTo(rb);
      });
      _order = [for (final o in ranked) o.id];
    }
    final single = mine.where((v) => v.option.id == p.answerOption?.id).firstOrNull;
    final body = voteBody(single?.response);
    _text.text = p.spec.prefix == 'text' ? (responseValue(body, 'text') ?? '') : '';
    _slider = responseNum(body, 'value');
    final ans = responseValue(body, 'ans');
    _answers = ans == null ? {} : Map<String, dynamic>.from(jsonDecode(ans) as Map);
    _anon = mine.any((v) => isHashedVoter(v.voteId)) || (p.meta.optionalAnonymity && member != null && p.voters.contains(hashedVoterKey(p.id, member)));
  }

  List<PollOption> _counted(PollView p) {
    final abstain = p.abstainOption?.id;
    final list = [
      for (final o in p.choices)
        if (o.id != abstain && !o.isOtherOption) o,
    ];
    if (!p.meta.randomize) return list;
    final seed = '${p.id}${ref.read(pollIdentityProvider)}'.hashCode;
    return list..shuffle(math.Random(seed));
  }

  Future<void> _run(Future<void> Function() f, String done) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await f();
      if (mounted) {
        unawaited(HapticFeedback.selectionClick());
        PrismToast.success(context, message: done);
        setState(() => _editing = false);
      }
    } catch (e) {
      if (mounted) PrismToast.error(context, message: '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String get _saved => tr(context, 'Vote saved', 'Voto guardado');

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(pollViewProvider(widget.pollId));
    if (p == null) return const SizedBox.shrink();
    final now = pollNow(ref);
    final s = ref.watch(pollSettingsProvider);
    final (:member, :eligible) = pollVoter(ref, p);
    _load(p, member);
    final voted = memberHasVoted(p, member);
    final open = p.isOpen(now);
    final canEdit = open && eligible && member != null && (!voted || p.meta.allowChange || _editing && p.meta.allowChange);
    final seeResults = canSeeResults(p, member, now);
    final theme = Theme.of(context);

    final notices = <Widget>[];
    if (p.status(now) == PollStatus.scheduled && p.opensAt != null) {
      notices.add(_Notice(PhosphorIcons.calendarPlus(), tr(context, 'Opens ${fmtDayTime(context, p.opensAt!)}', 'Abre ${fmtDayTime(context, p.opensAt!)}')));
    } else if (!open) {
      notices.add(_Notice(PhosphorIcons.lockSimple(), tr(context, 'Voting has ended.', 'La votación ha terminado.')));
    } else if (member == null) {
      notices.add(_Notice(PhosphorIcons.userCircle(), tr(context, 'Add a headmate to vote.', 'Añade un headmate para votar.')));
    } else if (!eligible) {
      notices.add(_Notice(PhosphorIcons.prohibit(), tr(context, 'This poll is for other headmates.', 'Esta encuesta es para otros headmates.')));
    } else if (voted && !p.meta.allowChange) {
      notices.add(_Notice(PhosphorIcons.sealCheck(), tr(context, 'Your vote is in. This poll doesn’t allow changes.', 'Tu voto está registrado. Esta encuesta no permite cambios.')));
    }

    final body = switch (p.spec.engine) {
      PollEngine.choice => _choice(p, s, canEdit, seeResults, voted, member),
      PollEngine.perOption => _perOption(p, s, canEdit, member),
      PollEngine.single => _single(p, s, canEdit, member),
      PollEngine.tournament => _tournament(p, s, open && eligible && member != null, seeResults, member),
    };

    final showSummary = seeResults && p.spec.engine != PollEngine.choice && p.spec.engine != PollEngine.tournament && (voted || !open) && p.voters.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (open && member != null && ref.watch(pollMembersProvider).length > 1) ...[
          _VotingAs(poll: p, member: member, compact: widget.compact),
          const SizedBox(height: 8),
        ],
        ...notices,
        if (notices.isNotEmpty) const SizedBox(height: 8),
        body,
        if (!seeResults && p.voters.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              p.meta.results == ResultsVisibility.afterClose
                  ? tr(context, 'Results appear when the poll closes.', 'Los resultados aparecen al cerrar.')
                  : tr(context, 'Vote to see the results.', 'Vota para ver los resultados.'),
              style: theme.textTheme.bodySmall,
            ),
          ),
        if (showSummary) ...[
          const SizedBox(height: 12),
          PollResultsView(pollId: p.id, compact: true),
        ],
        if (open && eligible && member != null) _footerExtras(p, voted, member),
      ],
    );
  }

  // ── Shared footer: reason, anonymity, suggest, withdraw ──

  bool _needsButton(PollView p) =>
      p.spec.engine != PollEngine.tournament &&
      !(p.spec.engine == PollEngine.choice && !p.multi && p.meta.reason == 'off' && !p.options.any((o) => o.isOtherOption && _sel.contains(o.id)));

  Widget _reasonField(PollView p) {
    if (p.meta.reason == 'off') return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: PrismTextField(
        controller: _reason,
        labelText: p.meta.reason == 'required'
            ? tr(context, 'Why? (required)', '¿Por qué? (obligatorio)')
            : tr(context, 'Why? (optional)', '¿Por qué? (opcional)'),
        maxLines: 3,
        minLines: 1,
      ),
    );
  }

  String? get _reasonText => _reason.text.trim().isEmpty ? null : _reason.text.trim();

  bool _reasonOk(PollView p) => p.meta.reason != 'required' || _reasonText != null;

  Widget _footerExtras(PollView p, bool voted, String member) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
        if (p.meta.optionalAnonymity && !voted)
          PrismChip(
            label: tr(context, 'Vote anonymously', 'Votar en anónimo'),
            selected: _anon,
            avatar: Icon(PhosphorIcons.eyeSlash(), size: 16),
            onTap: () => setState(() => _anon = !_anon),
          ),
        if (p.meta.allowSuggestions && p.spec.engine == PollEngine.choice)
          PrismButton(
            label: tr(context, 'Suggest an option', 'Sugerir opción'),
            icon: PhosphorIcons.lightbulb(),
            density: PrismControlDensity.compact,
            onPressed: () async {
              final dup = tr(context, 'That option is already there.', 'Esa opción ya existe.');
              final added = tr(context, 'Option added', 'Opción añadida');
              final t = await askText(context, title: tr(context, 'Suggest an option', 'Sugerir opción'));
              if (t == null || t.isEmpty || !mounted) return;
              if (p.options.any((o) => o.text.trim().toLowerCase() == t.toLowerCase())) {
                PrismToast.show(context, message: dup);
                return;
              }
              await _run(() => ref.read(pollActionsProvider).suggest(p, member, t), added);
            },
          ),
        if (voted && !p.meta.allowChange && p.meta.allowWithdraw || voted && p.meta.allowWithdraw)
          PrismButton(
            label: tr(context, 'Withdraw my vote', 'Retirar mi voto'),
            icon: PhosphorIcons.arrowCounterClockwise(),
            tone: PrismButtonTone.subtle,
            density: PrismControlDensity.compact,
            onPressed: () => _run(() => ref.read(pollActionsProvider).withdraw(p, member), tr(context, 'Vote withdrawn', 'Voto retirado')),
          ),
      ]),
    );
  }

  Widget _submit(PollView p, {required bool enabled, required VoidCallback onPressed, String? problem}) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(children: [
        if (problem != null)
          Expanded(child: Text(problem, style: Theme.of(context).textTheme.bodySmall))
        else
          const Spacer(),
        PrismButton(
          label: memberHasVoted(p, ref.read(pollIdentityProvider)) ? tr(context, 'Update vote', 'Actualizar voto') : tr(context, 'Submit vote', 'Enviar voto'),
          icon: PhosphorIcons.paperPlaneTilt(),
          tone: PrismButtonTone.filled,
          enabled: enabled && !_busy && problem == null,
          onPressed: onPressed,
        ),
      ]),
    );
  }

  // ── Choice formats ──

  Widget _choice(PollView p, PollSettings s, bool canEdit, bool seeResults, bool voted, String? member) {
    final outcome = computeOutcome(p);
    final byId = {for (final t in outcome.tallies) t.option.id: t};
    final showNumbers = seeResults && (voted || !p.isOpen(pollNow(ref)) || p.meta.results == ResultsVisibility.always && p.voters.isNotEmpty);
    final abstain = p.abstainOption;
    final list = [..._counted(p), ?abstain, ...p.options.where((o) => o.isOtherOption)];
    final multi = p.multi;
    final min = p.meta.minSelect;
    final max = p.meta.maxSelect;

    void tap(PollOption o) {
      if (!canEdit || member == null) return;
      if (!multi) {
        setState(() => _sel = {o.id});
        if (!_needsButton(p)) {
          _run(() => ref.read(pollActionsProvider).voteChoice(p, member, {o.id}, anonymously: _anon), _saved);
        }
        return;
      }
      setState(() {
        if (abstain != null && o.id == abstain.id) {
          _sel = _sel.contains(o.id) ? {} : {o.id};
          return;
        }
        _sel.remove(abstain?.id);
        if (_sel.contains(o.id)) {
          _sel.remove(o.id);
        } else if (max == null || _sel.length < max) {
          _sel.add(o.id);
        } else {
          PrismToast.show(context, message: tr(context, 'You can pick up to $max.', 'Puedes elegir hasta $max.'));
        }
      });
    }

    String? problem;
    if (multi && _sel.isNotEmpty && !_sel.contains(abstain?.id)) {
      if (min != null && _sel.length < min) problem = tr(context, 'Pick at least $min.', 'Elige al menos $min.');
    }
    if (_sel.isEmpty) problem = tr(context, 'Pick an option.', 'Elige una opción.');
    if (!_reasonOk(p)) problem = tr(context, 'Add a reason to vote.', 'Añade un motivo para votar.');
    final otherSelected = p.options.any((o) => o.isOtherOption && _sel.contains(o.id));
    if (otherSelected && _other.text.trim().isEmpty) problem = tr(context, 'Write your “Other” answer.', 'Escribe tu respuesta en “Otra”.');

    Widget optionsView;
    if (p.format == PollFormats.image) {
      optionsView = _imageGrid(p, s, list, byId, outcome, showNumbers, tap, canEdit);
    } else if (p.format == PollFormats.thisOrThat && list.length >= 2) {
      optionsView = _thisOrThat(p, s, list, byId, outcome, showNumbers, tap, canEdit);
    } else if ((p.format == PollFormats.emoji || p.format == PollFormats.scale) && !showNumbers) {
      optionsView = Wrap(spacing: 8, runSpacing: 8, children: [
        for (final o in list)
          Semantics(
            button: true,
            selected: _sel.contains(o.id),
            label: optionLabel(context, p, o),
            child: PrismSurface(
              padding: EdgeInsets.symmetric(horizontal: p.format == PollFormats.emoji ? 12 : 16, vertical: 10),
              tone: _sel.contains(o.id) ? PrismSurfaceTone.accent : PrismSurfaceTone.subtle,
              borderColor: _sel.contains(o.id) ? Theme.of(context).colorScheme.primary : null,
              onTap: canEdit ? () => tap(o) : null,
              child: Text(optionLabel(context, p, o), style: TextStyle(fontSize: p.format == PollFormats.emoji ? 28 : 18, fontWeight: FontWeight.w700)),
            ),
          ),
      ]);
    } else {
      optionsView = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final o in list)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: _OptionRow(
              poll: p,
              option: o,
              tally: byId[o.id],
              outcome: outcome,
              selected: _sel.contains(o.id),
              multi: multi,
              showNumbers: showNumbers,
              settings: s,
              onTap: canEdit ? () => tap(o) : null,
            ),
          ),
      ]);
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (multi && canEdit && (min != null || max != null))
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(
            min != null && max != null
                ? tr(context, 'Pick $min–$max options', 'Elige de $min a $max opciones')
                : max != null
                ? tr(context, 'Pick up to $max', 'Elige hasta $max')
                : tr(context, 'Pick at least $min', 'Elige al menos $min'),
            style: Theme.of(context).textTheme.labelMedium,
          ),
        ),
      optionsView,
      if (showNumbers && multi)
        Text(
          tr(context, 'Percentages are of voters (${outcome.totalVoters}); each voter could pick several.', 'Los porcentajes son sobre votantes (${outcome.totalVoters}); cada cual pudo elegir varias.'),
          style: Theme.of(context).textTheme.bodySmall,
        ),
      if (otherSelected && canEdit)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: PrismTextField(controller: _other, labelText: tr(context, 'Your answer', 'Tu respuesta'), onChanged: (_) => setState(() {})),
        ),
      if (canEdit) _reasonField(p),
      if (canEdit && _needsButton(p))
        _submit(
          p,
          enabled: true,
          problem: problem,
          onPressed: () => _run(
            () => ref.read(pollActionsProvider).voteChoice(p, member!, _sel, otherText: otherSelected ? _other.text.trim() : null, reason: _reasonText, anonymously: _anon),
            _saved,
          ),
        ),
    ]);
  }

  String _trailing(PollView p, OptionTally? t, PollOutcome o) {
    if (t == null) return '0';
    final pct = (o.voterShare(t) * 100).round();
    return '$pct% (${t.voters})';
  }

  Widget _imageGrid(PollView p, PollSettings s, List<PollOption> list, Map<String, OptionTally> byId, PollOutcome outcome, bool showNumbers, void Function(PollOption) tap, bool canEdit) {
    final theme = Theme.of(context);
    return LayoutBuilder(builder: (context, box) {
      final cols = box.maxWidth > 520 ? 3 : 2;
      final w = (box.maxWidth - (cols - 1) * 8) / cols;
      return Wrap(spacing: 8, runSpacing: 8, children: [
        for (final o in list)
          SizedBox(
            width: w,
            child: Semantics(
              button: true,
              selected: _sel.contains(o.id),
              label: '${o.text}${p.meta.option(o.id).description != null ? ', ${p.meta.option(o.id).description}' : ''}${showNumbers ? ', ${_trailing(p, byId[o.id], outcome)}' : ''}',
              child: PrismSurface(
                padding: EdgeInsets.zero,
                borderColor: _sel.contains(o.id) ? theme.colorScheme.primary : null,
                onTap: canEdit ? () => tap(o) : null,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  AspectRatio(
                    aspectRatio: 4 / 3,
                    child: p.meta.option(o.id).image != null
                        ? PrismMediaView(id: p.meta.option(o.id).image!)
                        : Container(color: theme.colorScheme.onSurface.withValues(alpha: 0.06), child: Icon(PhosphorIcons.image(), size: 32)),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Row(children: [
                      if (_sel.contains(o.id)) ...[Icon(PhosphorIcons.checkCircle(PhosphorIconsStyle.fill), size: 16), const SizedBox(width: 4)],
                      Expanded(child: Text(o.isOtherOption ? tr(context, 'Other', 'Otra') : o.text, maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.labelLarge)),
                      if (showNumbers) Text(_trailing(p, byId[o.id], outcome), style: theme.textTheme.labelMedium),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
      ]);
    });
  }

  Widget _thisOrThat(PollView p, PollSettings s, List<PollOption> list, Map<String, OptionTally> byId, PollOutcome outcome, bool showNumbers, void Function(PollOption) tap, bool canEdit) {
    final theme = Theme.of(context);
    Widget side(PollOption o) => Expanded(
      child: Semantics(
        button: true,
        selected: _sel.contains(o.id),
        label: '${o.text}${showNumbers ? ', ${_trailing(p, byId[o.id], outcome)}' : ''}',
        child: PrismSurface(
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 10),
          tone: _sel.contains(o.id) ? PrismSurfaceTone.accent : PrismSurfaceTone.subtle,
          borderColor: _sel.contains(o.id) ? theme.colorScheme.primary : null,
          onTap: canEdit ? () => tap(o) : null,
          child: Column(children: [
            OptionLeading(poll: p, option: o, size: 40),
            const SizedBox(height: 6),
            Text(o.text, textAlign: TextAlign.center, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            if (showNumbers) ...[const SizedBox(height: 4), Text(_trailing(p, byId[o.id], outcome), style: theme.textTheme.labelLarge)],
          ]),
        ),
      ),
    );
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      side(list[0]),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 30), child: Text(tr(context, 'or', 'o'), style: theme.textTheme.labelLarge)),
      side(list[1]),
    ]);
  }

  // ── Per-option formats ──

  Widget _perOption(PollView p, PollSettings s, bool canEdit, String? member) {
    final prefix = p.spec.prefix!;
    final counted = _counted(p);
    final theme = Theme.of(context);
    if (prefix == 'rank' && (_order.length != counted.length || !_order.every((id) => counted.any((o) => o.id == id)))) {
      _order = [for (final o in counted) o.id];
    }
    final byId = {for (final o in counted) o.id: o};
    String? problem;
    Widget content;
    switch (prefix) {
      case 'rank':
        content = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(
            p.format == PollFormats.priority
                ? tr(context, 'Most important first. Drag, or use the arrows.', 'Lo más importante primero. Arrastra o usa las flechas.')
                : tr(context, 'Favourite first. Drag, or use the arrows.', 'Tu favorita primero. Arrastra o usa las flechas.'),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 6),
          ReorderableListView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            onReorderItem: canEdit
                ? (from, to) => setState(() {
                    final x = _order.removeAt(from);
                    _order.insert(to, x);
                  })
                : (_, _) {},
            children: [
              for (final (i, id) in _order.indexed)
                Padding(
                  key: ValueKey(id),
                  padding: const EdgeInsets.only(bottom: 6),
                  child: PrismSurface(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    child: Row(children: [
                      SizedBox(width: 26, child: Text('${i + 1}', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
                      OptionLeading(poll: p, option: byId[id]!, size: 28),
                      const SizedBox(width: 6),
                      Expanded(child: Text(optionLabel(context, p, byId[id]!), style: theme.textTheme.bodyMedium)),
                      if (canEdit) ...[
                        PrismIconButton(icon: PhosphorIcons.caretUp(), tooltip: tr(context, 'Move up', 'Subir'), enabled: i > 0, onPressed: () => setState(() => _order.insert(i - 1, _order.removeAt(i)))),
                        PrismIconButton(icon: PhosphorIcons.caretDown(), tooltip: tr(context, 'Move down', 'Bajar'), enabled: i < _order.length - 1, onPressed: () => setState(() => _order.insert(i + 1, _order.removeAt(i)))),
                        ReorderableDragStartListener(index: i, child: Padding(padding: const EdgeInsets.all(6), child: Icon(PhosphorIcons.dotsSixVertical(), size: 20))),
                      ],
                    ]),
                  ),
                ),
            ],
          ),
        ]);
        if (canEdit) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            content,
            _reasonField(p),
            _submit(
              p,
              enabled: true,
              problem: _reasonOk(p) ? null : tr(context, 'Add a reason to vote.', 'Añade un motivo para votar.'),
              onPressed: () => _run(() => ref.read(pollActionsProvider).votePerOption(p, member!, {for (final (i, id) in _order.indexed) id: '${i + 1}'}, reason: _reasonText, anonymously: _anon), _saved),
            ),
          ]);
        }
        return content;
      case 'rating':
        final stars = (p.meta.config['stars'] as num?)?.toInt() ?? 5;
        content = Column(children: [
          for (final o in counted)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: PrismSurface(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                child: Row(children: [
                  OptionLeading(poll: p, option: o, size: 28),
                  const SizedBox(width: 6),
                  Expanded(child: Text(optionLabel(context, p, o))),
                  for (var n = 1; n <= stars; n++)
                    Semantics(
                      button: true,
                      label: tr(context, '$n of $stars stars for ${o.text}', '$n de $stars estrellas para ${o.text}'),
                      selected: (int.tryParse(_values[o.id] ?? '') ?? 0) >= n,
                      child: InkResponse(
                        radius: 18,
                        onTap: canEdit ? () => setState(() => _values[o.id] = '$n') : null,
                        child: Padding(
                          padding: const EdgeInsets.all(3),
                          child: Icon(
                            (int.tryParse(_values[o.id] ?? '') ?? 0) >= n ? PhosphorIcons.star(PhosphorIconsStyle.fill) : PhosphorIcons.star(),
                            size: 22,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ),
                    ),
                ]),
              ),
            ),
        ]);
        if (_values.isEmpty) problem = tr(context, 'Rate at least one option.', 'Puntúa al menos una opción.');
      case 'points':
        final budget = (p.meta.config['budget'] as num?)?.toInt() ?? 100;
        final step = math.max(1, (budget / 20).round());
        final used = _values.values.fold<int>(0, (sum, v) => sum + (int.tryParse(v) ?? 0));
        content = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(
            tr(context, '${budget - used} of $budget points left', 'Quedan ${budget - used} de $budget puntos'),
            style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700, color: used > budget ? theme.colorScheme.error : null),
          ),
          const SizedBox(height: 6),
          for (final o in counted)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: PrismSurface(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                child: Row(children: [
                  OptionLeading(poll: p, option: o, size: 28),
                  const SizedBox(width: 6),
                  Expanded(child: Text(optionLabel(context, p, o))),
                  PrismIconButton(
                    icon: PhosphorIcons.minus(),
                    tooltip: tr(context, 'Fewer points', 'Menos puntos'),
                    enabled: canEdit && (int.tryParse(_values[o.id] ?? '') ?? 0) > 0,
                    onPressed: () => setState(() => _values[o.id] = '${math.max(0, (int.tryParse(_values[o.id] ?? '') ?? 0) - step)}'),
                  ),
                  SizedBox(width: 40, child: Text(_values[o.id] ?? '0', textAlign: TextAlign.center, style: theme.textTheme.titleSmall)),
                  PrismIconButton(
                    icon: PhosphorIcons.plus(),
                    tooltip: tr(context, 'More points', 'Más puntos'),
                    enabled: canEdit && used < budget,
                    onPressed: () => setState(() => _values[o.id] = '${(int.tryParse(_values[o.id] ?? '') ?? 0) + math.min(step, budget - used)}'),
                  ),
                ]),
              ),
            ),
        ]);
        if (used == 0) problem = tr(context, 'Give out some points.', 'Reparte algunos puntos.');
        if (used > budget) problem = tr(context, 'That’s more than $budget points.', 'Son más de $budget puntos.');
      case 'avail':
        content = Column(children: [
          for (final o in counted)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: PrismSurface(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                child: Row(children: [
                  Expanded(child: Text(optionLabel(context, p, o), style: theme.textTheme.bodyMedium)),
                  for (final (k, en, es, icon) in [
                    ('yes', 'Yes', 'Sí', PhosphorIcons.check()),
                    ('maybe', 'Maybe', 'Quizás', PhosphorIcons.question()),
                    ('no', 'No', 'No', PhosphorIcons.x()),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: PrismChip(
                        label: tr(context, en, es),
                        avatar: Icon(icon, size: 14),
                        selected: _values[o.id] == k,
                        onTap: canEdit ? () => setState(() => _values[o.id] = k) : () {},
                      ),
                    ),
                ]),
              ),
            ),
        ]);
        if (_values.isEmpty) problem = tr(context, 'Mark at least one time.', 'Marca al menos una franja.');
      default: // col (matrix) and pick (preferences)
        content = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final o in counted)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: PrismSurface(
                padding: const EdgeInsets.all(10),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(optionLabel(context, p, o), style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final (i, c) in (prefix == 'col' ? [for (final x in (p.meta.config['columns'] as List? ?? const [])) '$x'] : p.meta.option(o.id).choices).indexed)
                      PrismChip(label: c, selected: _values[o.id] == '$i', onTap: canEdit ? () => setState(() => _values[o.id] = '$i') : () {}),
                  ]),
                ]),
              ),
            ),
        ]);
        if (_values.isEmpty) problem = tr(context, 'Answer at least one row.', 'Responde al menos una fila.');
    }
    if (!_reasonOk(p)) problem = tr(context, 'Add a reason to vote.', 'Añade un motivo para votar.');
    if (!canEdit) return content;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      content,
      _reasonField(p),
      _submit(p, enabled: true, problem: problem, onPressed: () => _run(() => ref.read(pollActionsProvider).votePerOption(p, member!, _values, reason: _reasonText, anonymously: _anon), _saved)),
    ]);
  }

  // ── Single-answer formats ──

  Widget _single(PollView p, PollSettings s, bool canEdit, String? member) {
    final theme = Theme.of(context);
    final actions = ref.read(pollActionsProvider);
    switch (p.format) {
      case PollFormats.slider:
        final c = p.meta.config;
        final lo = (c['min'] as num?)?.toDouble() ?? 0;
        final hi = (c['max'] as num?)?.toDouble() ?? 10;
        final step = (c['step'] as num?)?.toDouble() ?? 1;
        final unit = c['unit'] as String? ?? '';
        final v = (_slider ?? (lo + hi) / 2).clamp(lo, hi);
        String fmt(double x) => '${x == x.roundToDouble() ? x.round() : x.toStringAsFixed(1)}$unit';
        final divisions = ((hi - lo) / step).round();
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(child: Text(fmt(v), style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800))),
          Slider(
            value: v,
            min: lo,
            max: hi,
            divisions: divisions > 0 && divisions <= 1000 ? divisions : null,
            label: fmt(v),
            semanticFormatterCallback: fmt,
            onChanged: canEdit ? (x) => setState(() => _slider = x) : null,
          ),
          Row(children: [Text(fmt(lo), style: theme.textTheme.bodySmall), const Spacer(), Text(fmt(hi), style: theme.textTheme.bodySmall)]),
          if (canEdit) _reasonField(p),
          if (canEdit)
            _submit(p, enabled: true, problem: _reasonOk(p) ? null : tr(context, 'Add a reason to vote.', 'Añade un motivo para votar.'), onPressed: () => _run(() => actions.voteSingle(p, member!, fmt(v).replaceAll(unit, ''), reason: _reasonText, anonymously: _anon), _saved)),
        ]);
      case PollFormats.questionnaire:
        final qs = questionsOf(p);
        final missing = [
          for (final (i, q) in qs.indexed)
            if (q.required && (_answers['$i'] == null || _answers['$i'] == '' || _answers['$i'] is List && (_answers['$i'] as List).isEmpty)) i,
        ];
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, q) in qs.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: PrismSurface(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${i + 1}. ${q.text}${q.required ? ' *' : ''}', style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  _questionInput(q, '$i', canEdit),
                ]),
              ),
            ),
          if (canEdit)
            _submit(
              p,
              enabled: true,
              problem: missing.isEmpty ? null : tr(context, 'Answer the required questions.', 'Responde las preguntas obligatorias.'),
              onPressed: () => _run(() => actions.voteSingle(p, member!, jsonEncode(_answers), anonymously: _anon), tr(context, 'Answers saved', 'Respuestas guardadas')),
            ),
        ]);
      default: // open, feedback
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (p.format == PollFormats.feedback)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(children: [
                Icon(PhosphorIcons.eyeSlash(), size: 16),
                const SizedBox(width: 6),
                Expanded(child: Text(tr(context, 'Answers are anonymous. Names are never shown or stored with them.', 'Las respuestas son anónimas. Los nombres nunca se muestran ni se guardan.'), style: theme.textTheme.bodySmall)),
              ]),
            ),
          PrismTextField(controller: _text, enabled: canEdit, labelText: tr(context, 'Your answer', 'Tu respuesta'), maxLines: 6, minLines: 2, onChanged: (_) => setState(() {})),
          if (canEdit)
            _submit(
              p,
              enabled: true,
              problem: _text.text.trim().isEmpty ? tr(context, 'Write an answer.', 'Escribe una respuesta.') : null,
              onPressed: () => _run(() => actions.voteSingle(p, member!, _text.text.trim(), anonymously: _anon), tr(context, 'Answer saved', 'Respuesta guardada')),
            ),
        ]);
    }
  }

  Widget _questionInput(Question q, String key, bool canEdit) {
    switch (q.kind) {
      case 'text':
        return _AnswerField(initial: '${_answers[key] ?? ''}', enabled: canEdit, onChanged: (v) => setState(() => _answers[key] = v));
      case 'scale':
        return Wrap(spacing: 6, runSpacing: 6, children: [
          for (var n = q.min; n <= q.max; n++)
            PrismChip(label: '$n', selected: _answers[key] == n, onTap: canEdit ? () => setState(() => _answers[key] = n) : () {}),
        ]);
      case 'multi':
        final cur = [for (final x in (_answers[key] as List? ?? const [])) x as int];
        return Wrap(spacing: 6, runSpacing: 6, children: [
          for (final (i, c) in q.effectiveChoices.indexed)
            PrismChip(
              label: c,
              selected: cur.contains(i),
              onTap: canEdit ? () => setState(() => _answers[key] = cur.contains(i) ? (cur..remove(i)) : [...cur, i]) : () {},
            ),
        ]);
      default: // single, yesno
        return Wrap(spacing: 6, runSpacing: 6, children: [
          for (final (i, c) in q.effectiveChoices.indexed)
            PrismChip(label: q.kind == 'yesno' ? tr(context, c, i == 0 ? 'Sí' : 'No') : c, selected: _answers[key] == i, onTap: canEdit ? () => setState(() => _answers[key] = i) : () {}),
        ]);
    }
  }

  // ── Tournament ──

  Widget _tournament(PollView p, PollSettings s, bool canVote, bool seeResults, String? member) {
    final theme = Theme.of(context);
    final champ = tournamentChampion(p);
    if (champ != null) {
      final o = p.options.where((x) => x.id == champ).firstOrNull;
      return PrismSurface(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Icon(PhosphorIcons.trophy(PhosphorIconsStyle.fill), size: 28, color: theme.colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(child: Text(tr(context, 'Winner: ${o?.text ?? '—'}', 'Ganadora: ${o?.text ?? '—'}'), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
        ]),
      );
    }
    final round = 'round:${p.meta.round}';
    final matches = tournamentMatches(p);
    final byId = {for (final o in p.options) o.id: o};
    final keys = member == null ? <String>{} : memberKeys(p, member);
    int count(String id) => byId[id]?.votes.where((v) => v.responseText == round).length ?? 0;
    bool mine(String id) => byId[id]?.votes.any((v) => v.responseText == round && keys.contains(v.memberId)) ?? false;
    final open = p.isOpen(pollNow(ref));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(tr(context, 'Round ${p.meta.round} · ${matches.length} matchups', 'Ronda ${p.meta.round} · ${matches.length} enfrentamientos'), style: theme.textTheme.labelLarge),
      const SizedBox(height: 6),
      for (final m in matches)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: m.$2 == null
              ? PrismSurface(padding: const EdgeInsets.all(10), child: Text(tr(context, '${byId[m.$1]?.text} moves on (no opponent)', '${byId[m.$1]?.text} pasa de ronda (sin rival)')))
              : Row(children: [
                  for (final (i, id) in [m.$1, m.$2!].indexed) ...[
                    if (i == 1) Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: Text(tr(context, 'vs', 'vs'), style: theme.textTheme.labelMedium)),
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: mine(id),
                        label: '${byId[id]?.text}${seeResults ? ', ${count(id)}' : ''}',
                        child: PrismSurface(
                          padding: const EdgeInsets.all(10),
                          borderColor: mine(id) ? theme.colorScheme.primary : null,
                          tone: mine(id) ? PrismSurfaceTone.accent : PrismSurfaceTone.subtle,
                          onTap: canVote && byId[id] != null ? () => _run(() => ref.read(pollActionsProvider).voteMatch(p, member!, m, id), _saved) : null,
                          child: Column(children: [
                            if (byId[id] != null) OptionLeading(poll: p, option: byId[id]!, size: 32),
                            Text(byId[id]?.text ?? '—', textAlign: TextAlign.center, style: theme.textTheme.labelLarge),
                            if (seeResults) Text('${count(id)}', style: theme.textTheme.labelSmall),
                          ]),
                        ),
                      ),
                    ),
                  ],
                ]),
        ),
      if (open && !widget.compact && p.voters.isNotEmpty)
        Align(
          alignment: Alignment.centerRight,
          child: PrismButton(
            label: matches.length == 1 ? tr(context, 'Finish tournament', 'Terminar torneo') : tr(context, 'Finish round', 'Terminar ronda'),
            icon: PhosphorIcons.flagCheckered(),
            onPressed: () => _run(() => ref.read(pollActionsProvider).advanceTournament(p), tr(context, 'Round finished', 'Ronda terminada')),
          ),
        ),
      if (bracketHistory(p).isNotEmpty && !widget.compact) ...[const SizedBox(height: 8), BracketView(pollId: p.id)],
    ]);
  }
}

class _AnswerField extends StatefulWidget {
  const _AnswerField({required this.initial, required this.enabled, required this.onChanged});
  final String initial;
  final bool enabled;
  final ValueChanged<String> onChanged;
  @override
  State<_AnswerField> createState() => _AnswerFieldState();
}

class _AnswerFieldState extends State<_AnswerField> {
  late final _c = TextEditingController(text: widget.initial);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PrismTextField(controller: _c, enabled: widget.enabled, maxLines: 4, minLines: 1, onChanged: widget.onChanged);
}

class _Notice extends StatelessWidget {
  const _Notice(this.icon, this.text);
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(children: [
      Icon(icon, size: 16, color: theme.colorScheme.onSurfaceVariant),
      const SizedBox(width: 6),
      Expanded(child: Text(text, style: theme.textTheme.bodySmall)),
    ]);
  }
}

/// One choice row: selectable, and a result bar once results are visible.
class _OptionRow extends ConsumerWidget {
  const _OptionRow({
    required this.poll,
    required this.option,
    required this.tally,
    required this.outcome,
    required this.selected,
    required this.multi,
    required this.showNumbers,
    required this.settings,
    this.onTap,
  });
  final PollView poll;
  final PollOption option;
  final OptionTally? tally;
  final PollOutcome outcome;
  final bool selected;
  final bool multi;
  final bool showNumbers;
  final PollSettings settings;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final label = optionLabel(context, poll, option);
    final extra = poll.meta.option(option.id);
    final color = optionColor(context, poll, option, settings);
    final share = tally == null ? 0.0 : outcome.voterShare(tally!);
    final isWinner = showNumbers && outcome.winners.any((w) => w.option.id == option.id) && !poll.isOpen(DateTime.now());
    final marker = Icon(
      multi
          ? (selected ? PhosphorIcons.checkSquare(PhosphorIconsStyle.fill) : PhosphorIcons.square())
          : (selected ? PhosphorIcons.radioButton(PhosphorIconsStyle.fill) : PhosphorIcons.circle()),
      size: 20,
      color: selected ? cs.primary : cs.onSurfaceVariant,
    );
    final lead = Row(mainAxisSize: MainAxisSize.min, children: [
      if (onTap != null) ...[marker, const SizedBox(width: 8)],
      OptionLeading(poll: poll, option: option, size: 30),
    ]);
    final row = showNumbers
        ? ResultBar(
            label: label,
            value: share,
            trailing: '${(share * 100).round()}% (${tally?.voters ?? 0})',
            color: color,
            leading: lead,
            selected: selected,
            winner: isWinner,
            style: settings.barStyle,
            duration: pollAnim(context, settings),
          )
        : Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: selected ? color.withValues(alpha: 0.16) : cs.onSurface.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: selected ? color.withValues(alpha: 0.85) : cs.outlineVariant.withValues(alpha: 0.5), width: selected ? 1.5 : 1),
            ),
            child: Row(children: [
              lead,
              const SizedBox(width: 8),
              Expanded(child: Text(label, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: selected ? FontWeight.w700 : FontWeight.w500))),
            ]),
          );
    return Semantics(
      button: onTap != null,
      selected: selected,
      inMutuallyExclusiveGroup: !multi,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          row,
          if (extra.description != null || extra.suggestedBy != null || extra.attachment != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 2),
              child: Wrap(spacing: 8, children: [
                if (extra.description != null) Text(extra.description!, style: theme.textTheme.bodySmall),
                if (extra.attachment != null) PollMetaItem(icon: PhosphorIcons.paperclip(), text: extra.attachment!),
                if (extra.suggestedBy != null) ...[
                  Text(tr(context, 'Suggested by', 'Sugerida por'), style: theme.textTheme.bodySmall),
                  PollMemberTag(memberId: extra.suggestedBy!, size: 16),
                ],
              ]),
            ),
        ]),
      ),
    );
  }
}

/// "Voting as" identity picker. Defaults to the primary fronter.
class _VotingAs extends ConsumerWidget {
  const _VotingAs({required this.poll, required this.member, required this.compact});
  final PollView poll;
  final String member;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctx = ref.watch(audienceContextProvider);
    final eligible = eligibleMembers(poll, ctx);
    return Align(
      alignment: Alignment.centerLeft,
      child: Semantics(
        button: true,
        label: tr(context, 'Change who is voting', 'Cambiar quién vota'),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () async {
            final picked = await pickPollMembers(context, ref, title: tr(context, 'Vote as', 'Votar como'), selected: [member], single: true, only: eligible);
            final id = picked?.firstOrNull;
            if (id != null) ref.read(votingAsProvider.notifier).setMember(id);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(tr(context, 'Voting as', 'Votas como'), style: Theme.of(context).textTheme.labelMedium),
              const SizedBox(width: 6),
              PollMemberTag(memberId: member, size: compact ? 18 : 22),
              Icon(PhosphorIcons.caretDown(), size: 14),
            ]),
          ),
        ),
      ),
    );
  }
}
