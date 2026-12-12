import 'package:collection/collection.dart';
import 'package:intl/intl.dart';

import 'package:prism_plurality/core/features/feature_state.dart';

import 'package:prism_plurality/features/work/center/work_calc.dart';
import 'package:prism_plurality/features/work/center/work_data.dart';
import 'package:prism_plurality/features/work/center/work_export.dart';
import 'package:prism_plurality/features/work/center/work_sheets.dart';
import 'package:prism_plurality/features/work/center/work_widgets.dart';
import 'package:prism_plurality/features/work/providers/work_providers.dart';
import 'package:prism_plurality/features/work/utils/money.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

enum _View { day, week, month }

String shiftStatusLabel(BuildContext context, String s) => switch (s) {
  'scheduled' => tr(context, 'Scheduled', 'Programado'),
  'confirmed' => tr(context, 'Confirmed', 'Confirmado'),
  'progress' => tr(context, 'In progress', 'En curso'),
  'completed' => tr(context, 'Completed', 'Completado'),
  'canceled' => tr(context, 'Canceled', 'Cancelado'),
  'rescheduled' => tr(context, 'Rescheduled', 'Reprogramado'),
  'missed' => tr(context, 'Missed', 'No asistido'),
  'timeoff' => tr(context, 'Time off', 'Ausencia'),
  _ => s,
};

Color shiftStatusColor(BuildContext context, String s) => switch (s) {
  'confirmed' => workActiveGreen,
  'progress' => const Color(0xFF38BDF8),
  'completed' => Theme.of(context).colorScheme.primary,
  'canceled' || 'missed' => Theme.of(context).colorScheme.error,
  'rescheduled' => const Color(0xFFF5B942),
  'timeoff' => const Color(0xFFEC4899),
  _ => Theme.of(context).colorScheme.onSurfaceVariant,
};

/// Conflicts for a planned shift: availability, time off and overlaps.
List<String> scheduleConflicts(
  BuildContext context, {
  required DateTime start,
  required DateTime end,
  required Availability availability,
  required List<TimeOff> timeOff,
  required List<PlannedShift> others,
  String? ignoreRule,
}) {
  final out = <String>[];
  if (!availability.isAvailable(start, end)) {
    out.add(tr(context, 'Outside your availability.', 'Fuera de tu disponibilidad.'));
  }
  final mins = start.hour * 60 + start.minute;
  for (final c in availability.commitments) {
    if (c.$1 == start.weekday && c.$2 < mins + end.difference(start).inMinutes && c.$3 > mins) {
      out.add(tr(context, 'Clashes with “${c.$4}”.', 'Choca con «${c.$4}».'));
    }
  }
  for (final t in timeOff) {
    if (t.status == 'denied') continue;
    if (!dayOf(start).isBefore(t.start) && !dayOf(start).isAfter(t.end)) {
      out.add(tr(context, 'During time off.', 'Durante una ausencia.'));
      break;
    }
  }
  for (final o in others) {
    if (ignoreRule != null && o.id.startsWith('$ignoreRule@')) continue;
    if (o.start.isBefore(end) && o.end.isAfter(start)) {
      out.add(tr(context, 'Overlaps another scheduled shift.', 'Se solapa con otro turno.'));
      break;
    }
  }
  return out;
}

/// Planned shifts by day, week or month with recurrence and statuses.
class WorkSchedulePage extends ConsumerStatefulWidget {
  const WorkSchedulePage({super.key});

  @override
  ConsumerState<WorkSchedulePage> createState() => _WorkSchedulePageState();
}

class _WorkSchedulePageState extends ConsumerState<WorkSchedulePage> {
  _View _view = _View.week;
  late DateTime _day = dayOf(DateTime.now());

  (DateTime, DateTime) _bounds(int first) => switch (_view) {
    _View.day => (_day, addDays(_day, 1)),
    _View.week => (weekStart(_day, first), addDays(weekStart(_day, first), 7)),
    _View.month => (DateTime(_day.year, _day.month), DateTime(_day.year, _day.month + 1)),
  };

