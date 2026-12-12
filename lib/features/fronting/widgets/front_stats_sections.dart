import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:prism_plurality/core/database/database_providers.dart';
import 'package:prism_plurality/domain/models/fronting_session.dart';
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/domain/models/mood_entry.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/fronting/services/front_stats.dart';
import 'package:prism_plurality/features/health/health_model.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/mood/data/emotion_library.dart';
import 'package:prism_plurality/features/mood/providers/mood_providers.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';
import 'package:prism_plurality/features/trackers/tracker_kinds.dart';
import 'package:prism_plurality/shared/l10n/tr.dart';
import 'package:prism_plurality/shared/theme/app_colors.dart';
import 'package:prism_plurality/shared/widgets/entrance_fade.dart';
import 'package:prism_plurality/shared/widgets/prism_section_card.dart';

/// Fronting sessions for the last [days] days. Re-reads whenever someone
/// starts or stops fronting.
final frontHistoryProvider = FutureProvider.autoDispose
    .family<List<FrontingSession>, int>((ref, days) async {
      ref.watch(activeSessionsProvider);
      final now = DateTime.now();
      return ref
          .read(frontingSessionRepositoryProvider)
          .getSessionsBetween(now.subtract(Duration(days: days)), now);
    });

/// Health check-ins shared with the whole system (private ones stay out).
final sharedHealthNotesProvider = Provider.autoDispose<List<HealthNote>>((ref) {
  final recs =
      ref.watch(trackerKindProvider(TrackerKind.healthCheckin)).value ??
      const [];
  return [
    for (final r in recs)
      if (r.fields['visibility'] == 'system')
        HealthNote(r.happenedAt, r.memberId, [
          for (final s in r.symptoms)
            if (s.label.trim().isNotEmpty) s.label.trim(),
        ]),
  ];
});

/// How the stats cards look, so they match the page they sit on.
enum FrontStatsStyle {
  /// The fronting period page: cards 8 px apart, small grey headers.
  period,

  /// The session page: cards 16 px apart, bold headers.
  session,

  /// The member profile: icon and title above the card, like the other
  /// profile sections.
  profile,
}

String fmtMinutes(num minutes) {
  final m = minutes.round();
  if (m < 60) return '${m}m';
  final h = m ~/ 60, r = m % 60;
  if (h >= 48 && r == 0) return '${h}h';
  return r == 0 ? '${h}h' : '${h}h ${r}m';
}

String moodFace(double v) => switch (v.round()) {
  <= 1 => '😢',
  2 => '🙁',
  3 => '😐',
  4 => '🙂',
  _ => '😄',
};

/// Stats for a group of headmates who front together.
class GroupFrontStatsSections extends ConsumerWidget {
  const GroupFrontStatsSections({super.key, required this.memberIds});

  final List<String> memberIds;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ids = memberIds.toSet().toList();
    if (ids.length < 2) return const SizedBox.shrink();
    final history = ref.watch(frontHistoryProvider(90)).value;
    if (history == null) return const SizedBox.shrink();
    final moods = ref.watch(moodEntriesProvider).value ?? const <MoodEntry>[];
    final members = ref.watch(allMembersProvider).value ?? const <Member>[];
    final byId = {for (final m in members) m.id: m};
    final s = GroupFrontStats.compute(
      memberIds: ids,
      sessions: history,
      moods: moods,
      health: ref.watch(sharedHealthNotesProvider),
      now: DateTime.now(),
    );
    String name(String id) => byId[id]?.name ?? '?';
    Color color(String id) {
      final m = byId[id];
      return m != null && m.customColorEnabled && m.customColorHex != null
          ? AppColors.fromHex(m.customColorHex!)
          : Theme.of(context).colorScheme.primary;
    }

