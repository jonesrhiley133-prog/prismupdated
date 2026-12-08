import 'dart:async';

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import 'package:prism_plurality/core/router/app_routes.dart';
import 'package:prism_plurality/domain/models/models.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_cards_data.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_cards_editors.dart';
import 'package:prism_plurality/features/chat/providers/chat_providers.dart';
import 'package:prism_plurality/features/links/models/record_ref.dart';
import 'package:prism_plurality/features/links/providers/link_providers.dart';
import 'package:prism_plurality/features/links/views/record_opener.dart';
import 'package:prism_plurality/features/media_hub/media_data.dart';
import 'package:prism_plurality/features/media_hub/views/media_item_screen.dart';
import 'package:prism_plurality/features/media_hub/views/media_widgets.dart';
import 'package:prism_plurality/features/members/providers/member_groups_providers.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/member_avatar.dart';

/// Extra renderers registered by later phases (letters, capsules, …) so this
/// file doesn't depend on them.
final Map<CardType, Widget Function(BuildContext, WidgetRef, CardContext)>
cardRenderers = {};

String cardTypeLabel(BuildContext c, CardType t) => switch (t) {
  CardType.poll => tr(c, 'Poll', 'Encuesta'),
  CardType.checklist => tr(c, 'Checklist', 'Lista'),
  CardType.decision => tr(c, 'Decision', 'Decisión'),
  CardType.event => tr(c, 'Event', 'Evento'),
  CardType.countdown => tr(c, 'Countdown', 'Cuenta atrás'),
  CardType.mood => tr(c, 'Mood check-in', 'Ánimo'),
  CardType.note => tr(c, 'Note', 'Nota'),
  CardType.announcement => tr(c, 'Announcement', 'Anuncio'),
  CardType.quote => tr(c, 'Quote', 'Cita'),
  CardType.greeting => tr(c, 'Card', 'Tarjeta'),
  CardType.profile => tr(c, 'Profile', 'Perfil'),
  CardType.compare => tr(c, 'Before & after', 'Antes y después'),
  CardType.carousel => tr(c, 'Gallery', 'Galería'),
  CardType.questionnaire => tr(c, 'Questions', 'Preguntas'),
  CardType.contact => tr(c, 'Contact', 'Contacto'),
  CardType.memory => tr(c, 'Memory', 'Recuerdo'),
  CardType.share => tr(c, 'Shared from Prism', 'Compartido de Prism'),
  CardType.capsule => tr(c, 'Time capsule', 'Cápsula del tiempo'),
  CardType.letter => tr(c, 'Letter', 'Carta'),
  CardType.activity => tr(c, 'Activity', 'Actividad'),
  CardType.handover => tr(c, 'Handover', 'Relevo'),
};

IconData cardTypeIcon(CardType t) => switch (t) {
  CardType.poll => Icons.poll_outlined,
  CardType.checklist => Icons.checklist,
  CardType.decision => Icons.balance,
  CardType.event => Icons.event,
  CardType.countdown => Icons.hourglass_bottom,
  CardType.mood => Icons.mood,
  CardType.note => Icons.sticky_note_2_outlined,
  CardType.announcement => Icons.campaign_outlined,
  CardType.quote => Icons.format_quote,
  CardType.greeting => Icons.card_giftcard,
  CardType.profile => Icons.badge_outlined,
  CardType.compare => Icons.compare,
  CardType.carousel => Icons.collections_outlined,
  CardType.questionnaire => Icons.quiz_outlined,
  CardType.contact => Icons.contact_page_outlined,
  CardType.memory => Icons.auto_awesome_outlined,
  CardType.share => Icons.link,
  CardType.capsule => Icons.lock_clock_outlined,
  CardType.letter => Icons.mail_outline,
  CardType.activity => Icons.extension_outlined,
  CardType.handover => Icons.swap_horizontal_circle_outlined,
};

Map<String, Member> _members(WidgetRef ref) => {
  for (final m in ref.watch(allMembersProvider).value ?? const <Member>[])
    m.id: m,
};

String _name(Map<String, Member> m, String? id) =>
    id == null ? '—' : (m[id]?.name ?? '—');

String _day(DateTime d) {
  final l = d.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${l.year}-${two(l.month)}-${two(l.day)}';
}

String _dayTime(DateTime d) {
  final l = d.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${_day(d)} ${two(l.hour)}:${two(l.minute)}';
}

/// Renders an interactive card message inside the existing bubble.
class ChatCardView extends ConsumerWidget {
  const ChatCardView({
    super.key,
    required this.cardId,
    required this.typeName,
    required this.fallback,
    required this.canInteract,
    required this.textColor,
    this.fallbackBuilder,
  });

  final String cardId;
  final String typeName;
  final String fallback;
  final bool canInteract;
  final Color textColor;

