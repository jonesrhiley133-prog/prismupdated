import 'package:intl/intl.dart';

import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/headmates/headmate_tools.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/presences/presence_data.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';

String presenceStatusLabel(BuildContext c, String s) => switch (s) {
  PresenceStatus.newOne => tr(c, 'New', 'Nueva'),
  PresenceStatus.recurring => tr(c, 'Comes back', 'Vuelve'),
  PresenceStatus.emerging => tr(c, 'Taking shape', 'Tomando forma'),
  PresenceStatus.identified => tr(c, 'Became a headmate', 'Ahora es headmate'),
  PresenceStatus.faded => tr(c, 'Faded', 'Se desvaneció'),
  _ => s,
};

String presenceTowardLabel(BuildContext c, String s) => switch (s) {
  PresenceToward.friendly => tr(c, 'Friendly', 'Amistosa'),
  PresenceToward.neutral => tr(c, 'Neutral', 'Neutral'),
  PresenceToward.wary => tr(c, 'Wary', 'Recelosa'),
  PresenceToward.hostile => tr(c, 'Hostile', 'Hostil'),
  _ => tr(c, 'Can’t tell', 'No sé'),
};

String presenceClarityLabel(BuildContext c, int v) => switch (v) {
  1 => tr(c, 'Faint', 'Leve'),
  2 => tr(c, 'Noticeable', 'Notable'),
  3 => tr(c, 'Clear', 'Clara'),
  _ => tr(c, 'Strong', 'Fuerte'),
};

(String, String) presenceFeeling(BuildContext c, String k) {
  for (final (key, en, es, emoji) in presenceFeelings) {
    if (key == k) return (tr(c, en, es), emoji);
  }
  return (k, '•');
}

String _senseLabel(BuildContext c, String k) {
  for (final (key, en, es) in presenceSenses) {
    if (key == k) return tr(c, en, es);
  }
  return k;
}

/// The Presences page, as a nav tab or pushed.
class PresencesScreen extends ConsumerWidget {
  const PresencesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: tr(context, 'Presences', 'Presencias'),
        subtitle: tr(context, 'Who else is around', 'Quién más está por aquí'),
        showBackButton: Navigator.of(context).canPop(),
      ),
      topBarMaxWidth: PrismTokens.contentMaxWidth,
      bodyPadding: EdgeInsets.zero,
      body: ClampedBody(
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + NavBarInset.of(context)),
          children: const [PresencesView()],
        ),
      ),
    );
  }
}

Future<void> openPresences(BuildContext context) => Navigator.of(context, rootNavigator: true).push(
  MaterialPageRoute<void>(builder: (_) => const PresencesScreen()),
);

class PresencesView extends ConsumerWidget {
  const PresencesView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final presences = ref.watch(presencesProvider);
    final logs = ref.watch(presenceLogsProvider);
    final byPresence = <String, List<PresenceLog>>{};
    for (final l in logs) {
      byPresence.putIfAbsent(l.presenceId, () => []).add(l);
    }
    final df = DateFormat.MMMd(context.dateLocale);
    final active = [for (final p in presences) if (p.status != PresenceStatus.faded && p.status != PresenceStatus.identified) p];
    final settled = [for (final p in presences) if (!active.contains(p)) p];

    Widget tile(Presence p) {
      final mine = byPresence[p.id] ?? const <PresenceLog>[];
      final last = mine.firstOrNull;
      final feel = <String, int>{};
      for (final l in mine.take(10)) {
        for (final f in l.feelings) {
          feel[f] = (feel[f] ?? 0) + 1;
        }
      }
      final top = (feel.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).take(3).map((e) => presenceFeeling(context, e.key).$2).join(' ');
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: HubInset(
          onTap: () => showPresenceProfile(context, p),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: cs.primary.withValues(alpha: 0.14), shape: BoxShape.circle),
                child: Text(p.emoji ?? '✦', style: TextStyle(fontSize: 20, color: cs.primary)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.name, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(
                      [
                        presenceStatusLabel(context, p.status),
                        tr(context, '${mine.length} time${mine.length == 1 ? '' : 's'}', '${mine.length} ${mine.length == 1 ? 'vez' : 'veces'}'),
                        if (last != null) tr(context, 'last ${df.format(last.at)}', 'última ${df.format(last.at)}'),
                      ].join(' · '),
                      style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              if (top.isNotEmpty) Text(top, style: const TextStyle(fontSize: 16)),
              const SizedBox(width: 4),
              Icon(PhosphorIcons.caretRight(), size: 16),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr(
            context,
            'Log presences you notice: someone new, a feeling that isn’t yours, a figure in the inner world. Note how they seem to feel. Some become headmates, some fade, and that’s all OK.',
            'Registra las presencias que notes: alguien nuevo, un sentimiento ajeno, una figura en el mundo interior. Anota cómo parecen sentirse. Algunas se vuelven headmates, otras se desvanecen, y todo está bien.',
          ),
          style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        PrismButton(
          label: tr(context, 'Log a presence', 'Registrar una presencia'),
          icon: PhosphorIcons.sparkle(),
          tone: PrismButtonTone.filled,
          expanded: true,
          onPressed: () => showPresenceLog(context),
        ),
        const SizedBox(height: 16),
        if (presences.isEmpty)
          HubCard(
            child: Text(
              tr(context, 'No presences logged yet.', 'Aún no hay presencias registradas.'),
              style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
            ),
          )
        else ...[
          if (active.isNotEmpty) ...[HmLabel(tr(context, 'Around lately', 'Recientes'), top: 0), for (final p in active) tile(p)],
          if (settled.isNotEmpty) ...[HmLabel(tr(context, 'Identified or faded', 'Identificadas o desvanecidas')), for (final p in settled) tile(p)],
        ],
        if (logs.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            tr(context, 'Patterns and charts are in Statistics › Presences.', 'Los patrones y gráficos están en Estadísticas › Presencias.'),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
          ),
        ],
      ],
    );
  }
}

