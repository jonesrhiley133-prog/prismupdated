import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:prism_plurality/features/trackers/widgets/tracker_widgets.dart'
    show TrackerStatGrid, TrackerStatTile;
import 'package:prism_plurality/shared/l10n/tr.dart';
import 'package:prism_plurality/shared/widgets/prism_button.dart';
import 'package:prism_plurality/shared/widgets/prism_segmented_control.dart';
import 'package:prism_plurality/shared/widgets/prism_surface.dart';
import 'package:prism_plurality/shared/widgets/section_switcher.dart';

/// What one day of a [PrismActivityCalendar] shows.
@immutable
class CalendarDay {
  const CalendarDay({
    this.level = 0.5,
    this.color,
    this.label,
    this.count = 1,
    this.marks = const [],
  });

  /// How strongly the day is shaded, 0–1.
  final double level;

  /// The shade's colour (the theme's primary when null).
  final Color? color;

  /// A short value under the date, such as "7h" or "3".
  final String? label;

  /// How many entries the day has (shown as dots when there's no [label]).
  final int count;

  /// Up to three small coloured dots, such as who fronted.
  final List<Color> marks;
}

/// One extra figure in the month summary.
@immutable
class CalendarStat {
  const CalendarStat(this.label, this.value, {this.icon});
  final String label;
  final String value;
  final IconData? icon;
}

/// A month calendar for tracked days: shaded days, a legend, a month
/// summary with streaks, a year overview, and the chosen day's entries.
///
/// [days] is keyed by local midnight (`DateUtils.dateOnly`).
class PrismActivityCalendar extends StatefulWidget {
  const PrismActivityCalendar({
    super.key,
    required this.days,
    required this.dayBuilder,
    this.monthStats,
    this.legend = const [],
    this.hint,
    this.nights = false,
    this.accent,
  });

  final Map<DateTime, CalendarDay> days;

  /// The chosen day's entries (or an empty state).
  final Widget Function(BuildContext context, DateTime day) dayBuilder;

  /// Extra figures for the shown month, after days logged and streaks.
  final List<CalendarStat> Function(DateTime month)? monthStats;

  final List<(Color, String)> legend;
  final String? hint;

  /// Count "nights" instead of "days" in the summary.
  final bool nights;

  /// Colour for days without their own [CalendarDay.color].
  final Color? accent;

  @override
  State<PrismActivityCalendar> createState() => _PrismActivityCalendarState();
}

