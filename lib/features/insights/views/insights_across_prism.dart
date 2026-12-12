import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:prism_plurality/core/router/app_routes.dart';
import 'package:prism_plurality/domain/models/habit.dart';
import 'package:prism_plurality/domain/models/habit_completion.dart';
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/domain/models/mood_entry.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/finance/providers/finance_providers.dart';
import 'package:prism_plurality/features/fronting/widgets/front_stats_sections.dart';
import 'package:prism_plurality/features/habits/providers/habit_providers.dart';
import 'package:prism_plurality/features/insights/providers/insight_providers.dart';
import 'package:prism_plurality/features/insights/utils/life_insight.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/mood/data/emotion_library.dart';
import 'package:prism_plurality/features/mood/providers/mood_providers.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';
import 'package:prism_plurality/features/trackers/tracker_kinds.dart';
import 'package:prism_plurality/features/work/providers/work_providers.dart';
import 'package:prism_plurality/shared/l10n/tr.dart';
import 'package:prism_plurality/shared/theme/app_colors.dart';
import 'package:prism_plurality/shared/widgets/entrance_fade.dart';
import 'package:prism_plurality/shared/widgets/prism_surface.dart';

const _kinds = [
  TrackerKind.fitnessWorkout,
  TrackerKind.nutriDrink,
  TrackerKind.nutriMeal,
  TrackerKind.financeTxn,
  TrackerKind.schoolStudy,
  TrackerKind.schoolAssignment,
  TrackerKind.healthCheckin,
  TrackerKind.journalEntry,
  TrackerKind.dreamEntry,
  TrackerKind.cozyPost,
  TrackerKind.noteMeta,
  TrackerKind.scrapPage,
];

/// The whole-app look back for the 30 days ending on [day].
final lifeInsightProvider = Provider.autoDispose.family<LifeInsight?, DateTime>(
  (ref, day) {
    final sessions = ref.watch(insightFrontingSessionsProvider(day));
    final moods = ref.watch(moodEntriesProvider);
    if (!sessions.hasValue || !moods.hasValue) return null;
    return buildLifeInsight(
      day: day,
      now: DateTime.now(),
      days: insightLookBackDays,
      sessions: sessions.value!,
      moods: moods.value ?? const <MoodEntry>[],
      habits: ref.watch(habitsProvider).value ?? const <Habit>[],
      completions:
          ref.watch(allCompletionsProvider).value ?? const <HabitCompletion>[],
      work: ref.watch(workSessionsProvider).value ?? const [],
      records: {
        for (final k in _kinds)
          k: ref.watch(trackerKindProvider(k)).value ?? const <TrackerRecord>[],
      },
    );
  },
);

/// Extra Insights sections: the last 30 days across every part of Prism.
/// Matches the page around it: titleSmall headers 8 px above
/// [PrismSurface] cards, 16 px between sections.
class InsightsAcrossPrism extends ConsumerWidget {
  const InsightsAcrossPrism({super.key, required this.day});

