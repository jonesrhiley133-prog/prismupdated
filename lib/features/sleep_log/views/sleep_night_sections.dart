import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:prism_plurality/domain/models/fronting_session.dart';
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/domain/models/mood_entry.dart';
import 'package:prism_plurality/features/fronting/services/front_stats.dart';
import 'package:prism_plurality/features/fronting/widgets/front_stats_sections.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/mood/data/emotion_library.dart';
import 'package:prism_plurality/features/mood/providers/mood_providers.dart';
import 'package:prism_plurality/features/sleep_log/providers/sleep_log_providers.dart';
import 'package:prism_plurality/features/sleep_log/utils/sleep_log.dart';
import 'package:prism_plurality/features/sleep_log/views/sleep_details_sheet.dart';
import 'package:prism_plurality/features/sleep_log/views/sleep_labels.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/l10n/tr.dart';
import 'package:prism_plurality/shared/widgets/entrance_fade.dart';
import 'package:prism_plurality/shared/widgets/prism_button.dart';
import 'package:prism_plurality/shared/widgets/prism_surface.dart';

/// Everything logged about one night (from the sleep details sheet), how it
/// compares with recent nights, and the mood the day after. Cards sit 16 px
/// apart like the rest of the sleep page.
class SleepNightSections extends ConsumerWidget {
  const SleepNightSections({super.key, required this.session});

  final FrontingSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final log = ref
        .watch(sleepLogsProvider)
        .where((r) => r.parentId == session.id)
        .firstOrNull;
    final members = ref.watch(allMembersProvider).value ?? const <Member>[];
    final night = SleepNight(session: session, log: log);
    final schedule = ref.watch(sleepScheduleProvider);
    final target = schedule?.number(SleepField.targetHours) ?? 8;
    String opt(String? k) => k == null ? '' : sleepOptionLabel(l10n, k);

    // Details the user logged.
    final temp = log?.number(SleepField.temperatureC);
    final latency = log?.integer(SleepField.latencyMin);
    final reasons = log?.strings(SleepField.interruptionReasons) ?? const [];
    final factors = log?.strings(SleepField.factors) ?? const [];
    final comfort = log?.integer(SleepField.comfort);
    final wake = log?.integer(SleepField.wakeFeeling);
    final wokeAs = log?.memberId == null
        ? null
        : members.where((m) => m.id == log!.memberId).firstOrNull?.name;
    final rows = <(IconData, String, String)>[
      if (session.endTime != null)
        (
          Icons.bedtime_outlined,
          tr(context, 'Time asleep', 'Tiempo dormido'),
          fmtMinutes(night.asleep.inMinutes),
        ),
      if (latency != null)
        (Icons.hourglass_bottom_rounded, l10n.slpLatency, '$latency min'),
      if (log != null)
        (
          Icons.notifications_paused_outlined,
          tr(context, 'Interruptions', 'Interrupciones'),
          l10n.slpInterruptions(night.interruptions) +
              (reasons.isEmpty ? '' : ' · ${reasons.map(opt).join(', ')}'),
        ),
      if (wake != null)
        (Icons.wb_sunny_outlined, l10n.slpWakeFeeling, '$wake/5'),
      if (comfort != null)
        (Icons.weekend_outlined, l10n.slpComfort, '$comfort/5'),
      if (log?.str(SleepField.location) != null)
        (
          Icons.place_outlined,
          l10n.slpWhere,
          opt(log!.str(SleepField.location)),
        ),
      if (log?.str(SleepField.lighting) != null)
        (
          Icons.light_mode_outlined,
          l10n.slpLighting,
          opt(log!.str(SleepField.lighting)),
        ),
      if (log?.str(SleepField.noise) != null)
        (
          Icons.volume_up_outlined,
          l10n.slpNoise,
          opt(log!.str(SleepField.noise)),
        ),
      if (temp != null)
        (
          Icons.thermostat_outlined,
          l10n.slpTemperature,
          '${temp.toStringAsFixed(temp % 1 == 0 ? 0 : 1)} °C',
        ),
      if (log?.str(SleepField.sharedWith) != null)
        (
          Icons.people_outline,
          l10n.slpSharedWith,
          opt(log!.str(SleepField.sharedWith)),
        ),
      if (log?.str(SleepField.dreams) != null)
        (
          Icons.cloud_outlined,
          l10n.slpDreams,
          opt(log!.str(SleepField.dreams)),
        ),
      if (wokeAs != null) (Icons.person_outline, l10n.slpWokeUpAs, wokeAs),
    ];

