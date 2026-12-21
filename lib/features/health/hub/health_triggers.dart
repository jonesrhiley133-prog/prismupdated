import 'package:intl/intl.dart';

import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/headmates/headmate_cues.dart';
import 'package:prism_plurality/features/headmates/headmate_data.dart';
import 'package:prism_plurality/features/headmates/headmate_tools.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/safety_plan/safety_plan.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';

/// One time an alter was triggered. Triggers themselves are shared with
/// Headmate tools › Triggers & glimmers (kind [HmKind.cue]).
const triggerEventKind = 'health.triggerEvent';

/// Common reactions: (key, English, Spanish).
const triggerReactions = <(String, String, String)>[
  ('panic', 'Panic or fear', 'Pánico o miedo'),
  ('flashback', 'Flashback', 'Flashback'),
  ('dissociated', 'Dissociated', 'Disociación'),
  ('switched', 'Switched', 'Cambio'),
  ('shutdown', 'Shut down', 'Bloqueo'),
  ('anger', 'Anger', 'Enfado'),
  ('tears', 'Tears', 'Llanto'),
  ('body', 'Body reaction', 'Reacción física'),
  ('urges', 'Urges', 'Impulsos'),
  ('avoided', 'Avoided it', 'Lo evité'),
];

/// Rough lengths, in minutes (0 = not sure).
const triggerLengths = [5, 15, 60, 240, 0];

class TriggerEvent {
  const TriggerEvent(this.record);
  final TrackerRecord record;
  String get id => record.id;
  String get cueId => record.parentId ?? '';
  String? get memberId => record.memberId;
  DateTime get at => (record.occurredAt ?? record.createdAt).toLocal();

  /// 1 (mild) to 5 (overwhelming).
  int get intensity => (record.integer('intensity') ?? 3).clamp(1, 5);
  List<String> get reactions => record.strings('reactions');
  String? get helped => record.str('helped');
  int? get minutes {
    final m = record.integer('minutes');
    return m == null || m <= 0 ? null : m;
  }

  String? get note => record.body?.trim().isEmpty ?? true ? null : record.body!.trim();
}

final triggerEventsProvider = Provider<List<TriggerEvent>>(
  (ref) => [
    for (final r in ref.watch(trackerKindProvider(triggerEventKind)).value ?? const <TrackerRecord>[]) TriggerEvent(r),
  ]..sort((a, b) => b.at.compareTo(a.at)),
);

/// Triggers (not glimmers), optionally only one alter's.
List<Cue> triggersFor(List<Cue> cues, String? memberId) => [
  for (final c in cues)
    if (!c.glimmer && (memberId == null || c.members.isEmpty || c.members.contains(memberId))) c,
];

/// How often each trigger came up since [since], most first.
List<MapEntry<String, int>> triggerCounts(List<TriggerEvent> events, DateTime since, {String? memberId}) {
  final counts = <String, int>{};
  for (final e in events) {
    if (e.at.isBefore(since) || (memberId != null && e.memberId != memberId)) continue;
    counts[e.cueId] = (counts[e.cueId] ?? 0) + 1;
  }
  return counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
}

String _reactionLabel(BuildContext c, String k) {
  for (final (key, en, es) in triggerReactions) {
    if (key == k) return tr(c, en, es);
  }
  return k;
}

String triggerIntensityLabel(BuildContext c, int v) => switch (v) {
  1 => tr(c, 'Mild', 'Leve'),
  2 => tr(c, 'Uncomfortable', 'Incómodo'),
  3 => tr(c, 'Hard', 'Difícil'),
  4 => tr(c, 'Very hard', 'Muy difícil'),
  _ => tr(c, 'Overwhelming', 'Abrumador'),
};

String _lengthLabel(BuildContext c, int m) => m <= 0
    ? tr(c, 'Not sure', 'No sé')
    : m < 60
    ? '~$m min'
    : '~${m ~/ 60} h';

/// The Triggers tab, as its own page.
class TriggersScreen extends ConsumerWidget {
  const TriggersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => PrismPageScaffold(
    topBar: PrismTopBar(
      title: tr(context, 'Triggers', 'Detonantes'),
      subtitle: tr(context, 'Each headmate’s own', 'Los de cada headmate'),
      showBackButton: Navigator.of(context).canPop(),
    ),
    topBarMaxWidth: PrismTokens.contentMaxWidth,
    bodyPadding: EdgeInsets.zero,
    body: ClampedBody(
      child: ListView(
        padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + NavBarInset.of(context)),
        children: const [HealthTriggersPage()],
      ),
    ),
  );
}

