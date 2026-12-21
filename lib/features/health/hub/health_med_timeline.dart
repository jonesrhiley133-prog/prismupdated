import 'package:intl/intl.dart';

import 'package:prism_plurality/shared/widgets/prism_spinner.dart';
import 'package:prism_plurality/features/health/health_model.dart';
import 'package:prism_plurality/features/health/health_widgets.dart';
import 'package:prism_plurality/features/health/hub/health_hub_data.dart';
import 'package:prism_plurality/features/health/hub/health_overview.dart' show medFormIcon;
import 'package:prism_plurality/features/health/hub/med_effects.dart';
import 'package:prism_plurality/features/insights/views/cross_patterns_section.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_reveal.dart';

/// Kinds of entries in a medication's history.
abstract final class MedChangeKind {
  static const started = 'started';
  static const changed = 'changed';
  static const stopped = 'stopped';
  static const restarted = 'restarted';
  static const checkin = 'checkin';
}

/// How a medication seems to be going, in the person's own words.
abstract final class MedFeeling {
  static const better = 'better';
  static const same = 'same';
  static const worse = 'worse';
  static const unsure = 'unsure';
  static const values = [better, same, worse, unsure];
}

String medFeelingLabel(BuildContext c, String f) => switch (f) {
  MedFeeling.better => tr(c, 'Feels better', 'Mejor'),
  MedFeeling.same => tr(c, 'About the same', 'Más o menos igual'),
  MedFeeling.worse => tr(c, 'Feels worse', 'Peor'),
  _ => tr(c, 'Not sure', 'No lo sé'),
};

/// Side effects offered as quick picks; anything else can be typed.
const _effects = [
  ('nausea', 'Nausea', 'Náuseas'),
  ('headache', 'Headache', 'Dolor de cabeza'),
  ('drowsy', 'Drowsy', 'Somnolencia'),
  ('insomnia', 'Trouble sleeping', 'Insomnio'),
  ('appetite', 'Appetite change', 'Cambio de apetito'),
  ('dizzy', 'Dizzy', 'Mareo'),
  ('restless', 'Restless', 'Inquietud'),
  ('flat', 'Feeling flat', 'Apatía'),
  ('dissociation', 'More dissociation', 'Más disociación'),
  ('dryMouth', 'Dry mouth', 'Boca seca'),
];

String _effectLabel(BuildContext c, String k) {
  for (final (key, en, es) in _effects) {
    if (key == k) return tr(c, en, es);
  }
  return k;
}

/// One entry in a medication's history.
class MedChange {
  const MedChange({required this.med, required this.kind, required this.at, this.diff = const {}, this.note, this.feeling, this.effects = const [], this.author, this.implied = false});
  final Medication med;
  final String kind;
  final DateTime at;

  /// field → (before, after), e.g. strength: (10 mg, 20 mg).
  final Map<String, (String?, String?)> diff;
  final String? note;
  final String? feeling;
  final List<String> effects;
  final String? author;

  /// Worked out from the start and end dates rather than recorded.
  final bool implied;
}

extension MedHistoryX on Medication {
  List<Map<String, Object?>> get rawHistory => [
    for (final h in (record.fields['history'] as List?) ?? const [])
      if (h is Map) h.cast<String, Object?>(),
  ];

  /// Everything recorded about this medication over time, newest first.
  List<MedChange> get changes {
    final out = <MedChange>[];
    for (final h in rawHistory) {
      final at = DateTime.tryParse('${h['at'] ?? ''}')?.toLocal();
      if (at == null) continue;
      final diff = <String, (String?, String?)>{};
      final d = h['diff'];
      if (d is Map) {
        for (final e in d.entries) {
          if (e.value is List && (e.value as List).length == 2) {
            final l = e.value as List;
            diff['${e.key}'] = (l[0] as String?, l[1] as String?);
          }
        }
      }
      out.add(
        MedChange(
          med: this,
          kind: '${h['kind'] ?? MedChangeKind.changed}',
          at: at,
          diff: diff,
          note: (h['note'] as String?)?.trim().isEmpty ?? true ? null : (h['note'] as String).trim(),
          feeling: h['feeling'] as String?,
          effects: [for (final x in (h['effects'] as List?) ?? const []) if (x is String) x],
          author: h['author'] as String?,
        ),
      );
    }
    if (!out.any((c) => c.kind == MedChangeKind.started)) {
      out.add(MedChange(med: this, kind: MedChangeKind.started, at: start ?? record.createdAt.toLocal(), implied: true));
    }
    if (end != null && !end!.isAfter(DateTime.now()) && !out.any((c) => c.kind == MedChangeKind.stopped)) {
      out.add(MedChange(med: this, kind: MedChangeKind.stopped, at: end!, implied: true));
    }
    return out..sort((a, b) => b.at.compareTo(a.at));
  }
}