    final details = PrismSurface(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.slpDetailsTitle,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          for (final (icon, label, value) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    icon,
                    size: 18,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 5,
                    child: Text(
                      label,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 6,
                    child: Text(
                      value,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (factors.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              l10n.slpBeforeBed,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final f in factors)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.tertiary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(opt(f), style: theme.textTheme.labelMedium),
                  ),
              ],
            ),
          ],
          if ((log?.body ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              context.l10n.frontingNotesSection,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            Text(log!.body!.trim(), style: theme.textTheme.bodyMedium),
          ],
          if (log == null) ...[
            Text(
              tr(
                context,
                'Add how the night went: where you slept, light, sound, temperature, how long it took to fall asleep, interruptions, what happened before bed, dreams, how rested you felt and who woke up.',
                'Añade cómo fue la noche: dónde dormiste, luz, sonido, temperatura, cuánto tardaste en dormirte, interrupciones, qué pasó antes de dormir, sueños, cómo despertaste y quién despertó.',
              ),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          if (session.endTime != null) ...[
            const SizedBox(height: 16),
            PrismButton(
              label: log == null
                  ? tr(
                      context,
                      'Add sleep details',
                      'Añadir detalles del sueño',
                    )
                  : tr(
                      context,
                      'Edit sleep details',
                      'Editar detalles del sueño',
                    ),
              icon: log == null ? Icons.add_rounded : Icons.edit_outlined,
              expanded: true,
              onPressed: () => showSleepDetails(context, session),
            ),
          ],
        ],
      ),
    );

    // Compared with the last 30 nights before this one.
    final nights = ref.watch(sleepNightsProvider).value ?? const <SleepNight>[];
    final before = [
      for (final n in nights)
        if (n.session.id != session.id &&
            n.start.isBefore(session.startTime) &&
            n.start.isAfter(
              session.startTime.subtract(const Duration(days: 30)),
            ))
          n,
    ];
    final sum = SleepSummary.of(before, targetHours: target);
    String clock(int fromNoon) => MaterialLocalizations.of(
      context,
    ).formatTimeOfDay(TimeOfDay.fromDateTime(fromNoonMinutes(fromNoon)));
    String diff(int minutes) {
      if (minutes.abs() < 5) return tr(context, 'about the same', 'casi igual');
      final s = fmtMinutes(minutes.abs());
      return minutes > 0
          ? tr(context, '$s more', '$s más')
          : tr(context, '$s less', '$s menos');
    }

    String shift(int minutes) {
      if (minutes.abs() < 10)
        return tr(context, 'on time', 'a la hora habitual');
      final s = fmtMinutes(minutes.abs());
      return minutes > 0
          ? tr(context, '$s later', '$s más tarde')
          : tr(context, '$s earlier', '$s antes');
    }

