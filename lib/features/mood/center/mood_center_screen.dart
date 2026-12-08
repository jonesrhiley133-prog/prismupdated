import 'package:collection/collection.dart';
import 'package:intl/intl.dart';

import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/domain/models/mood_entry.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/mood/center/mood_center_data.dart';
import 'package:prism_plurality/features/mood/center/mood_center_history.dart';
import 'package:prism_plurality/features/mood/center/mood_center_insights.dart';
import 'package:prism_plurality/features/mood/center/mood_center_settings.dart';
import 'package:prism_plurality/features/mood/center/mood_center_spaces.dart';
import 'package:prism_plurality/features/mood/center/mood_center_state.dart';
import 'package:prism_plurality/features/mood/center/mood_center_stats.dart';
import 'package:prism_plurality/features/mood/center/mood_center_widgets.dart';
import 'package:prism_plurality/features/mood/center/mood_check_in.dart';
import 'package:prism_plurality/features/mood/data/emotion_library.dart';
import 'package:prism_plurality/features/mood/providers/emotion_providers.dart';
import 'package:prism_plurality/features/mood/providers/mood_providers.dart';
import 'package:prism_plurality/features/settings/views/feature_data_screen.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Pages of the Mood & Emotional Wellbeing Center.
enum MoodPage {
  overview('Overview', 'Resumen', Icons.dashboard_outlined),
  calendar('Calendar', 'Calendario', Icons.calendar_month_outlined),
  history('History', 'Historial', Icons.history),
  insights('Insights', 'Patrones', Icons.insights_outlined),
  headmates('Headmates', 'Headmates', Icons.diversity_3_outlined),
  library('Mood Library', 'Biblioteca', Icons.palette_outlined),
  reflections('Reflections', 'Reflexiones', Icons.edit_note),
  comfort('Comfort Space', 'Espacio de calma', Icons.spa_outlined);

  const MoodPage(this.en, this.es, this.icon);
  final String en;
  final String es;
  final IconData icon;
}

class MoodCenterScreen extends ConsumerStatefulWidget {
  const MoodCenterScreen({super.key, this.showBackButton = false, this.page});
  final bool showBackButton;
  final MoodPage? page;

  @override
  ConsumerState<MoodCenterScreen> createState() => _MoodCenterScreenState();
}

class _MoodCenterScreenState extends ConsumerState<MoodCenterScreen> {
  late MoodPage _page = widget.page ?? MoodPage.overview;

  void go(MoodPage p) => setState(() => _page = p);