  final DateTime day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final x = ref.watch(lifeInsightProvider(day));
    if (x == null || x.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final money = ref.watch(financeMoneyFormatterProvider);
    final members = ref.watch(allMembersProvider).value ?? const <Member>[];
    final byId = {for (final m in members) m.id: m};
    Color colorOf(String id) {
      final m = byId[id];
      return m != null && m.customColorEnabled && m.customColorHex != null
          ? AppColors.fromHex(m.customColorHex!)
          : theme.colorScheme.primary;
    }

    final c = x.counts;
    final tiles = <(String, String)>[
      if (x.frontMinutes > 0)
        (
          fmtMinutes(x.frontMinutes),
          tr(context, 'Fronting logged', 'Tiempo al frente'),
        ),
      if (x.frontChanges > 0)
        (
          '${x.frontChanges}',
          tr(context, 'Fronting changes', 'Cambios al frente'),
        ),
      if (x.mood != null)
        (
          '${moodFace(x.mood!.average)} ${x.mood!.average.toStringAsFixed(1)}',
          tr(context, 'Average mood', 'Ánimo medio'),
        ),
      if (x.mood != null)
        (
          '${x.mood!.count}',
          tr(context, 'Mood check-ins', 'Registros de ánimo'),
        ),
      if (x.sleepHours != null)
        (
          '${x.sleepHours!.toStringAsFixed(1)}h',
          tr(context, 'Average sleep', 'Sueño medio'),
        ),
      if (x.habitDone > 0)
        ('${x.habitDone}', tr(context, 'Habits done', 'Hábitos hechos')),
      if (c['journal']! > 0)
        (
          '${c['journal']}',
          tr(context, 'Journal entries', 'Entradas de diario'),
        ),
      if (c['notes']! > 0) ('${c['notes']}', tr(context, 'Notes', 'Notas')),
      if (c['dreams']! > 0) ('${c['dreams']}', tr(context, 'Dreams', 'Sueños')),
      if (c['workouts']! > 0)
        ('${c['workouts']}', tr(context, 'Workouts', 'Entrenamientos')),
      if (x.studyMinutes > 0)
        (fmtMinutes(x.studyMinutes), tr(context, 'Studied', 'Estudio')),
      if (x.workMinutes > 0)
        (fmtMinutes(x.workMinutes), tr(context, 'Worked', 'Trabajo')),
      if (c['cozy']! > 0)
        ('${c['cozy']}', tr(context, 'Cozy posts', 'Publicaciones Cozy')),
      if (c['scrapbook']! > 0)
        (
          '${c['scrapbook']}',
          tr(context, 'Scrapbook pages', 'Páginas de álbum'),
        ),
    ];

    final sections = <(String, Widget)>[
      (
        tr(context, 'Your last ${x.days} days', 'Tus últimos ${x.days} días'),
        PrismSurface(child: _Tiles(tiles)),
      ),
      if (x.frontMinutes > 0)
        (
          tr(context, 'Fronting', 'Al frente'),
          PrismSurface(
            onTap: () => context.push(AppRoutePaths.patterns),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (id, m) in x.topFronters)
                  _Meter(
                    label: byId[id]?.name ?? '?',
                    value: m / x.topFronters.first.$2,
                    trailing: fmtMinutes(m),
                    color: colorOf(id),
                  ),
                const SizedBox(height: 8),
                _Line(
                  Icons.groups_2_outlined,
                  tr(
                    context,
                    'More than one headmate was out for ${(x.coFrontShare * 100).round()}% of fronting time.',
                    'Hubo más de un headmate al frente el ${(x.coFrontShare * 100).round()}% del tiempo.',
                  ),
                ),
                const SizedBox(height: 12),
                _Caption(
                  tr(
                    context,
                    'When fronting happens',
                    'Cuándo se está al frente',
                  ),
                ),
                const SizedBox(height: 8),
                _Columns(
                  labels: _parts(context),
                  values: [for (final v in x.frontDayParts) v.toDouble()],
                  captions: [
                    for (final v in x.frontDayParts)
                      v == 0 ? '–' : fmtMinutes(v),
                  ],
                  color: theme.colorScheme.primary,
                ),
              ],
            ),
          ),
        ),
      if (x.mood != null)
        (
          tr(context, 'Mood over time', 'Ánimo en el tiempo'),
          PrismSurface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Strip(x.mood!.daily, theme.colorScheme.primary),
                const SizedBox(height: 4),
                Row(
                  children: [
                    _Caption(
                      tr(context, '${x.days} days ago', 'Hace ${x.days} días'),
                    ),
                    const Spacer(),
                    _Caption(tr(context, 'Today', 'Hoy')),
                  ],
                ),
                if (x.moodByWeekday.whereType<double>().length >= 2) ...[
                  const SizedBox(height: 12),
                  _Caption(
                    tr(context, 'By day of the week', 'Por día de la semana'),
                  ),
                  const SizedBox(height: 8),
                  _Columns(
                    labels: tr(
                      context,
                      'M T W T F S S',
                      'L M X J V S D',
                    ).split(' '),
                    values: [for (final v in x.moodByWeekday) v ?? 0],
                    captions: [
                      for (final v in x.moodByWeekday)
                        v == null ? '–' : v.toStringAsFixed(1),
                    ],
                    color: theme.colorScheme.tertiary,
                    min: 1,
                    max: 5,
                  ),
                ],
                if (x.moodByDayPart.whereType<double>().length >= 2) ...[
                  const SizedBox(height: 12),
                  _Caption(tr(context, 'By time of day', 'Por hora del día')),
                  const SizedBox(height: 8),
                  _Columns(
                    labels: _parts(context),
                    values: [for (final v in x.moodByDayPart) v ?? 0],
                    captions: [
                      for (final v in x.moodByDayPart)
                        v == null ? '–' : v.toStringAsFixed(1),
                    ],
                    color: theme.colorScheme.tertiary,
                    min: 1,
                    max: 5,
                  ),
                ],
                if (x.mood!.topEmotions.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _Line(
                    Icons.favorite_border_rounded,
                    tr(context, 'Felt most: ', 'Lo que más se sintió: ') +
                        x.mood!.topEmotions
                            .map((e) => emotionLabel(e.$1))
                            .join(', '),
                  ),
                ],
              ],
            ),
          ),
        ),
      if (x.links.isNotEmpty)
        (
          tr(context, 'How things connect', 'Cómo se conectan las cosas'),
          Column(
            children: [
              for (final l in x.links)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: PrismSurface(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _linkTitle(context, l.key),
                          style: theme.textTheme.titleSmall,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          tr(
                            context,
                            'Mood averaged ${l.withAvg.toStringAsFixed(1)} on those days and ${l.withoutAvg.toStringAsFixed(1)} on other days (${l.withDays} vs ${l.withoutDays} days).',
                            'El ánimo promedió ${l.withAvg.toStringAsFixed(1)} esos días y ${l.withoutAvg.toStringAsFixed(1)} los demás (${l.withDays} frente a ${l.withoutDays} días).',
                          ),
                          style: theme.textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 8),
                        _Compare(l.withAvg, l.withoutAvg),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      if (x.habitDone > 0 ||
          c['workouts']! > 0 ||
          c['drinks']! > 0 ||
          c['meals']! > 0 ||
          x.healthShared > 0)
        (
          tr(context, 'Body and routines', 'Cuerpo y rutinas'),
          PrismSurface(
            child: Column(
              children: [
                if (x.habitDone > 0)
                  _Line(
                    Icons.check_circle_outline_rounded,
                    tr(
                          context,
                          '${x.habitDone} habits done on ${x.habitDays} of ${x.days} days',
                          '${x.habitDone} hábitos hechos en ${x.habitDays} de ${x.days} días',
                        ) +
                        (x.topHabit == null
                            ? ''
                            : tr(
                                context,
                                ' · most: ${x.topHabit!.$1} (${x.topHabit!.$2})',
                                ' · más: ${x.topHabit!.$1} (${x.topHabit!.$2})',
                              )),
                  ),
                if (c['workouts']! > 0)
                  _Line(
                    Icons.fitness_center_rounded,
                    tr(
                      context,
                      '${c['workouts']} workouts${x.workoutMinutes > 0 ? ' · ${fmtMinutes(x.workoutMinutes)} moving' : ''}',
                      '${c['workouts']} entrenamientos${x.workoutMinutes > 0 ? ' · ${fmtMinutes(x.workoutMinutes)} en movimiento' : ''}',
                    ),
                  ),
                if (c['meals']! > 0 || c['drinks']! > 0)
                  _Line(
                    Icons.restaurant_rounded,
                    tr(
                      context,
                      '${c['meals']} meals and ${c['drinks']} drinks logged${x.waterMl > 0 ? ' · ${(x.waterMl / 1000).toStringAsFixed(1)} L to drink' : ''}',
                      '${c['meals']} comidas y ${c['drinks']} bebidas${x.waterMl > 0 ? ' · ${(x.waterMl / 1000).toStringAsFixed(1)} L' : ''}',
                    ),
                  ),
                if (x.sleepHours != null)
                  _Line(
                    Icons.bedtime_outlined,
                    tr(
                      context,
                      'Slept ${x.sleepHours!.toStringAsFixed(1)}h a night on average (${x.sleepNights} nights)',
                      'Durmieron ${x.sleepHours!.toStringAsFixed(1)} h de media (${x.sleepNights} noches)',
                    ),
                  ),
                if (x.healthShared > 0)
                  _Line(
                    Icons.healing_outlined,
                    tr(
                          context,
                          '${x.healthShared} shared health check-ins',
                          '${x.healthShared} registros de salud compartidos',
                        ) +
                        (x.topSymptoms.isEmpty
                            ? ''
                            : ' · ${x.topSymptoms.map((e) => e.$1).join(', ')}'),
                  ),
              ],
            ),
          ),
        ),
      if (x.spentCents > 0 ||
          x.earnedCents > 0 ||
          x.studyMinutes > 0 ||
          c['assignmentsDone']! > 0)
        (
          tr(context, 'Money, school and work', 'Dinero, estudios y trabajo'),
          PrismSurface(
            child: Column(
              children: [
                if (x.spentCents > 0 || x.earnedCents > 0)
                  _Line(
                    Icons.account_balance_wallet_outlined,
                    tr(
                          context,
                          '${money(x.earnedCents)} in · ${money(x.spentCents)} out',
                          '${money(x.earnedCents)} entrada · ${money(x.spentCents)} salida',
                        ) +
                        (x.topSpend == null
                            ? ''
                            : tr(
                                context,
                                ' · most on ${x.topSpend!.$1} (${money(x.topSpend!.$2)})',
                                ' · más en ${x.topSpend!.$1} (${money(x.topSpend!.$2)})',
                              )),
                  ),
                if (x.studyMinutes > 0 || c['assignmentsDone']! > 0)
                  _Line(
                    Icons.school_outlined,
                    tr(
                      context,
                      'Studied ${fmtMinutes(x.studyMinutes)} in ${c['study']} sessions · ${c['assignmentsDone']} assignments finished',
                      'Estudio ${fmtMinutes(x.studyMinutes)} en ${c['study']} sesiones · ${c['assignmentsDone']} tareas terminadas',
                    ),
                  ),
                if (x.workMinutes > 0)
                  _Line(
                    Icons.work_outline_rounded,
                    tr(
                      context,
                      'Worked ${fmtMinutes(x.workMinutes)}',
                      'Trabajo: ${fmtMinutes(x.workMinutes)}',
                    ),
                  ),
              ],
            ),
          ),
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, (title, body)) in sections.indexed)
          EntranceFade(
            index: i,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(title, style: theme.textTheme.titleSmall),
                  ),
                  body,
                ],
              ),
            ),
          ),
      ],
    );
  }
}

