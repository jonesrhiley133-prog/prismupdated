import 'package:flutter/material.dart';
import 'package:prism_plurality/shared/widgets/prism_page_scaffold.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:prism_plurality/features/settings/views/feature_data_screen.dart';
import 'package:prism_plurality/core/router/app_routes.dart';
import 'package:prism_plurality/domain/models/fronting_session.dart';
import 'package:prism_plurality/features/fronting/views/session_detail_screen.dart';
import 'package:prism_plurality/shared/widgets/adaptive_detail_surface.dart';
import 'package:prism_plurality/features/fronting/providers/sleep_providers.dart';
import 'package:prism_plurality/features/fronting/utils/session_day_grouping.dart';
import 'package:prism_plurality/features/fronting/views/start_sleep_sheet.dart';
import 'package:prism_plurality/features/fronting/widgets/sleep_mode_card.dart';
import 'package:prism_plurality/features/fronting/widgets/sleep_fronting_info_banner.dart';
import 'package:prism_plurality/features/fronting/widgets/sleep_recovery_sheet.dart';
import 'package:prism_plurality/features/fronting/widgets/sleep_session_row.dart';
import 'package:prism_plurality/features/fronting/views/sleep_overview.dart';
import 'package:prism_plurality/features/fronting/views/sleep_calendar.dart';
import 'package:prism_plurality/shared/widgets/section_switcher.dart';
import 'package:prism_plurality/features/settings/views/sleep_feature_settings_screen.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/theme/app_icons.dart';
import 'package:prism_plurality/shared/utils/haptics.dart';
import 'package:prism_plurality/shared/widgets/app_shell.dart';
import 'package:prism_plurality/shared/widgets/clamped_body.dart';
import 'package:prism_plurality/shared/widgets/empty_state.dart';
import 'package:prism_plurality/shared/widgets/prism_dialog.dart';
import 'package:prism_plurality/shared/widgets/prism_loading_state.dart';
import 'package:prism_plurality/shared/widgets/prism_section_card.dart';
import 'package:prism_plurality/shared/widgets/prism_sheet.dart';
import 'package:prism_plurality/shared/widgets/info_banner.dart';
import 'package:prism_plurality/shared/widgets/prism_top_bar.dart';
import 'package:prism_plurality/shared/widgets/prism_top_bar_action.dart';
import 'package:prism_plurality/shared/widgets/sliver_pinned_top_bar.dart';
import 'package:prism_plurality/shared/l10n/tr.dart';
import 'package:prism_plurality/shared/widgets/prism_chip.dart';
import 'package:prism_plurality/shared/widgets/prism_button.dart';

class SleepScreen extends ConsumerStatefulWidget {
  const SleepScreen({super.key, this.showBackButton = true});

  final bool showBackButton;

  @override
  ConsumerState<SleepScreen> createState() => _SleepScreenState();
}

class _SleepScreenState extends ConsumerState<SleepScreen> {
  final _scrollController = ScrollController();

  /// Session-local hide for the recovery banner. Recovering clears the
  /// underlying count (so the banner self-dismisses); this lets a user who
  /// doesn't want to recover tuck it away for the current visit.
  bool _recoveryBannerDismissed = false;

  /// Overview (dashboard), Calendar (which nights were logged) or History
  /// (every night, newest first).
  String _view = 'overview';
  bool get _history => _view == 'history';

