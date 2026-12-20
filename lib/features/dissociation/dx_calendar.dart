import 'package:prism_plurality/features/dissociation/dx_data.dart';
import 'package:prism_plurality/features/dissociation/dx_library.dart';
import 'package:prism_plurality/features/dissociation/dx_log.dart';
import 'package:prism_plurality/features/dissociation/dx_timeline.dart';
import 'package:prism_plurality/features/dissociation/dx_widgets.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_activity_calendar.dart';

String _dur(Duration d) => d.inHours > 0
    ? '${d.inHours}h ${(d.inMinutes % 60).toString().padLeft(2, '0')}m'
    : '${d.inMinutes}m';

/// The calendar tab: which days have entries, how many and how intense.
class DxCalendarPage extends ConsumerWidget {
  const DxCalendarPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final s = ref.watch(dxSettingsProvider);
    final es = dxEs(context);
    final entries = ref.watch(dxEntriesProvider);
    final now = DateTime.now();

    /// Intensity as a share of its scale (null when unrated or unsure).
    double? share(DxEntry e) {
      final v = e.intensity;
      if (v == null || v <= 0) return null;
      final steps = dxScaleSteps(e.scale ?? s.scale, es, s.customScale).length;
      final max = steps == 0 ? 10 : steps;
      return (v / max).clamp(0.0, 1.0);
    }

    final byDay = <DateTime, List<DxEntry>>{};
    for (final e in entries) {
      byDay.putIfAbsent(dxDay(e.sortTime.toLocal()), () => []).add(e);
    }
    final mild = theme.colorScheme.primary;
    final strong = theme.colorScheme.tertiary;
    final severe = theme.colorScheme.error;
    Color colorFor(double? peak) =>
        peak == null ? mild : (peak >= 0.75 ? severe : (peak >= 0.45 ? strong : mild));
    double? peakOf(List<DxEntry> l) {
      double? p;
      for (final e in l) {
        final v = share(e);
        if (v != null && (p == null || v > p)) p = v;
      }
      return p;
    }

    final days = {
      for (final MapEntry(:key, :value) in byDay.entries)
        key: CalendarDay(
          level: peakOf(value) ?? (0.25 + 0.15 * value.length).clamp(0.25, 0.7),
          color: colorFor(peakOf(value)),
          label: s.showNumbers && value.length > 1 ? '×${value.length}' : null,
          count: value.length,
        ),
    };

    return PrismActivityCalendar(
      days: days,
      legend: [
        (mild, tr(context, 'Mild or unrated', 'Leve o sin nivel')),
        (strong, tr(context, 'Moderate', 'Moderada')),
        (severe, tr(context, 'Intense', 'Intensa')),
      ],
      hint: tr(
        context,
        'Days are shaded by the strongest entry. Tap a day to see what was logged.',
        'Los días se colorean según la entrada más intensa. Toca un día para ver sus registros.',
      ),
      monthStats: (month) {
        final list = [
          for (final MapEntry(:key, :value) in byDay.entries)
            if (key.year == month.year && key.month == month.month) ...value,
        ];
        if (list.isEmpty) return const [];
        final shares = [for (final e in list) ?share(e)];
        var time = Duration.zero;
        for (final e in list) {
          time += e.durationAt(now) ?? Duration.zero;
        }
        final counts = <String, int>{};
        for (final e in list) {
          for (final x in e.experiences) {
            counts[x] = (counts[x] ?? 0) + 1;
          }
        }
        final top = counts.entries.isEmpty
            ? null
            : (counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key;
        String? topLabel;
        if (top != null) {
          for (final e in list) {
            final l = e.labels[top];
            if (l != null && l.isNotEmpty) {
              topLabel = l;
              break;
            }
          }
        }
        return [
          CalendarStat(tr(context, 'Entries', 'Entradas'), '${list.length}', icon: Icons.edit_note),
          if (s.showNumbers && shares.isNotEmpty)
            CalendarStat(
              tr(context, 'Average intensity', 'Intensidad media'),
              '${(shares.reduce((a, b) => a + b) / shares.length * 100).round()}%',
              icon: Icons.speed_outlined,
            ),
          if (time > Duration.zero)
            CalendarStat(tr(context, 'Time recorded', 'Tiempo registrado'), _dur(time), icon: Icons.timer_outlined),
          if (topLabel != null)
            CalendarStat(tr(context, 'Most logged', 'Más registrado'), topLabel, icon: Icons.star_outline),
        ];
      },
      dayBuilder: (context, day) {
        final list = byDay[day] ?? const <DxEntry>[];
        if (list.isEmpty) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                tr(context, 'Nothing logged this day.', 'Nada registrado este día.'),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 10),
              Center(
                child: PrismButton(
                  label: tr(context, 'Log for this day', 'Registrar para este día'),
                  icon: Icons.add,
                  density: PrismControlDensity.compact,
                  onPressed: () => showDxLog(
                    context,
                    mode: 'retro',
                    at: DateUtils.isSameDay(day, DateTime.now()) ? null : day.add(const Duration(hours: 12)),
                  ),
                ),
              ),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final e in list.reversed)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: DxEntryTile(entry: e, showDate: false, onTap: () => showDxEntry(context, e.id)),
              ),
          ],
        );
      },
    );
  }
}
