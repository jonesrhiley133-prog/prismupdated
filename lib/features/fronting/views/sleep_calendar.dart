import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:prism_plurality/core/database/database_providers.dart';
import 'package:prism_plurality/domain/models/fronting_session.dart';
import 'package:prism_plurality/features/fronting/widgets/sleep_session_row.dart';
import 'package:prism_plurality/features/sleep_log/providers/sleep_log_providers.dart';
import 'package:prism_plurality/features/sleep_log/utils/sleep_log.dart';
import 'package:prism_plurality/shared/l10n/tr.dart';
import 'package:prism_plurality/shared/widgets/prism_activity_calendar.dart';
import 'package:prism_plurality/shared/widgets/prism_button.dart';
import 'package:prism_plurality/shared/widgets/prism_loading_state.dart';

/// Every recorded sleep session (newest first), for the calendar.
final allSleepSessionsProvider = StreamProvider.autoDispose<List<FrontingSession>>(
  (ref) => ref.watch(frontingSessionRepositoryProvider).watchAllSleepSessions(),
);

/// The night a sleep belongs to: anything that starts before 6am counts
/// toward the evening before.
DateTime sleepNightOf(DateTime start) {
  final l = start.toLocal().subtract(const Duration(hours: 6));
  return DateTime(l.year, l.month, l.day);
}

String _hours(Duration d) {
  final h = d.inMinutes / 60;
  return h >= 10 ? '${h.round()}h' : '${h.toStringAsFixed(1).replaceAll('.0', '')}h';
}

String _hm(Duration d) => '${d.inHours}h ${(d.inMinutes % 60).toString().padLeft(2, '0')}m';

/// Sleep calendar: which nights were logged, how long and how well.
class SleepCalendarView extends ConsumerWidget {
  const SleepCalendarView({
    super.key,
    required this.onOpen,
    required this.onDelete,
    required this.onLog,
  });

  final void Function(FrontingSession) onOpen;
  final void Function(FrontingSession) onDelete;
  /// Log a night; [night] is the evening it starts on.
  final void Function(DateTime night) onLog;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final async = ref.watch(allSleepSessionsProvider);
    final target = ref.watch(sleepScheduleProvider)?.number(SleepField.targetHours) ?? 8;
    return async.when(
      skipLoadingOnReload: true,
      loading: () => const Padding(padding: EdgeInsets.all(32), child: PrismLoadingState()),
      error: (e, _) => Padding(padding: const EdgeInsets.all(24), child: Text('$e')),
      data: (sessions) {
        final byNight = <DateTime, List<FrontingSession>>{};
        for (final s in sessions) {
          byNight.putIfAbsent(sleepNightOf(s.startTime), () => []).add(s);
        }
        Duration total(List<FrontingSession> l) =>
            l.fold(Duration.zero, (a, s) => a + s.duration);
        final good = theme.colorScheme.primary;
        final short = theme.colorScheme.tertiary;
        final low = theme.colorScheme.error;
        Color colorFor(Duration d) {
          final r = d.inMinutes / 60 / target;
          return r >= 0.9 ? good : (r >= 0.7 ? short : low);
        }

        final days = {
          for (final MapEntry(:key, :value) in byNight.entries)
            key: CalendarDay(
              level: (total(value).inMinutes / 60 / target).clamp(0.15, 1.0),
              color: colorFor(total(value)),
              label: _hours(total(value)),
              count: value.length,
            ),
        };
        final t = target.toStringAsFixed(target % 1 == 0 ? 0 : 1);
        return PrismActivityCalendar(
          days: days,
          nights: true,
          legend: [
            (good, tr(context, 'Met your ${t}h goal', 'Meta de ${t}h cumplida')),
            (short, tr(context, 'A little short', 'Algo corta')),
            (low, tr(context, 'Short night', 'Noche corta')),
          ],
          hint: tr(
            context,
            'Each night shows how long you slept. Tap a night to see it.',
            'Cada noche muestra cuánto dormiste. Toca una noche para verla.',
          ),
          monthStats: (month) {
            final nights = [
              for (final MapEntry(:key, :value) in byNight.entries)
                if (key.year == month.year && key.month == month.month) total(value),
            ];
            final qualities = [
              for (final MapEntry(:key, :value) in byNight.entries)
                if (key.year == month.year && key.month == month.month)
                  for (final s in value) ?qualityScore(s.quality),
            ];
            if (nights.isEmpty) return const [];
            nights.sort();
            final avg = nights.fold(Duration.zero, (a, b) => a + b) ~/ nights.length;
            final metGoal = nights.where((d) => d.inMinutes / 60 >= target * 0.9).length;
            return [
              CalendarStat(tr(context, 'Average sleep', 'Sueño medio'), _hm(avg), icon: Icons.bedtime_outlined),
              CalendarStat(tr(context, 'Longest night', 'Noche más larga'), _hm(nights.last), icon: Icons.trending_up),
              CalendarStat(tr(context, 'Shortest night', 'Noche más corta'), _hm(nights.first), icon: Icons.trending_down),
              CalendarStat(tr(context, 'Met your goal', 'Meta cumplida'), '$metGoal / ${nights.length}', icon: Icons.flag_outlined),
              if (qualities.isNotEmpty)
                CalendarStat(
                  tr(context, 'Average quality', 'Calidad media'),
                  '${(qualities.reduce((a, b) => a + b) / qualities.length).toStringAsFixed(1)} / 5',
                  icon: Icons.star_outline,
                ),
            ];
          },
          dayBuilder: (context, day) {
            final list = byNight[day] ?? const <FrontingSession>[];
            if (list.isEmpty) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    tr(context, 'No sleep logged this night.', 'No hay sueño registrado esta noche.'),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 10),
                  Center(
                    child: PrismButton(
                      label: tr(context, 'Log this night', 'Registrar esta noche'),
                      icon: Icons.bed_outlined,
                      density: PrismControlDensity.compact,
                      onPressed: () => onLog(day),
                    ),
                  ),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  list.length == 1
                      ? tr(context, '${_hm(total(list))} asleep', '${_hm(total(list))} de sueño')
                      : tr(
                          context,
                          '${_hm(total(list))} asleep across ${list.length} sleeps',
                          '${_hm(total(list))} de sueño en ${list.length} periodos',
                        ),
                  style: theme.textTheme.bodyMedium?.copyWith(color: colorFor(total(list)), fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                for (final s in list.reversed)
                  SleepSessionRow(session: s, onTap: () => onOpen(s), onLongPress: () => onDelete(s)),
              ],
            );
          },
        );
      },
    );
  }
}
