
import 'package:prism_plurality/shared/widgets/tab_scroll_reset.dart';
import 'package:collection/collection.dart';
import 'package:intl/intl.dart';

import 'package:prism_plurality/domain/models/mood_entry.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/mood/center/mood_center_data.dart';
import 'package:prism_plurality/features/mood/center/mood_center_history.dart';
import 'package:prism_plurality/features/mood/center/mood_center_parts.dart';
import 'package:prism_plurality/features/mood/center/mood_center_insights.dart';
import 'package:prism_plurality/features/mood/center/mood_center_settings.dart';
import 'package:prism_plurality/features/mood/center/mood_center_spaces.dart';
import 'package:prism_plurality/features/mood/center/mood_center_state.dart';
import 'package:prism_plurality/features/mood/center/mood_center_stats.dart';
import 'package:prism_plurality/features/mood/center/mood_center_widgets.dart';
import 'package:prism_plurality/features/mood/center/mood_check_in.dart';
import 'package:prism_plurality/features/mood/data/emotion_library.dart';
import 'package:prism_plurality/features/mood/providers/mood_providers.dart';
import 'package:prism_plurality/features/settings/views/feature_data_screen.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Pages of the Mood Center. The first five are the tabs; the rest open
/// from the pages menu in the top bar.
enum MoodPage {
  overview('Overview', 'Resumen', Icons.dashboard_outlined),
  log('Log Mood', 'Registrar', Icons.add_reaction_outlined),
  insights('Insights', 'Patrones', Icons.insights_outlined),
  calendar('Calendar', 'Calendario', Icons.calendar_month_outlined),
  history('History', 'Historial', Icons.history),
  headmates('Headmates', 'Headmates', Icons.diversity_3_outlined),
  library('Mood Library', 'Biblioteca', Icons.palette_outlined),
  reflections('Reflections', 'Reflexiones', Icons.edit_note),
  comfort('Comfort Space', 'Espacio de calma', Icons.spa_outlined);

  const MoodPage(this.en, this.es, this.icon);
  final String en;
  final String es;
  final IconData icon;
  bool get isTab => index < 5;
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