  /// Renders [fallback] like an ordinary message when the card can't be shown.
  final Widget Function(String text)? fallbackBuilder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final card = ref.watch(chatCardProvider(cardId));
    Widget plain(String note) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (fallback.isNotEmpty)
          fallbackBuilder?.call(fallback) ??
              Text(fallback, style: TextStyle(color: textColor)),
        Text(
          note,
          style: TextStyle(
            color: textColor.withValues(alpha: 0.6),
            fontSize: 12,
            fontStyle: FontStyle.italic,
          ),
        ),
      ],
    );
    if (card == null) {
      return plain(
        tr(
          context,
          'This card is no longer available.',
          'Esta tarjeta ya no está disponible.',
        ),
      );
    }
    final type = card.type;
    if (!card.supported || type == null) {
      return plain(
        tr(
          context,
          'Update Prism to use this card.',
          'Actualiza Prism para usar esta tarjeta.',
        ),
      );
    }
    final me = ref.watch(speakingAsProvider);
    final ctx = CardContext(
      card: card,
      me: me,
      canInteract: canInteract && me != null,
      textColor: textColor,
    );
    final body = switch (type) {
      CardType.poll => _PollBody(ctx),
      CardType.checklist => _ChecklistBody(ctx),
      CardType.decision => _DecisionBody(ctx),
      CardType.event => _EventBody(ctx),
      CardType.countdown => _CountdownBody(ctx),
      CardType.mood => _MoodBody(ctx),
      CardType.note => _NoteBody(ctx),
      CardType.announcement => _AnnouncementBody(ctx),
      CardType.quote => _QuoteBody(ctx),
      CardType.greeting => _GreetingBody(ctx),
      CardType.profile => _ProfileBody(ctx),
      CardType.compare => _CompareBody(ctx),
      CardType.carousel => _CarouselBody(ctx),
      CardType.questionnaire => _QuestionsBody(ctx),
      CardType.contact => _ContactBody(ctx),
      CardType.memory => _MemoryBody(ctx),
      CardType.share => _ShareBody(ctx),
      _ =>
        cardRenderers[type]?.call(context, ref, ctx) ??
            plain(
              tr(
                context,
                'Update Prism to use this card.',
                'Actualiza Prism para usar esta tarjeta.',
              ),
            ),
    };
    return Semantics(
      container: true,
      label: '${cardTypeLabel(context, type)}: ${card.title}',
      child: CardShell(
        type: type,
        title: card.title,
        textColor: textColor,
        onEdit: canInteract && me != null && editableCard(type)
            ? () => editCard(context, ref, card)
            : null,
        child: body,
      ),
    );
  }
}

class CardContext {
  const CardContext({
    required this.card,
    required this.me,
    required this.canInteract,
    required this.textColor,
  });
  final ChatCard card;
  final String? me;
  final bool canInteract;
  final Color textColor;
  Json get d => card.data;
  TextStyle get muted =>
      TextStyle(color: textColor.withValues(alpha: 0.7), fontSize: 12.5);
  TextStyle get body => TextStyle(color: textColor, fontSize: 14.5);
  void update(WidgetRef ref, Json Function(Json) f) =>
      unawaited(ref.read(chatCardActionsProvider).update(card.id, f));
}

/// The frame shared by every card: type label, title and an edit button.
class CardShell extends StatelessWidget {
  const CardShell({
    super.key,
    required this.type,
    required this.title,
    required this.textColor,
    required this.child,
    this.onEdit,
  });
  final CardType type;
  final String title;
  final Color textColor;
  final Widget child;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final r = PrismShapes.of(context).radius(12);
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 220, maxWidth: 360),
      child: Container(
        margin: const EdgeInsets.only(top: 2, bottom: 2),
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
        decoration: BoxDecoration(
          color: textColor.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(r),
          border: Border.all(color: textColor.withValues(alpha: 0.14)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(
                  cardTypeIcon(type),
                  size: 15,
                  color: textColor.withValues(alpha: 0.7),
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    cardTypeLabel(context, type).toUpperCase(),
                    style: TextStyle(
                      color: textColor.withValues(alpha: 0.7),
                      fontSize: 10.5,
                      letterSpacing: 0.6,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (onEdit != null)
                  Semantics(
                    button: true,
                    label: tr(context, 'Edit card', 'Editar tarjeta'),
                    child: InkWell(
                      onTap: onEdit,
                      borderRadius: BorderRadius.circular(20),
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Icon(
                          Icons.edit_outlined,
                          size: 16,
                          color: textColor.withValues(alpha: 0.6),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            if (title.trim().isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                title,
                style: TextStyle(
                  color: textColor,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 6),
            child,
          ],
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.value, required this.color});
  final double value;
  final Color color;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(4),
    child: LinearProgressIndicator(
      value: value.isNaN ? 0 : value.clamp(0, 1),
      minHeight: 6,
      color: color,
      backgroundColor: color.withValues(alpha: 0.15),
    ),
  );
}

// ── Poll ─────────────────────────────────────────────────────────────────────

class _PollBody extends ConsumerWidget {
  const _PollBody(this.c);
  final CardContext c;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = c.d;
    final options = PollCard.options(d);
    final tally = PollCard.tally(d);
    final mine = PollCard.votes(d)[c.me] ?? const [];
    final total = tally.values.fold<int>(0, (a, b) => a + b);
    final closed =
        c.card.closed || (c.card.deadline?.isBefore(DateTime.now()) ?? false);
    final accent = Theme.of(context).colorScheme.primary;
    final anonymous = d['anonymous'] == true;
    final votes = PollCard.votes(d);
    final members = _members(ref);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final o in options)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: c.canInteract && !closed
                  ? () => c.update(
                      ref,
                      (x) => PollCard.vote(x, c.me!, '${o['id']}'),
                    )
                  : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          mine.contains('${o['id']}')
                              ? (d['multi'] == true
                                    ? Icons.check_box
                                    : Icons.radio_button_checked)
                              : (d['multi'] == true
                                    ? Icons.check_box_outline_blank
                                    : Icons.radio_button_unchecked),
                          size: 18,
                          color: c.textColor.withValues(alpha: 0.8),
                        ),
                        const SizedBox(width: 6),
                        Expanded(child: Text('${o['text']}', style: c.body)),
                        Text('${tally['${o['id']}'] ?? 0}', style: c.muted),
                      ],
                    ),
                    const SizedBox(height: 4),
                    _Bar(
                      value: total == 0
                          ? 0
                          : (tally['${o['id']}'] ?? 0) / total,
                      color: accent,
                    ),
                    if (!anonymous)
                      Builder(
                        builder: (_) {
                          final who = [
                            for (final e in votes.entries)
                              if (e.value.contains('${o['id']}'))
                                _name(members, e.key),
                          ];
                          return who.isEmpty
                              ? const SizedBox.shrink()
                              : Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    who.join(', '),
                                    style: c.muted.copyWith(fontSize: 11),
                                  ),
                                );
                        },
                      ),
                  ],
                ),
              ),
            ),
          ),
        Text(
          [
            '${PollCard.voters(d)} ${tr(context, 'voted', 'votaron')}',
            if (d['multi'] == true)
              tr(context, 'multiple choice', 'varias opciones'),
            if (closed)
              tr(context, 'closed', 'cerrada')
            else if (c.card.deadline != null)
              '${tr(context, 'until', 'hasta')} ${_dayTime(c.card.deadline!)}',
          ].join(' · '),
          style: c.muted,
        ),
        if (c.canInteract && c.card.creatorId == c.me)
          Align(
            alignment: Alignment.centerLeft,
            child: PrismButton(
              label: closed
                  ? tr(context, 'Reopen', 'Reabrir')
                  : tr(context, 'Close poll', 'Cerrar'),
              density: PrismControlDensity.compact,
              tone: PrismButtonTone.subtle,
              onPressed: () => c.update(
                ref,
                (x) =>
                    {...x, 'closed': !closed, 'deadline': null}
                      ..remove('deadline'),
              ),
            ),
          ),
      ],
    );
  }
}

