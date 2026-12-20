import 'package:intl/intl.dart';

import 'package:prism_plurality/features/care/care_data.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/fronting_stats/fs_data.dart';
import 'package:prism_plurality/features/fronting_stats/fs_engine.dart';
import 'package:prism_plurality/features/headmates/headmate_tools.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';

String timeLossLength(BuildContext c, int? m) {
  if (m == null || m <= 0) return tr(c, 'Not sure how long', 'No sé cuánto');
  if (m < 60) return tr(c, '~$m min', '~$m min');
  if (m < 1440) {
    final h = (m / 60).round();
    return tr(c, '~$h h', '~$h h');
  }
  final d = (m / 1440).round();
  return tr(c, '~$d day${d == 1 ? '' : 's'}', '~$d día${d == 1 ? '' : 's'}');
}

String _findLabel(BuildContext c, String k) {
  for (final (key, en, es) in timeLossFinds) {
    if (key == k) return tr(c, en, es);
  }
  return k;
}

String partOfDayLabel(BuildContext c, String p) => switch (p) {
  'morning' => tr(c, 'Morning', 'Mañana'),
  'afternoon' => tr(c, 'Afternoon', 'Tarde'),
  'evening' => tr(c, 'Evening', 'Noche'),
  _ => tr(c, 'Night', 'Madrugada'),
};

Future<void> showTimeLossEditor(BuildContext context, {TimeLoss? existing}) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _TimeLossEditor(scroll: scroll, existing: existing),
);

class _TimeLossEditor extends ConsumerStatefulWidget {
  const _TimeLossEditor({required this.scroll, this.existing});
  final ScrollController scroll;
  final TimeLoss? existing;
  @override
  ConsumerState<_TimeLossEditor> createState() => _TimeLossEditorState();
}

class _TimeLossEditorState extends ConsumerState<_TimeLossEditor> {
  TimeLoss? get _e => widget.existing;
  late DateTime _cameTo = _e?.cameTo ?? DateTime.now();
  late int _minutes = _e?.minutes ?? 0;
  late final _place = TextEditingController(text: _e?.place ?? '');
  late final _note = TextEditingController(text: _e?.note ?? '');
  late final Set<String> _found = {...?_e?.found};
  late Set<String> _noticed = {?(_e?.noticedBy ?? ref.read(currentFronterProvider).value?.id)};
  bool _saving = false;