    final compare = session.endTime == null || sum.nights == 0
        ? null
        : PrismSurface(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr(
                    context,
                    'Compared with the last ${sum.nights} nights',
                    'Comparado con las últimas ${sum.nights} noches',
                  ),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                _Row(
                  tr(context, 'Time asleep', 'Tiempo dormido'),
                  '${fmtMinutes(night.asleep.inMinutes)} · ${diff(night.asleep.inMinutes - sum.averageAsleep.inMinutes)}',
                  tr(
                    context,
                    'Usually ${fmtMinutes(sum.averageAsleep.inMinutes)}',
                    'Normalmente ${fmtMinutes(sum.averageAsleep.inMinutes)}',
                  ),
                ),
                if (sum.averageBedtimeFromNoon != null)
                  _Row(
                    tr(context, 'Bedtime', 'Hora de dormir'),
                    shift(
                      _wrap(
                        minutesFromNoon(session.startTime) -
                            sum.averageBedtimeFromNoon!,
                      ),
                    ),
                    tr(
                      context,
                      'Usually ${clock(sum.averageBedtimeFromNoon!)}',
                      'Normalmente ${clock(sum.averageBedtimeFromNoon!)}',
                    ),
                  ),
                if (sum.averageWakeFromNoon != null)
                  _Row(
                    tr(context, 'Woke up', 'Despertar'),
                    shift(
                      _wrap(
                        minutesFromNoon(session.endTime!) -
                            sum.averageWakeFromNoon!,
                      ),
                    ),
                    tr(
                      context,
                      'Usually ${clock(sum.averageWakeFromNoon!)}',
                      'Normalmente ${clock(sum.averageWakeFromNoon!)}',
                    ),
                  ),
                if (night.quality != null && sum.averageQuality != null)
                  _Row(
                    tr(context, 'Quality', 'Calidad'),
                    '${night.quality}/5',
                    tr(
                      context,
                      'Usually ${sum.averageQuality!.toStringAsFixed(1)}/5',
                      'Normalmente ${sum.averageQuality!.toStringAsFixed(1)}/5',
                    ),
                  ),
                if (latency != null && sum.averageLatency != null)
                  _Row(
                    tr(context, 'Falling asleep', 'Dormirse'),
                    '$latency min',
                    tr(
                      context,
                      'Usually ${sum.averageLatency!.round()} min',
                      'Normalmente ${sum.averageLatency!.round()} min',
                    ),
                  ),
                if (log != null)
                  _Row(
                    tr(context, 'Interruptions', 'Interrupciones'),
                    '${night.interruptions}',
                    tr(
                      context,
                      'Usually ${sum.averageInterruptions.toStringAsFixed(1)}',
                      'Normalmente ${sum.averageInterruptions.toStringAsFixed(1)}',
                    ),
                  ),
                const SizedBox(height: 8),
                _Meter(
                  label: tr(
                    context,
                    'Of your ${target.toStringAsFixed(target % 1 == 0 ? 0 : 1)}h goal',
                    'De tu objetivo de ${target.toStringAsFixed(target % 1 == 0 ? 0 : 1)} h',
                  ),
                  value: night.asleep.inMinutes / (target * 60),
                  color: theme.colorScheme.tertiary,
                ),
                if (sum.bedtimeSpreadMin != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    tr(
                      context,
                      'Bedtimes vary by about ${fmtMinutes(sum.bedtimeSpreadMin!)} night to night. Sleep debt over these nights: ${sum.debtHours.toStringAsFixed(1)}h.',
                      'La hora de dormir varía unos ${fmtMinutes(sum.bedtimeSpreadMin!)} de noche a noche. Deuda de sueño: ${sum.debtHours.toStringAsFixed(1)} h.',
                    ),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          );

    // Mood the day after waking.
    final end = session.endTime;
    final moods = ref.watch(moodEntriesProvider).value ?? const <MoodEntry>[];
    final after = end == null
        ? const <MoodEntry>[]
        : [
            for (final m in moods)
              if (!m.recordedAt.isBefore(end) &&
                  m.recordedAt.isBefore(end.add(const Duration(hours: 18))))
                m,
          ];
    final ms = MoodSummary.of(after);
    final next = ms == null
        ? null
        : PrismSurface(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr(context, 'The day after', 'El día siguiente'),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                _Row(
                  tr(context, 'Mood', 'Ánimo'),
                  '${moodFace(ms.average)} ${ms.average.toStringAsFixed(1)}',
                  tr(context, '${ms.count} check-ins', '${ms.count} registros'),
                ),
                if (ms.energy != null)
                  _Row(
                    tr(context, 'Energy', 'Energía'),
                    '${ms.energy!.toStringAsFixed(1)}/5',
                    '',
                  ),
                if (ms.stress != null)
                  _Row(
                    tr(context, 'Stress', 'Estrés'),
                    '${ms.stress!.toStringAsFixed(1)}/5',
                    '',
                  ),
                if (ms.topEmotions.isNotEmpty)
                  _Row(
                    tr(context, 'Felt', 'Sintieron'),
                    ms.topEmotions.map((e) => emotionLabel(e.$1)).join(', '),
                    '',
                  ),
              ],
            ),
          );

    final cards = [details, ?compare, ?next];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, c) in cards.indexed)
          EntranceFade(
            index: i,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: c,
            ),
          ),
      ],
    );
  }
}

/// Wraps a minutes difference into -720..720 so 23:50 vs 00:10 is 20 min.
int _wrap(int m) {
  var v = m % 1440;
  if (v > 720) v -= 1440;
  return v;
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value, this.note);
  final String label, value, note;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (note.isNotEmpty)
                  Text(
                    note,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Meter extends StatelessWidget {
  const _Meter({required this.label, required this.value, required this.color});
  final String label;
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            Text(
              '${(value * 100).round()}%',
              style: theme.textTheme.labelMedium,
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: value.clamp(0, 1)),
            duration: const Duration(milliseconds: 500),
            curve: Curves.easeOutCubic,
            builder: (context, f, _) => LinearProgressIndicator(
              value: f,
              minHeight: 6,
              color: color,
              backgroundColor: theme.colorScheme.onSurface.withValues(
                alpha: 0.08,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