String _fmtTimes(Object? times) {
  final list = [for (final t in (times as List?) ?? const []) ?MedTime.fromJson(t)]..sort((a, b) => a.minutes.compareTo(b.minutes));
  return [for (final t in list) '${(t.minutes ~/ 60).toString().padLeft(2, '0')}:${(t.minutes % 60).toString().padLeft(2, '0')}'].join(', ');
}

/// History entries for saving [fields] over [old] (null for a new
/// medication). Only what changed is recorded; earlier entries are kept.
List<Map<String, Object?>> medHistoryAfterSave(Medication? old, Map<String, Object?> fields, {String? reason, String? author}) {
  final now = DateTime.now().toUtc().toIso8601String();
  final history = [...?old?.rawHistory];
  String? s(Object? v) => v is String && v.trim().isNotEmpty ? v.trim() : null;
  if (old == null) {
    history.add({'kind': MedChangeKind.started, 'at': s(fields['start']) ?? now, 'note': s(reason), 'author': author});
    return history;
  }
  final diff = <String, List<String?>>{};
  void cmp(String key, String? before, String? after) {
    if ((before ?? '') != (after ?? '')) diff[key] = [before, after];
  }

  cmp('strength', old.strength, s(fields['strength']));
  cmp('amount', old.amount, s(fields['amount']));
  cmp('times', old.asNeeded ? 'asNeeded' : _fmtTimes(old.record.fields['times']), fields['asNeeded'] == true ? 'asNeeded' : _fmtTimes(fields['times']));
  cmp('instructions', old.instructions, s(fields['instructions']));
  final newEnd = DateTime.tryParse(s(fields['end']) ?? '');
  final stopping = newEnd != null && old.end == null;
  final restarting = newEnd == null && old.end != null;
  if (stopping) {
    history.add({'kind': MedChangeKind.stopped, 'at': newEnd.toUtc().toIso8601String(), 'note': s(reason), 'author': author});
  } else if (restarting) {
    history.add({'kind': MedChangeKind.restarted, 'at': now, 'note': s(reason), 'author': author, if (diff.isNotEmpty) 'diff': diff});
  } else if (diff.isNotEmpty) {
    history.add({'kind': MedChangeKind.changed, 'at': now, 'diff': diff, 'note': s(reason), 'author': author});
  }
  return history;
}

/// The history after archiving or restoring.
List<Map<String, Object?>> medHistoryAfterArchive(Medication m, bool archived, {String? author}) => [
  ...m.rawHistory,
  {'kind': archived ? MedChangeKind.stopped : MedChangeKind.restarted, 'at': DateTime.now().toUtc().toIso8601String(), 'author': author},
];

String medChangeKindLabel(BuildContext c, String k) => switch (k) {
  MedChangeKind.started => tr(c, 'Started', 'Empezado'),
  MedChangeKind.stopped => tr(c, 'Stopped', 'Dejado'),
  MedChangeKind.restarted => tr(c, 'Restarted', 'Retomado'),
  MedChangeKind.checkin => tr(c, 'Check-in', 'Seguimiento'),
  _ => tr(c, 'Changed', 'Cambiado'),
};

IconData medChangeKindIcon(String k) => switch (k) {
  MedChangeKind.started => PhosphorIcons.playCircle(),
  MedChangeKind.stopped => PhosphorIcons.stopCircle(),
  MedChangeKind.restarted => PhosphorIcons.arrowCounterClockwise(),
  MedChangeKind.checkin => PhosphorIcons.chatCircleText(),
  _ => PhosphorIcons.arrowsLeftRight(),
};

String _diffLabel(BuildContext c, String k) => switch (k) {
  'strength' => tr(c, 'Strength', 'Concentración'),
  'amount' => tr(c, 'Amount', 'Cantidad'),
  'times' => tr(c, 'Times', 'Horario'),
  'instructions' => tr(c, 'Instructions', 'Indicaciones'),
  _ => k,
};

String _diffValue(BuildContext c, String? v) => v == null || v.isEmpty ? '—' : (v == 'asNeeded' ? tr(c, 'As needed', 'Según necesidad') : v);

// ───────────────────────────── Timeline ─────────────────────────────

Future<void> showMedTimeline(BuildContext context, {String? medId}) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _MedTimeline(scroll: scroll, medId: medId),
);