// ── Checklist ────────────────────────────────────────────────────────────────

class _ChecklistBody extends ConsumerWidget {
  const _ChecklistBody(this.c);
  final CardContext c;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = c.d;
    final items = ChecklistCard.items(d);
    final p = ChecklistCard.progress(d);
    final members = _members(ref);
    final accent = Theme.of(context).colorScheme.primary;
    final desc = '${d['desc'] ?? ''}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (desc.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(desc, style: c.muted),
          ),
        Row(
          children: [
            Expanded(
              child: _Bar(
                value: p.total == 0 ? 0 : p.done / p.total,
                color: accent,
              ),
            ),
            const SizedBox(width: 8),
            Text('${p.done}/${p.total}', style: c.muted),
          ],
        ),
        const SizedBox(height: 4),
        for (final i in items)
          Padding(
            padding: EdgeInsets.only(
              left: 16.0 * ((i['depth'] as num?)?.toInt() ?? 0),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: c.canInteract
                  ? () => c.update(
                      ref,
                      (x) => ChecklistCard.toggle(x, '${i['id']}', c.me!),
                    )
                  : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      checked: i['done'] == true,
                      child: Icon(
                        i['done'] == true
                            ? Icons.check_circle
                            : Icons.radio_button_unchecked,
                        size: 19,
                        color: i['done'] == true
                            ? accent
                            : c.textColor.withValues(alpha: 0.6),
                      ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${i['text']}',
                            style: c.body.copyWith(
                              decoration: i['done'] == true
                                  ? TextDecoration.lineThrough
                                  : null,
                              color: c.textColor.withValues(
                                alpha: i['done'] == true ? 0.6 : 1,
                              ),
                            ),
                          ),
                          if ([
                            i['assignee'],
                            i['due'],
                            i['note'],
                            i['doneBy'],
                          ].any((v) => v != null))
                            Text(
                              [
                                if (i['assignee'] != null)
                                  '→ ${_name(members, '${i['assignee']}')}',
                                if (DateTime.tryParse('${i['due'] ?? ''}')
                                    case final due?)
                                  '${tr(context, 'due', 'vence')} ${_day(due)}',
                                if (i['done'] == true && i['doneBy'] != null)
                                  '✓ ${_name(members, '${i['doneBy']}')}',
                                if (i['note'] != null) '${i['note']}',
                              ].join(' · '),
                              style: c.muted.copyWith(fontSize: 11.5),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (c.card.history.isNotEmpty)
          Align(
            alignment: Alignment.centerLeft,
            child: PrismButton(
              label: tr(context, 'History', 'Historial'),
              density: PrismControlDensity.compact,
              tone: PrismButtonTone.subtle,
              onPressed: () => showCardHistory(context, ref, c.card),
            ),
          ),
      ],
    );
  }
}

