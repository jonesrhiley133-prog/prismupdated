import 'package:collection/collection.dart';
import 'package:intl/intl.dart';

import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/domain/models/work.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/work/center/work_calc.dart';
import 'package:prism_plurality/features/work/center/work_data.dart';
import 'package:prism_plurality/features/work/center/work_sheets.dart';
import 'package:prism_plurality/features/work/center/work_widgets.dart';
import 'package:prism_plurality/features/work/providers/work_providers.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/live_ticker.dart';

enum _View { list, calendar, timeline }

/// Live tracker plus every shift as a list, calendar or timeline.
class WorkShiftsPage extends ConsumerStatefulWidget {
  const WorkShiftsPage({super.key});

  @override
  ConsumerState<WorkShiftsPage> createState() => _WorkShiftsPageState();
}

class _WorkShiftsPageState extends ConsumerState<WorkShiftsPage> {
  _View _view = _View.list;

  @override
  Widget build(BuildContext context) {
    final active = ref.watch(activeWorkSessionsProvider);
    final now = DateTime.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final s in active) ...[WorkLiveTracker(session: s), const SizedBox(height: 14)],
        if (active.isEmpty) ...[const _ClockInCard(), const SizedBox(height: 14)],
        Row(
          children: [
            Expanded(
              child: PrismSegmentedControl<_View>(
                segments: [
                  PrismSegment(value: _View.list, label: tr(context, 'List', 'Lista')),
                  PrismSegment(value: _View.calendar, label: tr(context, 'Calendar', 'Calendario')),
                  PrismSegment(value: _View.timeline, label: tr(context, 'Timeline', 'Cronología')),
                ],
                selected: _view,
                onChanged: (v) => setState(() => _view = v),
              ),
            ),
            const SizedBox(width: 8),
            WorkCircleButton(
              icon: Icons.add,
              tooltip: tr(context, 'Add shift', 'Añadir turno'),
              onPressed: () => showWorkShiftEditor(context),
            ),
          ],
        ),
        const SizedBox(height: 14),
        SectionSwitcher(
          id: _view,
          child: switch (_view) {
            _View.list => WorkShiftHistory(now: now),
            _View.calendar => const WorkMonthCalendar(),
            _View.timeline => const _WeekTimeline(),
          },
        ),
      ],
    );
  }
}

class _ClockInCard extends ConsumerWidget {
  const _ClockInCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final jobs = ref.watch(jobProfilesProvider).where((j) => !j.job.isArchived).toList();
    return WorkPanel(
      child: Row(
        children: [
          Icon(Icons.timer_outlined, color: theme.colorScheme.primary, size: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr(context, 'Not on a shift', 'Sin turno en curso'), style: theme.textTheme.titleMedium),
                Text(
                  tr(
                    context,
                    'Clock in to track time, breaks and earnings live.',
                    'Entra para registrar tiempo y descansos.',
                  ),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          PrismButton(
            label: tr(context, 'Clock In', 'Entrar'),
            icon: Icons.login,
            tone: PrismButtonTone.filled,
            density: PrismControlDensity.compact,
            onPressed: jobs.isEmpty
                ? () => showWorkJobEditor(context)
                : () async {
                    final p = jobs.length == 1
                        ? jobs.first
                        : await pickWorkJob(context, ref, forClockIn: true);
                    if (p != null && context.mounted) await workClockIn(context, ref, p.job);
                  },
          ),
        ],
      ),
    );
  }
}