String _linkTitle(BuildContext context, String key) => switch (key) {
  'workout' => tr(context, 'Days with a workout', 'Días con entrenamiento'),
  'journal' => tr(
    context,
    'Days with a journal entry',
    'Días con entrada de diario',
  ),
  'habit' => tr(context, 'Days with a habit done', 'Días con algún hábito'),
  'study' => tr(context, 'Study days', 'Días de estudio'),
  'water' => tr(
    context,
    'Days with drinks logged',
    'Días con bebidas registradas',
  ),
  'work' => tr(context, 'Work days', 'Días de trabajo'),
  'cozy' => tr(
    context,
    'Days with a Cozy post',
    'Días con publicación en Cozy',
  ),
  'dream' => tr(
    context,
    'Mornings after a logged dream',
    'Días con un sueño registrado',
  ),
  _ => key,
};

List<String> _parts(BuildContext context) => [
  tr(context, 'Night', 'Noche'),
  tr(context, 'Morning', 'Mañana'),
  tr(context, 'Afternoon', 'Tarde'),
  tr(context, 'Evening', 'Noche temprana'),
];

class _Caption extends StatelessWidget {
  const _Caption(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: Theme.of(context).textTheme.labelSmall?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    ),
  );
}

class _Line extends StatelessWidget {
  const _Line(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}

class _Tiles extends StatelessWidget {
  const _Tiles(this.tiles);
  final List<(String, String)> tiles;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, c) {
        final cols = c.maxWidth > 520 ? 4 : (c.maxWidth > 300 ? 3 : 2);
        final w = (c.maxWidth - 8 * (cols - 1)) / cols;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (v, l) in tiles)
              Container(
                width: w,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      v,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l,
                      maxLines: 2,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Meter extends StatelessWidget {
  const _Meter({
    required this.label,
    required this.value,
    required this.trailing,
    required this.color,
  });
  final String label;
  final double value;
  final String trailing;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              Text(
                trailing,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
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
      ),
    );
  }
}