class _MedTimeline extends ConsumerStatefulWidget {
  const _MedTimeline({required this.scroll, this.medId});
  final ScrollController scroll;
  final String? medId;
  @override
  ConsumerState<_MedTimeline> createState() => _MedTimelineState();
}

class _MedTimelineState extends ConsumerState<_MedTimeline> {
  late String? _med = widget.medId;
  final _open = <String>{};

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final meds = ref.watch(medicationsProvider);
    final names = ref.watch(memberNameMapProvider);
    final all = [
      for (final m in meds)
        if (_med == null || m.id == _med) ...m.changes,
    ]..sort((a, b) => b.at.compareTo(a.at));
    final months = <DateTime, List<MedChange>>{};
    for (final c in all) {
      months.putIfAbsent(DateTime(c.at.year, c.at.month), () => []).add(c);
    }
    return SafeArea(
      child: Column(
        children: [
          PrismSheetTopBar(title: tr(context, 'Medication timeline', 'Cronología de medicación')),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: ListView(
                  controller: widget.scroll,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                  children: [
                    Text(
                      tr(
                        context,
                        'When each medication was started, changed or stopped, and how things looked in the two weeks before and after.',
                        'Cuándo se empezó, cambió o dejó cada medicamento, y cómo fueron las dos semanas antes y después.',
                      ),
                      style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                    ),
                    const SizedBox(height: 12),
                    if (meds.length > 1)
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            PrismChip(label: tr(context, 'All', 'Todos'), selected: _med == null, onTap: () => setState(() => _med = null)),
                            for (final m in meds) ...[
                              const SizedBox(width: 6),
                              PrismChip(label: m.name, selected: _med == m.id, onTap: () => setState(() => _med = m.id)),
                            ],
                          ],
                        ),
                      ),
                    const SizedBox(height: 12),
                    PrismButton(
                      label: tr(context, 'Check in about a medication', 'Seguimiento de un medicamento'),
                      icon: PhosphorIcons.chatCircleText(),
                      tone: PrismButtonTone.filled,
                      expanded: true,
                      enabled: meds.isNotEmpty,
                      onPressed: () => showMedCheckin(context, medId: _med),
                    ),
                    if (all.isEmpty) ...[
                      const SizedBox(height: 16),
                      HubCard(child: Text(tr(context, 'Add a medication to start its timeline.', 'Añade un medicamento para empezar su cronología.'), style: theme.textTheme.bodyMedium)),
                    ],
                    SectionSwitcher(
                      id: _med,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final e in months.entries) ...[
                            Padding(
                              padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
                              child: Text(DateFormat.yMMMM(context.dateLocale).format(e.key), style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                            ),
                            for (final (i, c) in e.value.indexed)
                              _TimelineEntry(
                                change: c,
                                author: c.author == null ? null : names[c.author],
                                last: i == e.value.length - 1,
                                open: _open.contains('${c.med.id}|${c.at.toIso8601String()}|${c.kind}'),
                                onToggle: () => setState(() {
                                  final k = '${c.med.id}|${c.at.toIso8601String()}|${c.kind}';
                                  _open.contains(k) ? _open.remove(k) : _open.add(k);
                                }),
                              ),
                          ],
                        ],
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

class _TimelineEntry extends StatelessWidget {
  const _TimelineEntry({required this.change, required this.last, required this.open, required this.onToggle, this.author});
  final MedChange change;
  final String? author;
  final bool last;
  final bool open;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final c = change;
    final canCompare = c.kind != MedChangeKind.checkin;
    final color = switch (c.kind) {
      MedChangeKind.stopped => cs.error,
      MedChangeKind.checkin => cs.tertiary,
      _ => cs.primary,
    };
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 28,
            child: Column(
              children: [
                const SizedBox(height: 14),
                Container(width: 12, height: 12, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                if (!last) Expanded(child: Container(width: 2, color: cs.outlineVariant.withValues(alpha: 0.6))),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: HubInset(
                onTap: canCompare ? onToggle : null,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(medFormIcon(c.med.form), size: 18, color: cs.primary),
                        const SizedBox(width: 8),
                        Expanded(child: Text(c.med.name, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
                        HubPill(medChangeKindLabel(context, c.kind), icon: medChangeKindIcon(c.kind), color: color),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      [
                        DateFormat.MMMd(context.dateLocale).format(c.at),
                        if (author != null) author!,
                        if (c.implied) tr(context, 'from the start/end date', 'según la fecha de inicio/fin'),
                      ].join(' · '),
                      style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant),
                    ),
                    for (final MapEntry(:key, :value) in c.diff.entries)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(text: '${_diffLabel(context, key)}: ', style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                              TextSpan(text: _diffValue(context, value.$1), style: theme.textTheme.bodyMedium?.copyWith(decoration: TextDecoration.lineThrough, color: cs.onSurfaceVariant)),
                              WidgetSpan(
                                alignment: PlaceholderAlignment.middle,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 6),
                                  child: Icon(Icons.arrow_forward, size: 14, color: cs.onSurfaceVariant),
                                ),
                              ),
                              TextSpan(text: _diffValue(context, value.$2), style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
                            ],
                          ),
                        ),
                      ),
                    if (c.feeling != null || c.effects.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          if (c.feeling != null) HubPill(medFeelingLabel(context, c.feeling!)),
                          for (final e in c.effects) HubPill(_effectLabel(context, e), color: cs.tertiary),
                        ],
                      ),
                    ],
                    if (c.note != null) ...[
                      const SizedBox(height: 6),
                      Text(c.note!, style: theme.textTheme.bodyMedium),
                    ],
                    if (canCompare) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(PhosphorIcons.chartBar(), size: 14, color: cs.primary),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(tr(context, 'Before and after', 'Antes y después'), style: theme.textTheme.labelMedium?.copyWith(color: cs.primary)),
                          ),
                          AnimatedRotation(
                            turns: open ? 0.5 : 0,
                            duration: const Duration(milliseconds: 200),
                            child: Icon(Icons.expand_more, size: 18, color: cs.primary),
                          ),
                        ],
                      ),
                      PrismReveal(open: open, child: open ? MedBeforeAfter(at: c.at) : const SizedBox.shrink()),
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