Future<void> showCardHistory(
  BuildContext context,
  WidgetRef ref,
  ChatCard card,
) {
  final members = {
    for (final m in ref.read(allMembersProvider).value ?? const <Member>[])
      m.id: m,
  };
  String verb(String a) => switch (a) {
    'done' => tr(context, 'completed', 'completó'),
    'undone' => tr(context, 'unchecked', 'desmarcó'),
    'vote' => tr(context, 'voted for', 'votó por'),
    'decided' => tr(context, 'decided', 'decidió'),
    'reopened' => tr(context, 'reopened', 'reabrió'),
    'suggested' => tr(context, 'suggested', 'sugirió'),
    _ => a,
  };
  return PrismSheet.show<void>(
    context: context,
    title: tr(context, 'History', 'Historial'),
    builder: (ctx) => ListView(
      shrinkWrap: true,
      children: [
        for (final h in card.history.reversed)
          PrismListRow(
            dense: true,
            title: Text(
              '${_name(members, '${h['by']}')} ${verb('${h['action']}')} ${h['detail'] ?? ''}',
            ),
            subtitle: Text(
              DateTime.tryParse('${h['at']}') == null
                  ? ''
                  : _dayTime(DateTime.parse('${h['at']}')),
            ),
          ),
      ],
    ),
  );
}

// ── Decision ─────────────────────────────────────────────────────────────────

class _DecisionBody extends ConsumerWidget {
  const _DecisionBody(this.c);
  final CardContext c;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = c.d;
    final choices = DecisionCard.choices(d);
    final tally = DecisionCard.tally(d);
    final mine = PollCard.votes(d)[c.me] ?? const [];
    final finalId = d['final'] as String?;
    final accent = Theme.of(context).colorScheme.primary;
    final desc = '${d['desc'] ?? ''}';
    final suggestions = (d['suggestions'] as List?) ?? const [];
    final members = _members(ref);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (desc.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(desc, style: c.muted),
          ),
        if (finalId != null)
          Container(
            padding: const EdgeInsets.all(8),
            margin: const EdgeInsets.only(bottom: 6),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(Icons.verified_outlined, size: 18, color: accent),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${tr(context, 'Decided', 'Decidido')}: ${choices.where((x) => '${x['id']}' == finalId).map((x) => x['text']).firstOrNull ?? '—'}',
                    style: c.body.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        for (final ch in choices)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: c.canInteract && finalId == null
                  ? () => c.update(
                      ref,
                      (x) => DecisionCard.vote(x, c.me!, '${ch['id']}'),
                    )
                  : null,
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          mine.contains('${ch['id']}')
                              ? Icons.how_to_vote
                              : Icons.how_to_vote_outlined,
                          size: 17,
                          color: c.textColor.withValues(alpha: 0.8),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '${ch['text']}',
                            style: c.body.copyWith(fontWeight: FontWeight.w500),
                          ),
                        ),
                        Text('${tally['${ch['id']}'] ?? 0}', style: c.muted),
                      ],
                    ),
                    for (final pro in (ch['pros'] as List?) ?? const [])
                      Text(
                        '＋ $pro',
                        style: c.muted.copyWith(color: Colors.green.shade600),
                      ),
                    for (final con in (ch['cons'] as List?) ?? const [])
                      Text(
                        '－ $con',
                        style: c.muted.copyWith(color: Colors.red.shade400),
                      ),
                  ],
                ),
              ),
            ),
          ),
        for (final s in suggestions)
          if (s is Map)
            Text(
              '💡 ${s['text']} — ${_name(members, '${s['by']}')}',
              style: c.muted,
            ),
        if (c.card.deadline != null && finalId == null)
          Text(
            '${tr(context, 'Decide by', 'Decidir antes de')} ${_dayTime(c.card.deadline!)}',
            style: c.muted,
          ),
        if (c.canInteract)
          Wrap(
            spacing: 4,
            children: [
              PrismButton(
                label: tr(context, 'Suggest', 'Sugerir'),
                density: PrismControlDensity.compact,
                tone: PrismButtonTone.subtle,
                onPressed: () async {
                  final t = await mediaAskText(
                    context,
                    title: tr(context, 'Suggestion', 'Sugerencia'),
                  );
                  if (t != null && t.trim().isNotEmpty) {
                    c.update(
                      ref,
                      (x) => DecisionCard.suggest(x, c.me!, t.trim()),
                    );
                  }
                },
              ),
              PrismButton(
                label: finalId == null
                    ? tr(context, 'Decide', 'Decidir')
                    : tr(context, 'Reopen', 'Reabrir'),
                density: PrismControlDensity.compact,
                tone: PrismButtonTone.subtle,
                onPressed: () async {
                  if (finalId != null) {
                    c.update(ref, (x) => DecisionCard.decide(x, c.me!, null));
                    return;
                  }
                  final pick = await mediaChoose<String>(
                    context,
                    title: tr(context, 'Final decision', 'Decisión final'),
                    options: [
                      for (final ch in choices)
                        ('${ch['id']}', '${ch['text']}', null),
                    ],
                  );
                  if (pick != null)
                    c.update(ref, (x) => DecisionCard.decide(x, c.me!, pick));
                },
              ),
              if (c.card.history.isNotEmpty)
                PrismButton(
                  label: tr(context, 'History', 'Historial'),
                  density: PrismControlDensity.compact,
                  tone: PrismButtonTone.subtle,
                  onPressed: () => showCardHistory(context, ref, c.card),
                ),
              if (finalId != null && cardSaveHooks['decision'] != null)
                PrismButton(
                  label: tr(context, 'Save to notes', 'Guardar en notas'),
                  density: PrismControlDensity.compact,
                  tone: PrismButtonTone.subtle,
                  onPressed: () =>
                      cardSaveHooks['decision']!(context, ref, c.card),
                ),
            ],
          ),
      ],
    );
  }
}

/// Hooks other modules register, e.g. "save decision to notes".
final Map<String, Future<void> Function(BuildContext, WidgetRef, ChatCard)>
cardSaveHooks = {};

