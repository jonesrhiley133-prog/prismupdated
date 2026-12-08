import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:prism_plurality/features/calendar/providers/calendar_providers.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_cards_data.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_cards_view.dart';
import 'package:prism_plurality/features/chat/providers/chat_providers.dart';
import 'package:prism_plurality/features/notes/hub/notes_data.dart';
import 'package:prism_plurality/shared/l10n/tr.dart';
import 'package:prism_plurality/shared/widgets/prism_toast.dart';

bool _registered = false;

/// Connects cards to other Prism modules. Each hook runs only when the
/// person taps its button; nothing is shared automatically.
void registerChatCardHooks() {
  if (_registered) return;
  _registered = true;
  cardSaveHooks['decision'] = _saveDecisionToNotes;
  cardSaveHooks['event'] = _addEventToCalendar;
}

/// Markdown summary of a decision card, used for the saved note.
String decisionSummary(ChatCard card, {bool es = false}) {
  final d = card.data;
  final tally = DecisionCard.tally(d);
  final finalId = d['final'];
  final b = StringBuffer();
  final desc = '${d['desc'] ?? ''}'.trim();
  if (desc.isNotEmpty) b.writeln('$desc\n');
  for (final ch in DecisionCard.choices(d)) {
    final id = '${ch['id']}';
    final mark = id == finalId ? ' ✅' : '';
    b.writeln('## ${ch['text']}$mark');
    b.writeln('${es ? 'Votos' : 'Votes'}: ${tally[id] ?? 0}');
    for (final p in (ch['pros'] as List?) ?? const []) {
      b.writeln('- 👍 $p');
    }
    for (final c in (ch['cons'] as List?) ?? const []) {
      b.writeln('- 👎 $c');
    }
    b.writeln();
  }
  final sug = (d['suggestions'] as List?) ?? const [];
  if (sug.isNotEmpty) {
    b.writeln('## ${es ? 'Sugerencias' : 'Suggestions'}');
    for (final s in sug) {
      if (s is Map) b.writeln('- ${s['text']}');
    }
  }
  return b.toString().trim();
}

Future<void> _saveDecisionToNotes(
  BuildContext context,
  WidgetRef ref,
  ChatCard card,
) async {
  final es = Localizations.localeOf(context).languageCode == 'es';
  final id = await ref
      .read(noteActionsProvider)
      .createNote(
        title: card.title.isEmpty ? (es ? 'Decisión' : 'Decision') : card.title,
        body: decisionSummary(card, es: es),
        memberId: ref.read(speakingAsProvider),
      );
  if (!context.mounted) return;
  if (id == null) {
    PrismToast.error(
      context,
      message: tr(context, 'Couldn’t save the note', 'No se pudo guardar'),
    );
  } else {
    PrismToast.show(
      context,
      message: tr(context, 'Saved to Notes', 'Guardado en Notas'),
    );
  }
}

Future<void> _addEventToCalendar(
  BuildContext context,
  WidgetRef ref,
  ChatCard card,
) async {
  final d = card.data;
  final start = DateTime.tryParse('${d['start'] ?? ''}');
  if (start == null) return;
  final allDay = d['allDay'] == true;
  final end =
      DateTime.tryParse('${d['end'] ?? ''}') ??
      (allDay ? start : start.add(const Duration(hours: 1)));
  final n = ref.read(calendarNotifierProvider.notifier);
  final place = '${d['place'] ?? ''}'.trim();
  final desc = '${d['desc'] ?? ''}'.trim();
  await n.create(
    n
        .newEvent(title: card.title, startAt: start, endAt: end)
        .copyWith(
          isAllDay: allDay,
          location: place.isEmpty ? null : place,
          description: desc.isEmpty ? null : desc,
        ),
  );
  if (!context.mounted) return;
  final failed = ref.read(calendarNotifierProvider).hasError;
  failed
      ? PrismToast.error(
          context,
          message: tr(context, 'Couldn’t add the event', 'No se pudo añadir'),
        )
      : PrismToast.show(
          context,
          message: tr(context, 'Added to Calendar', 'Añadido al calendario'),
        );
}
