import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/domain/models/mood_entry.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/dissociation/dx_data.dart';
import 'package:prism_plurality/features/fronting/views/sleep_calendar.dart';
import 'package:prism_plurality/features/fronting_stats/fs_data.dart';
import 'package:prism_plurality/features/health/health_model.dart';
import 'package:prism_plurality/features/health/health_widgets.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/mood/providers/mood_providers.dart';
import 'package:prism_plurality/features/sleep_log/providers/sleep_log_providers.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';
import 'package:prism_plurality/features/trackers/tracker_kinds.dart';
import 'package:prism_plurality/shared/l10n/tr.dart';
import 'package:prism_plurality/shared/theme/app_colors.dart';
import 'package:prism_plurality/shared/widgets/prism_activity_calendar.dart';
import 'package:prism_plurality/shared/widgets/prism_chip.dart';
import 'package:prism_plurality/shared/widgets/prism_section_card.dart';

DateTime _d(DateTime t) {
  final l = t.toLocal();
  return DateTime(l.year, l.month, l.day);
}

String _hm(Duration d) => d.inHours > 0
    ? '${d.inHours}h ${(d.inMinutes % 60).toString().padLeft(2, '0')}m'
    : '${d.inMinutes}m';

String _short(Duration d) {
  final h = d.inMinutes / 60;
  if (h < 1) return '${d.inMinutes}m';
  return h >= 10 ? '${h.round()}h' : '${h.toStringAsFixed(1).replaceAll('.0', '')}h';
}

const _moodColors = [Color(0xFFE5535F), Color(0xFFF08A4B), Color(0xFFF5D547), Color(0xFF7BCB5F), Color(0xFF2EC4B6)];

/// One entry in a dashboard day.
class _Item {
  const _Item(this.at, this.text);
  final DateTime at;
  final String text;
}

/// A headmate's own calendars: when they fronted, and their mood, sleep,
/// health and dissociation. Only records tied to this headmate are used,
/// and private ones stay out.
class MemberDashboard extends ConsumerStatefulWidget {
  const MemberDashboard({super.key, required this.memberId});
  final String memberId;

  @override
  ConsumerState<MemberDashboard> createState() => _MemberDashboardState();
}

class _MemberDashboardState extends ConsumerState<MemberDashboard> {
  String _view = 'fronting';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final id = widget.memberId;
    final es = Localizations.localeOf(context).languageCode == 'es';
    final locale = Localizations.localeOf(context).toLanguageTag();
    final now = DateTime.now();
    final members = ref.watch(allMembersProvider).value ?? const <Member>[];
    final me = members.where((m) => m.id == id).firstOrNull;
    final accent = me != null && me.customColorEnabled && me.customColorHex != null
        ? AppColors.fromHex(me.customColorHex!)
        : theme.colorScheme.primary;
    String time(DateTime t) => DateFormat.jm(locale).format(t.toLocal());

    // Fronting.
    final front = <DateTime, Duration>{};
    final frontItems = <DateTime, List<_Item>>{};
    for (final s in ref.watch(fsSourceProvider).value?.sessions ?? const []) {
      if (s.memberId != id) continue;
      final end = s.end ?? now;
      if (!end.isAfter(s.start)) continue;
      var day = _d(s.start);
      while (day.isBefore(end)) {
        final next = DateTime(day.year, day.month, day.day + 1);
        final a = s.start.isAfter(day) ? s.start : day;
        final b = end.isBefore(next) ? end : next;
        if (b.isAfter(a)) front[day] = (front[day] ?? Duration.zero) + b.difference(a);
        day = next;
      }
      frontItems.putIfAbsent(_d(s.start), () => []).add(
        _Item(s.start, '${time(s.start)} – ${s.end == null ? tr(context, 'now', 'ahora') : time(s.end!)}'),
      );
    }

    // Mood.
    final mood = <DateTime, List<MoodEntry>>{};
    for (final m in ref.watch(moodEntriesProvider).value ?? const <MoodEntry>[]) {
      if (m.memberId == id) mood.putIfAbsent(_d(m.recordedAt), () => []).add(m);
    }

    // Sleep: sessions this headmate started, or whose sleep log names them.
    final logOwner = {
      for (final r in ref.watch(sleepLogsProvider))
        if (r.parentId != null && r.memberId != null) r.parentId!: r.memberId!,
    };
    final sleep = <DateTime, Duration>{};
    final sleepItems = <DateTime, List<_Item>>{};
    for (final s in ref.watch(allSleepSessionsProvider).value ?? const []) {
      if ((logOwner[s.id] ?? s.memberId) != id || s.endTime == null) continue;
      final n = sleepNightOf(s.startTime);
      sleep[n] = (sleep[n] ?? Duration.zero) + s.duration;
      sleepItems.putIfAbsent(n, () => []).add(
        _Item(s.startTime, '${time(s.startTime)} – ${time(s.endTime!)} · ${_hm(s.duration)}'),
      );
    }