  @override
  Widget build(BuildContext context) {
    final es = moodEs(context);
    final async = ref.watch(moodEntriesProvider);
    final showPrivate = ref.watch(moodShowPrivateProvider);
    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: tr(context, 'Mood', 'Ánimo'),
        showBackButton: widget.showBackButton,
        actions: [
          PrismTopBarAction(
            icon: showPrivate
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
            tooltip: showPrivate
                ? tr(context, 'Hide private', 'Ocultar privados')
                : tr(context, 'Show private', 'Mostrar privados'),
            onPressed: () =>
                ref.read(moodShowPrivateProvider.notifier).toggle(),
          ),
          PrismTopBarAction(
            icon: Icons.settings_outlined,
            tooltip: tr(context, 'Mood settings', 'Ajustes de ánimo'),
            onPressed: () => openMoodSettings(context),
          ),
          const FeatureDataAction(featureId: 'mood'),
          PrismTopBarAction(
            icon: AppIcons.add,
            tooltip: tr(context, 'Check in', 'Registrar'),
            onPressed: () => showMoodCheckIn(context),
          ),
        ],
      ),
      topBarMaxWidth: PrismTokens.contentMaxWidth,
      bodyPadding: EdgeInsets.zero,
      body: async.when(
        loading: () => const PrismLoadingState(),
        error: (e, _) => Center(child: Text('$e')),
        data: (_) => ClampedBody(
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              8,
              16,
              24 + NavBarInset.of(context),
            ),
            children: [
              SizedBox(
                height: 38,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final p in MoodPage.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: PrismChip(
                          avatar: Icon(p.icon, size: 16),
                          label: es ? p.es : p.en,
                          selected: _page == p,
                          onTap: () => go(p),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              SectionSwitcher(
                id: _page,
                child: switch (_page) {
                  MoodPage.overview => MoodOverview(onOpen: go),
                  MoodPage.calendar => const MoodCalendarPage(),
                  MoodPage.history => const MoodHistoryPage(),
                  MoodPage.insights => const MoodInsightsPage(),
                  MoodPage.headmates => const MoodHeadmatesPage(),
                  MoodPage.library => const MoodLibraryPage(),
                  MoodPage.reflections => const MoodReflectionsPage(),
                  MoodPage.comfort => const MoodComfortPage(),
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Overview ─────────────────────────────────────────────────────────────────

class MoodOverview extends ConsumerWidget {
  const MoodOverview({super.key, required this.onOpen});
  final ValueChanged<MoodPage> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(moodVisibleEntriesProvider);
    final settings = ref.watch(moodSettingsProvider);
    final hidden = ref.watch(moodHiddenCountProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final s in settings.dashboard)
          switch (s) {
            DashSection.now => _NowCard(entries: entries),
            DashSection.timeline => _TodayTimeline(entries: entries),
            DashSection.frequency => _Frequency(entries: entries),
            DashSection.patterns => _Patterns(
              entries: entries,
              onMore: () => onOpen(MoodPage.insights),
            ),
            DashSection.headmates => _HeadmatesStrip(
              entries: entries,
              onMore: () => onOpen(MoodPage.headmates),
            ),
            DashSection.recent => _Recent(
              entries: entries,
              onMore: () => onOpen(MoodPage.history),
            ),
          },
        if (hidden > 0)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              tr(
                context,
                '$hidden private check-ins are hidden. Tap the eye above to show them.',
                '$hidden registros privados ocultos. Toca el ojo de arriba para verlos.',
              ),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }
}

String _ago(BuildContext context, DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return tr(context, 'just now', 'ahora');
  if (d.inMinutes < 60)
    return tr(context, '${d.inMinutes} min ago', 'hace ${d.inMinutes} min');
  if (d.inHours < 24)
    return tr(context, '${d.inHours} h ago', 'hace ${d.inHours} h');
  return DateFormat('EEE d MMM').format(t.toLocal());
}

class _NowCard extends ConsumerWidget {
  const _NowCard({required this.entries});
  final List<MoodEntry> entries;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final es = moodEs(context);
    final meta = ref.watch(moodMetaProvider);
    final settings = ref.watch(moodSettingsProvider);
    final latest = entries.firstOrNull;
    final p = latest == null ? null : primaryEmotion(latest, meta[latest.id]);
    final favs = ref.watch(favoriteEmotionsProvider).value ?? const [];
    final recent = ref.watch(recentEmotionsProvider);
    final quick = <String>{
      ...favs,
      ...recent,
      'happy',
      'calm',
      'okay',
      'tired',
      'sad',
      'worried',
      'frustrated',
      'numb',
    }.take(8).toList();
    final streak = settings.streaks ? currentStreak(entries) : 0;
    final color = p == null
        ? theme.colorScheme.primary
        : watchMoodColor(ref, p);
    return MoodCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: p == null
                    ? Icon(Icons.favorite_outline, color: color, size: 28)
                    : MoodGlyph(p, size: 40),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      latest == null
                          ? tr(
                              context,
                              'How are you feeling?',
                              '¿Cómo te sientes?',
                            )
                          : tr(context, 'Last check-in', 'Último registro'),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      p == null
                          ? (latest == null
                                ? tr(context, 'Nothing logged yet', 'Aún nada')
                                : tr(context, 'Check-in', 'Registro'))
                          : emotionLabel(p),
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (latest != null)
                      Row(
                        children: [
                          Text(
                            _ago(context, latest.recordedAt),
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: MoodMemberTag(
                              entryMembers(latest, meta[latest.id]).firstOrNull,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            tr(context, 'Quick check-in', 'Registro rápido'),
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final k in quick)
                Tooltip(
                  message: emotionLabel(k),
                  child: InkResponse(
                    radius: 28,
                    onTap: () => showMoodCheckIn(context, emotion: k),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: watchMoodColor(
                              ref,
                              k,
                            ).withValues(alpha: 0.14),
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: MoodGlyph(k, size: 28),
                        ),
                        const SizedBox(height: 4),
                        SizedBox(
                          width: 58,
                          child: Text(
                            emotionLabel(k),
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          PrismButton(
            label: tr(context, 'Full check-in', 'Registro completo'),
            icon: Icons.tune,
            tone: PrismButtonTone.filled,
            expanded: true,
            onPressed: () => showMoodCheckIn(context),
          ),
          if (streak > 1) ...[
            const SizedBox(height: 10),
            Text(
              es
                  ? '$streak días seguidos registrando. Sin presión: cada registro cuenta.'
                  : '$streak days of check-ins in a row. No pressure: every check-in counts.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TodayTimeline extends ConsumerWidget {
  const _TodayTimeline({required this.entries});
  final List<MoodEntry> entries;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final meta = ref.watch(moodMetaProvider);
    final today = dayTimeline(entries, DateTime.now());
    return MoodCard(
      title: tr(context, 'Today’s timeline', 'Línea de hoy'),
      subtitle: today.isEmpty
          ? tr(
              context,
              'Check-ins you make today show up here, in order.',
              'Los registros de hoy aparecen aquí, en orden.',
            )
          : null,
      child: today.isEmpty
          ? const SizedBox(height: 4)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 70,
                  child: LayoutBuilder(
                    builder: (context, c) {
                      final w = c.maxWidth;
                      double x(DateTime t) {
                        final l = t.toLocal();
                        return (l.hour * 60 + l.minute) / 1440 * (w - 28) + 14;
                      }

                      return Stack(
                        children: [
                          Positioned(
                            left: 0,
                            right: 0,
                            top: 44,
                            child: Container(
                              height: 4,
                              decoration: BoxDecoration(
                                color: theme.colorScheme.onSurface.withValues(
                                  alpha: 0.08,
                                ),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                          for (final e in today)
                            if (primaryEmotion(e, meta[e.id]) case final p?)
                              Positioned(
                                left: x(e.recordedAt) - 14,
                                top: 4,
                                child: Column(
                                  children: [
                                    MoodGlyph(p, size: 28),
                                    const SizedBox(height: 6),
                                    Container(
                                      width: 10,
                                      height: 10,
                                      decoration: BoxDecoration(
                                        color: watchMoodColor(ref, p),
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                        ],
                      );
                    },
                  ),
                ),
                Row(
                  children: [
                    for (final h in const ['00', '06', '12', '18', '24'])
                      Expanded(
                        child: Text(
                          h,
                          textAlign: h == '00'
                              ? TextAlign.left
                              : (h == '24'
                                    ? TextAlign.right
                                    : TextAlign.center),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                for (final e in today.reversed)
                  MoodEntryCard(
                    entry: e,
                    onTap: () => showMoodCheckIn(context, editing: e),
                  ),
              ],
            ),
    );
  }
}

class _Frequency extends ConsumerStatefulWidget {
  const _Frequency({required this.entries});
  final List<MoodEntry> entries;

  @override
  ConsumerState<_Frequency> createState() => _FrequencyState();
}

class _FrequencyState extends ConsumerState<_Frequency> {
  int _days = 30;
  bool _groups = true;

  @override
  Widget build(BuildContext context) {
    final es = moodEs(context);
    final settings = ref.watch(moodSettingsProvider);
    final groups = ref.watch(customMoodGroupsProvider);
    final list = since(
      widget.entries,
      DateTime.now().subtract(Duration(days: _days)),
    );
    final items = _groups
        ? [
            for (final (g, n) in groupFrequency(list, customGroups: groups))
              (
                Text(g.emoji, style: const TextStyle(fontSize: 18)),
                settings.groupLabel(g, es),
                n,
                settings.groupColor(g),
              ),
          ]
        : [
            for (final (k, n) in emotionFrequency(list))
              (
                MoodGlyph(k, size: 22) as Widget,
                emotionLabel(k),
                n,
                watchMoodColor(ref, k),
              ),
          ];
    return MoodCard(
      title: tr(context, 'Mood frequency', 'Frecuencia'),
      trailing: PrismSelect<int>.compact(
        value: _days,
        items: [
          for (final d in const [7, 30, 90, 365])
            PrismSelectItem(value: d, label: es ? '$d días' : '$d days'),
        ],
        onChanged: (v) => setState(() => _days = v ?? _days),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PrismSegmentedControl<bool>(
            segments: [
              PrismSegment(value: true, label: es ? 'Grupos' : 'Groups'),
              PrismSegment(value: false, label: es ? 'Emociones' : 'Emotions'),
            ],
            selected: _groups,
            onChanged: (v) => setState(() => _groups = v),
          ),
          const SizedBox(height: 10),
          if (items.isEmpty)
            Text(
              tr(
                context,
                'Nothing logged in this range.',
                'Nada en este periodo.',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            )
          else
            MoodBars(items: items, max: 7),
        ],
      ),
    );
  }
}

class _Patterns extends ConsumerWidget {
  const _Patterns({required this.entries, required this.onMore});
  final List<MoodEntry> entries;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final es = moodEs(context);
    final settings = ref.watch(moodSettingsProvider);
    final groups = ref.watch(customMoodGroupsProvider);
    final recent = since(
      entries,
      DateTime.now().subtract(const Duration(days: 30)),
    );
    final lines = observations(
      recent,
      ref.watch(moodMetaProvider),
      es: es,
      settings: settings,
      customGroups: groups,
      influences: ref.watch(moodInfluencesProvider(es)),
    ).take(3).toList();
    return MoodCard(
      title: tr(context, 'Recent patterns', 'Patrones recientes'),
      trailing: PrismButton(
        label: tr(context, 'More', 'Más'),
        density: PrismControlDensity.compact,
        onPressed: onMore,
      ),
      child: lines.isEmpty
          ? Text(
              tr(
                context,
                'After a few more check-ins, gentle observations will appear here.',
                'Tras unos cuantos registros más, aparecerán observaciones aquí.',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            )
          : Column(children: [for (final l in lines) ObservationRow(l)]),
    );
  }
}

class _HeadmatesStrip extends ConsumerWidget {
  const _HeadmatesStrip({required this.entries, required this.onMore});
  final List<MoodEntry> entries;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final meta = ref.watch(moodMetaProvider);
    final members = ref.watch(allMembersProvider).value ?? const [];
    final week = since(
      entries,
      DateTime.now().subtract(const Duration(days: 7)),
    );
    final per = perMember(week, meta)..remove(null);
    if (per.isEmpty) return const SizedBox.shrink();
    final rows = per.entries.toList()
      ..sort((a, b) => b.value.$1.compareTo(a.value.$1));
    return MoodCard(
      title: tr(context, 'Headmates this week', 'Headmates esta semana'),
      trailing: PrismButton(
        label: tr(context, 'All', 'Todos'),
        density: PrismControlDensity.compact,
        onPressed: onMore,
      ),
      child: SizedBox(
        height: 96,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            for (final r in rows)
              if (members.firstWhereOrNull((m) => m.id == r.key) != null)
                Padding(
                  padding: const EdgeInsets.only(right: 14),
                  child: SizedBox(
                    width: 72,
                    child: Column(
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            MoodHeadmateAvatar(r.key, size: 48),
                            if (r.value.$2.firstOrNull case final k?)
                              Positioned(
                                right: -6,
                                bottom: -4,
                                child: MoodGlyph(k, size: 22),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          members
                              .firstWhere((m) => m.id == r.key)
                              .effectiveName(
                                preferDisplayName: ref.watch(
                                  memberNamePreferDisplayProvider,
                                ),
                              ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelMedium,
                        ),
                        Text(
                          '${r.value.$1}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class _Recent extends StatelessWidget {
  const _Recent({required this.entries, required this.onMore});
  final List<MoodEntry> entries;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return MoodCard(
        child: EmptyState(
          icon: const Icon(Icons.favorite_outline),
          title: tr(context, 'No check-ins yet', 'Aún no hay registros'),
          subtitle: tr(
            context,
            'Log how you’re feeling whenever you like. There’s no right amount.',
            'Registra cómo te sientes cuando quieras. No hay una cantidad correcta.',
          ),
        ),
      );
    }
    final today = DateUtils.dateOnly(DateTime.now());
    final earlier = [
      for (final e in entries)
        if (DateUtils.dateOnly(e.recordedAt.toLocal()) != today) e,
    ];
    if (earlier.isEmpty) return const SizedBox.shrink();
    return MoodCard(
      title: tr(context, 'Earlier check-ins', 'Registros anteriores'),
      trailing: PrismButton(
        label: tr(context, 'History', 'Historial'),
        density: PrismControlDensity.compact,
        onPressed: onMore,
      ),
      child: Column(
        children: [
          for (final e in earlier.take(4))
            MoodEntryCard(
              entry: e,
              showDate: true,
              onTap: () => showMoodCheckIn(context, editing: e),
            ),
        ],
      ),
    );
  }
}