/// The running shift: timer, earnings so far, breaks, fronting and notes.
/// Everything lives in the database, so it survives restarts.
class WorkLiveTracker extends ConsumerWidget {
  const WorkLiveTracker({super.key, required this.session});
  final WorkSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final s = session;
    final p = ref.watch(jobProfileByIdProvider)[s.jobId];
    final m = ref.watch(shiftMetaProvider)[s.id];
    final open = m?.openBreak;
    final members = ref.watch(allMembersProvider).value ?? const <Member>[];
    final prefer = ref.watch(memberNamePreferDisplayProvider);
    final present = m?.members ?? [if (s.memberId != null) s.memberId!];
    return WorkPanel(
      accent: true,
      child: LiveTicker(
        builder: (context, now) {
          final openUnpaid = open != null && !open.$2 ? now.difference(open.$1).inSeconds : 0;
          final paid = (s.workedAt(now).inSeconds - openUnpaid).clamp(0, 1 << 31);
          final cents =
              estimateEarningsCents(paid, s.hourlyRateCents) + (m?.tipsCents ?? 0) + (m?.bonusCents ?? 0);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  WorkJobLogo(profile: p, size: 48),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          p?.name ?? '—',
                          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          tr(
                            context,
                            'Since ${DateFormat.jm().format(s.startedAt)}',
                            'Desde ${DateFormat.jm().format(s.startedAt)}',
                          ),
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  WorkStatusChip(
                    label: open != null
                        ? tr(context, 'On break', 'En descanso')
                        : tr(context, 'On shift', 'En turno'),
                    color: open != null ? const Color(0xFFF5B942) : workActiveGreen,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(tr(context, 'Paid time', 'Tiempo pagado'), style: theme.textTheme.labelMedium),
                        Text(
                          _clock(paid),
                          style: theme.textTheme.displaySmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(tr(context, 'Estimated so far', 'Estimado'), style: theme.textTheme.labelMedium),
                      Text(
                        workMoney(cents, s.currencyCode),
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              if (open != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    '${open.$2 ? tr(context, 'Paid break', 'Descanso pagado') : tr(context, 'Unpaid break', 'Descanso sin pagar')} · ${_clock(now.difference(open.$1).inSeconds)}',
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              if ((m?.breaks ?? const []).isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    tr(
                      context,
                      '${m!.breaks.length} break(s) · ${fmtDuration(m.breaks.fold(0, (n, b) => n + b.seconds))}',
                      '${m.breaks.length} descanso(s) · ${fmtDuration(m.breaks.fold(0, (n, b) => n + b.seconds))}',
                    ),
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              if (present.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final id in present)
                      WorkBadge(
                        label:
                            members
                                .firstWhereOrNull((x) => x.id == id)
                                ?.effectiveName(preferDisplayName: prefer) ??
                            '?',
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (open == null) ...[
                    PrismButton(
                      label: tr(context, 'Start break', 'Descanso'),
                      icon: Icons.free_breakfast_outlined,
                      density: PrismControlDensity.compact,
                      onPressed: () => ref.read(workActionsProvider).startBreak(s),
                    ),
                    PrismButton(
                      label: tr(context, 'Paid break', 'Descanso pagado'),
                      icon: Icons.paid_outlined,
                      density: PrismControlDensity.compact,
                      onPressed: () => ref.read(workActionsProvider).startBreak(s, paid: true),
                    ),
                  ] else
                    PrismButton(
                      label: tr(context, 'End break', 'Fin del descanso'),
                      icon: Icons.play_arrow,
                      tone: PrismButtonTone.filled,
                      density: PrismControlDensity.compact,
                      onPressed: () => ref.read(workActionsProvider).endBreak(s),
                    ),
                  PrismButton(
                    label: tr(context, 'Front change', 'Cambio al frente'),
                    icon: Icons.swap_horiz,
                    density: PrismControlDensity.compact,
                    onPressed: () => _frontChange(context, ref),
                  ),
                  PrismButton(
                    label: tr(context, 'Note', 'Nota'),
                    icon: Icons.edit_note,
                    density: PrismControlDensity.compact,
                    onPressed: () => _note(context, ref),
                  ),
                  PrismButton(
                    label: tr(context, 'Fix start time', 'Corregir entrada'),
                    icon: Icons.edit_calendar_outlined,
                    density: PrismControlDensity.compact,
                    onPressed: () async {
                      final t = await showPrismTimePicker(
                        context: context,
                        initialTime: TimeOfDay.fromDateTime(s.startedAt),
                      );
                      if (t == null) return;
                      var at = DateTime(
                        s.startedAt.year,
                        s.startedAt.month,
                        s.startedAt.day,
                        t.hour,
                        t.minute,
                      );
                      if (at.isAfter(DateTime.now())) at = at.subtract(const Duration(days: 1));
                      await ref.read(workNotifierProvider.notifier).saveSession(s.copyWith(startedAt: at));
                      await ref
                          .read(workActionsProvider)
                          .saveShiftMeta(s.id, {}, log: 'Start time corrected');
                    },
                  ),
                  PrismButton(
                    label: tr(context, 'Clock Out', 'Salir'),
                    icon: Icons.logout,
                    tone: PrismButtonTone.filled,
                    density: PrismControlDensity.compact,
                    onPressed: () async {
                      if (open != null) await ref.read(workActionsProvider).endBreak(s);
                      if (context.mounted) await workClockOut(context, ref, s);
                    },
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  static String _clock(int sec) {
    final h = sec ~/ 3600;
    final m = (sec % 3600) ~/ 60;
    final s = sec % 60;
    return '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  Future<void> _frontChange(BuildContext context, WidgetRef ref) async {
    final members = (ref.read(allMembersProvider).value ?? const <Member>[])
        .where((m) => m.isActive)
        .toList();
    final prefer = ref.read(memberNamePreferDisplayProvider);
    final id = await PrismSheet.show<String>(
      context: context,
      title: tr(context, 'Who’s fronting now?', '¿Quién está al frente?'),
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final m in members)
            PrismListRow(
              title: Text(m.effectiveName(preferDisplayName: prefer)),
              onTap: () => Navigator.of(ctx).pop(m.id),
            ),
        ],
      ),
    );
    if (id != null) await ref.read(workActionsProvider).addFrontChange(session, id);
  }

  Future<void> _note(BuildContext context, WidgetRef ref) async {
    final c = TextEditingController(text: session.note ?? '');
    final ok = await PrismDialog.show<bool>(
      context: context,
      title: tr(context, 'Shift note', 'Nota del turno'),
      builder: (ctx) => PrismTextField(controller: c, autofocus: true, minLines: 3, maxLines: 8),
      actions: [
        PrismButton(
          label: tr(context, 'Cancel', 'Cancelar'),
          onPressed: () => Navigator.of(context, rootNavigator: true).pop(false),
        ),
        PrismButton(
          label: tr(context, 'Save', 'Guardar'),
          tone: PrismButtonTone.filled,
          onPressed: () => Navigator.of(context, rootNavigator: true).pop(true),
        ),
      ],
    );
    if (ok == true) {
      final t = c.text.trim();
      await ref.read(workNotifierProvider.notifier).saveSession(session.copyWith(note: t.isEmpty ? null : t));
    }
    c.dispose();
  }
}

// ── Calendar ─────────────────────────────────────────────────────────────────

/// A month grid of worked hours and earnings; scheduled days are outlined.
class WorkMonthCalendar extends ConsumerStatefulWidget {
  const WorkMonthCalendar({super.key, this.showScheduled = true});
  final bool showScheduled;

  @override
  ConsumerState<WorkMonthCalendar> createState() => _WorkMonthCalendarState();
}

class _WorkMonthCalendarState extends ConsumerState<WorkMonthCalendar> {
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final inputs = ref.watch(workInputsProvider);
    final jobId = ref.watch(workJobFilterProvider);
    final cur = ref.watch(workSettingsProvider).currency;
    final first = inputs.firstWeekday;
    final next = DateTime(_month.year, _month.month + 1);
    final sum = inputs.summary(_month, next, now, jobId: jobId);
    final gridStart = weekStart(_month, first);
    final cells = <DateTime>[
      for (var d = gridStart; d.isBefore(next) || d.weekday != first; d = addDays(d, 1)) d,
    ];
    final maxSec = sum.byDay.values.fold<int>(1, (m, a) => a.seconds > m ? a.seconds : m);
    return WorkPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              PrismIconButton(
                icon: Icons.chevron_left,
                tooltip: tr(context, 'Previous month', 'Mes anterior'),
                onPressed: () => setState(() => _month = DateTime(_month.year, _month.month - 1)),
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(DateFormat.yMMMM().format(_month), style: theme.textTheme.titleMedium),
                    Text(
                      '${fmtDuration(sum.worked.seconds)} · ${workMoney(sum.worked.cents, cur)}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              PrismIconButton(
                icon: Icons.chevron_right,
                tooltip: tr(context, 'Next month', 'Mes siguiente'),
                onPressed: () => setState(() => _month = DateTime(_month.year, _month.month + 1)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Center(
                    child: Text(
                      DateFormat.E().format(addDays(gridStart, i)).substring(0, 2),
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
            childAspectRatio: 0.78,
            mainAxisSpacing: 4,
            crossAxisSpacing: 4,
            children: [
              for (final d in cells)
                _DayCell(
                  day: d,
                  inMonth: d.month == _month.month,
                  today: d == dayOf(now),
                  worked: sum.byDay[d],
                  scheduled: widget.showScheduled ? sum.scheduledByDay[d] : null,
                  intensity: (sum.byDay[d]?.seconds ?? 0) / maxSec,
                  currency: cur,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.inMonth,
    required this.today,
    required this.worked,
    required this.scheduled,
    required this.intensity,
    required this.currency,
  });
  final DateTime day;
  final bool inMonth;
  final bool today;
  final WorkAmount? worked;
  final WorkAmount? scheduled;
  final double intensity;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final has = (worked?.seconds ?? 0) > 0;
    final plan = (scheduled?.seconds ?? 0) > 0;
    return Opacity(
      opacity: inMonth ? 1 : 0.35,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => showWorkDay(context, day),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: has
                  ? c.primary.withValues(alpha: 0.15 + 0.5 * intensity)
                  : c.surface.withValues(alpha: 0.25),
              border: Border.all(
                color: today
                    ? c.primary
                    : (plan ? c.primary.withValues(alpha: 0.6) : c.onSurface.withValues(alpha: 0.08)),
                width: today ? 2 : 1,
              ),
            ),
            padding: const EdgeInsets.all(3),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${day.day}',
                  style: theme.textTheme.labelMedium?.copyWith(fontWeight: today ? FontWeight.w800 : null),
                ),
                if (has)
                  FittedBox(
                    child: Text(
                      fmtDuration(worked!.seconds),
                      style: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  )
                else if (plan)
                  Icon(Icons.event_outlined, size: 12, color: c.primary)
                else
                  const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Timeline ─────────────────────────────────────────────────────────────────

class _WeekTimeline extends ConsumerStatefulWidget {
  const _WeekTimeline();

  @override
  ConsumerState<_WeekTimeline> createState() => _WeekTimelineState();
}

class _WeekTimelineState extends ConsumerState<_WeekTimeline> {
  late DateTime _week = weekStart(DateTime.now(), ref.read(workSettingsProvider).firstWeekday);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final inputs = ref.watch(workInputsProvider);
    final jobId = ref.watch(workJobFilterProvider);
    final jobs = ref.watch(jobProfileByIdProvider);
    final end = addDays(_week, 7);
    final sessions = dedupeSessions(inputs.sessions)
        .where(
          (s) =>
              (jobId == null || s.jobId == jobId) &&
              s.startedAt.isBefore(end) &&
              (s.endedAt ?? now).isAfter(_week),
        )
        .toList();
    final planned = plannedBetween(
      inputs.schedule,
      inputs.metas,
      _week,
      end,
    ).where((p) => (jobId == null || p.jobId == jobId) && p.start.isAfter(now)).toList();
    final sum = inputs.summary(_week, end, now, jobId: jobId);
    return WorkPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              PrismIconButton(
                icon: Icons.chevron_left,
                tooltip: tr(context, 'Previous week', 'Semana anterior'),
                onPressed: () => setState(() => _week = addDays(_week, -7)),
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(workRangeLabel(_week, end), style: theme.textTheme.titleMedium),
                    Text(
                      '${fmtDuration(sum.worked.seconds)} · ${workMoney(sum.worked.cents, ref.watch(workSettingsProvider).currency)}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              PrismIconButton(
                icon: Icons.chevron_right,
                tooltip: tr(context, 'Next week', 'Semana siguiente'),
                onPressed: () => setState(() => _week = addDays(_week, 7)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(left: 44),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final h in const [0, 6, 12, 18, 24]) Text('$h', style: theme.textTheme.labelSmall),
              ],
            ),
          ),
          for (var i = 0; i < 7; i++)
            _TimelineRow(
              day: addDays(_week, i),
              sessions: sessions,
              planned: planned,
              now: now,
              colorFor: (id) => workJobColor(context, jobs[id]),
            ),
          const SizedBox(height: 6),
          Text(
            tr(
              context,
              'Filled bars are worked time; outlined bars are scheduled.',
              'Barras llenas: trabajado; con borde: programado.',
            ),
            style: theme.textTheme.labelSmall,
          ),
        ],
      ),
    );
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    required this.day,
    required this.sessions,
    required this.planned,
    required this.now,
    required this.colorFor,
  });
  final DateTime day;
  final List<WorkSession> sessions;
  final List<PlannedShift> planned;
  final DateTime now;
  final Color Function(String jobId) colorFor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final next = addDays(day, 1);
    final dayLen = next.difference(day).inSeconds;
    double frac(DateTime t) {
      final c = t.isBefore(day) ? day : (t.isAfter(next) ? next : t);
      return c.difference(day).inSeconds / dayLen;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(width: 44, child: Text(DateFormat('E d').format(day), style: theme.textTheme.labelSmall)),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                final w = box.maxWidth;
                Widget bar(DateTime a, DateTime b, Color color, {required bool filled, VoidCallback? onTap}) {
                  final l = frac(a) * w;
                  final r = frac(b) * w;
                  return Positioned(
                    left: l,
                    width: (r - l).clamp(3, w),
                    top: 3,
                    bottom: 3,
                    child: GestureDetector(
                      onTap: onTap,
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(6),
                          color: filled ? color.withValues(alpha: 0.8) : Colors.transparent,
                          border: Border.all(color: color, width: 1.5),
                        ),
                      ),
                    ),
                  );
                }

                return SizedBox(
                  height: 26,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(6),
                            color: theme.colorScheme.onSurface.withValues(alpha: 0.05),
                          ),
                        ),
                      ),
                      for (final s in sessions)
                        if (s.startedAt.isBefore(next) && (s.endedAt ?? now).isAfter(day))
                          bar(
                            s.startedAt,
                            s.endedAt ?? now,
                            colorFor(s.jobId),
                            filled: true,
                            onTap: () => openWorkShift(context, s),
                          ),
                      for (final p in planned)
                        if (p.start.isBefore(next) && p.end.isAfter(day))
                          bar(p.start, p.end, colorFor(p.jobId), filled: false),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
