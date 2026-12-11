// Cycle Calendar: month (swipeable), week and year views with indicators
// that never rely on colour alone. Recorded days are filled; estimates are
// drawn with dashed outlines and are labelled as estimates in the legend.
import 'dart:math' as math;

import 'package:intl/intl.dart';

import 'package:prism_plurality/features/cycle/cx/cx_catalog.dart';
import 'package:prism_plurality/features/cycle/cx/cx_data.dart';
import 'package:prism_plurality/features/cycle/cx/cx_log.dart';
import 'package:prism_plurality/features/cycle/cx/cx_widgets.dart';
import 'package:prism_plurality/features/cycle/utils/cycle_advanced.dart';
import 'package:prism_plurality/features/cycle/utils/cycle_stats.dart';
import 'package:prism_plurality/features/health/hub/health_hub_data.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/section_switcher.dart';

const _basePage = 1200;

/// Everything a calendar cell needs, gathered once per build.
class CxCalData {
  CxCalData({
    required this.days,
    required this.forecast,
    required this.settings,
    required this.moodKeys,
    required this.medKeys,
    required this.apptKeys,
    required this.starts,
    required this.phases,
  });
  final Map<String, CxDayData> days;
  final CxForecast forecast;
  final CxSettings settings;
  final Set<String> moodKeys;
  final Set<String> medKeys;
  final Set<String> apptKeys;
  final List<DateTime> starts;
  final List<CyclePhase> phases;

  bool on(String k) => settings.indicators.contains(k);

  CxDayMarks marks(DateTime d) {
    final k = CycleStats.dateKey(d);
    final x = days[k];
    final flow = x?.flow ?? 0;
    final predict = settings.predictions;
    final hasNote =
        (x?.entry?.note?.trim().isNotEmpty ?? false) ||
        (x?.logs.any((l) => l.note?.trim().isNotEmpty ?? false) ?? false);
    return CxDayMarks(
      flow: flow,
      period: on('period') && flow >= 2,
      spotting: on('spotting') && flow == 1,
      estimated: predict && on('estimated') && flow == 0 && forecast.estimatedPeriodOn(d),
      fertile: predict && settings.fertile && on('fertile') && forecast.fertileOn(d),
      ovulation: predict && settings.fertile && on('ovulation') && forecast.ovulationOn(d),
      symptoms: on('symptoms') && (x?.symptoms.isNotEmpty ?? false),
      mood: on('mood') && (moodKeys.contains(k) || (x?.logs.any((l) => l.feelings.isNotEmpty) ?? false)),
      medication:
          on('medication') && (medKeys.contains(k) || (x?.logs.any((l) => l.medication != null) ?? false)),
      appointment: on('appointments') && apptKeys.contains(k),
      note: on('notes') && hasNote,
      event: on('events') && (x?.logs.any((l) => l.event?.trim().isNotEmpty ?? false) ?? false),
      showFlow: on('flow'),
    );
  }
}

class CxDayMarks {
  const CxDayMarks({
    required this.flow,
    required this.period,
    required this.spotting,
    required this.estimated,
    required this.fertile,
    required this.ovulation,
    required this.symptoms,
    required this.mood,
    required this.medication,
    required this.appointment,
    required this.note,
    required this.event,
    required this.showFlow,
  });
  final int flow;
  final bool period, spotting, estimated, fertile, ovulation;
  final bool symptoms, mood, medication, appointment, note, event, showFlow;

  List<IconData> get icons => [
    if (symptoms) Icons.healing_outlined,
    if (mood) Icons.mood,
    if (medication) Icons.medication_outlined,
    if (appointment) Icons.event_outlined,
    if (note) Icons.sticky_note_2_outlined,
    if (event) Icons.star_outline,
  ];

  /// Words for screen readers.
  String describe(BuildContext c) => [
    if (period) tr(c, 'recorded bleeding', 'sangrado registrado'),
    if (spotting) tr(c, 'spotting', 'manchado'),
    if (estimated) tr(c, 'estimated period', 'periodo estimado'),
    if (fertile) tr(c, 'estimated fertile window', 'ventana fértil estimada'),
    if (ovulation) tr(c, 'estimated ovulation', 'ovulación estimada'),
    if (symptoms) tr(c, 'symptoms', 'síntomas'),
    if (mood) tr(c, 'mood', 'ánimo'),
    if (medication) tr(c, 'medication', 'medicación'),
    if (appointment) tr(c, 'appointment', 'cita'),
    if (note) tr(c, 'note', 'nota'),
    if (event) tr(c, 'event', 'evento'),
  ].join(', ');
}