  @override
  void dispose() {
    _place.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final fields = {
      'minutes': _minutes,
      'place': _place.text.trim().isEmpty ? null : _place.text.trim(),
      'found': [for (final (k, _, _) in timeLossFinds) if (_found.contains(k)) k],
    };
    final start = _minutes > 0 ? _cameTo.subtract(Duration(minutes: _minutes)) : _cameTo;
    final n = ref.read(trackerNotifierProvider.notifier);
    final e = _e;
    if (e == null) {
      await n.create(
        kind: CareKind.timeLoss,
        title: tr(context, 'Lost time', 'Tiempo perdido'),
        body: _note.text.trim(),
        memberId: _noticed.firstOrNull,
        occurredAt: start,
        endedAt: _cameTo,
        fields: fields,
        isPrivate: true,
      );
    } else {
      await n.save(e.record.copyWith(body: _note.text.trim(), memberId: _noticed.firstOrNull, occurredAt: start, endedAt: _cameTo).withFields(fields));
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _pickTime() async {
    final d = await showPrismDatePicker(context: context, initialDate: _cameTo, firstDate: DateTime(2000), lastDate: DateTime.now());
    if (d == null || !mounted) return;
    final t = await showPrismTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_cameTo));
    if (!mounted) return;
    setState(() => _cameTo = DateTime(d.year, d.month, d.day, t?.hour ?? _cameTo.hour, t?.minute ?? _cameTo.minute));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final e = _e;
    return SafeArea(
      child: Column(
        children: [
          HmSheetBar(title: tr(context, 'Lost time', 'Tiempo perdido'), canSave: !_saving, onSave: _save),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: ListView(
                  controller: widget.scroll,
                  padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.viewInsetsOf(context).bottom + 32),
                  children: [
                    Text(
                      tr(context, 'Fill in only what you know. Rough is fine.', 'Rellena solo lo que sepas. Aproximado está bien.'),
                      style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                    HmLabel(tr(context, 'When you came to', 'Cuándo volviste en ti')),
                    HubInset(
                      onTap: _pickTime,
                      child: Row(
                        children: [
                          Icon(PhosphorIcons.clock(), size: 18),
                          const SizedBox(width: 10),
                          Expanded(child: Text(DateFormat.MMMEd(context.dateLocale).add_jm().format(_cameTo), style: theme.textTheme.bodyLarge)),
                          Icon(PhosphorIcons.caretRight(), size: 16),
                        ],
                      ),
                    ),
                    HmLabel(tr(context, 'Roughly how long', 'Más o menos cuánto')),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final m in timeLossLengths)
                          PrismChip(label: timeLossLength(context, m), selected: _minutes == m, onTap: () => setState(() => _minutes = m)),
                      ],
                    ),
                    HmLabel(tr(context, 'Where you came to', 'Dónde volviste en ti')),
                    PrismTextField(controller: _place, hintText: tr(context, 'e.g. Kitchen, bus stop', 'p. ej. Cocina, parada del bus'), textCapitalization: TextCapitalization.sentences),
                    HmLabel(tr(context, 'What you found', 'Qué encontraste')),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final (k, en, es) in timeLossFinds)
                          PrismChip(
                            label: tr(context, en, es),
                            selected: _found.contains(k),
                            onTap: () => setState(() => _found.contains(k) ? _found.remove(k) : _found.add(k)),
                          ),
                      ],
                    ),
                    HmLabel(tr(context, 'Who noticed', 'Quién lo notó')),
                    HmMemberChips(selected: _noticed, multi: false, onChanged: (v) => setState(() => _noticed = v)),
                    HmLabel(tr(context, 'Notes', 'Notas')),
                    PrismTextField(
                      controller: _note,
                      hintText: tr(context, 'Anything else, like messages to follow up on', 'Algo más, como mensajes que revisar'),
                      maxLines: 4,
                      minLines: 2,
                      textCapitalization: TextCapitalization.sentences,
                    ),
                    if (e != null) ...[
                      const SizedBox(height: 20),
                      PrismButton(
                        label: tr(context, 'Delete', 'Eliminar'),
                        icon: AppIcons.delete,
                        tone: PrismButtonTone.destructive,
                        onPressed: () async {
                          final ok = await PrismDialog.confirm(
                            context: context,
                            title: tr(context, 'Delete this entry?', '¿Eliminar este registro?'),
                            confirmLabel: tr(context, 'Delete', 'Eliminar'),
                            destructive: true,
                          );
                          if (!ok || !context.mounted) return;
                          await ref.read(trackerNotifierProvider.notifier).delete(e.id);
                          if (context.mounted) Navigator.of(context).pop();
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class TimeLossView extends ConsumerWidget {
  const TimeLossView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final all = ref.watch(timeLossProvider);
    final names = ref.watch(memberNameMapProvider);
    final sessions = ref.watch(fsSourceProvider).value?.sessions ?? const <FsSession>[];
    final df = DateFormat.MMMEd(context.dateLocale).add_jm();
    final month = DateTime.now().subtract(const Duration(days: 30));
    final recent = [for (final t in all) if (t.cameTo.isAfter(month)) t];
    final parts = <String, int>{};
    final places = <String, int>{};
    final placeNames = <String, String>{};
    for (final t in all) {
      final p = partOfDay(t.start.hour);
      parts[p] = (parts[p] ?? 0) + 1;
      if (t.place case final pl?) {
        final k = pl.toLowerCase();
        places[k] = (places[k] ?? 0) + 1;
        placeNames.putIfAbsent(k, () => pl);
      }
    }
    final topParts = parts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final topPlaces = (places.entries.where((e) => e.value > 1).toList()..sort((a, b) => b.value.compareTo(a.value))).take(3).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr(context, 'When you come to and don’t know what happened, log it here. Prism shows who was recorded as fronting, and patterns over time.', 'Cuando vuelvas en ti sin saber qué pasó, regístralo aquí. Prism muestra quién estaba registrado al frente y los patrones con el tiempo.'),
          style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        PrismButton(
          label: tr(context, 'I just lost time', 'Acabo de perder tiempo'),
          icon: PhosphorIcons.hourglassMedium(),
          tone: PrismButtonTone.filled,
          expanded: true,
          onPressed: () => showTimeLossEditor(context),
        ),
        if (all.length >= 3) ...[
          const SizedBox(height: 12),
          HubCard(
            title: tr(context, 'Patterns', 'Patrones'),
            icon: PhosphorIcons.chartBar(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(tr(context, '${recent.length} in the last 30 days', '${recent.length} en los últimos 30 días'), style: theme.textTheme.bodyMedium),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final e in topParts) HubPill('${partOfDayLabel(context, e.key)} · ${e.value}'),
                    for (final e in topPlaces) HubPill('${placeNames[e.key] ?? e.key} · ${e.value}', icon: PhosphorIcons.mapPin()),
                  ],
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        if (all.isEmpty)
          HubCard(child: Text(tr(context, 'Nothing logged yet.', 'Aún no hay registros.'), style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant)))
        else
          for (final t in all.take(30))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: HubInset(
                onTap: () => showTimeLossEditor(context, existing: t),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(PhosphorIcons.hourglassMedium(), size: 16, color: cs.primary),
                        const SizedBox(width: 8),
                        Expanded(child: Text(df.format(t.cameTo), style: theme.textTheme.titleSmall)),
                        Text(timeLossLength(context, t.minutes), style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
                      ],
                    ),
                    if (t.place != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(t.place!, style: theme.textTheme.bodyMedium)),
                    if (t.minutes != null)
                      if (frontersDuring(t, sessions) case final who when who.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            tr(context, 'Recorded fronting: ${who.map((w) => names[w] ?? '?').join(', ')}', 'Registrado al frente: ${who.map((w) => names[w] ?? '?').join(', ')}'),
                            style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                          ),
                        ),
                    if (t.found.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Wrap(spacing: 6, runSpacing: 6, children: [for (final f in t.found) HubPill(_findLabel(context, f))]),
                    ],
                    if (t.note != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(t.note!, style: theme.textTheme.bodySmall)),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}