    // Health: check-ins shared with the system that are about them.
    final health = <DateTime, List<TrackerRecord>>{};
    for (final r in ref.watch(trackerKindProvider(TrackerKind.healthCheckin)).value ?? const <TrackerRecord>[]) {
      if (r.fields['visibility'] == 'system' && Attribution.of(r).subjects.contains(id)) {
        health.putIfAbsent(_d(r.happenedAt), () => []).add(r);
      }
    }

    // Dissociation: only when unlocked, and never private entries.
    final dx = <DateTime, List<DxEntry>>{};
    if (!ref.watch(dxSettingsProvider).lock) {
      for (final e in ref.watch(dxEntriesProvider)) {
        if (!e.isPrivate && e.members.contains(id)) dx.putIfAbsent(_d(e.sortTime), () => []).add(e);
      }
    }

    final views = <(String, String, IconData, bool)>[
      ('fronting', tr(context, 'Fronting', 'Frente'), Icons.swap_horiz, front.isNotEmpty),
      ('mood', tr(context, 'Mood', 'Ánimo'), Icons.mood_outlined, mood.isNotEmpty),
      ('sleep', tr(context, 'Sleep', 'Sueño'), Icons.bedtime_outlined, sleep.isNotEmpty),
      ('health', tr(context, 'Health', 'Salud'), Icons.healing_outlined, health.isNotEmpty),
      ('dissociation', tr(context, 'Dissociation', 'Disociación'), Icons.blur_on, dx.isNotEmpty),
    ].where((v) => v.$4).toList();
    if (views.isEmpty) return const SizedBox.shrink();
    final view = views.any((v) => v.$1 == _view) ? _view : views.first.$1;