CxCalData _calData(WidgetRef ref, String lang) {
  final days = ref.watch(cxDayIndexProvider);
  return CxCalData(
    days: days,
    forecast: ref.watch(cxForecastProvider),
    settings: ref.watch(cxSettingsProvider),
    moodKeys: ref.watch(cxMoodByDayProvider).keys.toSet(),
    medKeys: {for (final e in ref.watch(medEventsProvider)) CycleStats.dateKey(e.at.toLocal())},
    apptKeys: {for (final a in ref.watch(appointmentsProvider)) CycleStats.dateKey(a.start.toLocal())},
    starts: [for (final c in ref.watch(cxCyclesProvider)) c.start],
    phases: ref.watch(cxPhasesProvider(lang)),
  );
}

List<String> _weekdayNames(BuildContext context, int first) {
  final f = DateFormat.E(Localizations.localeOf(context).toString());
  // 2024-01-01 is a Monday.
  return [for (var i = 0; i < 7; i++) f.format(DateTime(2024, 1, 1 + ((first - 1 + i) % 7)))];
}

class CxCalendar extends ConsumerStatefulWidget {
  const CxCalendar({super.key});

  @override
  ConsumerState<CxCalendar> createState() => _CxCalendarState();
}

class _CxCalendarState extends ConsumerState<CxCalendar> {
  late final PageController _pages = PageController(initialPage: _basePage);
  String? _view;
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _week = cxDay(DateTime.now());
  int _year = DateTime.now().year;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  DateTime _monthForPage(int p) {
    final n = DateTime.now();
    return DateTime(n.year, n.month + p - _basePage);
  }

  int _pageForMonth(DateTime m) {
    final n = DateTime.now();
    return _basePage + (m.year - n.year) * 12 + m.month - n.month;
  }

  void _goMonth(DateTime m, {bool animate = true}) {
    final p = _pageForMonth(m);
    if (!_pages.hasClients) {
      setState(() => _month = DateTime(m.year, m.month));
      return;
    }
    final reduce = MediaQuery.of(context).disableAnimations;
    if (animate && !reduce && ((_pages.page ?? p) - p).abs() <= 2) {
      _pages.animateToPage(p, duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic);
    } else {
      _pages.jumpToPage(p);
    }
  }

  void _today() {
    final t = cxDay(DateTime.now());
    setState(() {
      _week = t;
      _year = t.year;
    });
    _goMonth(DateTime(t.year, t.month));
  }

  Future<void> _jump() async {
    final initial = switch (_view) {
      'week' => _week,
      'year' => DateTime(_year),
      _ => _month,
    };
    final d = await showPrismDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(DateTime.now().year + 3, 12, 31),
    );
    if (d == null || !mounted) return;
    setState(() {
      _week = cxDay(d);
      _year = d.year;
    });
    _goMonth(DateTime(d.year, d.month), animate: false);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final s = ref.watch(cxSettingsProvider);
    final view = _view ?? s.defaultView;
    final data = _calData(ref, cxLang(context));
    final loc = Localizations.localeOf(context).toString();

    final title = switch (view) {
      'week' => () {
        final start = _weekStart(_week, s.firstWeekday);
        return cxRangeText(context, start, cxAdd(start, 6));
      }(),
      'year' => '$_year',
      _ => DateFormat.yMMMM(loc).format(_month),
    };