/// Triggers, as a Health section.
class HealthTriggersPage extends ConsumerStatefulWidget {
  const HealthTriggersPage({super.key});
  @override
  ConsumerState<HealthTriggersPage> createState() => _HealthTriggersPageState();
}

class _HealthTriggersPageState extends ConsumerState<HealthTriggersPage> {
  late String? _member = ref.read(currentFronterProvider).value?.id;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final cues = ref.watch(cuesProvider);
    final events = ref.watch(triggerEventsProvider);
    final names = ref.watch(memberNameMapProvider);
    final mine = triggersFor(cues, _member);
    final month = DateTime.now().subtract(const Duration(days: 30));
    final counts = triggerCounts(events, month, memberId: _member);
    final countOf = {for (final e in counts) e.key: e.value};
    final recent = [for (final e in events) if (!e.at.isBefore(month) && (_member == null || e.memberId == _member)) e];
    final avg = recent.isEmpty ? null : recent.fold<int>(0, (a, e) => a + e.intensity) / recent.length;
    final lastOf = <String, DateTime>{};
    for (final e in events) {
      if (_member != null && e.memberId != _member) continue;
      lastOf.putIfAbsent(e.cueId, () => e.at);
    }
    final sorted = [...mine]..sort((a, b) => (countOf[b.id] ?? 0).compareTo(countOf[a.id] ?? 0));
    final df = DateFormat.MMMd(context.dateLocale);
    final cueById = {for (final c in cues) c.id: c};

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr(
            context,
            'Each headmate can keep track of what triggers them, how strong it was and what helped. Triggers are shared with Headmate tools, so everyone sees the same list.',
            'Cada headmate puede registrar lo que le detona, con qué fuerza y qué ayudó. Los detonantes se comparten con Herramientas de headmates, así todos ven la misma lista.',
          ),
          style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            PrismChip(label: tr(context, 'Everyone', 'Todos'), selected: _member == null, onTap: () => setState(() => _member = null)),
            for (final m in hmMembers(ref))
              PrismChip(label: names[m.id] ?? m.name, selected: _member == m.id, onTap: () => setState(() => _member = m.id)),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: PrismButton(
                label: tr(context, 'I was triggered', 'Me detoné'),
                icon: PhosphorIcons.lightning(),
                tone: PrismButtonTone.filled,
                expanded: true,
                onPressed: () => showTriggerLog(context, memberId: _member),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: PrismButton(
                label: tr(context, 'Add a trigger', 'Añadir detonante'),
                icon: PhosphorIcons.plus(),
                expanded: true,
                onPressed: () => showCueEditor(context, glimmer: false, memberId: _member),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        HubCard(
          title: tr(context, 'Last 30 days', 'Últimos 30 días'),
          icon: PhosphorIcons.chartBar(),
          child: recent.isEmpty
              ? Text(tr(context, 'Nothing logged in the last 30 days.', 'Nada registrado en los últimos 30 días.'), style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant))
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(child: _Stat(value: '${recent.length}', label: tr(context, 'times triggered', 'veces detonado'))),
                        const SizedBox(width: 8),
                        Expanded(child: _Stat(value: avg!.toStringAsFixed(1), label: tr(context, 'average of 5', 'media de 5'))),
                      ],
                    ),
                    const SizedBox(height: 10),
                    for (final e in counts.take(4))
                      if (cueById[e.key] case final c?)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(
                            children: [
                              Icon(cueIcon(c), size: 15, color: cs.error),
                              const SizedBox(width: 8),
                              Expanded(child: Text(c.title, style: theme.textTheme.bodyMedium)),
                              Text('${e.value}×', style: theme.textTheme.labelLarge),
                            ],
                          ),
                        ),
                  ],
                ),
        ),
        const SizedBox(height: 12),
        if (sorted.isEmpty)
          HubCard(
            child: Text(
              _member == null ? tr(context, 'No triggers noted yet.', 'Aún no hay detonantes.') : tr(context, 'No triggers noted for ${names[_member] ?? ''} yet.', 'Aún no hay detonantes para ${names[_member] ?? ''}.'),
              style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
            ),
          )
        else
          for (final c in sorted)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: HubInset(
                onTap: () => showTriggerDetail(context, c),
                child: Row(
                  children: [
                    HubIconBadge(cueIcon(c), color: cs.error, size: 38),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(c.title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 2),
                          Text(
                            [
                              cueSenseLabel(context, c.sense),
                              if (c.members.isNotEmpty) c.members.map((m) => names[m] ?? '?').join(', '),
                              if (lastOf[c.id] case final t?) tr(context, 'last ${df.format(t)}', 'último ${df.format(t)}'),
                            ].join(' · '),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    if ((countOf[c.id] ?? 0) > 0) HubPill('${countOf[c.id]}×', color: cs.error),
                    const SizedBox(width: 4),
                    Icon(PhosphorIcons.caretRight(), size: 16),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});
  final String value;
  final String label;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return HubInset(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      child: Column(
        children: [
          Text(value, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
          Text(label, textAlign: TextAlign.center, style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}

// ───────────────────────────── Log sheet ─────────────────────────────

Future<void> showTriggerLog(BuildContext context, {String? memberId, Cue? cue, TriggerEvent? existing}) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _LogSheet(scroll: scroll, memberId: memberId, cue: cue, existing: existing),
);

class _LogSheet extends ConsumerStatefulWidget {
  const _LogSheet({required this.scroll, this.memberId, this.cue, this.existing});
  final ScrollController scroll;
  final String? memberId;
  final Cue? cue;
  final TriggerEvent? existing;
  @override
  ConsumerState<_LogSheet> createState() => _LogSheetState();
}

class _LogSheetState extends ConsumerState<_LogSheet> {
  TriggerEvent? get _e => widget.existing;
  late String? _cueId = _e?.cueId ?? widget.cue?.id;
  late bool _isNew = _cueId == null;
  final _name = TextEditingController();
  late final _helped = TextEditingController(text: _e?.helped ?? '');
  late final _note = TextEditingController(text: _e?.note ?? '');
  late Set<String> _member = {?(_e?.memberId ?? widget.memberId ?? ref.read(currentFronterProvider).value?.id)};
  late int _intensity = _e?.intensity ?? 3;
  late final Set<String> _reactions = {...?_e?.reactions};
  late int _minutes = _e?.minutes ?? 0;
  late DateTime _at = _e?.at ?? DateTime.now();
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_name, _helped, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _canSave => !_saving && (_isNew ? _name.text.trim().isNotEmpty : _cueId != null);

  Future<void> _save() async {
    if (!_canSave) return;
    setState(() => _saving = true);
    final n = ref.read(trackerNotifierProvider.notifier);
    final member = _member.firstOrNull;
    final stamp = _at.toUtc().toIso8601String();
    var cid = _cueId;
    if (_isNew) {
      final c = await n.create(
        kind: HmKind.cue,
        title: _name.text.trim(),
        fields: {
          'type': CueType.trigger,
          'sense': CueSense.other,
          'strength': _intensity >= 4 ? 3 : (_intensity <= 2 ? 1 : 2),
          'members': [?member],
          'seen': [stamp],
        },
        isPrivate: true,
      );
      cid = c.id;
    } else if (_e == null) {
      // Keep Headmate tools' "noticed" count in step, and add this alter.
      final c = ref.read(cuesProvider).where((x) => x.id == cid).firstOrNull;
      if (c != null) {
        await n.save(c.record.withFields({
          'seen': [...c.record.strings('seen'), stamp],
          'members': {...c.members, ?member}.toList(),
        }));
      }
    }
    final fields = {
      'intensity': _intensity,
      'reactions': [for (final (k, _, _) in triggerReactions) if (_reactions.contains(k)) k],
      'helped': _helped.text.trim().isEmpty ? null : _helped.text.trim(),
      'minutes': _minutes,
    };
    final e = _e;
    if (e == null) {
      await n.create(kind: triggerEventKind, parentId: cid, memberId: member, occurredAt: _at, body: _note.text.trim(), fields: fields, isPrivate: true);
    } else {
      await n.save(e.record.copyWith(parentId: cid, memberId: member, occurredAt: _at, body: _note.text.trim()).withFields(fields));
    }
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _pickTime() async {
    final d = await showPrismDatePicker(context: context, initialDate: _at, firstDate: DateTime(2000), lastDate: DateTime.now());
    if (d == null || !mounted) return;
    final t = await showPrismTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_at));
    if (!mounted) return;
    setState(() => _at = DateTime(d.year, d.month, d.day, t?.hour ?? _at.hour, t?.minute ?? _at.minute));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final member = _member.firstOrNull;
    final all = triggersFor(ref.watch(cuesProvider), null);
    // This alter's triggers first.
    final list = [
      ...all.where((c) => member != null && c.members.contains(member)),
      ...all.where((c) => member == null || !c.members.contains(member)),
    ];
    return SafeArea(
      child: Column(
        children: [
          HmSheetBar(title: tr(context, 'Triggered', 'Detonado'), canSave: _canSave, onSave: _save),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: ListView(
                  controller: widget.scroll,
                  padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.viewInsetsOf(context).bottom + 32),
                  children: [
                    if (_e == null && _intensity >= 4)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: HubInset(
                          onTap: () => openSafetyPlans(context, memberId: member),
                          child: Row(
                            children: [
                              Icon(PhosphorIcons.lifebuoy(), color: cs.primary),
                              const SizedBox(width: 10),
                              Expanded(child: Text(tr(context, 'If it’s still hard, open your grounding & support plan.', 'Si sigue siendo difícil, abre tu plan de anclaje y apoyo.'), style: theme.textTheme.bodyMedium)),
                              Icon(PhosphorIcons.caretRight(), size: 16),
                            ],
                          ),
                        ),
                      ),
                    HmLabel(tr(context, 'Who', 'Quién'), top: 0),
                    HmMemberChips(selected: _member, multi: false, onChanged: (v) => setState(() => _member = v)),
                    HmLabel(tr(context, 'What triggered it', 'Qué lo detonó')),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        PrismChip(
                          label: tr(context, 'Something new', 'Algo nuevo'),
                          avatar: Icon(PhosphorIcons.plus(), size: 15),
                          selected: _isNew,
                          onTap: () => setState(() {
                            _isNew = true;
                            _cueId = null;
                          }),
                        ),
                        for (final c in list)
                          PrismChip(
                            label: c.title,
                            selected: !_isNew && _cueId == c.id,
                            onTap: () => setState(() {
                              _isNew = false;
                              _cueId = c.id;
                            }),
                          ),
                      ],
                    ),
                    if (_isNew) ...[
                      const SizedBox(height: 10),
                      PrismTextField(
                        controller: _name,
                        hintText: tr(context, 'e.g. Slammed doors', 'p. ej. Portazos'),
                        textCapitalization: TextCapitalization.sentences,
                        onChanged: (_) => setState(() {}),
                      ),
                    ],
                    HmLabel(tr(context, 'How strong', 'Con qué fuerza')),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final v in [1, 2, 3, 4, 5])
                          PrismChip(
                            label: '$v · ${triggerIntensityLabel(context, v)}',
                            selected: _intensity == v,
                            selectedColor: v >= 4 ? cs.error : null,
                            onTap: () => setState(() => _intensity = v),
                          ),
                      ],
                    ),
                    HmLabel(tr(context, 'What happened', 'Qué pasó')),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final (k, en, es) in triggerReactions)
                          PrismChip(
                            label: tr(context, en, es),
                            selected: _reactions.contains(k),
                            onTap: () => setState(() => _reactions.contains(k) ? _reactions.remove(k) : _reactions.add(k)),
                          ),
                      ],
                    ),
                    HmLabel(tr(context, 'How long it lasted', 'Cuánto duró')),
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final m in triggerLengths)
                          PrismChip(label: _lengthLabel(context, m), selected: _minutes == m, onTap: () => setState(() => _minutes = m)),
                      ],
                    ),
                    HmLabel(tr(context, 'What helped', 'Qué ayudó')),
                    PrismTextField(controller: _helped, hintText: tr(context, 'e.g. Cold water, stepping outside', 'p. ej. Agua fría, salir fuera'), textCapitalization: TextCapitalization.sentences),
                    HmLabel(tr(context, 'When', 'Cuándo')),
                    HubInset(
                      onTap: _pickTime,
                      child: Row(
                        children: [
                          Icon(PhosphorIcons.clock(), size: 18),
                          const SizedBox(width: 10),
                          Expanded(child: Text(DateFormat.MMMEd(context.dateLocale).add_jm().format(_at), style: theme.textTheme.bodyLarge)),
                          Icon(PhosphorIcons.caretRight(), size: 16),
                        ],
                      ),
                    ),
                    HmLabel(tr(context, 'Notes', 'Notas')),
                    PrismTextField(controller: _note, maxLines: 4, minLines: 2, textCapitalization: TextCapitalization.sentences),
                    if (_e case final e?) ...[
                      const SizedBox(height: 20),
                      PrismButton(
                        label: tr(context, 'Delete this log', 'Eliminar este registro'),
                        icon: AppIcons.delete,
                        tone: PrismButtonTone.destructive,
                        onPressed: () async {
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

// ───────────────────────────── Detail sheet ─────────────────────────────

Future<void> showTriggerDetail(BuildContext context, Cue cue) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _DetailSheet(scroll: scroll, id: cue.id),
);

class _DetailSheet extends ConsumerWidget {
  const _DetailSheet({required this.scroll, required this.id});
  final ScrollController scroll;
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final c = ref.watch(cuesProvider).where((x) => x.id == id).firstOrNull;
    if (c == null) return const SizedBox.shrink();
    final events = [for (final e in ref.watch(triggerEventsProvider)) if (e.cueId == id) e];
    final names = ref.watch(memberNameMapProvider);
    final df = DateFormat.MMMEd(context.dateLocale).add_jm();
    final reactions = <String, int>{};
    final helped = <String>{};
    for (final e in events) {
      for (final r in e.reactions) {
        reactions[r] = (reactions[r] ?? 0) + 1;
      }
      if (e.helped case final h?) helped.add(h);
    }
    final topReactions = reactions.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final avg = events.isEmpty ? null : events.fold<int>(0, (a, e) => a + e.intensity) / events.length;

    return SafeArea(
      child: Column(
        children: [
          PrismSheetTopBar(
            title: c.title,
            trailing: PrismIconButton(
              icon: PhosphorIcons.pencilSimple(),
              tooltip: tr(context, 'Edit', 'Editar'),
              onPressed: () => showCueEditor(context, existing: c),
            ),
          ),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: ListView(
                  controller: scroll,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                  children: [
                    Text(
                      [
                        cueSenseLabel(context, c.sense),
                        if (c.members.isNotEmpty) c.members.map((m) => names[m] ?? '?').join(', '),
                        tr(context, '${events.length} logged', '${events.length} registrados'),
                        if (avg != null) tr(context, 'average ${avg.toStringAsFixed(1)}/5', 'media ${avg.toStringAsFixed(1)}/5'),
                      ].join(' · '),
                      style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                    ),
                    const SizedBox(height: 12),
                    PrismButton(
                      label: tr(context, 'Log this trigger', 'Registrar este detonante'),
                      icon: PhosphorIcons.lightning(),
                      tone: PrismButtonTone.filled,
                      expanded: true,
                      onPressed: () => showTriggerLog(context, cue: c),
                    ),
                    if (c.helps != null || helped.isNotEmpty) ...[
                      HmLabel(tr(context, 'What helps', 'Qué ayuda')),
                      HubInset(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (c.helps != null) Text(c.helps!, style: theme.textTheme.bodyMedium),
                            for (final h in helped.take(5)) Text('•  $h', style: theme.textTheme.bodyMedium),
                          ],
                        ),
                      ),
                    ],
                    if (topReactions.isNotEmpty) ...[
                      HmLabel(tr(context, 'Usual reactions', 'Reacciones habituales')),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [for (final e in topReactions) HubPill('${_reactionLabel(context, e.key)} · ${e.value}')],
                      ),
                    ],
                    HmLabel(tr(context, 'History', 'Historial')),
                    if (events.isEmpty)
                      Text(tr(context, 'Not logged yet.', 'Aún sin registros.'), style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant))
                    else
                      for (final e in events)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: HubInset(
                            onTap: () => showTriggerLog(context, cue: c, existing: e),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(child: Text(df.format(e.at), style: theme.textTheme.labelLarge)),
                                    HubPill('${e.intensity}/5', color: e.intensity >= 4 ? cs.error : null),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  [
                                    ?names[e.memberId],
                                    for (final r in e.reactions) _reactionLabel(context, r),
                                    if (e.minutes != null) _lengthLabel(context, e.minutes!),
                                  ].join(' · '),
                                  style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                                ),
                                if (e.helped != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(tr(context, 'Helped: ${e.helped}', 'Ayudó: ${e.helped}'), style: theme.textTheme.bodySmall)),
                                if (e.note != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(e.note!, style: theme.textTheme.bodySmall)),
                              ],
                            ),
                          ),
                        ),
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