  void _show(String view) {
    if (_view == view) return;
    setState(() => _view = view);
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
  }

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_history || !_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels < pos.maxScrollExtent - 300) return;

    final history = ref.read(sleepHistoryProvider);
    if (history.isLoading) return;
    final loaded = history.value?.length ?? 0;
    final currentLimit = ref.read(sleepHistoryLimitProvider);
    if (loaded >= currentLimit) {
      ref.read(sleepHistoryLimitProvider.notifier).loadMore();
    }
  }

  void _openAddSheet({DateTime? night}) {
    PrismSheet.showFullScreen(
      context: context,
      useRootNavigator: true,
      builder: (ctx, sc) => StartSleepSheet(scrollController: sc, night: night),
    );
  }

  void _openSettings() {
    context.push(
      AppRoutePaths.settingsFeaturesSleep,
      extra: const SleepFeatureSettingsArgs(fromSleepView: true),
    );
  }

  Future<void> _openRecoverySheet() async {
    await SleepRecoverySheet.show(context);
  }

  void _openSessionDetail(FrontingSession session) {
    showAdaptiveDetailSurface<void>(
      context: context,
      builder: (_) => SessionDetailScreen(sessionId: session.id),
      route: (context) => context.push(AppRoutePaths.sleepSession(session.id)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final activeSleep = ref.watch(activeSleepSessionProvider).value;
    final sessionsAsync = ref.watch(sleepHistoryProvider);
    final statsAsync = ref.watch(sleepStatsProvider);
    final recoverableCount = ref
        .watch(deletedSleepSessionCountProvider)
        .maybeWhen(data: (c) => c, orElse: () => 0);
    final showRecoveryBanner =
        recoverableCount > 0 && !_recoveryBannerDismissed;

    return LookBackdrop(
      builder: (bg) => Scaffold(
        backgroundColor: bg ?? Theme.of(context).scaffoldBackgroundColor,
        body: ClampedBody(
          child: CustomScrollView(
            controller: _scrollController,
            slivers: [
              SliverPinnedTopBar(
                child: PrismTopBar(
                  title: l10n.sleepScreenTitle,
                  showBackButton: widget.showBackButton,
                  actions: [
                    FeatureDataAction(featureId: 'sleep'),
                    PrismTopBarAction(
                      icon: AppIcons.navSettings,
                      tooltip: l10n.sleepScreenSettingsTooltip,
                      onPressed: _openSettings,
                    ),
                    PrismTopBarAction(
                      icon: AppIcons.add,
                      tooltip: l10n.sleepScreenAddTooltip,
                      onPressed: _openAddSheet,
                    ),
                  ],
                ),
              ),

              SliverToBoxAdapter(
                child: SleepFrontingInfoBanner(onOpenSettings: _openSettings),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                  child: _SleepSections(
                    view: _view,
                    onOverview: () => _show('overview'),
                    onCalendar: () => _show('calendar'),
                    onHistory: () => _show('history'),
                    onLog: _openAddSheet,
                    onAnalysis: () => context.push(AppRoutePaths.sleepLog),
                  ),
                ),
              ),
              if (showRecoveryBanner)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    child: InfoBanner(
                      icon: AppIcons.history,
                      iconColor: Theme.of(context).colorScheme.primary,
                      title: l10n.featureSleepRecoveryBannerTitle,
                      message: l10n.featureSleepRecoveryBannerBody(
                        recoverableCount,
                      ),
                      buttonText: l10n.featureSleepRecoveryBannerAction,
                      onButtonPressed: _openRecoverySheet,
                      onDismiss: () =>
                          setState(() => _recoveryBannerDismissed = true),
                      dismissLabel: l10n.dismiss,
                      dismissTooltip: l10n.dismiss,
                      actionsBelow: true,
                    ),
                  ),
                ),

              if (activeSleep != null)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
                    child: SleepModeCard(),
                  ),
                ),

              ..._buildBody(
                l10n: l10n,
                sessionsAsync: sessionsAsync,
                statsAsync: statsAsync,
              ),

              SliverPadding(
                padding: EdgeInsets.only(bottom: NavBarInset.of(context)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildBody({
    required dynamic l10n,
    required AsyncValue<List<FrontingSession>> sessionsAsync,
    required AsyncValue<dynamic> statsAsync,
  }) {
    return sessionsAsync.when(
      skipLoadingOnReload: true,
      loading: () => const [
        _SleepStateSliver(child: Center(child: PrismLoadingState())),
      ],
      error: (e, _) => [
        _SleepStateSliver(
          child: Padding(padding: const EdgeInsets.all(24), child: Text('$e')),
        ),
      ],
      data: (sessions) {
        // EmptyState only when there are zero sleep sessions ever
        // (active or recent).
        final activeSleep = ref.read(activeSleepSessionProvider).value;
        if (sessions.isEmpty && activeSleep == null) {
          return [
            _SleepStateSliver(
              child: EmptyState(
                icon: Icon(AppIcons.navSleep),
                title: l10n.sleepEmptyTitle,
                subtitle: l10n.sleepEmptyBody,
                actionLabel: l10n.sleepScreenAddTooltip,
                actionIcon: AppIcons.add,
                onAction: _openAddSheet,
              ),
            ),
          ];
        }

        if (_view == 'calendar') {
          return [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: SectionSwitcher(
                  id: 'calendar',
                  animateOnMount: true,
                  child: SleepCalendarView(
                    onOpen: _openSessionDetail,
                    onDelete: _confirmDelete,
                    onLog: (n) => _openAddSheet(night: n),
                  ),
                ),
              ),
            ),
          ];
        }

        if (!_history) {
          // Overview: the dashboard, then the latest few nights.
          final recent = sessions.take(3).toList();
          return [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: SleepOverview(onLogSleep: _openAddSheet),
              ),
            ),
            if (recent.isNotEmpty) ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 22, 16, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          tr(context, 'Recent nights', 'Noches recientes'),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      PrismButton(
                        label: tr(context, 'See all', 'Ver todo'),
                        density: PrismControlDensity.compact,
                        onPressed: () => _show('history'),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: PrismSectionCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        for (final session in recent)
                          SleepSessionRow(
                            session: session,
                            onTap: () => _openSessionDetail(session),
                            onLongPress: () => _confirmDelete(session),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ];
        }

        final grouped = groupSleepByEndDate(sessions);
        final sortedKeys = grouped.keys.toList()
          ..sort((a, b) => b.compareTo(a));

        return [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(
                l10n.sleepRecentSectionHeader,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ),
          for (final dayKey in sortedKeys)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: PrismSectionCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (final session in grouped[dayKey]!)
                        SleepSessionRow(
                          session: session,
                          onTap: () => _openSessionDetail(session),
                          onLongPress: () => _confirmDelete(session),
                        ),
                    ],
                  ),
                ),
              ),
            ),
        ];
      },
    );
  }

  Future<void> _confirmDelete(FrontingSession session) async {
    final confirmed = await PrismDialog.confirm(
      context: context,
      title: context.l10n.frontingDeleteSleepTitle,
      message: context.l10n.frontingDeleteSleepMessage,
      confirmLabel: context.l10n.delete,
      destructive: true,
    );
    if (!mounted) return;
    if (confirmed) {
      Haptics.heavy();
      await ref.read(sleepNotifierProvider.notifier).deleteSleep(session.id);
    }
  }
}