    Widget emptyDay(String text) => Text(
      text,
      textAlign: TextAlign.center,
      style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
    );
    Widget lines(List<_Item> items) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final i in items..sort((a, b) => a.at.compareTo(b.at)))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Text(i.text, style: theme.textTheme.bodyMedium),
          ),
      ],
    );

    final PrismActivityCalendar calendar = switch (view) {
      'mood' => PrismActivityCalendar(
        key: const ValueKey('mood'),
        days: {
          for (final MapEntry(:key, :value) in mood.entries)
            key: () {
              final avg = value.fold(0, (a, m) => a + m.mood) / value.length;
              return CalendarDay(
                level: 0.35 + 0.13 * avg,
                color: _moodColors[(avg.round() - 1).clamp(0, 4)],
                label: avg.toStringAsFixed(1),
                count: value.length,
              );
            }(),
        },
        legend: [
          (_moodColors[0], tr(context, 'Very low', 'Muy bajo')),
          (_moodColors[2], tr(context, 'Okay', 'Normal')),
          (_moodColors[4], tr(context, 'Great', 'Genial')),
        ],
        monthStats: (m) {
          final l = [
            for (final MapEntry(:key, :value) in mood.entries)
              if (key.year == m.year && key.month == m.month) ...value,
          ];
          if (l.isEmpty) return const [];
          return [
            CalendarStat(tr(context, 'Check-ins', 'Registros'), '${l.length}', icon: Icons.mood_outlined),
            CalendarStat(
              tr(context, 'Average mood', 'Ánimo medio'),
              '${(l.fold(0, (a, x) => a + x.mood) / l.length).toStringAsFixed(1)} / 5',
              icon: Icons.insights_outlined,
            ),
          ];
        },
        dayBuilder: (context, day) {
          final l = mood[day];
          if (l == null) return emptyDay(tr(context, 'No mood check-ins this day.', 'Sin registros de ánimo este día.'));
          return lines([
            for (final m in l)
              _Item(m.recordedAt, '${time(m.recordedAt)} · ${m.mood}/5${m.note?.trim().isNotEmpty == true ? ' · ${m.note!.trim()}' : ''}'),
          ]);
        },
      ),
      'sleep' => PrismActivityCalendar(
        key: const ValueKey('sleep'),
        nights: true,
        accent: accent,
        days: {
          for (final MapEntry(:key, :value) in sleep.entries)
            key: CalendarDay(level: (value.inMinutes / 480).clamp(0.2, 1.0), label: _short(value)),
        },
        monthStats: (m) {
          final l = [
            for (final MapEntry(:key, :value) in sleep.entries)
              if (key.year == m.year && key.month == m.month) value,
          ];
          if (l.isEmpty) return const [];
          return [
            CalendarStat(
              tr(context, 'Average sleep', 'Sueño medio'),
              _hm(l.fold(Duration.zero, (a, b) => a + b) ~/ l.length),
              icon: Icons.bedtime_outlined,
            ),
          ];
        },
        dayBuilder: (context, day) => sleepItems[day] == null
            ? emptyDay(tr(context, 'No sleep logged for them this night.', 'Sin sueño registrado esta noche.'))
            : lines(sleepItems[day]!),
      ),
      'health' => PrismActivityCalendar(
        key: const ValueKey('health'),
        days: {
          for (final MapEntry(:key, :value) in health.entries)
            key: () {
              Severity? w;
              for (final r in value) {
                for (final s in r.symptoms) {
                  if (s.severity != null && s.severity != Severity.unsure && (w == null || s.severity!.index > w.index)) w = s.severity;
                }
              }
              return CalendarDay(
                level: w == null ? 0.3 : (0.25 + 0.25 * (w.index - 1)).clamp(0.25, 1.0),
                color: w == null ? accent : severityColor(theme, w),
                count: value.length,
              );
            }(),
        },
        legend: [
          for (final s in const [Severity.mild, Severity.moderate, Severity.severe, Severity.verySevere])
            (severityColor(theme, s), severityLabel(s, es)),
        ],
        hint: tr(context, 'Only check-ins shared with the system.', 'Solo registros compartidos con el sistema.'),
        dayBuilder: (context, day) => health[day] == null
            ? emptyDay(tr(context, 'No shared check-ins this day.', 'Sin registros compartidos este día.'))
            : lines([
                for (final r in health[day]!)
                  _Item(
                    r.happenedAt,
                    '${time(r.happenedAt)} · ${[for (final s in r.symptoms) if (s.label.trim().isNotEmpty) s.label.trim()].join(', ').ifEmpty(tr(context, 'Check-in', 'Registro'))}',
                  ),
              ]),
      ),
      'dissociation' => PrismActivityCalendar(
        key: const ValueKey('dissociation'),
        accent: theme.colorScheme.tertiary,
        days: {
          for (final MapEntry(:key, :value) in dx.entries)
            key: CalendarDay(level: (0.3 + 0.15 * value.length).clamp(0.3, 1.0), count: value.length),
        },
        hint: tr(context, 'Entries that name them. Private entries stay out.', 'Entradas que les nombran. Las privadas no se muestran.'),
        dayBuilder: (context, day) => dx[day] == null
            ? emptyDay(tr(context, 'Nothing logged for them this day.', 'Nada registrado este día.'))
            : lines([
                for (final e in dx[day]!)
                  _Item(
                    e.sortTime,
                    '${time(e.sortTime)} · ${e.labels.values.where((l) => l.isNotEmpty).join(', ').ifEmpty(tr(context, 'Entry', 'Entrada'))}',
                  ),
              ]),
      ),
      _ => PrismActivityCalendar(
        key: const ValueKey('fronting'),
        accent: accent,
        days: {
          for (final MapEntry(:key, :value) in front.entries)
            key: CalendarDay(level: (value.inMinutes / 720).clamp(0.2, 1.0), label: _short(value)),
        },
        hint: tr(context, 'Each day shows how long they fronted.', 'Cada día muestra cuánto tiempo estuvo al frente.'),
        monthStats: (m) {
          final l = [
            for (final MapEntry(:key, :value) in front.entries)
              if (key.year == m.year && key.month == m.month) value,
          ];
          if (l.isEmpty) return const [];
          final total = l.fold(Duration.zero, (a, b) => a + b);
          return [
            CalendarStat(tr(context, 'Time fronting', 'Tiempo al frente'), _hm(total), icon: Icons.timer_outlined),
            CalendarStat(tr(context, 'Average per day', 'Media por día'), _hm(total ~/ l.length), icon: Icons.insights_outlined),
          ];
        },
        dayBuilder: (context, day) {
          final total = front[day];
          if (total == null) return emptyDay(tr(context, 'They didn\'t front this day.', 'No estuvo al frente este día.'));
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                tr(context, '${_hm(total)} fronting', '${_hm(total)} al frente'),
                style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600, color: accent),
              ),
              const SizedBox(height: 6),
              if (frontItems[day] != null) lines(frontItems[day]!),
            ],
          );
        },
      ),
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.calendar_month_outlined, size: 18, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Text(
                tr(context, 'Dashboard', 'Panel'),
                style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.primary, fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: PrismSectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (views.length > 1) ...[
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final v in views)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: PrismChip(
                                label: v.$2,
                                avatar: Icon(v.$3, size: 16),
                                selected: view == v.$1,
                                onTap: () => setState(() => _view = v.$1),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  calendar,
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}
