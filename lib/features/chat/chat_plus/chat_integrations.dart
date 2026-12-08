import 'package:prism_plurality/domain/models/models.dart';
import 'package:prism_plurality/features/calendar/providers/calendar_providers.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_cards_data.dart';
import 'package:prism_plurality/features/chat/providers/chat_providers.dart';
import 'package:prism_plurality/features/media_hub/views/media_widgets.dart'
    show mediaAskText;
import 'package:prism_plurality/features/notes/hub/notes_data.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';
import 'package:prism_plurality/features/trackers/tracker_kinds.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_date_picker.dart';

/// Where a message can be copied to. Every target is chosen by the person,
/// shows an editable draft first, and copies only the text they confirm —
/// nothing is shared between features automatically.
enum SaveTarget {
  note(Icons.sticky_note_2_outlined, 'Notes', 'Notas'),
  journal(Icons.book_outlined, 'Journal', 'Diario'),
  calendar(Icons.event_outlined, 'Calendar', 'Calendario'),
  dictionary(Icons.menu_book_outlined, 'Dictionary', 'Diccionario');

  const SaveTarget(this.icon, this.en, this.es);
  final IconData icon;
  final String en;
  final String es;
}

/// A first-line title and the full text for a message.
({String title, String body}) messageDraft(ChatMessage m) {
  final text = stripCardToken(m.content).trim();
  final first = text.split('\n').first.trim();
  final title = first.length > 60 ? '${first.substring(0, 57)}…' : first;
  return (title: title, body: text);
}

Future<void> saveMessageToPrism(
  BuildContext context,
  WidgetRef ref,
  ChatMessage message,
) async {
  final es = Localizations.localeOf(context).languageCode == 'es';
  final target = await PrismSheet.show<SaveTarget>(
    context: context,
    title: tr(context, 'Save to Prism', 'Guardar en Prism'),
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
          child: Text(
            tr(
              ctx,
              'Makes a copy you can edit first. The message stays here.',
              'Hace una copia que puedes editar antes. El mensaje se queda aquí.',
            ),
            style: Theme.of(ctx).textTheme.bodySmall,
          ),
        ),
        for (final t in SaveTarget.values)
          PrismListRow(
            leading: Icon(t.icon),
            title: Text(es ? t.es : t.en),
            showChevron: true,
            onTap: () => Navigator.of(ctx).pop(t),
          ),
      ],
    ),
  );
  if (target == null || !context.mounted) return;
  final draft = messageDraft(message);
  final title = await mediaAskText(
    context,
    title: switch (target) {
      SaveTarget.dictionary => tr(context, 'Term', 'Término'),
      _ => tr(context, 'Title', 'Título'),
    },
    initial: draft.title,
  );
  if (title == null || title.trim().isEmpty || !context.mounted) return;
  final body = await mediaAskText(
    context,
    title: switch (target) {
      SaveTarget.dictionary => tr(context, 'Definition', 'Definición'),
      _ => tr(context, 'Text', 'Texto'),
    },
    initial: draft.body,
    maxLines: 8,
  );
  if (body == null || !context.mounted) return;
  final who = ref.read(speakingAsProvider);
  var ok = true;
  switch (target) {
    case SaveTarget.note:
      ok =
          await ref
              .read(noteActionsProvider)
              .createNote(title: title.trim(), body: body, memberId: who) !=
          null;
    case SaveTarget.journal:
      await ref
          .read(trackerNotifierProvider.notifier)
          .create(
            kind: TrackerKind.journalEntry,
            title: title.trim(),
            body: body,
            memberId: who,
            occurredAt: DateTime.now(),
            tags: const ['chat'],
          );
    case SaveTarget.dictionary:
      await ref
          .read(trackerNotifierProvider.notifier)
          .create(
            kind: TrackerKind.dictTerm,
            title: title.trim(),
            body: body,
            memberId: who,
          );
    case SaveTarget.calendar:
      final day = await showPrismDatePicker(
        context: context,
        initialDate: DateTime.now(),
      );
      if (day == null || !context.mounted) return;
      final n = ref.read(calendarNotifierProvider.notifier);
      await n.create(
        n
            .newEvent(title: title.trim(), startAt: day, endAt: day)
            .copyWith(
              isAllDay: true,
              description: body.trim().isEmpty ? null : body,
            ),
      );
      ok = !ref.read(calendarNotifierProvider).hasError;
  }
  if (!context.mounted) return;
  ok
      ? PrismToast.show(
          context,
          message: tr(
            context,
            'Saved to ${target.en}',
            'Guardado en ${target.es}',
          ),
        )
      : PrismToast.error(
          context,
          message: tr(context, 'Couldn’t save', 'No se pudo guardar'),
        );
}
