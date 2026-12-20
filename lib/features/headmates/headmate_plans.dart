import 'package:intl/intl.dart';

import 'package:prism_plurality/features/fronting_stats/fs_data.dart';
import 'package:prism_plurality/features/fronting_stats/fs_engine.dart';
import 'package:prism_plurality/features/headmates/headmate_data.dart';
import 'package:prism_plurality/features/headmates/headmate_tools.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';

/// Who covers what: planned time out front, and how it went.
class FrontPlansView extends ConsumerWidget {
  const FrontPlansView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final plans = ref.watch(frontPlansProvider);
    final names = ref.watch(memberNameMapProvider);
    final sessions = [
      for (final s in ref.watch(fsSourceProvider).value?.sessions ?? const <FsSession>[]) (memberId: s.memberId, start: s.start, end: s.end),
    ];
    final now = DateTime.now();
    final upcoming = [for (final p in plans) if (!p.past) p];
    final past = [for (final p in plans) if (p.past && now.difference(p.end).inDays < 30) p].reversed.toList();
    final byDay = <DateTime, List<FrontPlan>>{};
    for (final p in upcoming) {
      byDay.putIfAbsent(DateTime(p.start.year, p.start.month, p.start.day), () => []).add(p);
    }
    final time = DateFormat.jm(context.dateLocale);

    Widget tile(FrontPlan p, {double? coverage}) {
      final live = !p.past && p.start.isBefore(now);
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: HubInset(
          onTap: () => showFrontPlanEditor(context, existing: p),
          child: Row(
            children: [
              SizedBox(
                width: 64,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(time.format(p.start), style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
                    Text(time.format(p.end), style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
                  ],
                ),
              ),
              Container(width: 3, height: 36, margin: const EdgeInsets.only(right: 10), decoration: BoxDecoration(color: live ? cs.primary : cs.outlineVariant, borderRadius: BorderRadius.circular(2))),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    Text(
                      [
                        names[p.memberId] ?? tr(context, 'Anyone', 'Cualquiera'),
                        if (p.backups.isNotEmpty) tr(context, 'backup: ${[for (final b in p.backups) ?names[b]].join(', ')}', 'apoyo: ${[for (final b in p.backups) ?names[b]].join(', ')}'),
                      ].join(' · '),
                      style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              if (live) HubPill(tr(context, 'Now', 'Ahora'), icon: PhosphorIcons.broadcast()),
              if (coverage != null)
                HubPill(
                  coverage >= 0.75
                      ? tr(context, 'As planned', 'Según lo previsto')
                      : coverage > 0
                      ? tr(context, '${(coverage * 100).round()}% as planned', '${(coverage * 100).round()}% según lo previsto')
                      : tr(context, 'Didn\'t happen', 'No ocurrió'),
                  color: coverage >= 0.75 ? cs.primary : (coverage > 0 ? cs.tertiary : cs.onSurfaceVariant),
                ),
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
            'Plan who covers what: a work shift, a class, an appointment, bedtime. Afterwards you can see whether it went to plan. Switching isn\'t always a choice, so this is a plan, not a promise.',
            'Planea quién cubre qué: un turno, una clase, una cita, la hora de dormir. Después verás si salió según lo previsto. Cambiar no siempre se elige, así que es un plan, no una promesa.',
          ),
          style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        PrismButton(
          label: tr(context, 'Plan time out front', 'Planear tiempo al frente'),
          icon: PhosphorIcons.plus(),
          tone: PrismButtonTone.filled,
          expanded: true,
          onPressed: () => showFrontPlanEditor(context),
        ),
        if (upcoming.isEmpty) ...[
          const SizedBox(height: 12),
          HubCard(child: Text(tr(context, 'Nothing planned yet.', 'Aún no hay nada planeado.'), style: theme.textTheme.bodyMedium)),
        ],
        for (final e in byDay.entries) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
            child: Text(DateFormat.MMMMEEEEd(context.dateLocale).format(e.key), style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
          ),
          for (final p in e.value) tile(p),
        ],
        if (past.isNotEmpty) ...[
          HmLabel(tr(context, 'How recent plans went', 'Cómo fueron los planes recientes'), top: 20),
          for (final p in past.take(10)) tile(p, coverage: planCoverage(p, sessions)),
        ],
      ],
    );
  }
}

Future<void> showFrontPlanEditor(BuildContext context, {FrontPlan? existing, String? memberId}) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _PlanEditor(scroll: scroll, existing: existing, memberId: memberId),
);

class _PlanEditor extends ConsumerStatefulWidget {
  const _PlanEditor({required this.scroll, this.existing, this.memberId});
  final ScrollController scroll;
  final FrontPlan? existing;
  final String? memberId;
  @override
  ConsumerState<_PlanEditor> createState() => _PlanEditorState();
}