    void step(int dir) {
      switch (view) {
        case 'week':
          setState(() => _week = cxAdd(_week, 7 * dir));
        case 'year':
          setState(() => _year += dir);
        default:
          _goMonth(DateTime(_month.year, _month.month + dir));
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        PrismSegmentedControl<String>(
          segments: [
            PrismSegment(value: 'month', label: tr(context, 'Month', 'Mes')),
            PrismSegment(value: 'week', label: tr(context, 'Week', 'Semana')),
            PrismSegment(value: 'year', label: tr(context, 'Year', 'Año')),
          ],
          selected: view,
          onChanged: (v) => setState(() {
            _view = v;
            if (v == 'week') _week = _month.month == DateTime.now().month ? cxDay(DateTime.now()) : _month;
            if (v == 'year') _year = _month.year;
          }),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            PrismIconButton(
              icon: Icons.chevron_left,
              tooltip: tr(context, 'Previous', 'Anterior'),
              onPressed: () => step(-1),
            ),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  cxCap(title),
                  textAlign: TextAlign.center,
                  style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            PrismIconButton(
              icon: Icons.chevron_right,
              tooltip: tr(context, 'Next', 'Siguiente'),
              onPressed: () => step(1),
            ),
          ],
        ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          children: [
            TextButtonLike(label: tr(context, 'Today', 'Hoy'), icon: Icons.today_outlined, onTap: _today),
            TextButtonLike(
              label: tr(context, 'Go to date', 'Ir a fecha'),
              icon: Icons.event_outlined,
              onTap: _jump,
            ),
          ],
        ),
        const SizedBox(height: 8),
        SectionSwitcher(
          id: view,
          child: switch (view) {
            'week' => GestureDetector(
              onHorizontalDragEnd: (d) {
                final v = d.primaryVelocity ?? 0;
                if (v.abs() > 200) step(v < 0 ? 1 : -1);
              },
              child: _WeekView(start: _weekStart(_week, s.firstWeekday), data: data),
            ),
            'year' => _YearView(
              year: _year,
              data: data,
              onMonth: (m) {
                setState(() => _view = 'month');
                WidgetsBinding.instance.addPostFrameCallback((_) => _goMonth(m, animate: false));
                _month = m;
              },
            ),
            _ => LayoutBuilder(
              builder: (context, c) {
                final cellW = c.maxWidth / 7;
                final cellH = (cellW * 0.95).clamp(48.0, 78.0);
                return Column(
                  children: [
                    Row(
                      children: [
                        for (final n in _weekdayNames(context, s.firstWeekday))
                          Expanded(
                            child: ExcludeSemantics(
                              child: Text(
                                n,
                                textAlign: TextAlign.center,
                                style: t.textTheme.labelSmall?.copyWith(
                                  color: t.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    SizedBox(
                      height: cellH * 6,
                      child: PageView.builder(
                        controller: _pages,
                        onPageChanged: (p) => setState(() => _month = _monthForPage(p)),
                        itemBuilder: (context, p) =>
                            _MonthGrid(month: _monthForPage(p), data: data, cellHeight: cellH),
                      ),
                    ),
                  ],
                );
              },
            ),
          },
        ),
        const SizedBox(height: 12),
        CxLegend(data: data),
      ],
    );
  }
}

DateTime _weekStart(DateTime d, int first) => cxAdd(cxDay(d), -((d.weekday - first + 7) % 7));

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({required this.month, required this.data, required this.cellHeight});
  final DateTime month;
  final CxCalData data;
  final double cellHeight;

  @override
  Widget build(BuildContext context) {
    final first = DateTime(month.year, month.month);
    final lead = (first.weekday - data.settings.firstWeekday + 7) % 7;
    final gridStart = cxAdd(first, -lead);
    final today = cxDay(DateTime.now());
    return Column(
      children: [
        for (var r = 0; r < 6; r++)
          SizedBox(
            height: cellHeight,
            child: Row(
              children: [
                for (var c = 0; c < 7; c++)
                  Expanded(
                    child: () {
                      final d = cxAdd(gridStart, r * 7 + c);
                      if (d.month != month.month) return const SizedBox.shrink();
                      return CxDayCell(day: d, marks: data.marks(d), today: d == today);
                    }(),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// One day in the month grid.
class CxDayCell extends StatelessWidget {
  const CxDayCell({
    super.key,
    required this.day,
    required this.marks,
    required this.today,
    this.compact = false,
  });
  final DateTime day;
  final CxDayMarks marks;
  final bool today;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final c = t.colorScheme;
    final m = marks;
    final icons = m.icons;
    final label = DateFormat.yMMMMd(Localizations.localeOf(context).toString()).format(day);
    final desc = m.describe(context);
    final fg = m.period ? c.onPrimary : c.onSurface;
    return Semantics(
      button: true,
      label: desc.isEmpty ? label : '$label: $desc',
      excludeSemantics: true,
      child: PrismSurface(
        onTap: () => showCxDay(context, day),
        padding: EdgeInsets.zero,
        margin: const EdgeInsets.all(1.5),
        fillColor: m.fertile ? c.secondaryContainer.withValues(alpha: 0.45) : Colors.transparent,
        borderColor: Colors.transparent,
        // Scales down rather than clipping on short cells or large text.
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 30,
                  height: 30,
                  child: CustomPaint(
                    painter: _DayDiscPainter(
                      fill: m.period ? cxFlowColor(context, math.max(m.flow, 3)) : null,
                      dashed: m.estimated ? c.primary : null,
                      ring: today ? c.onSurface : null,
                    ),
                    child: Center(
                      child: Text(
                        '${day.day}',
                        style: t.textTheme.labelLarge?.copyWith(
                          color: fg,
                          fontWeight: today || m.period ? FontWeight.w800 : FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                SizedBox(
                  height: 11,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (m.spotting) Icon(Icons.circle_outlined, size: 8, color: c.primary),
                      if (m.period && m.showFlow) CxFlowDrops(flow: m.flow, size: 8),
                      if (m.ovulation) Icon(Icons.diamond_outlined, size: 9, color: c.onSurface),
                      if (m.fertile && !m.ovulation)
                        Icon(Icons.more_horiz, size: 10, color: c.onSurfaceVariant),
                    ],
                  ),
                ),
                if (!compact && icons.isNotEmpty)
                  SizedBox(
                    height: 11,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final i in icons.take(3)) Icon(i, size: 9, color: c.onSurfaceVariant),
                        if (icons.length > 3)
                          Text('+', style: t.textTheme.labelSmall?.copyWith(fontSize: 9, height: 1)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DayDiscPainter extends CustomPainter {
  _DayDiscPainter({this.fill, this.dashed, this.ring});
  final Color? fill;
  final Color? dashed;
  final Color? ring;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 1;
    if (fill != null) canvas.drawCircle(center, r, Paint()..color = fill!);
    if (dashed != null) {
      final p = Paint()
        ..color = dashed!
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6;
      const n = 12;
      for (var i = 0; i < n; i++) {
        final a = i * 2 * math.pi / n;
        canvas.drawArc(Rect.fromCircle(center: center, radius: r - 1), a, math.pi / n, false, p);
      }
    }
    if (ring != null) {
      canvas.drawCircle(
        center,
        r + (fill != null ? 0 : -0.5),
        Paint()
          ..color = ring!
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );
    }
  }

  @override
  bool shouldRepaint(_DayDiscPainter o) => o.fill != fill || o.dashed != dashed || o.ring != ring;
}

class _WeekView extends StatelessWidget {
  const _WeekView({required this.start, required this.data});
  final DateTime start;
  final CxCalData data;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final loc = Localizations.localeOf(context).toString();
    final today = cxDay(DateTime.now());
    return Column(
      children: [
        for (var i = 0; i < 7; i++)
          () {
            final d = cxAdd(start, i);
            final m = data.marks(d);
            final x = data.days[CycleStats.dateKey(d)];
            final cd = cycleDayOn(d, data.starts);
            final phase = cxPhaseFor(cd, data.phases);
            final words = <String>[
              if (m.period || m.spotting) cxFlowLabel(context, m.flow),
              if (m.estimated) tr(context, 'Estimated period', 'Periodo estimado'),
              if (m.ovulation) tr(context, 'Estimated ovulation', 'Ovulación estimada'),
              if (m.fertile && !m.ovulation)
                tr(context, 'Estimated fertile window', 'Ventana fértil estimada'),
              if (m.symptoms)
                (x!.symptoms.keys.take(3).map((k) => cxL(context, cxSymptomLabels[k] ?? (k, k))).join(', ')),
              if (m.mood) tr(context, 'Mood logged', 'Ánimo registrado'),
              if (m.medication) tr(context, 'Medication', 'Medicación'),
              if (m.appointment) tr(context, 'Appointment', 'Cita'),
              if (m.note) tr(context, 'Note', 'Nota'),
              if (m.event) tr(context, 'Event', 'Evento'),
            ];
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: PrismSurface(
                onTap: () => showCxDay(context, d),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(
                  children: [
                    SizedBox(
                      width: 52,
                      child: CxDayCell(day: d, marks: m, today: d == today, compact: true),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(cxCap(DateFormat.MMMEd(loc).format(d)), style: t.textTheme.titleSmall),
                          if (cd != null)
                            Text(
                              [tr(context, 'Day $cd', 'Día $cd'), if (phase != null) phase.name].join(' · '),
                              style: t.textTheme.labelSmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
                            ),
                          if (words.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(words.join(' · '), style: t.textTheme.bodySmall),
                            ),
                        ],
                      ),
                    ),
                    if (m.icons.isNotEmpty)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final i in m.icons.take(3))
                            Icon(i, size: 16, color: t.colorScheme.onSurfaceVariant),
                        ],
                      ),
                  ],
                ),
              ),
            );
          }(),
      ],
    );
  }
}

class _YearView extends StatelessWidget {
  const _YearView({required this.year, required this.data, required this.onMonth});
  final int year;
  final CxCalData data;
  final ValueChanged<DateTime> onMonth;

  @override
  Widget build(BuildContext context) {
    final loc = Localizations.localeOf(context).toString();
    return LayoutBuilder(
      builder: (context, c) {
        final cols = c.maxWidth >= 900 ? 4 : (c.maxWidth >= 520 ? 3 : 2);
        const gap = 8.0;
        final w = (c.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (var m = 1; m <= 12; m++)
              SizedBox(
                width: w,
                child: _MiniMonth(
                  month: DateTime(year, m),
                  title: cxCap(DateFormat.MMMM(loc).format(DateTime(year, m))),
                  data: data,
                  onTap: () => onMonth(DateTime(year, m)),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _MiniMonth extends StatelessWidget {
  const _MiniMonth({required this.month, required this.title, required this.data, required this.onTap});
  final DateTime month;
  final String title;
  final CxCalData data;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final first = DateTime(month.year, month.month);
    final lead = (first.weekday - data.settings.firstWeekday + 7) % 7;
    final len = DateTime(month.year, month.month + 1, 0).day;
    var recorded = 0;
    for (var i = 0; i < len; i++) {
      if ((data.days[CycleStats.dateKey(cxAdd(first, i))]?.flow ?? 0) >= 2) recorded++;
    }
    return Semantics(
      button: true,
      label:
          '$title: ${tr(context, '$recorded bleeding days recorded', '$recorded días de sangrado registrados')}',
      excludeSemantics: true,
      child: PrismSurface(
        onTap: onTap,
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: t.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            LayoutBuilder(
              builder: (context, c) {
                final cell = c.maxWidth / 7;
                return SizedBox(
                  height: cell * ((lead + len + 6) ~/ 7),
                  width: c.maxWidth,
                  child: CustomPaint(
                    painter: _MiniPainter(
                      first: first,
                      lead: lead,
                      len: len,
                      data: data,
                      fill: t.colorScheme.primary,
                      faint: t.colorScheme.onSurface.withValues(alpha: 0.10),
                      dashed: t.colorScheme.primary,
                      today: cxDay(DateTime.now()),
                      ring: t.colorScheme.onSurface,
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniPainter extends CustomPainter {
  _MiniPainter({
    required this.first,
    required this.lead,
    required this.len,
    required this.data,
    required this.fill,
    required this.faint,
    required this.dashed,
    required this.today,
    required this.ring,
  });
  final DateTime first;
  final int lead, len;
  final CxCalData data;
  final Color fill, faint, dashed, ring;
  final DateTime today;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / 7;
    final r = cell * 0.36;
    for (var i = 0; i < len; i++) {
      final d = cxAdd(first, i);
      final idx = lead + i;
      final center = Offset((idx % 7 + 0.5) * cell, (idx ~/ 7 + 0.5) * cell);
      final m = data.marks(d);
      if (m.period) {
        canvas.drawCircle(center, r, Paint()..color = fill);
      } else if (m.spotting) {
        canvas.drawCircle(
          center,
          r * 0.7,
          Paint()
            ..color = fill
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1,
        );
      } else if (m.estimated) {
        final p = Paint()
          ..color = dashed
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1;
        for (var k = 0; k < 6; k++) {
          canvas.drawArc(Rect.fromCircle(center: center, radius: r), k * math.pi / 3, math.pi / 6, false, p);
        }
      } else {
        canvas.drawCircle(center, r * 0.45, Paint()..color = faint);
      }
      if (d == today) {
        canvas.drawCircle(
          center,
          r + 1.5,
          Paint()
            ..color = ring
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_MiniPainter o) =>
      o.data != data || o.first != first || o.fill != fill || o.today != today;
}

/// Legend with a sample glyph for each enabled indicator, plus a sheet to
/// choose which indicators the calendar shows.
class CxLegend extends ConsumerWidget {
  const CxLegend({super.key, required this.data});
  final CxCalData data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final c = t.colorScheme;
    Widget disc({Color? fill, Color? dashed}) => SizedBox(
      width: 16,
      height: 16,
      child: CustomPaint(
        painter: _DayDiscPainter(fill: fill, dashed: dashed),
      ),
    );
    Widget box(Color color) => Container(
      width: 16,
      height: 12,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
      child: Icon(Icons.more_horiz, size: 10, color: c.onSurfaceVariant),
    );
    final glyphs = <String, Widget>{
      'period': disc(fill: cxFlowColor(context, 3)),
      'estimated': disc(dashed: c.primary),
      'spotting': Icon(Icons.circle_outlined, size: 12, color: c.primary),
      'flow': const CxFlowDrops(flow: 3, size: 10),
      'fertile': box(c.secondaryContainer.withValues(alpha: 0.45)),
      'ovulation': Icon(Icons.diamond_outlined, size: 13, color: c.onSurface),
      'symptoms': Icon(Icons.healing_outlined, size: 14, color: c.onSurfaceVariant),
      'mood': Icon(Icons.mood, size: 14, color: c.onSurfaceVariant),
      'medication': Icon(Icons.medication_outlined, size: 14, color: c.onSurfaceVariant),
      'appointments': Icon(Icons.event_outlined, size: 14, color: c.onSurfaceVariant),
      'notes': Icon(Icons.sticky_note_2_outlined, size: 14, color: c.onSurfaceVariant),
      'events': Icon(Icons.star_outline, size: 14, color: c.onSurfaceVariant),
    };
    final s = data.settings;
    final predictionKeys = {'estimated', 'fertile', 'ovulation'};
    final shown = [
      for (final k in cxIndicators.keys)
        if (s.indicators.contains(k) &&
            (!predictionKeys.contains(k) || s.predictions) &&
            (!{'fertile', 'ovulation'}.contains(k) || s.fertile))
          k,
    ];
    return PrismSurface(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(tr(context, 'Legend', 'Leyenda'), style: t.textTheme.labelLarge)),
              TextButtonLike(
                label: tr(context, 'Customize', 'Personalizar'),
                icon: Icons.tune,
                onTap: () => showCxIndicatorSheet(context),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 14,
            runSpacing: 8,
            children: [
              for (final k in shown)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(width: 26, child: Center(child: glyphs[k])),
                    const SizedBox(width: 6),
                    Text(cxL(context, cxIndicators[k]!), style: t.textTheme.bodySmall),
                  ],
                ),
            ],
          ),
          if (s.predictions) ...[
            const SizedBox(height: 8),
            Text(
              tr(
                context,
                'Dashed outlines are estimates, not records. Today has a ring.',
                'Los contornos discontinuos son estimaciones, no registros. Hoy tiene un anillo.',
              ),
              style: t.textTheme.labelSmall?.copyWith(color: c.onSurfaceVariant),
            ),
          ],
        ],
      ),
    );
  }
}

Future<void> showCxIndicatorSheet(BuildContext context) => PrismSheet.show<void>(
  context: context,
  title: tr(context, 'Calendar indicators', 'Indicadores del calendario'),
  builder: (context) => Consumer(
    builder: (context, ref, _) {
      final s = ref.watch(cxSettingsProvider);
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final e in cxIndicators.entries)
            PrismSwitchRow(
              title: cxL(context, e.value),
              value: s.indicators.contains(e.key),
              onChanged: (v) {
                final next = {...s.indicators};
                v ? next.add(e.key) : next.remove(e.key);
                ref.read(cxActionsProvider).saveSettings({'indicators': next.toList()});
              },
            ),
        ],
      );
    },
  ),
);