    final all = ids.length == 2
        ? tr(context, 'Both of them', 'Los dos')
        : tr(context, 'All ${ids.length} of them', 'Los ${ids.length}');
    final cards = <Widget>[
      _StatsCard(
        style: FrontStatsStyle.period,
        title: tr(
          context,
          'Together · last 90 days',
          'Juntos · últimos 90 días',
        ),
        children: [
          _TileGrid(
            tiles: [
              (
                fmtMinutes(s.togetherMinutes),
                tr(context, '$all out at once', '$all a la vez'),
              ),
              ('${s.stretches}', tr(context, 'Times together', 'Veces juntos')),
              (
                fmtMinutes(s.averageMinutes),
                tr(context, 'Average stretch', 'Tramo medio'),
              ),
              (
                fmtMinutes(s.longest.inMinutes),
                tr(context, 'Longest stretch', 'Tramo más largo'),
              ),
            ],
          ),
          if (s.lastTogether != null) ...[
            const SizedBox(height: 12),
            _Line(
              icon: Icons.history_rounded,
              text: tr(
                context,
                'Last together ${_ago(context, s.lastTogether!)}',
                'Juntos por última vez ${_ago(context, s.lastTogether!)}',
              ),
            ),
          ],
          if (s.togetherMinutes > 0) ...[
            const SizedBox(height: 16),
            _SubHeader(
              tr(context, 'When they front together', 'Cuándo están juntos'),
            ),
            const SizedBox(height: 8),
            _Bars(
              labels: _dayPartLabels(context),
              values: s.dayParts,
              color: Theme.of(context).colorScheme.primary,
            ),
          ],
        ],
      ),
      _StatsCard(
        style: FrontStatsStyle.period,
        title: ids.length > 2
            ? tr(
                context,
                'Time shared, pair by pair',
                'Tiempo compartido por parejas',
              )
            : tr(
                context,
                'Each headmate\'s own time out · 90 days',
                'Tiempo al frente de cada uno · 90 días',
              ),
        children: [
          if (ids.length > 2) ...[
            for (final (a, b, m) in s.pairs.take(10))
              _PairRow(
                a: name(a),
                b: name(b),
                ca: color(a),
                cb: color(b),
                minutes: m,
                max: s.pairs.first.$3,
              ),
            const SizedBox(height: 8),
            _SubHeader(
              tr(
                context,
                'Each headmate\'s own time out',
                'Tiempo al frente de cada uno',
              ),
            ),
            const SizedBox(height: 8),
          ],
          for (final id in ids)
            _MeterRow(
              label: name(id),
              value: s.memberMinutes[id] ?? 0,
              max: s.memberMinutes.values.fold(1, (a, b) => a > b ? a : b),
              color: color(id),
              trailing: fmtMinutes(s.memberMinutes[id] ?? 0),
            ),
        ],
      ),
      _StatsCard(
        style: FrontStatsStyle.period,
        title: tr(context, 'Mood', 'Ánimo'),
        children: [
          if (s.moodTogether == null && s.moodApart == null)
            _Empty(
              tr(
                context,
                'None of them has checked in yet.',
                'Ninguno ha registrado su ánimo aún.',
              ),
            )
          else ...[
            _MoodCompare(
              left: s.moodTogether,
              leftLabel: tr(context, 'While together', 'Juntos'),
              right: s.moodApart,
              rightLabel: tr(context, 'Other times', 'Otras veces'),
            ),
            if ((s.moodTogether ?? s.moodApart)!.topEmotions.isNotEmpty) ...[
              const SizedBox(height: 12),
              _SubHeader(
                s.moodTogether != null
                    ? tr(
                        context,
                        'Felt most while together',
                        'Lo que más sintieron juntos',
                      )
                    : tr(
                        context,
                        'Felt most at other times',
                        'Lo que más sintieron otras veces',
                      ),
              ),
              const SizedBox(height: 8),
              _Chips([
                for (final (e, n)
                    in (s.moodTogether ?? s.moodApart)!.topEmotions)
                  '${emotionLabel(e)} · $n',
              ]),
            ],
          ],
        ],
      ),
      _StatsCard(
        style: FrontStatsStyle.period,
        title: tr(context, 'Health', 'Salud'),
        children: [
          if (s.healthAll == 0)
            _Empty(
              tr(
                context,
                'No shared health check-ins from them in the last 90 days.',
                'Sin registros de salud compartidos en los últimos 90 días.',
              ),
            )
          else ...[
            _TileGrid(
              tiles: [
                (
                  '${s.healthAll}',
                  tr(context, 'Shared check-ins', 'Registros compartidos'),
                ),
                (
                  '${s.healthTogether}',
                  tr(
                    context,
                    'Logged while together',
                    'Mientras estaban juntos',
                  ),
                ),
              ],
            ),
            if (s.topSymptoms.isNotEmpty) ...[
              const SizedBox(height: 12),
              _SubHeader(tr(context, 'Most noted', 'Lo más anotado')),
              const SizedBox(height: 8),
              _Chips([for (final (l, n) in s.topSymptoms) '$l · $n']),
            ],
          ],
          const SizedBox(height: 12),
          _Note(
            tr(
              context,
              'Only check-ins shared with the system are counted here.',
              'Solo se cuentan los registros compartidos con el sistema.',
            ),
          ),
        ],
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, c) in cards.indexed) EntranceFade(index: i, child: c),
      ],
    );
  }
}