/// Sleep, mood, fronting, dissociation and symptoms in the two weeks
/// before and after [at].
class MedBeforeAfter extends ConsumerWidget {
  const MedBeforeAfter({super.key, required this.at});
  final DateTime at;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final now = DateTime.now();
    final until = at.add(const Duration(days: 14));
    final days = ref.watch(crossPatternDaysProvider(DateTime(until.year, until.month, until.day).isAfter(now) ? DateTime(now.year, now.month, now.day) : DateTime(until.year, until.month, until.day)));
    if (days == null) return Padding(padding: const EdgeInsets.all(12), child: Center(child: PrismSpinner(color: Theme.of(context).colorScheme.primary)));
    final rows = compareAround(days, at);
    String fmt(EffectRow r, double v) => switch (r.measure) {
      EffectMeasure.sleep => '${v.toStringAsFixed(1)} h',
      EffectMeasure.mood => '${v.toStringAsFixed(1)} / 5',
      EffectMeasure.switches => v.toStringAsFixed(1),
      _ => '${(v * 100).round()}%',
    };
    String label(EffectMeasure m) => switch (m) {
      EffectMeasure.sleep => tr(context, 'Sleep per night', 'Sueño por noche'),
      EffectMeasure.mood => tr(context, 'Average mood', 'Ánimo medio'),
      EffectMeasure.switches => tr(context, 'Switches per day', 'Cambios por día'),
      EffectMeasure.dissociation => tr(context, 'Days with dissociation', 'Días con disociación'),
      EffectMeasure.symptoms => tr(context, 'Days with symptoms', 'Días con síntomas'),
    };
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (rows.isEmpty)
            Text(
              tr(
                context,
                'Not enough logged around this date yet. It needs at least $effectMinDays days of data on each side.',
                'Aún no hay suficientes registros alrededor de esta fecha. Hacen falta al menos $effectMinDays días de datos a cada lado.',
              ),
              style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            ),
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(child: Text(label(r.measure), style: theme.textTheme.bodySmall)),
                  Text(fmt(r, r.before), style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: Icon(Icons.arrow_forward, size: 14, color: cs.onSurfaceVariant)),
                  SizedBox(
                    width: 64,
                    child: Text(fmt(r, r.after), textAlign: TextAlign.end, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ),
          if (rows.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                tr(
                  context,
                  '14 days before vs. 14 days from this date. Other things change too, so this shows timing, not cause. Talk to your prescriber before changing anything.',
                  '14 días antes frente a 14 días desde esta fecha. También cambian otras cosas, así que muestra coincidencias, no causas. Habla con quien te lo recetó antes de cambiar nada.',
                ),
                style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant),
              ),
            ),
        ],
      ),
    );
  }
}

// ───────────────────────────── Check-in ─────────────────────────────

