import 'package:prism_plurality/features/fronting_stats/fs_data.dart';
import 'package:prism_plurality/features/fronting_stats/fs_widgets.dart';
import 'package:prism_plurality/features/presences/presence_data.dart';
import 'package:prism_plurality/features/presences/presence_screen.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';

String _partLabel(BuildContext c, String p) => switch (p) {
  'morning' => tr(c, 'Morning', 'Mañana'),
  'afternoon' => tr(c, 'Afternoon', 'Tarde'),
  'evening' => tr(c, 'Evening', 'Noche'),
  _ => tr(c, 'Night', 'Madrugada'),
};

/// Presence statistics for the Statistics page, using its date range.
class PresenceStatsTab extends ConsumerWidget {
  const PresenceStatsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final range = ref.watch(fsRangeProvider);
    final presences = ref.watch(presencesProvider);
    final logs = ref.watch(presenceLogsProvider);
    final s = presenceStats(presences, logs, range.from, range.to);

    Widget stat(String value, String label) => Expanded(
      child: HubInset(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        child: Column(
          children: [
            Text(value, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(label, textAlign: TextAlign.center, style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
          ],
        ),
      ),
    );

    Widget bars(Map<String, int> values, String Function(String) label) {
      final max = values.values.fold<int>(0, (a, b) => b > a ? b : a);
      return Column(
        children: [
          for (final e in values.entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  SizedBox(width: 120, child: Text(label(e.key), style: theme.textTheme.bodySmall)),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: max == 0 ? 0 : (e.value / max).clamp(0.04, 1.0),
                          child: Container(height: 10, color: cs.primary.withValues(alpha: 0.75)),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(width: 24, child: Text('${e.value}', textAlign: TextAlign.end, style: theme.textTheme.labelSmall)),
                ],
              ),
            ),
        ],
      );
    }

    if (logs.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Column(
          children: [
            Icon(PhosphorIcons.sparkle(), size: 36, color: cs.onSurfaceVariant),
            const SizedBox(height: 10),
            Text(tr(context, 'No presences logged yet.', 'Aún no hay presencias registradas.'), style: theme.textTheme.bodyMedium),
            const SizedBox(height: 12),
            PrismButton(label: tr(context, 'Log a presence', 'Registrar una presencia'), icon: PhosphorIcons.plus(), onPressed: () => showPresenceLog(context)),
          ],
        ),
      );
    }

    final weekMax = s.perWeek.fold<int>(0, (a, b) => b > a ? b : a);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            stat('${s.logs}', tr(context, 'times noticed', 'veces notadas')),
            const SizedBox(width: 8),
            stat('${s.presences}', tr(context, 'different presences', 'presencias distintas')),
            const SizedBox(width: 8),
            stat('${s.newPresences}', tr(context, 'new', 'nuevas')),
          ],
        ),
        const SizedBox(height: 12),
        if (s.perWeek.length > 1)
          FsSection(
            title: tr(context, 'Each week', 'Cada semana'),
            caption: tr(context, 'How often presences were logged', 'Con qué frecuencia se registraron'),
            child: SizedBox(
              height: 70,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final v in s.perWeek)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Container(
                          height: weekMax == 0 ? 2 : 2 + 66 * v / weekMax,
                          decoration: BoxDecoration(color: cs.primary.withValues(alpha: v == 0 ? 0.2 : 0.75), borderRadius: BorderRadius.circular(3)),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        if (s.feelings.isNotEmpty)
          FsSection(
            title: tr(context, 'How they felt', 'Cómo se sentían'),
            caption: tr(context, 'Feelings noted when logging', 'Sentimientos anotados al registrar'),
            child: bars(
              {for (final e in s.feelings.take(8)) e.key: e.value},
              (k) => '${presenceFeeling(context, k).$2} ${presenceFeeling(context, k).$1}',
            ),
          ),
        if (s.toward.isNotEmpty)
          FsSection(
            title: tr(context, 'Toward the system', 'Hacia el sistema'),
            child: bars(
              {for (final t in PresenceToward.values) if (s.toward[t] case final v?) t: v},
              (k) => presenceTowardLabel(context, k),
            ),
          ),
        if (s.partOfDay.isNotEmpty)
          FsSection(
            title: tr(context, 'Time of day', 'Momento del día'),
            child: bars(
              {for (final p in ['morning', 'afternoon', 'evening', 'night']) if (s.partOfDay[p] case final v?) p: v},
              (k) => _partLabel(context, k),
            ),
          ),
        if (s.averageClarity != null)
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 12),
            child: Text(
              tr(context, 'On average they were ${presenceClarityLabel(context, s.averageClarity!.round()).toLowerCase()}.', 'De media fueron ${presenceClarityLabel(context, s.averageClarity!.round()).toLowerCase()}.'),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            ),
          ),
        PrismButton(label: tr(context, 'Open Presences', 'Abrir Presencias'), icon: PhosphorIcons.sparkle(), expanded: true, onPressed: () => openPresences(context)),
      ],
    );
  }
}