class _PlanEditorState extends ConsumerState<_PlanEditor> {
  FrontPlan? get _e => widget.existing;
  late final _title = TextEditingController(text: _e?.title ?? '');
  late final _note = TextEditingController(text: _e?.note ?? '');
  late String? _member = _e?.memberId ?? widget.memberId;
  late Set<String> _backups = {...?_e?.backups};
  late DateTime _start = _e?.start ?? _nextHour();
  late DateTime _end = _e?.end ?? _nextHour().add(const Duration(hours: 2));
  bool _saving = false;

  static DateTime _nextHour() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day, n.hour + 1);
  }

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || _title.text.trim().isEmpty || !_end.isAfter(_start)) return;
    setState(() => _saving = true);
    final n = ref.read(trackerNotifierProvider.notifier);
    final fields = {'backups': [..._backups]};
    final e = _e;
    if (e == null) {
      await n.create(kind: HmKind.plan, title: _title.text.trim(), body: _note.text.trim(), memberId: _member, occurredAt: _start, endedAt: _end, fields: fields, isPrivate: true);
    } else {
      await n.save(e.record.copyWith(title: _title.text.trim(), body: _note.text.trim(), memberId: _member, occurredAt: _start, endedAt: _end).withFields(fields));
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _pickDay() async {
    final d = await showPrismDatePicker(context: context, initialDate: _start, firstDate: DateTime(2020), lastDate: DateTime(DateTime.now().year + 3));
    if (d == null) return;
    final len = _end.difference(_start);
    setState(() {
      _start = DateTime(d.year, d.month, d.day, _start.hour, _start.minute);
      _end = _start.add(len);
    });
  }

  Future<void> _pickTime(bool start) async {
    final cur = start ? _start : _end;
    final t = await showPrismTimePicker(context: context, initialTime: TimeOfDay(hour: cur.hour, minute: cur.minute));
    if (t == null) return;
    setState(() {
      if (start) {
        final len = _end.difference(_start);
        _start = DateTime(_start.year, _start.month, _start.day, t.hour, t.minute);
        _end = _start.add(len);
      } else {
        var e = DateTime(_start.year, _start.month, _start.day, t.hour, t.minute);
        if (!e.isAfter(_start)) e = e.add(const Duration(days: 1));
        _end = e;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final df = DateFormat.MMMEd(context.dateLocale);
    final tf = DateFormat.jm(context.dateLocale);
    return SafeArea(
      child: Column(
        children: [
          HmSheetBar(title: _e == null ? tr(context, 'New plan', 'Nuevo plan') : tr(context, 'Plan', 'Plan'), canSave: _title.text.trim().isNotEmpty && !_saving, onSave: _save),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: ListView(
                  controller: widget.scroll,
                  padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.viewInsetsOf(context).bottom + 32),
                  children: [
                    HmLabel(tr(context, 'What for', 'Para qué'), top: 4),
                    PrismTextField(
                      controller: _title,
                      hintText: tr(context, 'e.g. Work shift, therapy, bedtime', 'p. ej. Turno, terapia, hora de dormir'),
                      textCapitalization: TextCapitalization.sentences,
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final (en, es) in const [('Work', 'Trabajo'), ('School', 'Clase'), ('Appointment', 'Cita'), ('Driving', 'Conducir'), ('Bedtime', 'Dormir'), ('Social plans', 'Planes sociales')])
                          PrismChip(label: tr(context, en, es), selected: _title.text == tr(context, en, es), onTap: () => setState(() => _title.text = tr(context, en, es))),
                      ],
                    ),
                    HmLabel(tr(context, 'When', 'Cuándo')),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        PrismChip(label: df.format(_start), selected: true, onTap: _pickDay),
                        PrismChip(label: tf.format(_start), selected: true, onTap: () => _pickTime(true)),
                        PrismChip(label: '→ ${tf.format(_end)}', selected: true, onTap: () => _pickTime(false)),
                      ],
                    ),
                    HmLabel(tr(context, 'Who', 'Quién')),
                    HmMemberChips(selected: {?_member}, multi: false, onChanged: (s) => setState(() {
                      _member = s.firstOrNull;
                      _backups.remove(_member);
                    })),
                    HmLabel(tr(context, 'Backup if they can\'t', 'Apoyo si no puede')),
                    HmMemberChips(selected: _backups, exclude: {?_member}, onChanged: (s) => setState(() => _backups = s)),
                    HmLabel(tr(context, 'Notes for whoever is out', 'Notas para quien esté al frente')),
                    PrismTextField(controller: _note, hintText: tr(context, 'What to bring, who to talk to…', 'Qué llevar, con quién hablar…'), minLines: 2, maxLines: 6, textCapitalization: TextCapitalization.sentences),
                    if (_e != null) ...[
                      const SizedBox(height: 16),
                      PrismButton(
                        label: tr(context, 'Delete', 'Borrar'),
                        icon: Icons.delete_outline,
                        tone: PrismButtonTone.outlined,
                        expanded: true,
                        onPressed: () async {
                          await ref.read(trackerNotifierProvider.notifier).delete(_e!.id);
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