class _SleepStateSliver extends StatelessWidget {
  const _SleepStateSliver({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final remainingExtent =
            constraints.viewportMainAxisExtent -
            constraints.precedingScrollExtent;
        final minHeight = remainingExtent.isFinite && remainingExtent > 0
            ? remainingExtent
            : 0.0;

        return SliverToBoxAdapter(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: child,
          ),
        );
      },
    );
  }
}

/// Section chips under the top bar. Overview and History switch the page;
/// Log sleep and Analysis open their own screens.
class _SleepSections extends StatelessWidget {
  const _SleepSections({
    required this.view,
    required this.onOverview,
    required this.onCalendar,
    required this.onHistory,
    required this.onLog,
    required this.onAnalysis,
  });
  final String view;
  final VoidCallback onOverview, onCalendar, onHistory, onLog, onAnalysis;

  @override
  Widget build(BuildContext context) {
    Widget chip(
      String label,
      IconData icon,
      bool selected,
      VoidCallback onTap,
    ) => Padding(
      padding: const EdgeInsets.only(right: 8),
      child: PrismChip(
        label: label,
        avatar: Icon(icon, size: 16),
        selected: selected,
        onTap: onTap,
      ),
    );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          chip(
            tr(context, 'Overview', 'Resumen'),
            Icons.home_outlined,
            view == 'overview',
            onOverview,
          ),
          chip(
            tr(context, 'Calendar', 'Calendario'),
            Icons.calendar_month_outlined,
            view == 'calendar',
            onCalendar,
          ),
          chip(
            tr(context, 'Log sleep', 'Registrar'),
            Icons.bed_outlined,
            false,
            onLog,
          ),
          chip(
            tr(context, 'Analysis', 'Análisis'),
            Icons.insights_outlined,
            false,
            onAnalysis,
          ),
          chip(
            tr(context, 'History', 'Historial'),
            AppIcons.history,
            view == 'history',
            onHistory,
          ),
        ],
      ),
    );
  }
}