class _Columns extends StatelessWidget {
  const _Columns({
    required this.labels,
    required this.values,
    required this.captions,
    required this.color,
    this.min = 0,
    this.max,
  });
  final List<String> labels;
  final List<double> values;
  final List<String> captions;
  final Color color;
  final double min;
  final double? max;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final top = max ?? values.fold<double>(0, (a, b) => a > b ? a : b);
    return SizedBox(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < values.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      height: 54,
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(
                            begin: 0,
                            end: top <= min || values[i] <= min
                                ? 0
                                : ((values[i] - min) / (top - min)).clamp(0, 1),
                          ),
                          duration: const Duration(milliseconds: 500),
                          curve: Curves.easeOutCubic,
                          builder: (context, f, _) => Container(
                            height: 4 + 50 * f,
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.35 + 0.55 * f),
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      labels[i],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      captions[i],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Strip extends StatelessWidget {
  const _Strip(this.daily, this.color);
  final List<double?> daily;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: 60,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final v in daily)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 1.5),
                child: Container(
                  height: v == null ? 4 : 8 + 52 * ((v - 1) / 4).clamp(0, 1),
                  decoration: BoxDecoration(
                    color: v == null
                        ? theme.colorScheme.onSurface.withValues(alpha: 0.08)
                        : color.withValues(alpha: 0.3 + 0.14 * v),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Compare extends StatelessWidget {
  const _Compare(this.a, this.b);
  final double a, b;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget bar(double v, Color c, String label) => Row(
      children: [
        SizedBox(
          width: 64,
          child: Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: ((v - 1) / 4).clamp(0, 1),
              minHeight: 6,
              color: c,
              backgroundColor: theme.colorScheme.onSurface.withValues(
                alpha: 0.08,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '${moodFace(v)} ${v.toStringAsFixed(1)}',
          style: theme.textTheme.labelMedium,
        ),
      ],
    );
    return Column(
      children: [
        bar(
          a,
          theme.colorScheme.primary,
          tr(context, 'Those days', 'Esos días'),
        ),
        const SizedBox(height: 6),
        bar(
          b,
          theme.colorScheme.onSurfaceVariant,
          tr(context, 'Others', 'Otros'),
        ),
      ],
    );
  }
}