class _PrismActivityCalendarState extends State<PrismActivityCalendar> {
  late DateTime _month;
  late DateTime _day;
  bool _year = false;
  int _direction = 0;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
    _day = DateUtils.dateOnly(now);
  }

  DateTime get _today => DateUtils.dateOnly(DateTime.now());

  void _goMonth(DateTime m, {DateTime? select}) {
    final next = DateTime(m.year, m.month);
    final now = DateTime.now();
    if (next.isAfter(DateTime(now.year, now.month))) return;
    setState(() {
      _direction = next.compareTo(_month);
      _month = next;
      _year = false;
      _day = select ??
          (next.year == now.year && next.month == now.month
              ? _today
              : _lastLogged(next) ?? DateTime(next.year, next.month));
    });
  }

  DateTime? _lastLogged(DateTime month) {
    for (var d = DateUtils.getDaysInMonth(month.year, month.month); d >= 1; d--) {
      final day = DateTime(month.year, month.month, d);
      if (widget.days.containsKey(day)) return day;
    }
    return null;
  }

  /// Logged days in a row ending on [end] (or the day before, when [end]
  /// itself has nothing yet).
  int _streakEnding(DateTime end) {
    var d = widget.days.containsKey(end) ? end : end.subtract(const Duration(days: 1));
    var n = 0;
    while (widget.days.containsKey(d)) {
      n++;
      d = DateTime(d.year, d.month, d.day - 1);
    }
    return n;
  }

  int _longestIn(DateTime month) {
    final last = DateUtils.getDaysInMonth(month.year, month.month);
    var best = 0, run = 0;
    for (var i = 1; i <= last; i++) {
      if (widget.days.containsKey(DateTime(month.year, month.month, i))) {
        run++;
        best = math.max(best, run);
      } else {
        run = 0;
      }
    }
    return best;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final now = DateTime.now();
    final isCurrent = _month.year == now.year && _month.month == now.month;
    final header = Row(
      children: [
        PrismIconButton(
          icon: Icons.chevron_left,
          size: 36,
          tooltip: _year
              ? tr(context, 'Previous year', 'Año anterior')
              : tr(context, 'Previous month', 'Mes anterior'),
          onPressed: () => _year
              ? setState(() => _month = DateTime(_month.year - 1, _month.month))
              : _goMonth(DateTime(_month.year, _month.month - 1)),
        ),
        Expanded(
          child: Text(
            _year ? '${_month.year}' : DateFormat.yMMMM(locale).format(_month),
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        PrismIconButton(
          icon: Icons.chevron_right,
          size: 36,
          enabled: _year ? _month.year < now.year : !isCurrent,
          tooltip: _year
              ? tr(context, 'Next year', 'Año siguiente')
              : tr(context, 'Next month', 'Mes siguiente'),
          onPressed: () => _year
              ? setState(() => _month = DateTime(_month.year + 1, _month.year + 1 == now.year ? math.min(_month.month, now.month) : _month.month))
              : _goMonth(DateTime(_month.year, _month.month + 1)),
        ),
      ],
    );

    final grid = _year ? _yearView(context) : _monthGrid(context);
    final reduce = MediaQuery.of(context).disableAnimations;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PrismSurface(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: PrismSegmentedControl<bool>(
                      segments: [
                        PrismSegment(value: false, label: tr(context, 'Month', 'Mes')),
                        PrismSegment(value: true, label: tr(context, 'Year', 'Año')),
                      ],
                      selected: _year,
                      onChanged: (v) => setState(() => _year = v),
                    ),
                  ),
                  if (!isCurrent || _year) ...[
                    const SizedBox(width: 8),
                    PrismButton(
                      label: tr(context, 'Today', 'Hoy'),
                      density: PrismControlDensity.compact,
                      onPressed: () => _goMonth(DateTime(now.year, now.month)),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              header,
              const SizedBox(height: 8),
              GestureDetector(
                behavior: HitTestBehavior.translucent,
                onHorizontalDragEnd: (d) {
                  final v = d.primaryVelocity ?? 0;
                  if (v.abs() < 250) return;
                  if (_year) {
                    final y = _month.year + (v < 0 ? 1 : -1);
                    if (y <= now.year) setState(() => _month = DateTime(y, _month.month));
                  } else {
                    _goMonth(DateTime(_month.year, _month.month + (v < 0 ? 1 : -1)));
                  }
                },
                child: AnimatedSwitcher(
                  duration: reduce ? Duration.zero : const Duration(milliseconds: 240),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  layoutBuilder: (current, previous) => Stack(
                    alignment: Alignment.topCenter,
                    children: [...previous, ?current],
                  ),
                  transitionBuilder: (child, anim) {
                    final incoming = child.key == ValueKey('${_year}_$_month');
                    final dx = (incoming ? 1 : -1) * 0.06 * (_direction == 0 ? 0 : _direction.sign);
                    return FadeTransition(
                      opacity: anim,
                      child: SlideTransition(
                        position: Tween(begin: Offset(dx, 0), end: Offset.zero).animate(anim),
                        child: child,
                      ),
                    );
                  },
                  child: KeyedSubtree(key: ValueKey('${_year}_$_month'), child: grid),
                ),
              ),
              if (widget.legend.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 12,
                  runSpacing: 6,
                  children: [
                    for (final (c, l) in widget.legend)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              color: c.withValues(alpha: 0.75),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(l, style: theme.textTheme.labelSmall),
                        ],
                      ),
                  ],
                ),
              ],
              if (widget.hint != null) ...[
                const SizedBox(height: 8),
                Text(
                  widget.hint!,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionSwitcher(id: '${_year}_$_month', child: _summary(context)),
        if (!_year) ...[
          const SizedBox(height: 12),
          SectionSwitcher(
            id: _day,
            child: PrismSurface(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    DateFormat.MMMMEEEEd(locale).format(_day),
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  widget.dayBuilder(context, _day),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _summary(BuildContext context) {
    final now = DateTime.now();
    final noun = widget.nights;
    if (_year) {
      final y = _month.year;
      var logged = 0, best = 0, run = 0;
      final end = y == now.year ? _today : DateTime(y, 12, 31);
      var total = 0;
      for (var d = DateTime(y, 1, 1); !d.isAfter(end); d = DateTime(d.year, d.month, d.day + 1)) {
        total++;
        if (widget.days.containsKey(d)) {
          logged++;
          run++;
          best = math.max(best, run);
        } else {
          run = 0;
        }
      }
      return TrackerStatGrid(
        children: [
          TrackerStatTile(
            label: noun ? tr(context, 'Nights logged', 'Noches registradas') : tr(context, 'Days logged', 'Días registrados'),
            value: '$logged / $total',
            icon: Icons.event_available_outlined,
          ),
          TrackerStatTile(
            label: tr(context, 'Longest streak', 'Racha más larga'),
            value: _days(context, best),
            icon: Icons.local_fire_department_outlined,
          ),
          TrackerStatTile(
            label: tr(context, 'Logged', 'Registrado'),
            value: total == 0 ? '–' : '${(logged * 100 / total).round()}%',
            icon: Icons.pie_chart_outline,
          ),
        ],
      );
    }
    final daysIn = DateUtils.getDaysInMonth(_month.year, _month.month);
    final isCurrent = _month.year == now.year && _month.month == now.month;
    final elapsed = isCurrent ? now.day : daysIn;
    var logged = 0;
    for (var i = 1; i <= daysIn; i++) {
      if (widget.days.containsKey(DateTime(_month.year, _month.month, i))) logged++;
    }
    final extra = widget.monthStats?.call(_month) ?? const <CalendarStat>[];
    return TrackerStatGrid(
      children: [
        TrackerStatTile(
          label: noun ? tr(context, 'Nights logged', 'Noches registradas') : tr(context, 'Days logged', 'Días registrados'),
          value: '$logged / $elapsed',
          icon: Icons.event_available_outlined,
        ),
        TrackerStatTile(
          label: noun ? tr(context, 'Nights missed', 'Noches sin registro') : tr(context, 'Days missed', 'Días sin registro'),
          value: '${elapsed - logged}',
          icon: Icons.event_busy_outlined,
        ),
        if (isCurrent)
          TrackerStatTile(
            label: tr(context, 'Current streak', 'Racha actual'),
            value: _days(context, _streakEnding(_today)),
            icon: Icons.local_fire_department_outlined,
          ),
        TrackerStatTile(
          label: tr(context, 'Longest streak', 'Racha más larga'),
          value: _days(context, _longestIn(_month)),
          icon: Icons.emoji_events_outlined,
        ),
        for (final s in extra) TrackerStatTile(label: s.label, value: s.value, icon: s.icon),
      ],
    );
  }

  String _days(BuildContext context, int n) => widget.nights
      ? (n == 1 ? tr(context, '1 night', '1 noche') : tr(context, '$n nights', '$n noches'))
      : (n == 1 ? tr(context, '1 day', '1 día') : tr(context, '$n days', '$n días'));

  List<String> _weekdays(BuildContext context) {
    final locale = Localizations.localeOf(context).toLanguageTag();
    final f = DateFormat.E(locale);
    // 2024-01-01 was a Monday.
    return [for (var i = 0; i < 7; i++) f.format(DateTime(2024, 1, 1 + i)).substring(0, 1).toUpperCase()];
  }

  Widget _monthGrid(BuildContext context) {
    final theme = Theme.of(context);
    final first = DateTime(_month.year, _month.month);
    final daysIn = DateUtils.getDaysInMonth(_month.year, _month.month);
    final lead = (first.weekday + 6) % 7;
    final today = _today;
    return Column(
      children: [
        Row(
          children: [
            for (final w in _weekdays(context))
              Expanded(
                child: Text(
                  w,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 5,
          crossAxisSpacing: 5,
          childAspectRatio: 0.82,
          children: [
            for (var i = 0; i < lead; i++) const SizedBox.shrink(),
            for (var d = 1; d <= daysIn; d++)
              _DayCell(
                day: DateTime(_month.year, _month.month, d),
                info: widget.days[DateTime(_month.year, _month.month, d)],
                accent: widget.accent ?? theme.colorScheme.primary,
                selected: _day == DateTime(_month.year, _month.month, d),
                today: today == DateTime(_month.year, _month.month, d),
                future: DateTime(_month.year, _month.month, d).isAfter(today),
                onTap: () => setState(() => _day = DateTime(_month.year, _month.month, d)),
              ),
          ],
        ),
      ],
    );
  }

  Widget _yearView(BuildContext context) {
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final now = DateTime.now();
    final y = _month.year;
    final accent = widget.accent ?? theme.colorScheme.primary;
    return LayoutBuilder(
      builder: (context, c) {
        final cols = c.maxWidth >= 640 ? 4 : (c.maxWidth >= 380 ? 3 : 2);
        return GridView.count(
          crossAxisCount: cols,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 0.95,
          children: [
            for (var m = 1; m <= 12; m++)
              Builder(
                builder: (context) {
                  final month = DateTime(y, m);
                  final future = month.isAfter(DateTime(now.year, now.month));
                  final daysIn = DateUtils.getDaysInMonth(y, m);
                  final lead = (month.weekday + 6) % 7;
                  var logged = 0;
                  for (var d = 1; d <= daysIn; d++) {
                    if (widget.days.containsKey(DateTime(y, m, d))) logged++;
                  }
                  return Semantics(
                    button: !future,
                    label: '${DateFormat.MMMM(locale).format(month)}, $logged',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: future ? null : () => _goMonth(month),
                      child: Opacity(
                        opacity: future ? 0.4 : 1,
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      DateFormat.MMM(locale).format(month),
                                      style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
                                    ),
                                  ),
                                  Text('$logged', style: theme.textTheme.labelSmall),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Expanded(
                                child: GridView.count(
                                  crossAxisCount: 7,
                                  physics: const NeverScrollableScrollPhysics(),
                                  mainAxisSpacing: 2,
                                  crossAxisSpacing: 2,
                                  children: [
                                    for (var i = 0; i < lead; i++) const SizedBox.shrink(),
                                    for (var d = 1; d <= daysIn; d++)
                                      Builder(
                                        builder: (_) {
                                          final info = widget.days[DateTime(y, m, d)];
                                          final col = info?.color ?? accent;
                                          return DecoratedBox(
                                            decoration: BoxDecoration(
                                              borderRadius: BorderRadius.circular(2),
                                              color: info == null
                                                  ? theme.colorScheme.onSurface.withValues(alpha: 0.06)
                                                  : col.withValues(alpha: 0.3 + 0.6 * info.level.clamp(0, 1)),
                                            ),
                                          );
                                        },
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
          ],
        );
      },
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.info,
    required this.accent,
    required this.selected,
    required this.today,
    required this.future,
    required this.onTap,
  });

  final DateTime day;
  final CalendarDay? info;
  final Color accent;
  final bool selected;
  final bool today;
  final bool future;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final i = info;
    final c = i?.color ?? accent;
    final level = (i?.level ?? 0).clamp(0.0, 1.0);
    final fill = i == null
        ? theme.colorScheme.onSurface.withValues(alpha: 0.04)
        : c.withValues(alpha: 0.16 + 0.42 * level);
    final strong = i != null && level > 0.6;
    final fg = strong
        ? (ThemeData.estimateBrightnessForColor(Color.alphaBlend(fill, theme.colorScheme.surface)) == Brightness.dark
              ? Colors.white
              : Colors.black)
        : theme.colorScheme.onSurface;
    return Semantics(
      button: !future,
      selected: selected,
      label: '${day.day}${i == null ? '' : ', ${i.label ?? i.count}'}',
      child: Opacity(
        opacity: future ? 0.35 : 1,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: future ? null : onTap,
            borderRadius: BorderRadius.circular(12),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              decoration: BoxDecoration(
                color: fill,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: selected
                      ? theme.colorScheme.primary
                      : today
                      ? theme.colorScheme.primary.withValues(alpha: 0.55)
                      : (i == null ? Colors.transparent : c.withValues(alpha: 0.45)),
                  width: selected ? 2.2 : (today ? 1.6 : 1),
                ),
              ),
              padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 2),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  Text(
                    '${day.day}',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: fg,
                      fontWeight: today || selected ? FontWeight.w800 : FontWeight.w500,
                    ),
                  ),
                  if (i?.label != null)
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        i!.label!,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: fg,
                          fontWeight: FontWeight.w700,
                          fontSize: 10,
                        ),
                      ),
                    )
                  else if (i != null && i.marks.isEmpty)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var k = 0; k < math.min(i.count, 3); k++)
                          Container(
                            width: 4,
                            height: 4,
                            margin: const EdgeInsets.symmetric(horizontal: 1),
                            decoration: BoxDecoration(color: fg.withValues(alpha: 0.8), shape: BoxShape.circle),
                          ),
                      ],
                    )
                  else
                    const SizedBox(height: 4),
                  if (i != null && i.marks.isNotEmpty)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final m in i.marks.take(3))
                          Container(
                            width: 6,
                            height: 6,
                            margin: const EdgeInsets.symmetric(horizontal: 1),
                            decoration: BoxDecoration(
                              color: m,
                              shape: BoxShape.circle,
                              border: Border.all(color: theme.colorScheme.surface, width: 0.8),
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