// ── Event ────────────────────────────────────────────────────────────────────

class _EventBody extends ConsumerWidget {
  const _EventBody(this.c);
  final CardContext c;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = c.d;
    final start = DateTime.tryParse('${d['start'] ?? ''}');
    final end = DateTime.tryParse('${d['end'] ?? ''}');
    final counts = ResponsesCard.countBy(d, 'rsvp');
    final mine = '${ResponsesCard.responses(d)[c.me]?['rsvp'] ?? ''}';
    final members = _members(ref);
    final responses = ResponsesCard.responses(d);
    Widget rsvp(String v, String label) => Padding(
      padding: const EdgeInsets.only(right: 6),
      child: PrismChip(
        label: '$label ${counts[v] ?? 0}',
        selected: mine == v,
        onTap: c.canInteract
            ? () => c.update(
                ref,
                (x) => mine == v
                    ? ResponsesCard.clear(x, c.me!)
                    : ResponsesCard.respond(x, c.me!, {'rsvp': v}),
              )
            : () {},
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (start != null)
          Row(
            children: [
              Icon(
                Icons.schedule,
                size: 16,
                color: c.textColor.withValues(alpha: 0.7),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  d['allDay'] == true
                      ? _day(start)
                      : '${_dayTime(start)}${end == null ? '' : ' – ${_dayTime(end)}'}',
                  style: c.body,
                ),
              ),
            ],
          ),
        if ('${d['place'] ?? ''}'.isNotEmpty)
          Row(
            children: [
              Icon(
                Icons.place_outlined,
                size: 16,
                color: c.textColor.withValues(alpha: 0.7),
              ),
              const SizedBox(width: 6),
              Expanded(child: Text('${d['place']}', style: c.body)),
            ],
          ),
        if ('${d['desc'] ?? ''}'.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('${d['desc']}', style: c.muted),
          ),
        const SizedBox(height: 6),
        Wrap(
          runSpacing: 4,
          children: [
            rsvp('yes', tr(context, 'Going', 'Voy')),
            rsvp('maybe', tr(context, 'Maybe', 'Quizás')),
            rsvp('no', tr(context, 'Can\'t', 'No puedo')),
          ],
        ),
        if (responses.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              [
                for (final e in responses.entries)
                  '${_name(members, e.key)} ${switch ('${e.value['rsvp']}') {
                    'yes' => '✓',
                    'maybe' => '?',
                    _ => '✗',
                  }}',
              ].join(' · '),
              style: c.muted.copyWith(fontSize: 11.5),
            ),
          ),
        if (start != null && cardSaveHooks['event'] != null && c.canInteract)
          PrismButton(
            label: d['calendarId'] == null
                ? tr(context, 'Add to calendar', 'Añadir al calendario')
                : tr(context, 'In your calendar', 'En tu calendario'),
            icon: Icons.event_available,
            density: PrismControlDensity.compact,
            tone: PrismButtonTone.subtle,
            enabled: d['calendarId'] == null,
            onPressed: () => cardSaveHooks['event']!(context, ref, c.card),
          ),
      ],
    );
  }
}

// ── Countdown ────────────────────────────────────────────────────────────────

class _CountdownBody extends StatefulWidget {
  const _CountdownBody(this.c);
  final CardContext c;
  @override
  State<_CountdownBody> createState() => _CountdownBodyState();
}

class _CountdownBodyState extends State<_CountdownBody> {
  Timer? _t;
  @override
  void initState() {
    super.initState();
    // Minute precision keeps this cheap; it only ticks while built.
    _t = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted && TickerMode.valuesOf(context).enabled) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final target = DateTime.tryParse('${c.d['target'] ?? ''}');
    if (target == null) return Text('—', style: c.body);
    final left = target.difference(DateTime.now());
    String text;
    if (left.isNegative) {
      text = tr(context, 'It\'s here! 🎉', '¡Llegó! 🎉');
    } else {
      final dd = left.inDays;
      final hh = left.inHours % 24;
      final mm = left.inMinutes % 60;
      text = [
        if (dd > 0) '$dd ${tr(context, 'd', 'd')}',
        if (dd > 0 || hh > 0) '$hh ${tr(context, 'h', 'h')}',
        '$mm ${tr(context, 'min', 'min')}',
      ].join(' ');
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          text,
          style: c.body.copyWith(fontSize: 22, fontWeight: FontWeight.w700),
        ),
        Text(_dayTime(target), style: c.muted),
      ],
    );
  }
}

// ── Mood check-in ────────────────────────────────────────────────────────────

const moodChoices = ['😄', '🙂', '😐', '🙁', '😢', '😠', '😴', '😰'];

