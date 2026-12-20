import 'package:prism_plurality/features/fronting_stats/fs_data.dart';
import 'package:prism_plurality/features/fronting_stats/fs_engine.dart';
import 'package:prism_plurality/features/fronting_stats/fs_widgets.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_activity_calendar.dart';

/// One day of fronting, from recorded logs only.
class _FsDay {
  final minutes = <String, Duration>{};
  final sessions = <FsSession>[];
  int switches = 0;

  Duration get total => minutes.values.fold(Duration.zero, (a, b) => a + b);
  List<MapEntry<String, Duration>> get ranked =>
      minutes.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
}

/// Fronting calendar: who fronted each day, for how long, and how often
/// the front changed. Covers all recorded history, not just the range.
class FsCalendarTab extends ConsumerWidget {
  const FsCalendarTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final settings = ref.watch(fsSettingsProvider);
    final members = ref.watch(fsMembersProvider);
    return ref.watch(fsSourceProvider).when(
      skipLoadingOnReload: true,
      loading: () => const Padding(padding: EdgeInsets.all(48), child: PrismLoadingState()),
      error: (e, _) => Padding(padding: const EdgeInsets.all(24), child: Text('$e')),
      data: (src) {
        final now = DateTime.now();
        final byDay = <DateTime, _FsDay>{};
        final overall = <String, Duration>{};
        for (final s in src.sessions) {
          final end = s.end ?? now;
          if (!end.isAfter(s.start)) continue;
          final startDay = DateTime(s.start.year, s.start.month, s.start.day);
          byDay.putIfAbsent(startDay, _FsDay.new).switches++;
          var dayStart = startDay;
          // Split the session across every day it touches.
          while (dayStart.isBefore(end)) {
            final next = DateTime(dayStart.year, dayStart.month, dayStart.day + 1);
            final a = s.start.isAfter(dayStart) ? s.start : dayStart;
            final b = end.isBefore(next) ? end : next;
            if (b.isAfter(a)) {
              final d = byDay.putIfAbsent(dayStart, _FsDay.new);
              d.minutes[s.memberId] = (d.minutes[s.memberId] ?? Duration.zero) + b.difference(a);
              d.sessions.add(s);
              overall[s.memberId] = (overall[s.memberId] ?? Duration.zero) + b.difference(a);
            }
            dayStart = next;
          }
        }
        final colors = fsColors(context, settings, members, overall.keys);
        Color colorOf(String id) => colors[id] ?? t.colorScheme.primary;

        final days = <DateTime, CalendarDay>{
          for (final MapEntry(:key, :value) in byDay.entries)
            if (value.total > Duration.zero)
              key: CalendarDay(
                level: (value.total.inMinutes / (24 * 60)).clamp(0.3, 1.0),
                color: colorOf(value.ranked.first.key),
                label: value.switches > 1 ? '⇄${value.switches}' : null,
                count: value.switches,
                marks: [for (final e in value.ranked.take(3)) colorOf(e.key)],
              ),
        };
        final top = (overall.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).take(5);
        return PrismActivityCalendar(
          days: days,
          legend: [for (final e in top) (colorOf(e.key), fsMemberName(members[e.key]))],
          hint: tr(
            context,
            'Each day takes the colour of who fronted most; dots show the top three and ⇄ counts switches. Tap a day for details.',
            'Cada día toma el color de quien estuvo más al frente; los puntos muestran los tres primeros y ⇄ cuenta los cambios. Toca un día para ver detalles.',
          ),
          monthStats: (month) {
            final inMonth = [
              for (final MapEntry(:key, :value) in byDay.entries)
                if (key.year == month.year && key.month == month.month) value,
            ];
            if (inMonth.isEmpty) return const [];
            final switches = inMonth.fold(0, (a, d) => a + d.switches);
            final per = <String, Duration>{};
            for (final d in inMonth) {
              for (final MapEntry(:key, :value) in d.minutes.entries) {
                per[key] = (per[key] ?? Duration.zero) + value;
              }
            }
            final most = per.entries.isEmpty
                ? null
                : (per.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first;
            final active = inMonth.where((d) => d.total > Duration.zero).length;
            return [
              CalendarStat(tr(context, 'Switches', 'Cambios'), '$switches', icon: Icons.swap_horiz),
              if (active > 0)
                CalendarStat(
                  tr(context, 'Switches a day', 'Cambios al día'),
                  (switches / active).toStringAsFixed(1),
                  icon: Icons.timeline,
                ),
              CalendarStat(tr(context, 'Fronted this month', 'Al frente este mes'), '${per.length}', icon: Icons.people_outline),
              if (most != null)
                CalendarStat(
                  tr(context, 'Fronted most', 'Más tiempo al frente'),
                  '${fsMemberName(members[most.key])} · ${fsDur(most.value)}',
                  icon: Icons.emoji_events_outlined,
                ),
            ];
          },
          dayBuilder: (context, day) {
            final d = byDay[day];
            if (d == null || d.total == Duration.zero) {
              return Text(
                tr(context, 'No fronting recorded this day.', 'No hay frente registrado este día.'),
                textAlign: TextAlign.center,
                style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
              );
            }
            final ranked = d.ranked;
            final longest = ranked.first.value;
            final sessions = [...{...d.sessions}]..sort((a, b) => a.start.compareTo(b.start));
            String time(DateTime x) => TimeOfDay.fromDateTime(x).format(context);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  [
                    tr(context, '${fsDur(d.total)} recorded', '${fsDur(d.total)} registrado'),
                    d.switches == 1
                        ? tr(context, '1 switch', '1 cambio')
                        : tr(context, '${d.switches} switches', '${d.switches} cambios'),
                  ].join(' · '),
                  style: t.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                for (final e in ranked)
                  FsBarRow(
                    leading: FsAvatar(member: members[e.key]),
                    label: fsMemberName(members[e.key]),
                    value: '${fsDur(e.value)} · ${fsPct(e.value.inSeconds / d.total.inSeconds)}',
                    fraction: e.value.inSeconds / longest.inSeconds,
                    color: colorOf(e.key),
                  ),
                const SizedBox(height: 10),
                Text(tr(context, 'Fronting logs', 'Registros de frente'), style: t.textTheme.labelLarge),
                const SizedBox(height: 4),
                for (final s in sessions)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Container(
                          width: 4,
                          height: 28,
                          decoration: BoxDecoration(color: colorOf(s.memberId), borderRadius: BorderRadius.circular(2)),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(fsMemberName(members[s.memberId]), style: t.textTheme.bodyMedium),
                        ),
                        Text(
                          '${time(s.start)} – ${s.end == null ? tr(context, 'now', 'ahora') : time(s.end!)}',
                          style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }
}