/// One headmate's fronting and mood stats.
class MemberFrontStatsSections extends ConsumerWidget {
  const MemberFrontStatsSections({super.key, required this.memberId});

  final String memberId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(frontHistoryProvider(30)).value;
    if (history == null) return const SizedBox.shrink();
    final moods = ref.watch(moodEntriesProvider).value ?? const <MoodEntry>[];
    final members = ref.watch(allMembersProvider).value ?? const <Member>[];
    final byId = {for (final m in members) m.id: m};
    final s = MemberFrontStats.compute(
      memberId: memberId,
      sessions: history,
      moods: moods,
      now: DateTime.now(),
    );
    final me = byId[memberId];
    final accent =
        me != null && me.customColorEnabled && me.customColorHex != null
        ? AppColors.fromHex(me.customColorHex!)
        : Theme.of(context).colorScheme.primary;
    const st = FrontStatsStyle.session;
    final cards = <Widget>[
      _StatsCard(
        style: st,
        title: tr(
          context,
          'Fronting · last 30 days',
          'Al frente · últimos 30 días',
        ),
        children: [
          _TileGrid(
            tiles: [
              (
                fmtMinutes(s.minutes),
                tr(context, 'Total time out', 'Tiempo total'),
              ),
              (
                fmtMinutes(s.minutesWeek),
                tr(context, 'This week', 'Esta semana'),
              ),
              ('${s.sessions}', tr(context, 'Sessions', 'Sesiones')),
              (
                fmtMinutes(s.averageMinutes),
                tr(context, 'Average session', 'Sesión media'),
              ),
              (
                fmtMinutes(s.longest.inMinutes),
                tr(context, 'Longest session', 'Sesión más larga'),
              ),
              (
                '${(s.share * 100).round()}%',
                tr(context, 'Of all front time', 'Del tiempo al frente'),
              ),
              (
                '${s.daysFronted}',
                tr(context, 'Days fronted', 'Días al frente'),
              ),
              ('${s.streak}', tr(context, 'Day streak', 'Racha de días')),
            ],
          ),
          const SizedBox(height: 16),
          _SubHeader(tr(context, 'Time of day', 'Hora del día')),
          const SizedBox(height: 8),
          _Bars(
            labels: _dayPartLabels(context),
            values: s.dayParts,
            color: accent,
          ),
          const SizedBox(height: 16),
          _SubHeader(tr(context, 'Day of the week', 'Día de la semana')),
          const SizedBox(height: 8),
          _Bars(
            labels: _weekdayLabels(context),
            values: s.weekdays,
            color: accent,
          ),
        ],
      ),
      _StatsCard(
        style: st,
        title: tr(context, 'Who they front with', 'Con quién está al frente'),
        children: [
          _MeterRow(
            label: tr(context, 'On their own', 'Solo/a'),
            value: s.soloMinutes,
            max: s.minutes == 0 ? 1 : s.minutes,
            color: accent,
            trailing: fmtMinutes(s.soloMinutes),
          ),
          if (s.coFronters.isEmpty)
            _Empty(
              tr(
                context,
                'No co-fronting in the last 30 days.',
                'Sin co-frente en los últimos 30 días.',
              ),
            )
          else
            for (final (id, m) in s.coFronters.take(6))
              _MeterRow(
                label: byId[id]?.name ?? '?',
                value: m,
                max: s.minutes == 0 ? 1 : s.minutes,
                color: () {
                  final o = byId[id];
                  return o != null &&
                          o.customColorEnabled &&
                          o.customColorHex != null
                      ? AppColors.fromHex(o.customColorHex!)
                      : accent;
                }(),
                trailing: fmtMinutes(m),
              ),
        ],
      ),
      _StatsCard(
        style: st,
        title: tr(context, 'Mood · last 30 days', 'Ánimo · últimos 30 días'),
        children: [
          if (s.mood == null)
            _Empty(
              tr(
                context,
                'No check-ins from them yet.',
                'Aún no hay registros suyos.',
              ),
            )
          else ...[
            _TileGrid(
              tiles: [
                (
                  '${moodFace(s.mood!.average)} ${s.mood!.average.toStringAsFixed(1)}',
                  tr(context, 'Average mood', 'Ánimo medio'),
                ),
                ('${s.mood!.count}', tr(context, 'Check-ins', 'Registros')),
                if (s.mood!.energy != null)
                  (
                    '${s.mood!.energy!.toStringAsFixed(1)}/5',
                    tr(context, 'Energy', 'Energía'),
                  ),
                if (s.mood!.stress != null)
                  (
                    '${s.mood!.stress!.toStringAsFixed(1)}/5',
                    tr(context, 'Stress', 'Estrés'),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            _SubHeader(tr(context, 'Last 14 days', 'Últimos 14 días')),
            const SizedBox(height: 8),
            _MoodStrip(daily: s.mood!.daily, color: accent),
            if (s.moodWhileFronting != null) ...[
              const SizedBox(height: 12),
              _Line(
                icon: Icons.swap_horiz_rounded,
                text: tr(
                  context,
                  'Check-ins while fronting averaged ${s.moodWhileFronting!.average.toStringAsFixed(1)} (${s.moodWhileFronting!.count}).',
                  'Los registros al frente promediaron ${s.moodWhileFronting!.average.toStringAsFixed(1)} (${s.moodWhileFronting!.count}).',
                ),
              ),
            ],
            if (s.mood!.topEmotions.isNotEmpty) ...[
              const SizedBox(height: 12),
              _SubHeader(tr(context, 'Felt most', 'Lo que más sintió')),
              const SizedBox(height: 8),
              _Chips([
                for (final (e, n) in s.mood!.topEmotions)
                  '${emotionLabel(e)} · $n',
              ]),
            ],
          ],
        ],
      ),
    ];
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

/// One shared health check-in about a headmate, for their profile.
class _MemberHealth {
  const _MemberHealth(this.at, this.labels, this.severity);
  final DateTime at;
  final List<String> labels;
  final Severity? severity;
}

/// Shared health check-ins about [memberId] (private ones stay out).
final _memberHealthProvider = Provider.autoDispose
    .family<List<_MemberHealth>, String>((ref, memberId) {
      final recs =
          ref.watch(trackerKindProvider(TrackerKind.healthCheckin)).value ??
          const [];
      final out = <_MemberHealth>[
        for (final r in recs)
          if (r.fields['visibility'] == 'system' &&
              Attribution.of(r).subjects.contains(memberId))
            () {
              final sym = r.symptoms;
              Severity? worst;
              for (final x in sym) {
                if (x.severity != null &&
                    (worst == null || x.severity!.index > worst.index)) {
                  worst = x.severity;
                }
              }
              return _MemberHealth(r.happenedAt, [
                for (final x in sym)
                  if (x.label.trim().isNotEmpty) x.label.trim(),
              ], worst);
            }(),
      ]..sort((a, b) => b.at.compareTo(a.at));
      return out;
    });

/// Mood and health for a headmate's profile, styled like the other
/// profile sections.
class MemberMoodHealthSections extends ConsumerWidget {
  const MemberMoodHealthSections({super.key, required this.memberId});

  final String memberId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final history = ref.watch(frontHistoryProvider(30)).value ?? const [];
    final moods = ref.watch(moodEntriesProvider).value ?? const <MoodEntry>[];
    final members = ref.watch(allMembersProvider).value ?? const <Member>[];
    final me = members.where((m) => m.id == memberId).firstOrNull;
    final accent =
        me != null && me.customColorEnabled && me.customColorHex != null
        ? AppColors.fromHex(me.customColorHex!)
        : theme.colorScheme.primary;
    final now = DateTime.now();
    final s = MemberFrontStats.compute(
      memberId: memberId,
      sessions: history,
      moods: moods,
      now: now,
    );
    final mood = s.mood;
    final dayMood = [
      for (var p = 0; p < 4; p++)
        () {
          final v = [
            for (final m in moods)
              if (m.memberId == memberId &&
                  m.recordedAt.isAfter(
                    now.subtract(const Duration(days: 30)),
                  ) &&
                  dayPart(m.recordedAt) == p)
                m.mood,
          ];
          return v.isEmpty ? 0 : v.reduce((a, b) => a + b) / v.length;
        }(),
    ];
    final health = ref.watch(_memberHealthProvider(memberId));
    final recent = [
      for (final h in health)
        if (h.at.isAfter(now.subtract(const Duration(days: 90)))) h,
    ];
    final sym = <String, int>{};
    for (final h in recent) {
      for (final l in h.labels) {
        sym[l] = (sym[l] ?? 0) + 1;
      }
    }
    final topSym = sym.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    if (mood == null && health.isEmpty) return const SizedBox.shrink();
    const st = FrontStatsStyle.profile;
    final cards = <Widget>[
      if (mood != null)
        _StatsCard(
          style: st,
          icon: Icons.mood_outlined,
          title: tr(context, 'Mood · last 30 days', 'Ánimo · últimos 30 días'),
          children: [
            _TileGrid(
              tiles: [
                (
                  '${moodFace(mood.average)} ${mood.average.toStringAsFixed(1)}',
                  tr(context, 'Average mood', 'Ánimo medio'),
                ),
                ('${mood.count}', tr(context, 'Check-ins', 'Registros')),
                if (mood.energy != null)
                  (
                    '${mood.energy!.toStringAsFixed(1)}/5',
                    tr(context, 'Energy', 'Energía'),
                  ),
                if (mood.stress != null)
                  (
                    '${mood.stress!.toStringAsFixed(1)}/5',
                    tr(context, 'Stress', 'Estrés'),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            _SubHeader(tr(context, 'Last 14 days', 'Últimos 14 días')),
            const SizedBox(height: 8),
            _MoodStrip(daily: mood.daily, color: accent),
            if (dayMood.where((v) => v > 0).length >= 2) ...[
              const SizedBox(height: 16),
              _SubHeader(tr(context, 'By time of day', 'Por hora del día')),
              const SizedBox(height: 8),
              _MoodBars(
                labels: _dayPartLabels(context),
                values: [for (final v in dayMood) v.toDouble()],
                color: accent,
              ),
            ],
            if (s.moodWhileFronting != null) ...[
              const SizedBox(height: 12),
              _Line(
                icon: Icons.swap_horiz_rounded,
                text: tr(
                  context,
                  'Check-ins while fronting averaged ${s.moodWhileFronting!.average.toStringAsFixed(1)} (${s.moodWhileFronting!.count}).',
                  'Los registros al frente promediaron ${s.moodWhileFronting!.average.toStringAsFixed(1)} (${s.moodWhileFronting!.count}).',
                ),
              ),
            ],
            if (mood.topEmotions.isNotEmpty) ...[
              const SizedBox(height: 12),
              _SubHeader(tr(context, 'Felt most', 'Lo que más sintió')),
              const SizedBox(height: 8),
              _Chips([
                for (final (e, n) in mood.topEmotions)
                  '${emotionLabel(e)} · $n',
              ]),
            ],
          ],
        ),
      if (health.isNotEmpty)
        _StatsCard(
          style: st,
          icon: Icons.healing_outlined,
          title: tr(
            context,
            'Health · last 90 days',
            'Salud · últimos 90 días',
          ),
          children: [
            _TileGrid(
              tiles: [
                (
                  '${recent.length}',
                  tr(context, 'Shared check-ins', 'Registros compartidos'),
                ),
                (
                  _ago(context, health.first.at),
                  tr(context, 'Last check-in', 'Último registro'),
                ),
              ],
            ),
            if (topSym.isNotEmpty) ...[
              const SizedBox(height: 12),
              _SubHeader(tr(context, 'Most noted', 'Lo más anotado')),
              const SizedBox(height: 8),
              _Chips([for (final e in topSym.take(5)) '${e.key} · ${e.value}']),
            ],
            const SizedBox(height: 12),
            _SubHeader(tr(context, 'Recent', 'Recientes')),
            const SizedBox(height: 4),
            for (final h in health.take(3))
              _Line(
                icon: Icons.circle,
                text:
                    '${MaterialLocalizations.of(context).formatShortMonthDay(h.at)} · '
                    '${h.labels.isEmpty ? tr(context, 'Check-in', 'Registro') : h.labels.join(', ')}'
                    '${h.severity == null ? '' : ' · ${severityLabel(h.severity!, Localizations.localeOf(context).languageCode == 'es')}'}',
              ),
            const SizedBox(height: 8),
            _Note(
              tr(
                context,
                'Only check-ins shared with the system are shown here.',
                'Solo se muestran los registros compartidos con el sistema.',
              ),
            ),
          ],
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, c) in cards.indexed) EntranceFade(index: i, child: c),
      ],
    );
  }
}

/// Mood bars on a 1–5 scale.
class _MoodBars extends StatelessWidget {
  const _MoodBars({
    required this.labels,
    required this.values,
    required this.color,
  });
  final List<String> labels;
  final List<double> values;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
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
                    height: 56,
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Container(
                        height: values[i] <= 0
                            ? 4
                            : 8 + 48 * ((values[i] - 1) / 4).clamp(0, 1),
                        decoration: BoxDecoration(
                          color: values[i] <= 0
                              ? theme.colorScheme.onSurface.withValues(
                                  alpha: 0.08,
                                )
                              : color.withValues(alpha: 0.3 + 0.13 * values[i]),
                          borderRadius: BorderRadius.circular(6),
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
                    values[i] <= 0 ? '–' : values[i].toStringAsFixed(1),
                    style: theme.textTheme.labelSmall,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

List<String> _dayPartLabels(BuildContext context) => [
  tr(context, 'Night', 'Noche'),
  tr(context, 'Morning', 'Mañana'),
  tr(context, 'Afternoon', 'Tarde'),
  tr(context, 'Evening', 'Noche temprana'),
];

List<String> _weekdayLabels(BuildContext context) =>
    tr(context, 'M T W T F S S', 'L M X J V S D').split(' ');

String _ago(BuildContext context, DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 2) return tr(context, 'right now', 'ahora mismo');
  if (d.inHours < 1)
    return tr(context, '${d.inMinutes} min ago', 'hace ${d.inMinutes} min');
  if (d.inDays < 1)
    return tr(context, '${d.inHours}h ago', 'hace ${d.inHours} h');
  return tr(context, '${d.inDays} days ago', 'hace ${d.inDays} días');
}

class _StatsCard extends StatelessWidget {
  const _StatsCard({
    required this.style,
    required this.title,
    required this.children,
    this.icon,
  });

  final FrontStatsStyle style;
  final String title;
  final List<Widget> children;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (style == FrontStatsStyle.profile) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  icon ?? Icons.insights_outlined,
                  size: 18,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: PrismSectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: children,
                ),
              ),
            ),
          ],
        ),
      );
    }
    final period = style == FrontStatsStyle.period;
    return PrismSectionCard(
      margin: period
          ? const EdgeInsets.symmetric(vertical: 8)
          : EdgeInsets.zero,
      padding: period
          ? const EdgeInsets.fromLTRB(16, 12, 16, 16)
          : const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: period
                ? theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  )
                : theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
          ),
          SizedBox(height: period ? 10 : 12),
          ...children,
        ],
      ),
    );
  }
}

