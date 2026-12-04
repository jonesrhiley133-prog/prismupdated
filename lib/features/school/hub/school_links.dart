import 'package:go_router/go_router.dart';

import 'package:prism_plurality/core/features/feature_state.dart';
import 'package:prism_plurality/core/router/app_routes.dart';
import 'package:prism_plurality/domain/models/contact.dart';
import 'package:prism_plurality/domain/models/habit.dart';
import 'package:prism_plurality/domain/models/location.dart';
import 'package:prism_plurality/features/contacts/providers/contact_providers.dart';
import 'package:prism_plurality/features/finance/providers/finance_providers.dart';
import 'package:prism_plurality/features/finance/utils/finance.dart';
import 'package:prism_plurality/features/habits/providers/habit_providers.dart';
import 'package:prism_plurality/features/journal/views/journal_editor_sheet.dart';
import 'package:prism_plurality/features/links/models/record_ref.dart';
import 'package:prism_plurality/features/links/widgets/related_records.dart';
import 'package:prism_plurality/features/locations/providers/location_providers.dart';
import 'package:prism_plurality/features/mood/views/log_mood_sheet.dart';
import 'package:prism_plurality/features/school/hub/school_widgets.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Picks some ids from [options] in a sheet. Null when dismissed.
Future<List<String>?> pickMany(
  BuildContext context, {
  required String title,
  required List<(String, String)> options,
  required List<String> selected,
  bool single = false,
}) async {
  var picked = [...selected];
  var saved = false;
  await PrismSheet.show(
    context: context,
    title: title,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (options.isEmpty)
              Text(
                tr(
                  ctx,
                  'Nothing to choose from yet.',
                  'Aún no hay nada que elegir.',
                ),
              ),
            Flexible(
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final (id, label) in options)
                      PrismChip(
                        label: label,
                        selected: picked.contains(id),
                        onTap: () => set(() {
                          if (single) {
                            picked = picked.contains(id) ? [] : [id];
                          } else {
                            picked.contains(id)
                                ? picked.remove(id)
                                : picked.add(id);
                          }
                        }),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: PrismButton(
                label: tr(ctx, 'Done', 'Listo'),
                tone: PrismButtonTone.filled,
                onPressed: () {
                  saved = true;
                  Navigator.of(ctx).pop();
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
  return saved ? picked : null;
}

/// Links a class or activity to the rest of Prism: its place, people,
/// habits, scrapbook, expenses, journal entries and other records.
class SchoolConnections extends ConsumerWidget {
  const SchoolConnections({super.key, required this.record, this.peopleLabel});
  final TrackerRecord record;
  final String? peopleLabel;

  Future<void> _save(WidgetRef ref, Map<String, Object?> f) =>
      ref.read(trackerNotifierProvider.notifier).save(record.withFields(f));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    bool on(String f) => ref.watch(featureEnabledProvider(f));
    final placeId = record.str('locationId');
    final contactIds = record.strings('contacts');
    final habitIds = record.strings('habits');
    final scrapId = record.str('scrapbookId');
    final places = on('locations')
        ? ref.watch(savedLocationsProvider).value ?? const <SavedLocation>[]
        : const <SavedLocation>[];
    final contacts = on('contacts')
        ? ref.watch(contactsProvider).value ?? const <Contact>[]
        : const <Contact>[];
    final habits = on('habits')
        ? ref.watch(habitsProvider).value ?? const <Habit>[]
        : const <Habit>[];
    final books = on('scrapbook')
        ? ref.watch(trackerKindProvider(TrackerKind.scrapBook)).value ??
              const <TrackerRecord>[]
        : const <TrackerRecord>[];
    final txns = on('finance')
        ? [
            for (final t in ref.watch(financeTxnsProvider))
              if (t.str('schoolRef') == record.id) t,
          ]
        : const <TrackerRecord>[];
    final money = ref.watch(financeMoneyFormatterProvider);
    final place = places.where((p) => p.id == placeId).firstOrNull;
    final book = books.where((b) => b.id == scrapId).firstOrNull;

    Widget row(
      IconData icon,
      String label,
      String value, {
      VoidCallback? onTap,
      VoidCallback? onEdit,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: PrismSurface(
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        onTap: onTap ?? onEdit,
        child: Row(
          children: [
            Icon(icon, size: 20, color: theme.colorScheme.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: theme.textTheme.labelMedium),
                  Text(value, style: theme.textTheme.bodyMedium),
                ],
              ),
            ),
            if (onEdit != null)
              IconButton(
                tooltip: tr(context, 'Change', 'Cambiar'),
                icon: Icon(AppIcons.edit, size: 18),
                onPressed: onEdit,
              ),
          ],
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (on('locations'))
          row(
            PhosphorIcons.mapPin(),
            tr(context, 'Place', 'Lugar'),
            place == null
                ? tr(
                    context,
                    'Not linked — tap to choose',
                    'Sin enlazar — toca para elegir',
                  )
                : '${place.emoji ?? '📍'} ${place.name}',
            onTap: place == null
                ? null
                : () => context.push(AppRoutePaths.locationPlace(place.id)),
            onEdit: () async {
              final r = await pickMany(
                context,
                title: tr(context, 'Where is it?', '¿Dónde es?'),
                options: [
                  for (final p in places)
                    (p.id, '${p.emoji ?? '📍'} ${p.name}'),
                ],
                selected: [?placeId],
                single: true,
              );
              if (r != null) await _save(ref, {'locationId': r.firstOrNull});
            },
          ),
        if (on('contacts'))
          row(
            PhosphorIcons.addressBook(),
            peopleLabel ?? tr(context, 'People', 'Personas'),
            contactIds.isEmpty
                ? tr(
                    context,
                    'Teachers, coaches, classmates…',
                    'Profesores, entrenadores, compañeros…',
                  )
                : [
                    for (final id in contactIds)
                      ?contacts
                          .where((c) => c.id == id)
                          .firstOrNull
                          ?.displayName,
                  ].join(', '),
            onTap: contactIds.length == 1
                ? () => context.push(AppRoutePaths.contact(contactIds.first))
                : null,
            onEdit: () async {
              final r = await pickMany(
                context,
                title: tr(context, 'Linked contacts', 'Contactos enlazados'),
                options: [for (final c in contacts) (c.id, c.displayName)],
                selected: contactIds,
              );
              if (r != null) {
                await _save(ref, {'contacts': r.isEmpty ? null : r});
              }
            },
          ),
        if (on('habits'))
          row(
            PhosphorIcons.repeat(),
            tr(context, 'Habits & routines', 'Hábitos y rutinas'),
            habitIds.isEmpty
                ? tr(
                    context,
                    'e.g. homework or instrument practice',
                    'p. ej. deberes o práctica del instrumento',
                  )
                : [
                    for (final id in habitIds)
                      ?habits.where((h) => h.id == id).firstOrNull?.name,
                  ].join(', '),
            onTap: habitIds.length == 1
                ? () => context.push(AppRoutePaths.habit(habitIds.first))
                : null,
            onEdit: () async {
              final r = await pickMany(
                context,
                title: tr(context, 'Linked habits', 'Hábitos enlazados'),
                options: [for (final h in habits) (h.id, h.name)],
                selected: habitIds,
              );
              if (r != null) await _save(ref, {'habits': r.isEmpty ? null : r});
            },
          ),
        if (on('scrapbook'))
          row(
            PhosphorIcons.bookOpenText(),
            tr(context, 'Scrapbook', 'Álbum'),
            book == null
                ? tr(
                    context,
                    'Keep memories and photos',
                    'Guarda recuerdos y fotos',
                  )
                : (book.title.isEmpty
                      ? tr(context, 'Scrapbook', 'Álbum')
                      : book.title),
            onTap: book == null
                ? null
                : () => context.push('/scrapbook/book/${book.id}'),
            onEdit: () async {
              final r = await pickMany(
                context,
                title: tr(context, 'Scrapbook', 'Álbum'),
                options: [
                  for (final b in books)
                    (
                      b.id,
                      b.title.isEmpty
                          ? tr(context, 'Untitled', 'Sin título')
                          : b.title,
                    ),
                ],
                selected: [?scrapId],
                single: true,
              );
              if (r != null) await _save(ref, {'scrapbookId': r.firstOrNull});
            },
          ),
        if (on('finance'))
          row(
            PhosphorIcons.wallet(),
            tr(context, 'Expenses', 'Gastos'),
            txns.isEmpty
                ? tr(
                    context,
                    'Fees, supplies and costs',
                    'Cuotas, material y gastos',
                  )
                : tr(
                    context,
                    '${txns.length} · ${money(txns.fold(0, (t, x) => t + (x.amount ?? 0)))}',
                    '${txns.length} · ${money(txns.fold(0, (t, x) => t + (x.amount ?? 0)))}',
                  ),
            onTap: () => context.push(AppRoutePaths.finance),
            onEdit: () => addSchoolExpense(context, ref, record),
          ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (on('journal'))
              PrismButton(
                label: tr(context, 'Write in Journal', 'Escribir en el diario'),
                icon: PhosphorIcons.notebook(),
                density: PrismControlDensity.compact,
                onPressed: () => showJournalEditor(context),
              ),
            if (on('mood'))
              PrismButton(
                label: tr(context, 'Log a mood', 'Registrar ánimo'),
                icon: PhosphorIcons.smiley(),
                density: PrismControlDensity.compact,
                onPressed: () => showLogMoodSheet(context),
              ),
          ],
        ),
        RelatedRecordsSection(self: RecordRef(RecordRef.rec, record.id)),
      ],
    );
  }
}

/// Adds a Finance expense tied to a class or activity.
Future<void> addSchoolExpense(
  BuildContext context,
  WidgetRef ref,
  TrackerRecord parent,
) async {
  final what = await askText(
    context,
    title: tr(context, 'What was it for?', '¿Para qué fue?'),
    initial: parent.title,
  );
  if (what == null || what.isEmpty || !context.mounted) return;
  final amount = await askText(
    context,
    title: tr(context, 'Amount', 'Importe'),
    keyboard: const TextInputType.numberWithOptions(decimal: true),
  );
  final v = double.tryParse((amount ?? '').replaceAll(',', '.'));
  if (v == null || v <= 0) return;
  await ref
      .read(trackerNotifierProvider.notifier)
      .create(
        kind: TrackerKind.financeTxn,
        title: what,
        amount: (v * 100).round(),
        occurredAt: DateTime.now(),
        fields: {
          FinField.type: TxnType.expense,
          FinField.category: 'education',
          'schoolRef': parent.id,
        },
      );
  if (context.mounted) {
    PrismToast.success(
      context,
      message: tr(context, 'Added to Finance', 'Añadido a Finanzas'),
    );
  }
}