// ───────────────────────────── Log sheet ─────────────────────────────

Future<void> showPresenceLog(BuildContext context, {Presence? presence, PresenceLog? existing}) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _LogSheet(scroll: scroll, presence: presence, existing: existing),
);

class _LogSheet extends ConsumerStatefulWidget {
  const _LogSheet({required this.scroll, this.presence, this.existing});
  final ScrollController scroll;
  final Presence? presence;
  final PresenceLog? existing;
  @override
  ConsumerState<_LogSheet> createState() => _LogSheetState();
}

class _LogSheetState extends ConsumerState<_LogSheet> {
  PresenceLog? get _e => widget.existing;
  late String? _presenceId = _e?.presenceId ?? widget.presence?.id;
  late bool _isNew = _presenceId == null;
  final _name = TextEditingController();
  late final _note = TextEditingController(text: _e?.note ?? '');
  late final Set<String> _feelings = {...?_e?.feelings};
  late int _clarity = _e?.clarity ?? 2;
  late String _toward = _e?.toward ?? PresenceToward.unknown;
  late final Set<String> _sensed = {...?_e?.sensed};
  late Set<String> _noticed = {?(_e?.noticedBy ?? ref.read(currentFronterProvider).value?.id)};
  late DateTime _at = _e?.at ?? DateTime.now();
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _note.dispose();
    super.dispose();
  }

  bool get _canSave => !_saving && (_isNew ? _name.text.trim().isNotEmpty : _presenceId != null);

  Future<void> _save() async {
    if (!_canSave) return;
    setState(() => _saving = true);
    final n = ref.read(trackerNotifierProvider.notifier);
    var pid = _presenceId;
    if (_isNew) {
      final p = await n.create(
        kind: PresenceKind.presence,
        title: _name.text.trim(),
        occurredAt: _at,
        fields: {'status': PresenceStatus.newOne},
        isPrivate: true,
      );
      pid = p.id;
    } else if (pid != null) {
      // A presence seen again is recurring, unless it's already further along.
      final p = ref.read(presencesProvider).where((x) => x.id == pid).firstOrNull;
      if (p != null && p.status == PresenceStatus.newOne && _e == null) {
        await n.save(p.record.withFields({'status': PresenceStatus.recurring}));
      }
    }
    final fields = {
      'feelings': [for (final (k, _, _, _) in presenceFeelings) if (_feelings.contains(k)) k],
      'clarity': _clarity,
      'toward': _toward,
      'sensed': [for (final (k, _, _) in presenceSenses) if (_sensed.contains(k)) k],
    };
    final e = _e;
    if (e == null) {
      await n.create(kind: PresenceKind.log, parentId: pid, memberId: _noticed.firstOrNull, occurredAt: _at, body: _note.text.trim(), fields: fields, isPrivate: true);
    } else {
      await n.save(e.record.copyWith(parentId: pid, memberId: _noticed.firstOrNull, occurredAt: _at, body: _note.text.trim()).withFields(fields));
    }
    if (mounted) Navigator.of(context).pop();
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
    final presences = [for (final p in ref.watch(presencesProvider)) if (p.status != PresenceStatus.faded || p.id == _presenceId) p];
    return SafeArea(
      child: Column(
        children: [
          HmSheetBar(title: tr(context, 'Log a presence', 'Registrar una presencia'), canSave: _canSave, onSave: _save),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: ListView(
                  controller: widget.scroll,
                  padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.viewInsetsOf(context).bottom + 32),
                  children: [
                    HmLabel(tr(context, 'Who', 'Quién'), top: 0),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        PrismChip(
                          label: tr(context, 'Someone new', 'Alguien nuevo'),
                          avatar: Icon(PhosphorIcons.plus(), size: 15),
                          selected: _isNew,
                          onTap: () => setState(() {
                            _isNew = true;
                            _presenceId = null;
                          }),
                        ),
                        for (final p in presences)
                          PrismChip(
                            label: p.emoji == null ? p.name : '${p.emoji} ${p.name}',
                            selected: !_isNew && _presenceId == p.id,
                            onTap: () => setState(() {
                              _isNew = false;
                              _presenceId = p.id;
                            }),
                          ),
                      ],
                    ),
                    if (_isNew) ...[
                      const SizedBox(height: 10),
                      PrismTextField(
                        controller: _name,
                        hintText: tr(context, 'A name or description, e.g. “The quiet one by the door”', 'Un nombre o descripción, p. ej. “La silenciosa junto a la puerta”'),
                        textCapitalization: TextCapitalization.sentences,
                        onChanged: (_) => setState(() {}),
                      ),
                    ],
                    HmLabel(tr(context, 'How they seem to feel', 'Cómo parecen sentirse')),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final (k, en, es, emoji) in presenceFeelings)
                          PrismChip(
                            label: '$emoji ${tr(context, en, es)}',
                            selected: _feelings.contains(k),
                            onTap: () => setState(() => _feelings.contains(k) ? _feelings.remove(k) : _feelings.add(k)),
                          ),
                      ],
                    ),
                    HmLabel(tr(context, 'Toward the system, they seem', 'Hacia el sistema, parecen')),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final t in PresenceToward.values)
                          PrismChip(label: presenceTowardLabel(context, t), selected: _toward == t, onTap: () => setState(() => _toward = t)),
                      ],
                    ),
                    HmLabel(tr(context, 'How clearly you sensed them', 'Con qué claridad los notaste')),
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final v in [1, 2, 3, 4])
                          PrismChip(label: presenceClarityLabel(context, v), selected: _clarity == v, onTap: () => setState(() => _clarity = v)),
                      ],
                    ),
                    HmLabel(tr(context, 'Where you sensed them', 'Dónde los notaste')),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final (k, en, es) in presenceSenses)
                          PrismChip(
                            label: tr(context, en, es),
                            selected: _sensed.contains(k),
                            onTap: () => setState(() => _sensed.contains(k) ? _sensed.remove(k) : _sensed.add(k)),
                          ),
                      ],
                    ),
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
                    HmLabel(tr(context, 'Who noticed', 'Quién lo notó')),
                    HmMemberChips(selected: _noticed, multi: false, onChanged: (v) => setState(() => _noticed = v)),
                    HmLabel(tr(context, 'Notes', 'Notas')),
                    PrismTextField(
                      controller: _note,
                      hintText: tr(context, 'What they did or said, what it was like', 'Qué hicieron o dijeron, cómo fue'),
                      maxLines: 4,
                      minLines: 2,
                      textCapitalization: TextCapitalization.sentences,
                    ),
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
                    const SizedBox(height: 8),
                    Text(
                      tr(context, 'Presences stay private on this device.', 'Las presencias son privadas y se quedan en este dispositivo.'),
                      style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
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

// ───────────────────────────── Profile sheet ─────────────────────────────

Future<void> showPresenceProfile(BuildContext context, Presence presence) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _ProfileSheet(scroll: scroll, id: presence.id),
);