  void _step(int d) => setState(() {
    _day = switch (_view) {
      _View.day => addDays(_day, d),
      _View.week => addDays(_day, 7 * d),
      _View.month => DateTime(_day.year, _day.month + d, 1),
    };
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final inputs = ref.watch(workInputsProvider);
    final jobId = ref.watch(workJobFilterProvider);
    final cur = ref.watch(workSettingsProvider).currency;
    final (from, to) = _bounds(inputs.firstWeekday);
    final all = expandSchedule(
      inputs.schedule.map((r) => r.rule),
      from,
      to,
    ).where((p) => jobId == null || p.jobId == jobId).toList()..sort((a, b) => a.start.compareTo(b.start));
    final done = {for (final m in inputs.metas.values) ?m.scheduleKey};
    final upcoming = all.where(
      (p) => countsAsPlanned(p.status) && p.start.isAfter(now) && !done.contains(p.id),
    );
    final hours = upcoming.fold<int>(0, (n, p) => n + p.paidSeconds);
    final cents = upcoming.fold<int>(0, (n, p) => n + p.cents);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: PrismSegmentedControl<_View>(
                segments: [
                  PrismSegment(value: _View.day, label: tr(context, 'Day', 'Día')),
                  PrismSegment(value: _View.week, label: tr(context, 'Week', 'Semana')),
                  PrismSegment(value: _View.month, label: tr(context, 'Month', 'Mes')),
                ],
                selected: _view,
                onChanged: (v) => setState(() => _view = v),
              ),
            ),
            const SizedBox(width: 8),
            WorkCircleButton(
              icon: Icons.add,
              tooltip: tr(context, 'Add scheduled shift', 'Añadir turno'),
              onPressed: () => showScheduleEditor(context, day: _day),
            ),
            const SizedBox(width: 8),
            WorkCircleButton(
              icon: Icons.more_horiz,
              tooltip: tr(context, 'More', 'Más'),
              onPressed: () => _menu(from, to),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SectionSwitcher(id: (_view, from), child: WorkPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  PrismIconButton(
                    icon: Icons.chevron_left,
                    tooltip: tr(context, 'Previous', 'Anterior'),
                    onPressed: () => _step(-1),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          _view == _View.day
                              ? workDateLabel(_day)
                              : (_view == _View.month
                                    ? DateFormat.yMMMM().format(_day)
                                    : workRangeLabel(from, to)),
                          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          tr(
                            context,
                            '${all.length} shifts · ${fmtDuration(hours)} upcoming · ${workMoney(cents, cur)} projected',
                            '${all.length} turnos · ${fmtDuration(hours)} por venir · ${workMoney(cents, cur)} proyectado',
                          ),
                          style: theme.textTheme.labelMedium,
                        ),
                      ],
                    ),
                  ),
                  PrismIconButton(
                    icon: Icons.chevron_right,
                    tooltip: tr(context, 'Next', 'Siguiente'),
                    onPressed: () => _step(1),
                  ),
                ],
              ),
              if (_view == _View.month) ...[
                const SizedBox(height: 8),
                _MonthGrid(
                  month: _day,
                  shifts: all,
                  firstWeekday: inputs.firstWeekday,
                  onDay: (d) => setState(() {
                    _day = d;
                    _view = _View.day;
                  }),
                ),
              ],
            ],
          ),
        )),
        const SizedBox(height: 12),
        if (_view != _View.month || all.isNotEmpty)
          for (final d in [for (var x = from; x.isBefore(to); x = addDays(x, 1)) x])
            if (_view != _View.month || all.any((p) => dayOf(p.start) == d))
              _DayBlock(
                day: d,
                shifts: all.where((p) => dayOf(p.start) == d).toList(),
                done: done,
                showEmpty: _view != _View.month,
              ),
        if (all.isEmpty && _view == _View.month)
          WorkPanel(
            child: Text(
              tr(context, 'Nothing scheduled this month.', 'Nada programado este mes.'),
              textAlign: TextAlign.center,
            ),
          ),
      ],
    );
  }

  Future<void> _menu(DateTime from, DateTime to) async {
    final jobs = ref.read(jobProfileByIdProvider);
    final inputs = ref.read(workInputsProvider);
    await PrismSheet.show<void>(
      context: context,
      title: tr(context, 'Schedule', 'Horario'),
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PrismListRow(
            leading: const Icon(Icons.content_copy),
            title: Text(tr(ctx, 'Copy this week to next week', 'Copiar esta semana a la siguiente')),
            subtitle: Text(
              tr(ctx, 'Repeating shifts already continue.', 'Los turnos repetidos ya continúan.'),
            ),
            onTap: () async {
              Navigator.of(ctx).pop();
              final n = await ref.read(workActionsProvider).copyWeek(weekStart(_day, inputs.firstWeekday));
              if (mounted) {
                PrismToast.show(context, message: tr(context, 'Copied $n shift(s)', '$n turno(s) copiados'));
              }
            },
          ),
          PrismListRow(
            leading: const Icon(Icons.ios_share),
            title: Text(tr(ctx, 'Export as calendar file (.ics)', 'Exportar calendario (.ics)')),
            onTap: () async {
              Navigator.of(ctx).pop();
              final shifts = expandSchedule(
                inputs.schedule.map((r) => r.rule),
                from,
                to,
              ).where((p) => countsAsPlanned(p.status)).toList();
              await shareWorkFile(context, 'prism-work-schedule.ics', text: plannedToIcs(shifts, jobs));
            },
          ),
          PrismListRow(
            leading: const Icon(Icons.file_download_outlined),
            title: Text(tr(ctx, 'Import calendar file (.ics)', 'Importar calendario (.ics)')),
            onTap: () async {
              Navigator.of(ctx).pop();
              await _import();
            },
          ),
        ],
      ),
    );
  }

  Future<void> _import() async {
    final text = await pickIcsText();
    if (text == null || !mounted) return;
    final events = parseIcs(
      text,
    ).where((e) => e.$1.isAfter(DateTime.now().subtract(const Duration(days: 60)))).toList();
    if (events.isEmpty) {
      PrismToast.show(context, message: tr(context, 'No events found.', 'No se encontraron eventos.'));
      return;
    }
    final job = await pickWorkJob(context, ref, forClockIn: true);
    if (job == null || !mounted) return;
    final existing = expandSchedule(
      ref.read(scheduledShiftsProvider).map((r) => r.rule),
      events.first.$1,
      events.last.$2.add(const Duration(days: 1)),
    );
    var n = 0;
    for (final (s, e, summary) in events) {
      if (existing.any((x) => x.jobId == job.id && x.start == s && x.end == e)) continue; // no duplicates
      await ref
          .read(workActionsProvider)
          .create(
            WorkKind.schedule,
            at: s,
            end: e,
            body: summary.isEmpty ? null : summary,
            fields: {
              'job': job.id,
              'status': 'scheduled',
              'breakMin': job.defaultBreakMin,
              'breakPaid': job.defaultBreakPaid,
            },
          );
      n++;
    }
    if (mounted) {
      PrismToast.show(context, message: tr(context, 'Imported $n shift(s)', '$n turno(s) importados'));
    }
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.month,
    required this.shifts,
    required this.firstWeekday,
    required this.onDay,
  });
  final DateTime month;
  final List<PlannedShift> shifts;
  final int firstWeekday;
  final ValueChanged<DateTime> onDay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final m = DateTime(month.year, month.month);
    final next = DateTime(m.year, m.month + 1);
    final start = weekStart(m, firstWeekday);
    final cells = [for (var d = start; d.isBefore(next) || d.weekday != firstWeekday; d = addDays(d, 1)) d];
    final today = dayOf(DateTime.now());
    return Column(
      children: [
        Row(
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: Center(
                  child: Text(
                    DateFormat.E().format(addDays(start, i)).substring(0, 2),
                    style: theme.textTheme.labelSmall,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 4,
          crossAxisSpacing: 4,
          children: [
            for (final d in cells)
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => onDay(d),
                child: Opacity(
                  opacity: d.month == m.month ? 1 : 0.35,
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: d == today
                            ? theme.colorScheme.primary
                            : theme.colorScheme.onSurface.withValues(alpha: 0.08),
                        width: d == today ? 2 : 1,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text('${d.day}', style: theme.textTheme.labelMedium),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (final p in shifts.where((p) => dayOf(p.start) == d).take(3))
                              Container(
                                width: 6,
                                height: 6,
                                margin: const EdgeInsets.all(1),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: shiftStatusColor(context, p.status),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _DayBlock extends ConsumerWidget {
  const _DayBlock({required this.day, required this.shifts, required this.done, required this.showEmpty});
  final DateTime day;
  final List<PlannedShift> shifts;
  final Set<String> done;
  final bool showEmpty;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final today = day == dayOf(DateTime.now());
    if (shifts.isEmpty && !showEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
            child: Text(
              '${DateFormat('EEEE, MMM d').format(day)}${today ? ' · ${tr(context, 'Today', 'Hoy')}' : ''}',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: today ? theme.colorScheme.primary : null,
              ),
            ),
          ),
          if (shifts.isEmpty)
            WorkInset(
              onTap: () => showScheduleEditor(context, day: day),
              child: Text(
                tr(context, 'Free · tap to schedule', 'Libre · toca para programar'),
                style: theme.textTheme.bodySmall,
              ),
            ),
          for (final p in shifts) _PlannedTile(shift: p, done: done.contains(p.id)),
        ],
      ),
    );
  }
}

class _PlannedTile extends ConsumerWidget {
  const _PlannedTile({required this.shift, required this.done});
  final PlannedShift shift;
  final bool done;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final p = shift;
    final job = ref.watch(jobProfileByIdProvider)[p.jobId];
    final rule = ref.watch(scheduledShiftsProvider).firstWhereOrNull((r) => p.id.startsWith('${r.id}@'));
    final status = done ? 'completed' : p.status;
    final inputs = ref.watch(workInputsProvider);
    final conflicts = countsAsPlanned(status) && p.start.isAfter(DateTime.now())
        ? scheduleConflicts(
            context,
            start: p.start,
            end: p.end,
            availability: ref.watch(availabilityProvider),
            timeOff: ref.watch(timeOffProvider),
            others: plannedBetween(inputs.schedule, inputs.metas, dayOf(p.start), addDays(dayOf(p.start), 1)),
            ignoreRule: rule?.id,
          )
        : const <String>[];
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: WorkPanel(
        padding: const EdgeInsets.all(12),
        onTap: () => _actions(context, ref, rule),
        child: Row(
          children: [
            Container(
              width: 4,
              height: 48,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(2),
                color: workJobColor(context, job),
              ),
            ),
            const SizedBox(width: 10),
            WorkJobLogo(profile: job, size: 40, radius: 10),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          job?.name ?? '—',
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                      if (rule != null && rule.freq != 'none') ...[
                        const SizedBox(width: 4),
                        Icon(Icons.repeat, size: 14, color: theme.colorScheme.onSurfaceVariant),
                      ],
                    ],
                  ),
                  Text(
                    '${DateFormat.jm().format(p.start)} – ${DateFormat.jm().format(p.end)} · ${fmtDuration(p.paidSeconds)}${p.label != null ? ' · ${p.label}' : ''}',
                    style: theme.textTheme.bodySmall,
                  ),
                  for (final c in conflicts)
                    Row(
                      children: [
                        Icon(Icons.warning_amber_rounded, size: 14, color: theme.colorScheme.error),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            c,
                            style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.error),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                WorkStatusChip(
                  label: shiftStatusLabel(context, status),
                  color: shiftStatusColor(context, status),
                ),
                const SizedBox(height: 4),
                Text(workMoney(p.cents, job?.job.currencyCode ?? 'USD'), style: theme.textTheme.labelMedium),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _actions(BuildContext context, WidgetRef ref, ScheduledShift? rule) async {
    if (rule == null) return;
    final day = dayOf(shift.start);
    await PrismSheet.show<void>(
      context: context,
      title: '${DateFormat('EEE MMM d').format(shift.start)} · ${DateFormat.jm().format(shift.start)}',
      builder: (ctx) {
        void run(Future<void> Function() f) {
          Navigator.of(ctx).pop();
          f();
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!done && shift.start.difference(DateTime.now()).inHours.abs() < 4)
              PrismListRow(
                leading: const Icon(Icons.login),
                title: Text(tr(ctx, 'Clock in to this shift', 'Entrar en este turno')),
                onTap: () => run(() async {
                  final job = ref.read(jobByIdProvider)[shift.jobId];
                  if (job == null) return;
                  final s = await ref.read(workActionsProvider).clockIn(job, scheduleKey: shift.id);
                  if (context.mounted && s != null) {
                    PrismToast.show(context, message: tr(context, 'Clocked in', 'Entrada registrada'));
                  }
                }),
              ),
            if (!done)
              PrismListRow(
                leading: const Icon(Icons.task_alt),
                title: Text(tr(ctx, 'Log as worked', 'Registrar como trabajado')),
                subtitle: Text(tr(ctx, 'Opens a shift with these times', 'Abre un turno con estas horas')),
                onTap: () => run(() => showWorkShiftEditor(context, fromPlan: shift)),
              ),
            for (final st in const ['confirmed', 'canceled', 'rescheduled', 'missed', 'timeoff', 'scheduled'])
              if (st != shift.status)
                PrismListRow(
                  leading: Icon(Icons.circle, size: 12, color: shiftStatusColor(ctx, st)),
                  title: Text(
                    tr(
                      ctx,
                      'Mark ${shiftStatusLabel(ctx, st).toLowerCase()}',
                      'Marcar ${shiftStatusLabel(ctx, st).toLowerCase()}',
                    ),
                  ),
                  onTap: () => run(() => ref.read(workActionsProvider).setOccurrence(rule, day, status: st)),
                ),
            PrismListRow(
              leading: const Icon(Icons.edit_outlined),
              title: Text(
                rule.freq == 'none'
                    ? tr(ctx, 'Edit', 'Editar')
                    : tr(ctx, 'Edit the series', 'Editar la serie'),
              ),
              onTap: () => run(() => showScheduleEditor(context, editing: rule)),
            ),
            if (rule.freq != 'none')
              PrismListRow(
                leading: const Icon(Icons.event_busy_outlined),
                title: Text(tr(ctx, 'Remove just this day', 'Quitar solo este día')),
                onTap: () => run(() => ref.read(workActionsProvider).setOccurrence(rule, day, remove: true)),
              ),
            PrismListRow(
              leading: Icon(Icons.delete_outline, color: Theme.of(ctx).colorScheme.error),
              title: Text(
                rule.freq == 'none'
                    ? tr(ctx, 'Delete', 'Borrar')
                    : tr(ctx, 'Delete the whole series', 'Borrar toda la serie'),
              ),
              onTap: () => run(() async {
                final ok = await PrismDialog.confirm(
                  context: context,
                  title: tr(context, 'Delete scheduled shift?', '¿Borrar turno programado?'),
                  message: tr(context, 'Logged shifts are kept.', 'Los turnos registrados se conservan.'),
                  confirmLabel: tr(context, 'Delete', 'Borrar'),
                  destructive: true,
                );
                if (ok) await ref.read(workActionsProvider).delete(rule.record);
              }),
            ),
          ],
        );
      },
    );
  }
}

// ── Editor ───────────────────────────────────────────────────────────────────

Future<void> showScheduleEditor(BuildContext context, {ScheduledShift? editing, DateTime? day}) =>
    PrismSheet.showFullScreen<void>(
      context: context,
      builder: (ctx, scroll) => _ScheduleEditor(editing: editing, day: day, scroll: scroll),
    );

class _ScheduleEditor extends ConsumerStatefulWidget {
  const _ScheduleEditor({this.editing, this.day, required this.scroll});
  final ScheduledShift? editing;
  final DateTime? day;
  final ScrollController scroll;

  @override
  ConsumerState<_ScheduleEditor> createState() => _ScheduleEditorState();
}

class _ScheduleEditorState extends ConsumerState<_ScheduleEditor> {
  ScheduledShift? get e => widget.editing;
  late String? _job =
      e?.jobId ??
      ref.read(workJobFilterProvider) ??
      ref.read(jobProfilesProvider).where((j) => !j.job.isArchived).firstOrNull?.id;
  late DateTime _start = e?.start ?? _defaultStart();
  late DateTime _end =
      e?.end ?? _start.add(Duration(minutes: ref.read(jobProfileByIdProvider)[_job]?.defaultShiftMin ?? 240));
  late int _breakMin = e?.breakMin ?? ref.read(jobProfileByIdProvider)[_job]?.defaultBreakMin ?? 0;
  late bool _breakPaid = e?.breakPaid ?? ref.read(jobProfileByIdProvider)[_job]?.defaultBreakPaid ?? false;
  late String _status = e?.status ?? 'scheduled';
  late String _freq = e?.freq ?? 'none';
  late final List<int> _days = e?.weekdays.isNotEmpty == true ? [...e!.weekdays] : [_start.weekday];
  late int _interval = e?.intervalWeeks ?? 2;
  late DateTime? _until = e?.until;
  late int? _remind = e?.reminderMin ?? ref.read(workSettingsProvider).remindBeforeMin;
  late List<String> _members = [...?e?.members];
  late final _position = TextEditingController(text: e?.position ?? '');
  late final _location = TextEditingController(text: e?.location ?? '');
  late final _note = TextEditingController(text: e?.note ?? '');
  late final _rate = TextEditingController(
    text: e == null || e!.ownRateCents == 0 ? '' : (e!.ownRateCents / 100).toStringAsFixed(2),
  );

  DateTime _defaultStart() {
    final d = widget.day ?? DateTime.now();
    return DateTime(d.year, d.month, d.day, 17);
  }

  @override
  void dispose() {
    for (final c in [_position, _location, _note, _rate]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_job == null) {
      PrismToast.error(context, message: tr(context, 'Pick a job first.', 'Elige un trabajo.'));
      return;
    }
    final fields = <String, Object?>{
      'job': _job,
      'breakMin': _breakMin,
      'breakPaid': _breakPaid,
      'rate': parseMoneyToCents(_rate.text) ?? 0,
      'status': _status,
      'position': _position.text.trim().isEmpty ? null : _position.text.trim(),
      'location': _location.text.trim().isEmpty ? null : _location.text.trim(),
      'members': _members,
      'remind': _remind,
      'freq': _freq,
      'days': _freq == 'none' ? null : _days,
      'interval': _freq == 'custom' ? _interval : null,
      'until': _until == null ? null : dayKey(_until!),
    };
    final a = ref.read(workActionsProvider);
    final body = _note.text.trim().isEmpty ? null : _note.text.trim();
    if (e == null) {
      await a.create(WorkKind.schedule, at: _start, end: _end, body: body, fields: fields);
    } else {
      await a.save(e!.record.copyWith(occurredAt: _start, endedAt: _end, body: body).withFields(fields));
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<DateTime?> _time(DateTime base, {DateTime? after}) async {
    final t = await showPrismTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(base));
    if (t == null) return null;
    var x = DateTime(_start.year, _start.month, _start.day, t.hour, t.minute);
    if (after != null && !x.isAfter(after)) x = x.add(const Duration(days: 1));
    return x;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final jobs = ref.watch(jobProfilesProvider).where((j) => !j.job.isArchived || j.id == _job).toList();
    final inputs = ref.watch(workInputsProvider);
    final conflicts = scheduleConflicts(
      context,
      start: _start,
      end: _end,
      availability: ref.watch(availabilityProvider),
      timeOff: ref.watch(timeOffProvider),
      others: plannedBetween(inputs.schedule, inputs.metas, dayOf(_start), addDays(dayOf(_start), 1)),
      ignoreRule: e?.id,
    );
    final monday = weekStart(DateTime(2024, 1, 3), DateTime.monday);
    return WorkEditorScaffold(
      title: e == null
          ? tr(context, 'Schedule a shift', 'Programar turno')
          : tr(context, 'Edit scheduled shift', 'Editar turno programado'),
      scroll: widget.scroll,
      onSave: _save,
      children: [
        WorkFormSection(
          title: tr(context, 'When', 'Cuándo'),
          children: [
            PrismSelect<String>(
              value: _job,
              labelText: tr(context, 'Job', 'Trabajo'),
              items: [for (final j in jobs) PrismSelectItem(value: j.id, label: j.name)],
              onChanged: (v) => setState(() => _job = v),
            ),
            WorkPickerField(
              label: tr(context, 'Date', 'Fecha'),
              value: workDateLabel(_start),
              icon: Icons.event,
              onTap: () async {
                final d = await showPrismDatePicker(context: context, initialDate: _start);
                if (d == null) return;
                final shift = DateTime(d.year, d.month, d.day, _start.hour, _start.minute).difference(_start);
                setState(() {
                  _start = _start.add(shift);
                  _end = _end.add(shift);
                });
              },
            ),
            Row(
              children: [
                Expanded(
                  child: WorkPickerField(
                    label: tr(context, 'Start', 'Inicio'),
                    value: DateFormat.jm().format(_start),
                    icon: Icons.login,
                    onTap: () async {
                      final x = await _time(_start);
                      if (x == null) return;
                      final len = _end.difference(_start);
                      setState(() {
                        _start = x;
                        _end = x.add(len);
                      });
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: WorkPickerField(
                    label: tr(context, 'End', 'Fin'),
                    value: '${DateFormat.jm().format(_end)}${dayOf(_end) != dayOf(_start) ? ' (+1)' : ''}',
                    icon: Icons.logout,
                    onTap: () async {
                      final x = await _time(_end, after: _start);
                      if (x != null) setState(() => _end = x);
                    },
                  ),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: PrismSelect<int>(
                    value: const [0, 10, 15, 20, 30, 35, 45, 60].contains(_breakMin) ? _breakMin : 0,
                    labelText: tr(context, 'Break', 'Descanso'),
                    items: [
                      for (final m in const [0, 10, 15, 20, 30, 35, 45, 60])
                        PrismSelectItem(value: m, label: m == 0 ? tr(context, 'None', 'Ninguno') : '${m}m'),
                    ],
                    onChanged: (v) => setState(() => _breakMin = v ?? 0),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: PrismSelect<String>(
                    value: _status,
                    labelText: tr(context, 'Status', 'Estado'),
                    items: [
                      for (final s in shiftStatuses)
                        PrismSelectItem(value: s, label: shiftStatusLabel(context, s)),
                    ],
                    onChanged: (v) => setState(() => _status = v ?? _status),
                  ),
                ),
              ],
            ),
            PrismSwitchRow(
              title: tr(context, 'Break is paid', 'Descanso pagado'),
              value: _breakPaid,
              onChanged: (v) => setState(() => _breakPaid = v),
            ),
            for (final c in conflicts)
              Row(
                children: [
                  Icon(Icons.warning_amber_rounded, size: 18, color: theme.colorScheme.error),
                  const SizedBox(width: 6),
                  Expanded(child: Text(c, style: theme.textTheme.bodySmall)),
                ],
              ),
          ],
        ),
        WorkFormSection(
          title: tr(context, 'Repeat', 'Repetir'),
          children: [
            PrismSelect<String>(
              value: _freq,
              labelText: tr(context, 'Repeats', 'Se repite'),
              items: [
                PrismSelectItem(value: 'none', label: tr(context, 'Doesn’t repeat', 'No se repite')),
                PrismSelectItem(value: 'weekly', label: tr(context, 'Every week', 'Cada semana')),
                PrismSelectItem(value: 'biweekly', label: tr(context, 'Every 2 weeks', 'Cada 2 semanas')),
                PrismSelectItem(
                  value: 'custom',
                  label: tr(context, 'Every few weeks', 'Cada varias semanas'),
                ),
              ],
              onChanged: (v) => setState(() => _freq = v ?? 'none'),
            ),
            if (_freq != 'none') ...[
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var wd = 1; wd <= 7; wd++)
                    PrismChip(
                      label: DateFormat.E().format(addDays(monday, wd - 1)),
                      selected: _days.contains(wd),
                      onTap: () => setState(
                        () =>
                            _days.contains(wd) ? (_days.length > 1 ? _days.remove(wd) : null) : _days.add(wd),
                      ),
                    ),
                ],
              ),
              if (_freq == 'custom')
                Row(
                  children: [
                    Expanded(child: Text(tr(context, 'Every $_interval weeks', 'Cada $_interval semanas'))),
                    WorkStepper(
                      value: '$_interval',
                      onMinus: () => setState(() => _interval = (_interval - 1).clamp(1, 12)),
                      onPlus: () => setState(() => _interval = (_interval + 1).clamp(1, 12)),
                    ),
                  ],
                ),
              WorkPickerField(
                label: tr(context, 'Ends', 'Termina'),
                value: _until == null ? tr(context, 'Never', 'Nunca') : workDateLabel(_until!),
                icon: Icons.event_busy,
                onTap: () async {
                  final d = await showPrismDatePicker(
                    context: context,
                    initialDate: _until ?? addDays(_start, 90),
                  );
                  setState(() => _until = d);
                },
              ),
            ],
          ],
        ),
        WorkFormSection(
          title: tr(context, 'Details', 'Detalles'),
          children: [
            PrismTextField(controller: _position, labelText: tr(context, 'Position or role', 'Puesto')),
            PrismTextField(controller: _location, labelText: tr(context, 'Location', 'Lugar')),
            PrismTextField(
              controller: _rate,
              labelText: tr(context, 'Rate override (optional)', 'Tarifa especial (opcional)'),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
            ),
            PrismSelect<int?>(
              value: _remind,
              labelText: tr(context, 'Reminder', 'Recordatorio'),
              items: [
                PrismSelectItem(value: null, label: tr(context, 'None', 'Ninguno')),
                for (final m in const [15, 30, 60, 120, 1440])
                  PrismSelectItem(
                    value: m,
                    label: m >= 60
                        ? (m == 1440
                              ? tr(context, '1 day before', '1 día antes')
                              : tr(context, '${m ~/ 60} h before', '${m ~/ 60} h antes'))
                        : tr(context, '$m min before', '$m min antes'),
                  ),
              ],
              onChanged: (v) => setState(() => _remind = v),
            ),
            PrismTextField(
              controller: _note,
              minLines: 2,
              maxLines: 5,
              hintText: tr(context, 'Notes', 'Notas'),
            ),
          ],
        ),
        WorkFormSection(
          title: tr(context, 'Headmates expected to work it', 'Headmates que lo harán'),
          children: [WorkMemberPicker(selected: _members, onChanged: (v) => setState(() => _members = v))],
        ),
      ],
    );
  }
}

/// Work in the Calendar day view: scheduled shifts (when Calendar sync is on)
/// and shifts logged that day. Read-only here; taps open the Work editors.
class CalendarWorkForDay extends ConsumerWidget {
  const CalendarWorkForDay({super.key, required this.day});
  final DateTime day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(featureEnabledProvider('work'))) return const SizedBox.shrink();
    final settings = ref.watch(workSettingsProvider);
    if (!settings.calendarSync) return const SizedBox.shrink();
    final from = dayOf(day);
    final to = addDays(from, 1);
    final inputs = ref.watch(workInputsProvider);
    final jobs = ref.watch(jobProfileByIdProvider);
    final rules = {for (final r in inputs.schedule) r.id: r};
    final planned = plannedBetween(inputs.schedule, inputs.metas, from, to);
    final logged = [
      for (final w in inputs.sessions)
        if (w.startedAt.isBefore(to) && (w.endedAt ?? DateTime.now()).isAfter(from)) w,
    ]..sort((a, b) => a.startedAt.compareTo(b.startedAt));
    if (planned.isEmpty && logged.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final fmt = settings.time24 ? DateFormat.Hm() : DateFormat.jm();
    Widget row(JobProfile? j, String times, String trailing, VoidCallback onTap) => InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            WorkJobLogo(profile: j, size: 24, radius: 6),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${j?.name ?? tr(context, 'Work', 'Trabajo')} · $times',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Text(
              trailing,
              style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(tr(context, 'Work', 'Trabajo'), style: theme.textTheme.labelLarge),
          for (final w in logged)
            row(
              jobs[w.jobId],
              '${fmt.format(w.startedAt)} – ${w.endedAt == null ? tr(context, 'now', 'ahora') : fmt.format(w.endedAt!)}',
              w.endedAt == null ? tr(context, 'on shift', 'en turno') : tr(context, 'logged', 'registrado'),
              () => openWorkShift(context, w),
            ),
          for (final p in planned)
            row(
              jobs[p.jobId],
              '${fmt.format(p.start)} – ${fmt.format(p.end)}',
              shiftStatusLabel(context, p.status).toLowerCase(),
              () => showScheduleEditor(context, editing: rules[p.id.split('@').first], day: p.start),
            ),
        ],
      ),
    );
  }
}