Future<void> showMedCheckin(BuildContext context, {String? medId}) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _MedCheckin(scroll: scroll, medId: medId),
);

class _MedCheckin extends ConsumerStatefulWidget {
  const _MedCheckin({required this.scroll, this.medId});
  final ScrollController scroll;
  final String? medId;
  @override
  ConsumerState<_MedCheckin> createState() => _MedCheckinState();
}

class _MedCheckinState extends ConsumerState<_MedCheckin> {
  late String? _med = widget.medId;
  String? _feeling;
  final _effectsPicked = <String>{};
  final _note = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save(Medication m) async {
    if (_saving) return;
    setState(() => _saving = true);
    final entry = {
      'kind': MedChangeKind.checkin,
      'at': DateTime.now().toUtc().toIso8601String(),
      'feeling': _feeling,
      'effects': [..._effectsPicked],
      'note': _note.text.trim().isEmpty ? null : _note.text.trim(),
      'author': ref.read(healthViewerProvider),
    };
    await ref.read(healthHubActionsProvider).patch(m.record, {'history': [...m.rawHistory, entry]});
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final meds = [for (final m in ref.watch(medicationsProvider)) if (!m.archived) m];
    final m = meds.where((x) => x.id == _med).firstOrNull ?? (meds.length == 1 ? meds.first : null);
    final can = m != null && !_saving && (_feeling != null || _effectsPicked.isNotEmpty || _note.text.trim().isNotEmpty);
    return SafeArea(
      child: Column(
        children: [
          HealthSheetBar(title: tr(context, 'Medication check-in', 'Seguimiento de medicación'), canSave: can, onSave: () => _save(m!)),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: ListView(
                  controller: widget.scroll,
                  padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.viewInsetsOf(context).bottom + 32),
                  children: [
                    HealthFormLabel(tr(context, 'Medication', 'Medicamento'), top: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final x in meds) PrismChip(label: x.name, selected: m?.id == x.id, onTap: () => setState(() => _med = x.id)),
                      ],
                    ),
                    HealthFormLabel(tr(context, 'How is it going?', '¿Cómo va?'), optional: true),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final f in MedFeeling.values)
                          PrismChip(label: medFeelingLabel(context, f), selected: _feeling == f, onTap: () => setState(() => _feeling = _feeling == f ? null : f)),
                      ],
                    ),
                    HealthFormLabel(tr(context, 'Anything you noticed', 'Algo que hayas notado'), optional: true),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final (k, _, _) in _effects)
                          PrismChip(
                            label: _effectLabel(context, k),
                            selected: _effectsPicked.contains(k),
                            onTap: () => setState(() => _effectsPicked.contains(k) ? _effectsPicked.remove(k) : _effectsPicked.add(k)),
                          ),
                      ],
                    ),
                    HealthFormLabel(tr(context, 'Notes', 'Notas'), optional: true),
                    PrismTextField(
                      controller: _note,
                      hintText: tr(context, 'Anything to tell your prescriber', 'Algo que contar a quien te lo recetó'),
                      minLines: 2,
                      maxLines: 6,
                      textCapitalization: TextCapitalization.sentences,
                      onChanged: (_) => setState(() {}),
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

/// A short "Changes & check-ins" block for a medication's profile.
class MedChangesCard extends ConsumerWidget {
  const MedChangesCard({super.key, required this.med});
  final Medication med;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final changes = med.changes.take(3).toList();
    return HubCard(
      title: tr(context, 'Changes & check-ins', 'Cambios y seguimiento'),
      icon: PhosphorIcons.clockCounterClockwise(),
      onOpen: () => showMedTimeline(context, medId: med.id),
      openLabel: tr(context, 'Timeline', 'Cronología'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final c in changes)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Icon(medChangeKindIcon(c.kind), size: 16, color: theme.colorScheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      [
                        medChangeKindLabel(context, c.kind),
                        if (c.feeling != null) medFeelingLabel(context, c.feeling!),
                        for (final MapEntry(:key, :value) in c.diff.entries) '${_diffLabel(context, key)} ${_diffValue(context, value.$2)}',
                      ].join(' · '),
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                  Text(DateFormat.MMMd(context.dateLocale).format(c.at), style: theme.textTheme.labelSmall),
                ],
              ),
            ),
          const SizedBox(height: 8),
          PrismButton(
            label: tr(context, 'Check in', 'Hacer seguimiento'),
            icon: PhosphorIcons.chatCircleText(),
            onPressed: () => showMedCheckin(context, medId: med.id),
          ),
        ],
      ),
    );
  }
}