class _MoodBody extends ConsumerWidget {
  const _MoodBody(this.c);
  final CardContext c;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = c.d;
    final responses = ResponsesCard.responses(d);
    final mine = responses[c.me];
    final members = _members(ref);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if ('${d['prompt'] ?? ''}'.isNotEmpty)
          Text('${d['prompt']}', style: c.body),
        const SizedBox(height: 6),
        Wrap(
          spacing: 4,
          children: [
            for (final e in moodChoices)
              Semantics(
                button: true,
                selected: mine?['mood'] == e,
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: c.canInteract
                      ? () async {
                          final note = await mediaAskText(
                            context,
                            title: tr(
                              context,
                              'Add a note (optional)',
                              'Añade una nota (opcional)',
                            ),
                            initial: '${mine?['note'] ?? ''}',
                          );
                          c.update(
                            ref,
                            (x) => ResponsesCard.respond(x, c.me!, {
                              'mood': e,
                              if (note != null && note.trim().isNotEmpty)
                                'note': note.trim(),
                            }),
                          );
                        }
                      : null,
                  child: Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: mine?['mood'] == e
                          ? Theme.of(
                              context,
                            ).colorScheme.primary.withValues(alpha: 0.2)
                          : null,
                    ),
                    child: Text(e, style: const TextStyle(fontSize: 22)),
                  ),
                ),
              ),
          ],
        ),
        for (final e in responses.entries)
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(
              '${e.value['mood'] ?? ''} ${_name(members, e.key)}${e.value['note'] == null ? '' : ': ${e.value['note']}'}',
              style: c.muted,
            ),
          ),
      ],
    );
  }
}

// ── Note / announcement / quote / greeting ───────────────────────────────────

class _NoteBody extends StatefulWidget {
  const _NoteBody(this.c);
  final CardContext c;
  @override
  State<_NoteBody> createState() => _NoteBodyState();
}

class _NoteBodyState extends State<_NoteBody> {
  late bool _open = widget.c.d['collapsed'] != true;
  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final text = '${c.d['body'] ?? ''}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AnimatedSize(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 180),
          child: _open
              ? SelectableText(text, style: c.body)
              : Text(
                  text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: c.body,
                ),
        ),
        if (text.length > 80 || text.contains('\n'))
          PrismButton(
            label: _open
                ? tr(context, 'Show less', 'Ver menos')
                : tr(context, 'Show more', 'Ver más'),
            density: PrismControlDensity.compact,
            tone: PrismButtonTone.subtle,
            onPressed: () => setState(() => _open = !_open),
          ),
      ],
    );
  }
}

class _AnnouncementBody extends StatelessWidget {
  const _AnnouncementBody(this.c);
  final CardContext c;
  @override
  Widget build(BuildContext context) {
    final important = c.d['important'] == true;
    return Container(
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(
            color: important
                ? Colors.orange
                : Theme.of(context).colorScheme.primary,
            width: 3,
          ),
        ),
      ),
      padding: const EdgeInsets.only(left: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (important)
            Text(
              tr(context, 'Important', 'Importante'),
              style: c.muted.copyWith(
                color: Colors.orange.shade700,
                fontWeight: FontWeight.w600,
              ),
            ),
          SelectableText('${c.d['body'] ?? ''}', style: c.body),
        ],
      ),
    );
  }
}

class _QuoteBody extends StatelessWidget {
  const _QuoteBody(this.c);
  final CardContext c;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        '“${c.d['text'] ?? ''}”',
        style: c.body.copyWith(
          fontSize: 17,
          fontStyle: FontStyle.italic,
          height: 1.35,
        ),
      ),
      if ('${c.d['by'] ?? ''}'.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text('— ${c.d['by']}', style: c.muted),
        ),
    ],
  );
}

/// Greeting styles: appreciation, birthday, postcard, seasonal, compliment,
/// gift (no purchases involved).
const greetingStyles = <(String, String, String, String, int)>[
  ('appreciation', '💐', 'Appreciation', 'Agradecimiento', 0xFFE91E63),
  ('birthday', '🎂', 'Birthday', 'Cumpleaños', 0xFFFF9800),
  ('postcard', '🏞️', 'Postcard', 'Postal', 0xFF03A9F4),
  ('seasonal', '❄️', 'Seasonal', 'De temporada', 0xFF009688),
  ('compliment', '🌟', 'Compliment', 'Cumplido', 0xFFFFC107),
  ('gift', '🎁', 'Gift', 'Regalo', 0xFF9C27B0),
  ('thanks', '🙏', 'Thank you', 'Gracias', 0xFF4CAF50),
  ('comfort', '🫂', 'Comfort', 'Consuelo', 0xFF795548),
];

class _GreetingBody extends ConsumerWidget {
  const _GreetingBody(this.c);
  final CardContext c;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final style = greetingStyles.firstWhere(
      (s) => s.$1 == c.d['style'],
      orElse: () => greetingStyles.first,
    );
    final members = _members(ref);
    final color = Color(style.$5);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '${c.d['emoji'] ?? style.$2}',
                style: const TextStyle(fontSize: 30),
              ),
              const SizedBox(width: 8),
              if (c.d['to'] != null)
                Expanded(
                  child: Text(
                    '${tr(context, 'To', 'Para')} ${_name(members, '${c.d['to']}')}',
                    style: c.body.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          SelectableText(
            '${c.d['body'] ?? ''}',
            style: c.body.copyWith(height: 1.35),
          ),
          if (c.d['gift'] != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                '${c.d['gift']}',
                style: const TextStyle(fontSize: 34),
              ),
            ),
        ],
      ),
    );
  }
}

// ── Profile ──────────────────────────────────────────────────────────────────