  Future<void> _pagesMenu() async {
    final es = moodEs(context);
    final showPrivate = ref.read(moodShowPrivateProvider);
    await PrismSheet.show<void>(
      context: context,
      title: tr(context, 'More', 'Más'),
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final p in MoodPage.values.where((p) => !p.isTab))
            PrismListRow(
              leading: Icon(p.icon),
              title: Text(es ? p.es : p.en),
              showChevron: true,
              onTap: () {
                Navigator.of(ctx).pop();
                go(p);
              },
            ),
          PrismListRow(
            leading: Icon(showPrivate ? Icons.visibility_off_outlined : Icons.visibility_outlined),
            title: Text(
              showPrivate
                  ? tr(ctx, 'Hide private check-ins', 'Ocultar registros privados')
                  : tr(ctx, 'Show private check-ins', 'Mostrar registros privados'),
            ),
            onTap: () {
              ref.read(moodShowPrivateProvider.notifier).toggle();
              Navigator.of(ctx).pop();
            },
          ),
          PrismListRow(
            leading: const Icon(Icons.settings_outlined),
            title: Text(tr(ctx, 'Mood settings', 'Ajustes de ánimo')),
            showChevron: true,
            onTap: () {
              Navigator.of(ctx).pop();
              openMoodSettings(context);
            },
          ),
          PrismListRow(
            leading: const Icon(Icons.storage_outlined),
            title: Text(tr(ctx, 'Data management', 'Gestión de datos')),
            showChevron: true,
            onTap: () {
              Navigator.of(ctx).pop();
              openFeatureData(context, 'mood');
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final es = moodEs(context);
    final theme = Theme.of(context);
    final async = ref.watch(moodEntriesProvider);
    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: tr(context, 'Mood', 'Ánimo'),
        subtitle: tr(
          context,
          'Track your emotions, patterns, and what affects you.',
          'Registra tus emociones, patrones y lo que te afecta.',
        ),
        showBackButton: widget.showBackButton,
        actions: [
          PrismTopBarAction(
            icon: Icons.layers_outlined,
            tooltip: tr(context, 'More pages', 'Más páginas'),
            onPressed: _pagesMenu,
          ),
          PrismTopBarAction(
            icon: Icons.bar_chart_rounded,
            tooltip: tr(context, 'Insights', 'Patrones'),
            onPressed: () => go(MoodPage.insights),
          ),
          PrismTopBarAction(
            icon: Icons.add,
            tooltip: tr(context, 'Log mood', 'Registrar ánimo'),
            onPressed: () => showMoodCheckIn(context),
          ),
        ],
      ),
      topBarMaxWidth: PrismTokens.contentMaxWidth,
      bodyPadding: EdgeInsets.zero,
      body: TabScrollReset(
        id: _page,
        child: async.when(
        loading: () => const PrismLoadingState(),
        error: (e, _) => Center(child: Text('$e')),
        data: (_) => ClampedBody(
          child: ListView(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + NavBarInset.of(context)),
            children: [
              if (_page.isTab)
                PrismSegmentedControl<MoodPage>(
                  segments: [
                    for (final p in MoodPage.values.where((p) => p.isTab))
                      PrismSegment(value: p, label: es ? p.es : p.en),
                  ],
                  selected: _page,
                  onChanged: go,
                )
              else
                Row(
                  children: [
                    PrismIconButton(
                      icon: Icons.arrow_back,
                      tooltip: tr(context, 'Back to Overview', 'Volver al resumen'),
                      onPressed: () => go(MoodPage.overview),
                    ),
                    const SizedBox(width: 8),
                    Icon(_page.icon, size: 20, color: theme.colorScheme.primary),
                    const SizedBox(width: 8),
                    Text(es ? _page.es : _page.en, style: theme.textTheme.titleMedium),
                  ],
                ),
              const SizedBox(height: 16),
              SectionSwitcher(
                id: _page,
                child: switch (_page) {
                  MoodPage.overview => MoodOverview(onOpen: go),
                  MoodPage.log => const MoodCheckInSheet(embedded: true),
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
      ),
    );
  }
}

// ── Overview ─────────────────────────────────────────────────────────────────

enum _Range { today, d7, d30, d90, d365, custom }

class MoodOverview extends ConsumerStatefulWidget {
  const MoodOverview({super.key, required this.onOpen});
  final ValueChanged<MoodPage> onOpen;

  @override
  ConsumerState<MoodOverview> createState() => _MoodOverviewState();
}

class _MoodOverviewState extends ConsumerState<MoodOverview> {
  int? _level;
  _Range _range = _Range.d30;
  DateTimeRange? _custom;
  bool _bars = false;

  (DateTime, DateTime) get _window {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final end = today.add(const Duration(days: 1));
    return switch (_range) {
      _Range.today => (today, end),
      _Range.d7 => (today.subtract(const Duration(days: 6)), end),
      _Range.d30 => (today.subtract(const Duration(days: 29)), end),
      _Range.d90 => (today.subtract(const Duration(days: 89)), end),
      _Range.d365 => (today.subtract(const Duration(days: 364)), end),
      _Range.custom => (
        _custom?.start ?? today.subtract(const Duration(days: 29)),
        (_custom?.end ?? today).add(const Duration(days: 1)),
      ),
    };
  }

  List<MoodEntry> _in(List<MoodEntry> all, DateTime a, DateTime b) => [
    for (final e in all)
      if (!e.recordedAt.toLocal().isBefore(a) && e.recordedAt.toLocal().isBefore(b)) e,
  ];

  Future<void> _quickLog() async {
    if (_level == null) {
      await showMoodCheckIn(context, focus: LogSection.feelings);
      return;
    }
    final settings = ref.read(moodSettingsProvider);
    final fronter = settings.autoFronter ? ref.read(currentFronterProvider).value?.id : null;
    final id = await ref
        .read(moodCenterActionsProvider)
        .save(
          MoodDraft(
            level: _level,
            members: [?fronter],
            attribution: fronter == null ? MoodAttribution.unattributed : MoodAttribution.individual,
            at: DateTime.now(),
          ),
        );
    if (!mounted) return;
    final l = moodLevel(_level!);
    PrismToast.show(
      context,
      message: id == null
          ? tr(context, 'Couldn’t save that.', 'No se pudo guardar.')
          : tr(context, 'Logged ${l.en} ${l.emoji}', 'Registrado: ${l.es} ${l.emoji}'),
    );
    if (id != null) setState(() => _level = null);
  }

  Future<void> _pickCustom() async {
    final now = DateTime.now();
    final start = await showPrismDatePicker(
      context: context,
      initialDate: _custom?.start ?? now.subtract(const Duration(days: 29)),
    );
    if (start == null || !mounted) return;
    final end = await showPrismDatePicker(context: context, initialDate: _custom?.end ?? now);
    if (end == null || !mounted) return;
    setState(() {
      _custom = end.isBefore(start)
          ? DateTimeRange(start: end, end: start)
          : DateTimeRange(start: start, end: end);
      _range = _Range.custom;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final es = moodEs(context);
    final all = ref.watch(moodVisibleEntriesProvider);
    final meta = ref.watch(moodMetaProvider);
    final (from, to) = _window;
    final list = _in(all, from, to);
    final span = to.difference(from);
    final prev = _in(all, from.subtract(span), from);
    final avg = list.isEmpty ? null : list.map((e) => e.mood).sum / list.length;
    final prevAvg = prev.isEmpty ? null : prev.map((e) => e.mood).sum / prev.length;
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);

    Widget sectionTitle(String t, {Widget? trailing}) => Row(
      children: [
        Expanded(
          child: Text(t, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
        ),
        ?trailing,
      ],
    );

    Widget link(String t, VoidCallback onTap) => InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(t, style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.primary)),
            Icon(Icons.chevron_right, size: 18, color: theme.colorScheme.primary),
          ],
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // How are you feeling.
        MoodPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              sectionTitle(
                tr(context, 'How are you feeling right now?', '¿Cómo te sientes ahora?'),
                trailing: MoodPill(
                  dense: true,
                  leading: const Icon(Icons.bolt, size: 16),
                  label: tr(context, 'Quick Log', 'Rápido'),
                  onTap: _quickLog,
                ),
              ),
              const SizedBox(height: 16),
              MoodFaceRow(selected: _level, onTap: (v) => setState(() => _level = _level == v ? null : v)),
              const SizedBox(height: 14),
              Divider(height: 1, color: theme.colorScheme.onSurface.withValues(alpha: 0.08)),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      tr(context, 'Or choose a specific emotion…', 'O elige una emoción concreta…'),
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                  link(tr(context, 'View All', 'Ver todo'), () => widget.onOpen(MoodPage.library)),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  for (final e in quickEmotionIcons.entries)
                    MoodPill(
                      leading: Text(e.value, style: const TextStyle(fontSize: 16)),
                      label: emotionLabel(e.key),
                      onTap: () => showMoodCheckIn(context, emotion: e.key, level: _level),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Log details.
        MoodPanel(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.fact_check_outlined, size: 20, color: theme.colorScheme.primary),
                  const SizedBox(width: 8),
                  Text(tr(context, 'Log Details', 'Detalles'), style: theme.textTheme.titleSmall),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  for (final (icon, en, sp, section) in const [
                    (Icons.note_alt_outlined, 'Add Note', 'Nota', LogSection.note),
                    (Icons.bolt_outlined, 'Triggers', 'Causas', LogSection.influences),
                    (Icons.bar_chart_rounded, 'Intensity', 'Intensidad', LogSection.scales),
                    (Icons.place_outlined, 'Location', 'Lugar', LogSection.influences),
                    (Icons.directions_run, 'Activity', 'Actividad', LogSection.influences),
                    (Icons.groups_outlined, 'People', 'Gente', LogSection.influences),
                    (Icons.person_outline, 'Front', 'Frente', LogSection.who),
                  ])
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: _DetailTile(
                          icon: icon,
                          label: es ? sp : en,
                          onTap: () => showMoodCheckIn(context, level: _level, focus: section),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Range.
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (r, en, sp) in const [
                (_Range.today, 'Today', 'Hoy'),
                (_Range.d7, '7 days', '7 días'),
                (_Range.d30, '30 days', '30 días'),
                (_Range.d90, '90 days', '90 días'),
                (_Range.d365, '365 days', '365 días'),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: MoodPill(
                    label: es ? sp : en,
                    selected: _range == r,
                    onTap: () => setState(() => _range = r),
                  ),
                ),
              MoodPill(
                label: _range == _Range.custom && _custom != null
                    ? '${DateFormat('d MMM').format(_custom!.start)} – ${DateFormat('d MMM').format(_custom!.end)}'
                    : tr(context, 'Custom', 'Personalizado'),
                trailing: const Icon(Icons.calendar_month_outlined, size: 16),
                selected: _range == _Range.custom,
                onTap: _pickCustom,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Stats.
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: MoodStatCard(
                  lead: Text(
                    avg == null ? '😶' : moodLevel(levelForLegacy(avg.round())).emoji,
                    style: const TextStyle(fontSize: 22),
                  ),
                  value: avg == null ? '–' : avg.toStringAsFixed(1),
                  label: tr(context, 'Average mood', 'Ánimo medio'),
                  delta: avg != null && prevAvg != null ? avg - prevAvg : null,
                  decimals: 1,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: MoodStatCard(
                  lead: Icon(Icons.bar_chart_rounded, color: theme.colorScheme.primary, size: 24),
                  value: '${list.length}',
                  label: tr(context, 'Check-ins', 'Registros'),
                  delta: (list.length - prev.length).toDouble(),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: MoodStatCard(
                  lead: const Text('🔥', style: TextStyle(fontSize: 22)),
                  value: '${currentStreak(all)}',
                  label: tr(context, 'Day streak', 'Racha'),
                  note: '${tr(context, 'Best', 'Mejor')}: ${bestStreak(all)}',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Mood over time.
        MoodPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              sectionTitle(
                tr(context, 'Mood over time', 'Ánimo en el tiempo'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 104,
                      child: PrismSelect<bool>.compact(
                        value: _bars,
                        items: [
                          PrismSelectItem(value: false, label: tr(context, 'Line', 'Línea')),
                          PrismSelectItem(value: true, label: tr(context, 'Bar', 'Barras')),
                        ],
                        onChanged: (v) => setState(() => _bars = v ?? _bars),
                      ),
                    ),
                    const SizedBox(width: 8),
                    PrismIconButton(
                      icon: Icons.open_in_full,
                      size: 36,
                      iconSize: 18,
                      tooltip: tr(context, 'Full screen', 'Pantalla completa'),
                      onPressed: () => PrismSheet.showFullScreen<void>(
                        context: context,
                        builder: (ctx, _) => SafeArea(
                          child: Column(
                            children: [
                              PrismSheetTopBar(title: tr(ctx, 'Mood over time', 'Ánimo en el tiempo')),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(12, 8, 16, 24),
                                  child: MoodTimeChart(
                                    entries: list,
                                    meta: meta,
                                    from: from,
                                    to: to,
                                    bars: _bars,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 220,
                child: list.isEmpty
                    ? Center(
                        child: Text(
                          tr(
                            context,
                            'No check-ins in this range yet.',
                            'Aún no hay registros en este periodo.',
                          ),
                          style: muted,
                        ),
                      )
                    : MoodTimeChart(entries: list, meta: meta, from: from, to: to, bars: _bars),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Distribution + top emotions.
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: MoodDistributionCard(entries: list, meta: meta),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _TopEmotions(entries: list, onAll: () => widget.onOpen(MoodPage.insights), link: link),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Recent check-ins.
        MoodPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              sectionTitle(
                tr(context, 'Recent check-ins', 'Registros recientes'),
                trailing: link(
                  tr(context, 'View History', 'Ver historial'),
                  () => widget.onOpen(MoodPage.history),
                ),
              ),
              const SizedBox(height: 12),
              if (all.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    tr(
                      context,
                      'Nothing logged yet. Tap a face above to start.',
                      'Aún nada. Toca una cara arriba para empezar.',
                    ),
                    style: muted,
                    textAlign: TextAlign.center,
                  ),
                ),
              for (final e in all.take(5)) MoodCheckInRow(entry: e),
            ],
          ),
        ),
        if (ref.watch(moodHiddenCountProvider) case final n when n > 0)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              tr(
                context,
                '$n private check-ins are hidden. Show them from the pages menu at the top.',
                '$n registros privados ocultos. Muéstralos desde el menú de páginas de arriba.',
              ),
              textAlign: TextAlign.center,
              style: muted,
            ),
          ),
      ],
    );
  }
}

class _DetailTile extends StatelessWidget {
  const _DetailTile({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: theme.colorScheme.onSurface.withValues(alpha: 0.04),
            border: Border.all(color: theme.colorScheme.onSurface.withValues(alpha: 0.14)),
          ),
          child: Column(
            children: [
              Icon(icon, size: 22),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(label, maxLines: 1, style: theme.textTheme.labelSmall),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopEmotions extends ConsumerWidget {
  const _TopEmotions({required this.entries, required this.onAll, required this.link});
  final List<MoodEntry> entries;
  final VoidCallback onAll;
  final Widget Function(String, VoidCallback) link;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final top = emotionFrequency(entries).take(5).toList();
    return MoodPanel(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  tr(context, 'Top emotions', 'Más frecuentes'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              link(tr(context, 'View All', 'Ver todo'), onAll),
            ],
          ),
          const SizedBox(height: 8),
          if (top.isEmpty)
            Text(
              tr(context, 'No emotions logged yet.', 'Aún no hay emociones.'),
              style: theme.textTheme.bodySmall,
            ),
          for (final (k, n) in top)
            Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                color: theme.colorScheme.onSurface.withValues(alpha: 0.04),
                border: Border.all(color: theme.colorScheme.onSurface.withValues(alpha: 0.12)),
              ),
              child: Row(
                children: [
                  quickEmotionIcons[k] != null
                      ? Text(quickEmotionIcons[k]!, style: const TextStyle(fontSize: 14))
                      : MoodGlyph(k, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      emotionLabel(k),
                      style: theme.textTheme.labelMedium,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text('${n}x', style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