class _ProfileSheet extends ConsumerStatefulWidget {
  const _ProfileSheet({required this.scroll, required this.id});
  final ScrollController scroll;
  final String id;
  @override
  ConsumerState<_ProfileSheet> createState() => _ProfileSheetState();
}

class _ProfileSheetState extends ConsumerState<_ProfileSheet> {
  static const _emojis = ['✦', '🌫️', '🌙', '🕯️', '🦋', '🐾', '🌱', '🔥', '❄️', '👁️', '🧩', '🎈'];

  TextEditingController? _name;
  TrackerRecord? _record;
  TrackerNotifier? _notifier;

  @override
  void dispose() {
    _saveName();
    _name?.dispose();
    super.dispose();
  }

  void _saveName() {
    final r = _record;
    final t = _name?.text.trim() ?? '';
    if (r == null || t.isEmpty || t == r.title.trim()) return;
    _notifier?.save(r.copyWith(title: t));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final p = ref.watch(presencesProvider).where((x) => x.id == widget.id).firstOrNull;
    if (p == null) return const SizedBox.shrink();
    final logs = [for (final l in ref.watch(presenceLogsProvider)) if (l.presenceId == p.id) l];
    final names = ref.watch(memberNameMapProvider);
    final df = DateFormat.MMMEd(context.dateLocale).add_jm();
    final n = ref.read(trackerNotifierProvider.notifier);
    final feel = <String, int>{};
    for (final l in logs) {
      for (final f in l.feelings) {
        feel[f] = (feel[f] ?? 0) + 1;
      }
    }
    final topFeel = feel.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    _record = p.record;
    _notifier = n;
    _name ??= TextEditingController(text: p.name == '?' ? '' : p.name);

    return SafeArea(
      child: Column(
        children: [
          PrismSheetTopBar(title: p.name),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: ListView(
                  controller: widget.scroll,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                  children: [
                    Text(
                      tr(context, 'First noticed ${df.format(p.firstNoticed)} · ${logs.length} logs', 'Notada por primera vez ${df.format(p.firstNoticed)} · ${logs.length} registros'),
                      style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                    ),
                    const SizedBox(height: 12),
                    PrismButton(
                      label: tr(context, 'Log them again', 'Registrar de nuevo'),
                      icon: PhosphorIcons.plus(),
                      tone: PrismButtonTone.filled,
                      expanded: true,
                      onPressed: () => showPresenceLog(context, presence: p),
                    ),
                    HmLabel(tr(context, 'Name or description', 'Nombre o descripción')),
                    PrismTextField(
                      controller: _name,
                      textCapitalization: TextCapitalization.sentences,
                      onSubmitted: (_) => _saveName(),
                    ),
                    HmLabel(tr(context, 'Symbol', 'Símbolo')),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final e in _emojis)
                          PrismChip(label: e, selected: (p.emoji ?? '✦') == e, onTap: () => n.save(p.record.withFields({'emoji': e}))),
                      ],
                    ),
                    HmLabel(tr(context, 'Where they are now', 'Dónde están ahora')),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final s in PresenceStatus.values)
                          PrismChip(label: presenceStatusLabel(context, s), selected: p.status == s, onTap: () => n.save(p.record.withFields({'status': s}))),
                      ],
                    ),
                    if (p.status == PresenceStatus.identified) ...[
                      HmLabel(tr(context, 'Which headmate they became', 'En qué headmate se convirtieron')),
                      HmMemberChips(
                        selected: {?p.memberId},
                        multi: false,
                        onChanged: (v) => n.save(p.record.copyWith(memberId: v.firstOrNull)),
                      ),
                    ],
                    if (topFeel.isNotEmpty) ...[
                      HmLabel(tr(context, 'How they usually feel', 'Cómo suelen sentirse')),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final e in topFeel.take(6))
                            HubPill('${presenceFeeling(context, e.key).$2} ${presenceFeeling(context, e.key).$1} · ${e.value}'),
                        ],
                      ),
                    ],
                    HmLabel(tr(context, 'History', 'Historial')),
                    for (final l in logs)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: HubInset(
                          onTap: () => showPresenceLog(context, presence: p, existing: l),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(child: Text(df.format(l.at), style: theme.textTheme.labelLarge)),
                                  HubPill(presenceClarityLabel(context, l.clarity)),
                                ],
                              ),
                              if (l.feelings.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  l.feelings.map((f) => '${presenceFeeling(context, f).$2} ${presenceFeeling(context, f).$1}').join('  '),
                                  style: theme.textTheme.bodyMedium,
                                ),
                              ],
                              const SizedBox(height: 4),
                              Text(
                                [
                                  presenceTowardLabel(context, l.toward),
                                  for (final s in l.sensed) _senseLabel(context, s),
                                  if (names[l.noticedBy] case final who?) tr(context, 'noticed by $who', 'notado por $who'),
                                ].join(' · '),
                                style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                              ),
                              if (l.note != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(l.note!, style: theme.textTheme.bodySmall)),
                            ],
                          ),
                        ),
                      ),
                    const SizedBox(height: 16),
                    PrismButton(
                      label: tr(context, 'Delete this presence', 'Eliminar esta presencia'),
                      icon: AppIcons.delete,
                      tone: PrismButtonTone.destructive,
                      onPressed: () async {
                        final ok = await PrismDialog.confirm(
                          context: context,
                          title: tr(context, 'Delete ${p.name}?', '¿Eliminar ${p.name}?'),
                          message: tr(context, 'Their logs are deleted too.', 'También se eliminan sus registros.'),
                          confirmLabel: tr(context, 'Delete', 'Eliminar'),
                          destructive: true,
                        );
                        if (!ok) return;
                        for (final l in logs) {
                          await n.delete(l.id);
                        }
                        await n.delete(p.id);
                        if (context.mounted) Navigator.of(context).pop();
                      },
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