class _ProfileBody extends ConsumerWidget {
  const _ProfileBody(this.c);
  final CardContext c;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kind = '${c.d['kind'] ?? 'member'}';
    final id = '${c.d['ref'] ?? ''}';
    final snap = '${c.d['snapName'] ?? ''}';
    if (kind == 'group') {
      final g = (ref.watch(allGroupsProvider).value ?? const <MemberGroup>[])
          .where((g) => g.id == id)
          .firstOrNull;
      return PrismListRow(
        dense: true,
        leading: Text(g?.emoji ?? '👥', style: const TextStyle(fontSize: 26)),
        title: Text(
          g?.name ?? snap,
          style: c.body.copyWith(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          g == null
              ? tr(context, 'No longer available', 'Ya no disponible')
              : (g.description ?? ''),
          style: c.muted,
          maxLines: 2,
        ),
        onTap: g == null
            ? null
            : () => context.push(AppRoutePaths.memberGroup(id)),
      );
    }
    if (kind == 'subsystem') {
      final info = ref.watch(
        recordCatalogProvider,
      )[RecordRef(RecordRef.rec, id).key];
      return PrismListRow(
        dense: true,
        leading: const Icon(Icons.hub_outlined),
        title: Text(
          info?.title ?? snap,
          style: c.body.copyWith(fontWeight: FontWeight.w600),
        ),
        subtitle: info == null
            ? Text(
                tr(context, 'No longer available', 'Ya no disponible'),
                style: c.muted,
              )
            : null,
        onTap: info == null ? null : () => openRecord(context, ref, info),
      );
    }
    final m = _members(ref)[id];
    return PrismListRow(
      dense: true,
      leading: MemberAvatar(
        avatarImageData: m?.avatarImageData,
        memberName: m?.name ?? snap,
        emoji: m?.emoji ?? '❔',
        customColorEnabled: m?.customColorEnabled ?? false,
        customColorHex: m?.customColorHex,
        size: 40,
      ),
      title: Text(
        m?.name ?? snap,
        style: c.body.copyWith(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        m == null
            ? tr(context, 'No longer available', 'Ya no disponible')
            : [
                if (m.pronouns != null) m.pronouns!,
                if ('${c.d['note'] ?? ''}'.isNotEmpty) '${c.d['note']}',
              ].join(' · '),
        style: c.muted,
      ),
      onTap: m == null ? null : () => context.push(AppRoutePaths.member(id)),
    );
  }
}

// ── Images ───────────────────────────────────────────────────────────────────

class _Img extends ConsumerWidget {
  const _Img(this.src, {this.size = 150});
  final String src;
  final double size;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(mediaBySrcProvider)[src];
    if (e == null) {
      return Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        color: Colors.black12,
        child: const Icon(Icons.broken_image_outlined),
      );
    }
    return GestureDetector(
      onTap: () => openMediaItem(context, src),
      child: MediaThumb(entry: e, size: size, showType: false),
    );
  }
}

class _CompareBody extends StatefulWidget {
  const _CompareBody(this.c);
  final CardContext c;
  @override
  State<_CompareBody> createState() => _CompareBodyState();
}

class _CompareBodyState extends State<_CompareBody> {
  double _split = 0.5;
  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final before = c.d['before'] as String?;
    final after = c.d['after'] as String?;
    if (before == null || after == null) return Text('—', style: c.body);
    const w = 300.0, h = 220.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            width: w,
            height: h,
            child: Stack(
              children: [
                Positioned.fill(child: _Img(after, size: w)),
                Positioned.fill(
                  child: ClipRect(
                    clipper: _LeftClip(_split),
                    child: _Img(before, size: w),
                  ),
                ),
                Positioned(
                  left: w * _split - 1,
                  top: 0,
                  bottom: 0,
                  child: Container(width: 2, color: Colors.white),
                ),
                Positioned(
                  left: 6,
                  top: 6,
                  child: _Tag(tr(context, 'Before', 'Antes')),
                ),
                Positioned(
                  right: 6,
                  top: 6,
                  child: _Tag(tr(context, 'After', 'Después')),
                ),
              ],
            ),
          ),
        ),
        SizedBox(
          width: w,
          child: Slider(
            value: _split,
            onChanged: (v) => setState(() => _split = v),
            semanticFormatterCallback: (v) =>
                '${(v * 100).round()}% ${tr(context, 'before', 'antes')}',
          ),
        ),
        if ('${c.d['caption'] ?? ''}'.isNotEmpty)
          Text('${c.d['caption']}', style: c.muted),
      ],
    );
  }
}

class _LeftClip extends CustomClipper<Rect> {
  const _LeftClip(this.f);
  final double f;
  @override
  Rect getClip(Size s) => Rect.fromLTWH(0, 0, s.width * f, s.height);
  @override
  bool shouldReclip(_LeftClip o) => o.f != f;
}

class _Tag extends StatelessWidget {
  const _Tag(this.t);
  final String t;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      color: Colors.black54,
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(t, style: const TextStyle(color: Colors.white, fontSize: 11)),
  );
}

class _CarouselBody extends StatelessWidget {
  const _CarouselBody(this.c);
  final CardContext c;
  @override
  Widget build(BuildContext context) {
    final srcs = [for (final s in (c.d['srcs'] as List?) ?? const []) '$s'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 160,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: srcs.length,
            separatorBuilder: (_, _) => const SizedBox(width: 6),
            itemBuilder: (_, i) => ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: _Img(srcs[i], size: 160),
            ),
          ),
        ),
        if ('${c.d['caption'] ?? ''}'.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('${c.d['caption']}', style: c.muted),
          ),
        Text(
          '${srcs.length} ${tr(context, 'items', 'elementos')}',
          style: c.muted.copyWith(fontSize: 11),
        ),
      ],
    );
  }
}