class _SubHeader extends StatelessWidget {
  const _SubHeader(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: Theme.of(context).textTheme.labelMedium?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    ),
  );
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Text(
      text,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
  );
}

class _Note extends StatelessWidget {
  const _Note(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: Theme.of(context).textTheme.bodySmall?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    ),
  );
}

class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
      ],
    );
  }
}

/// Two-column grid of big number + caption tiles.
class _TileGrid extends StatelessWidget {
  const _TileGrid({required this.tiles});
  final List<(String, String)> tiles;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, c) {
        final cols = c.maxWidth > 520 ? 4 : 2;
        final w = (c.maxWidth - 8 * (cols - 1)) / cols;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (value, label) in tiles)
              Container(
                width: w,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      label,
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

/// Vertical bars with labels underneath.
class _Bars extends StatelessWidget {
  const _Bars({
    required this.labels,
    required this.values,
    required this.color,
  });
  final List<String> labels;
  final List<int> values;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final max = values.fold(0, (a, b) => a > b ? a : b);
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
                      height: 62,
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(
                            begin: 0,
                            end: max == 0 ? 0 : values[i] / max,
                          ),
                          duration: const Duration(milliseconds: 500),
                          curve: Curves.easeOutCubic,
                          builder: (context, f, _) => Container(
                            height: 4 + 58 * f,
                            decoration: BoxDecoration(
                              color: color.withValues(
                                alpha: values[i] == max && max > 0 ? 0.9 : 0.45,
                              ),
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
                      values[i] == 0 ? '–' : fmtMinutes(values[i]),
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

class _MeterRow extends StatelessWidget {
  const _MeterRow({
    required this.label,
    required this.value,
    required this.max,
    required this.color,
    required this.trailing,
  });
  final String label;
  final int value;
  final int max;
  final Color color;
  final String trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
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
              const SizedBox(width: 8),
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
              tween: Tween(
                begin: 0,
                end: max <= 0 ? 0 : (value / max).clamp(0, 1),
              ),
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

class _PairRow extends StatelessWidget {
  const _PairRow({
    required this.a,
    required this.b,
    required this.ca,
    required this.cb,
    required this.minutes,
    required this.max,
  });
  final String a, b;
  final Color ca, cb;
  final int minutes, max;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget dot(Color c) => Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(color: c, shape: BoxShape.circle),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              dot(ca),
              const SizedBox(width: 4),
              dot(cb),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '$a & $b',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                fmtMinutes(minutes),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: SizedBox(
              height: 6,
              child: Row(
                children: [
                  Expanded(
                    flex: max == 0 ? 0 : (minutes * 1000 ~/ max),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: [ca, cb]),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: max == 0 ? 1 : 1000 - (minutes * 1000 ~/ max),
                    child: ColoredBox(
                      color: theme.colorScheme.onSurface.withValues(
                        alpha: 0.08,
                      ),
                    ),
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

class _MoodCompare extends StatelessWidget {
  const _MoodCompare({
    required this.left,
    required this.leftLabel,
    required this.right,
    required this.rightLabel,
  });
  final MoodSummary? left, right;
  final String leftLabel, rightLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget side(MoodSummary? m, String label) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: theme.colorScheme.onSurface.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              m == null
                  ? '–'
                  : '${moodFace(m.average)} ${m.average.toStringAsFixed(1)}',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              m == null
                  ? label
                  : '$label · ${tr(context, '${m.count} check-ins', '${m.count} registros')}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
    return Row(
      children: [
        side(left, leftLabel),
        const SizedBox(width: 8),
        side(right, rightLabel),
      ],
    );
  }
}

class _MoodStrip extends StatelessWidget {
  const _MoodStrip({required this.daily, required this.color});
  final List<double?> daily;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: 56,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final v in daily)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: v == null
                    ? Container(
                        height: 4,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.onSurface.withValues(
                            alpha: 0.08,
                          ),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      )
                    : Tooltip(
                        message: '${moodFace(v)} ${v.toStringAsFixed(1)}',
                        child: Container(
                          height: 8 + 48 * ((v - 1) / 4).clamp(0, 1),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.35 + 0.13 * v),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Chips extends StatelessWidget {
  const _Chips(this.items);
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final t in items)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(t, style: theme.textTheme.labelMedium),
          ),
      ],
    );
  }
}