class _MemoryBody extends ConsumerWidget {
  const _MemoryBody(this.c);
  final CardContext c;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final date = DateTime.tryParse('${c.d['date'] ?? ''}');
    final img = c.d['img'] as String?;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (img != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: _Img(img, size: 300),
          ),
        if (date != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(_day(date), style: c.muted),
          ),
        if ('${c.d['body'] ?? ''}'.isNotEmpty)
          SelectableText('${c.d['body']}', style: c.body),
      ],
    );
  }
}

// ── Questionnaire ────────────────────────────────────────────────────────────

class _QuestionsBody extends ConsumerWidget {
  const _QuestionsBody(this.c);
  final CardContext c;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final qs = [for (final q in (c.d['questions'] as List?) ?? const []) '$q'];
    final responses = ResponsesCard.responses(c.d);
    final members = _members(ref);
    final mine = responses[c.me];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < qs.length; i++)
          Text('${i + 1}. ${qs[i]}', style: c.body),
        const SizedBox(height: 6),
        Text(
          '${responses.length} ${tr(context, 'answered', 'respondieron')}',
          style: c.muted,
        ),
        Wrap(
          spacing: 4,
          children: [
            if (c.canInteract)
              PrismButton(
                label: mine == null
                    ? tr(context, 'Answer', 'Responder')
                    : tr(context, 'Edit answers', 'Editar respuestas'),
                density: PrismControlDensity.compact,
                tone: PrismButtonTone.subtle,
                onPressed: () async {
                  final answers = <String>[];
                  for (var i = 0; i < qs.length; i++) {
                    final a = await mediaAskText(
                      context,
                      title: qs[i],
                      initial:
                          '${(mine?['a'] as List?)?.elementAtOrNull(i) ?? ''}',
                      maxLines: 4,
                    );
                    if (a == null) return;
                    answers.add(a.trim());
                  }
                  c.update(
                    ref,
                    (x) => ResponsesCard.respond(x, c.me!, {'a': answers}),
                  );
                },
              ),
            if (responses.isNotEmpty)
              PrismButton(
                label: tr(context, 'See answers', 'Ver respuestas'),
                density: PrismControlDensity.compact,
                tone: PrismButtonTone.subtle,
                onPressed: () => PrismSheet.show<void>(
                  context: context,
                  title: c.card.title,
                  builder: (ctx) => ListView(
                    shrinkWrap: true,
                    children: [
                      for (var i = 0; i < qs.length; i++) ...[
                        Padding(
                          padding: const EdgeInsets.only(top: 10, bottom: 4),
                          child: Text(
                            qs[i],
                            style: Theme.of(ctx).textTheme.titleSmall,
                          ),
                        ),
                        for (final e in responses.entries)
                          PrismListRow(
                            dense: true,
                            title: Text(_name(members, e.key)),
                            subtitle: Text(
                              '${(e.value['a'] as List?)?.elementAtOrNull(i) ?? '—'}',
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

// ── Contact ──────────────────────────────────────────────────────────────────

class _ContactBody extends StatelessWidget {
  const _ContactBody(this.c);
  final CardContext c;
  @override
  Widget build(BuildContext context) {
    Widget line(IconData i, String? v) => v == null || v.isEmpty
        ? const SizedBox.shrink()
        : InkWell(
            onTap: () {
              Clipboard.setData(ClipboardData(text: v));
              PrismToast.show(
                context,
                message: tr(context, 'Copied', 'Copiado'),
              );
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Icon(i, size: 16, color: c.textColor.withValues(alpha: 0.7)),
                  const SizedBox(width: 6),
                  Expanded(child: Text(v, style: c.body)),
                ],
              ),
            ),
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        line(Icons.phone_outlined, c.d['phone'] as String?),
        line(Icons.email_outlined, c.d['email'] as String?),
        line(Icons.public, c.d['web'] as String?),
        line(Icons.notes, c.d['note'] as String?),
      ],
    );
  }
}

// ── Shared Prism record ──────────────────────────────────────────────────────

/// Shows a live reference when the record still exists (and is visible),
/// otherwise the snapshot taken when it was shared.
class _ShareBody extends ConsumerWidget {
  const _ShareBody(this.c);
  final CardContext c;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = '${c.d['ref'] ?? ''}';
    final live = c.d['mode'] != 'snapshot'
        ? ref.watch(recordCatalogProvider)[key]
        : null;
    final module = recordModules
        .where((m) => m.key == (live?.module ?? c.d['module']))
        .firstOrNull;
    final title = live?.title ?? '${c.d['snapTitle'] ?? ''}';
    final subtitle = live?.subtitle ?? c.d['snapSubtitle'] as String?;
    final status = live != null
        ? tr(context, 'Live', 'En vivo')
        : c.d['mode'] == 'snapshot'
        ? tr(context, 'Snapshot', 'Instantánea')
        : tr(
            context,
            'Original no longer available — snapshot shown',
            'El original ya no está disponible; se muestra una instantánea',
          );
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: live == null ? null : () => openRecord(context, ref, live),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(module?.icon ?? Icons.link, color: module?.color ?? c.textColor),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: c.body.copyWith(fontWeight: FontWeight.w600),
                ),
                if (subtitle != null && subtitle.isNotEmpty)
                  Text(
                    subtitle,
                    style: c.muted,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                Text(
                  '${module?.label(context) ?? ''} · $status',
                  style: c.muted.copyWith(fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
