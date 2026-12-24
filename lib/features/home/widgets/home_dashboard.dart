import 'package:prism_plurality/features/cycle/cx/cx_home_card.dart';
import 'package:prism_plurality/features/discord/discord_screen.dart' show DiscordHomeCard;
import 'package:prism_plurality/features/care/care_data.dart' show lowCapacityProvider;
import 'package:prism_plurality/features/care/care_screen.dart' show CareHomeBanners, LowCapacityHomeCard;
import 'package:prism_plurality/features/fitness/fx/fx_home_card.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:prism_plurality/features/seasonal/digital_rooms.dart';
import 'package:prism_plurality/features/school/hub/school_customize.dart'
    show SchoolHomeCard;
import 'package:prism_plurality/features/polls/hub/poll_integrations.dart'
    show PollsHomeCard;
import 'package:prism_plurality/features/yumeships/yume_profile_module.dart'
    show YumeCountdownHomeCard;
import 'package:prism_plurality/features/companions/companion_home_card.dart';
import 'package:prism_plurality/features/experiences/experiences_hub.dart';
import 'package:prism_plurality/features/fitness/health/health_home_card.dart';
import 'package:prism_plurality/features/fronting_roles/roles_widgets.dart';
import 'package:prism_plurality/features/alter_status/status_widgets.dart'
    show StatusesDashboardCard;
import 'package:prism_plurality/features/automations/automations_screen.dart'
    show AutomationDashboardCard;
import 'package:prism_plurality/features/availability/availability_screen.dart'
    show AvailabilityNowCard;
import 'package:prism_plurality/features/nutrition/nr/nr_screen.dart' show NrHydrationCard;
import 'package:prism_plurality/shared/l10n/tr.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:prism_plurality/features/social/widgets/stories_row.dart';
import 'package:prism_plurality/features/app_update/app_update_widgets.dart';
import 'package:prism_plurality/core/database/database_providers.dart';
import 'package:prism_plurality/core/router/app_routes.dart';
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/domain/preferences/dashboard_preferences.dart';
import 'package:prism_plurality/features/calendar/providers/calendar_data_provider.dart';
import 'package:prism_plurality/features/calendar/views/edit_event_sheet.dart';
import 'package:prism_plurality/features/calendar/views/event_detail_sheet.dart';
import 'package:prism_plurality/features/connected/widgets/how_we_feel_card.dart';
import 'package:prism_plurality/features/contacts/providers/contact_providers.dart';
import 'package:prism_plurality/features/contacts/views/contact_editor_sheet.dart';
import 'package:prism_plurality/features/cycle/views/cycle_screen.dart';
import 'package:prism_plurality/features/fronting/views/add_front_session_sheet.dart';
import 'package:prism_plurality/features/home/widgets/home_now_section.dart';
import 'package:prism_plurality/features/home/hub/home_data.dart';
import 'package:prism_plurality/features/home/hub/home_sections.dart';
import 'package:prism_plurality/features/home/hub/home_studio.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:prism_plurality/features/insights/providers/insight_providers.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/members/utils/birthday.dart';
import 'package:prism_plurality/features/mood/views/log_mood_sheet.dart';
import 'package:prism_plurality/features/mood/widgets/mood_level.dart';
import 'package:prism_plurality/features/achievements/providers/achievement_providers.dart';
import 'package:prism_plurality/features/achievements/views/achievements_screen.dart';
import 'package:prism_plurality/features/dictionary/views/term_editor_sheet.dart';
import 'package:prism_plurality/features/journal/utils/journal_stats.dart';
import 'package:prism_plurality/features/journal/views/journal_editor_sheet.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';
import 'package:prism_plurality/features/trackers/tracker_kinds.dart';
import 'package:prism_plurality/features/trackers/widgets/tracker_widgets.dart';
import 'package:prism_plurality/features/whats_new/whats_new.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/extensions/duration_extensions.dart';
import 'package:prism_plurality/shared/theme/app_icons.dart';
import 'package:prism_plurality/shared/widgets/prism_button.dart';
import 'package:prism_plurality/shared/widgets/prism_surface.dart';

final dashboardWidgetsProvider = StreamProvider<List<String>>((ref) {
  final repo = ref.watch(appPreferenceRepositoryProvider);
  // One-time: lists saved before the roles strip, health card and companion
  // card became regular cards keep showing them (they used to be fixed).
  return repo.watch(dashboardWidgetsPreference).asyncMap((list) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      var next = list;
      if (prefs.getBool('dashboard.cards.v2') != true) {
        await prefs.setBool('dashboard.cards.v2', true);
        final missing = [
          for (final id in const [
            DashboardWidgetId.frontingRoles,
            DashboardWidgetId.health,
            DashboardWidgetId.companion,
          ])
            if (!next.contains(id)) id,
        ];
        final at = next.indexOf(DashboardWidgetId.now);
        if (missing.isNotEmpty)
          next = [...next]..insertAll(at < 0 ? 0 : at + 1, missing);
      }
      // v3: the Experiences modules (memory of the day, latest recap).
      if (prefs.getBool('dashboard.cards.v3') != true) {
        await prefs.setBool('dashboard.cards.v3', true);
        final missing = [
          for (final id in const [
            DashboardWidgetId.memoryOfDay,
            DashboardWidgetId.wrapped,
          ])
            if (!next.contains(id)) id,
        ];
        final at = next.indexOf(DashboardWidgetId.companion);
        if (missing.isNotEmpty)
          next = [...next]..insertAll(at < 0 ? next.length : at + 1, missing);
      }
      if (!identical(next, list))
        await repo.set(dashboardWidgetsPreference, next);
      return next;
    } catch (_) {
      return list;
    }
  });
});

/// Compact or full size per resizable Home card (device setting).
final homeCardSizesProvider =
    NotifierProvider<HomeCardSizes, Map<String, String>>(HomeCardSizes.new);

class HomeCardSizes extends Notifier<Map<String, String>> {
  static const _key = 'home.card.sizes';
  @override
  Map<String, String> build() {
    SharedPreferences.getInstance().then((p) {
      final raw = p.getStringList(_key) ?? const [];
      state = {
        for (final e in raw)
          if (e.contains('=')) e.split('=').first: e.split('=').last,
      };
    });
    return const {};
  }

  bool compact(String id) => state[id] == 'compact';

  Future<void> toggle(String id) async {
    state = {...state, id: state[id] == 'compact' ? 'full' : 'compact'};
    (await SharedPreferences.getInstance()).setStringList(_key, [
      for (final e in state.entries) '${e.key}=${e.value}',
    ]);
  }
}

final dashboardQuickActionsProvider = StreamProvider<List<String>>((ref) {
  return ref
      .watch(appPreferenceRepositoryProvider)
      .watch(dashboardQuickActionsPreference);
});

String dashboardWidgetLabel(BuildContext context, String id) {
  final l10n = context.l10n;
  return switch (id) {
    DashboardWidgetId.now => l10n.dashboardWidgetNow,
    DashboardWidgetId.quickActions => l10n.dashboardWidgetQuickActions,
    DashboardWidgetId.howWeFeel => l10n.howWeFeelTitle,
    DashboardWidgetId.insight => l10n.insightsTitle,
    DashboardWidgetId.stats => l10n.dashboardWidgetStats,
    DashboardWidgetId.sleep => l10n.navSleep,
    DashboardWidgetId.cycle => l10n.navCycle,
    DashboardWidgetId.birthdays => l10n.dashboardWidgetBirthdays,
    DashboardWidgetId.events => l10n.dashboardWidgetEvents,
    DashboardWidgetId.achievements => l10n.navAchievements,
    DashboardWidgetId.journal => l10n.navJournal,
    DashboardWidgetId.stories => l10n.stoTitle,
    DashboardWidgetId.statuses => tr(context, 'Statuses', 'Estados'),
    DashboardWidgetId.hydration => tr(context, 'Hydration', 'Hidratación'),
    DashboardWidgetId.availability => tr(
      context,
      'Availability',
      'Disponibilidad',
    ),
    DashboardWidgetId.automation => tr(
      context,
      'Automations',
      'Automatizaciones',
    ),
    DashboardWidgetId.frontingRoles => tr(
      context,
      'Who\'s fronting (statuses)',
      'Quién está al frente',
    ),
    DashboardWidgetId.health => tr(
      context,
      'Steps & health today',
      'Pasos y salud hoy',
    ),
    DashboardWidgetId.fitness => tr(context, 'Fitness this week', 'Ejercicio esta semana'),
    DashboardWidgetId.companion => tr(context, 'My companion', 'Mi compañero'),
    DashboardWidgetId.memoryOfDay => tr(
      context,
      'Memory of the day',
      'Recuerdo del día',
    ),
    DashboardWidgetId.wrapped => tr(
      context,
      'Recaps (Wrapped)',
      'Resúmenes (Wrapped)',
    ),
    DashboardWidgetId.passportStamps => tr(
      context,
      'Passport & latest stamps',
      'Pasaporte y sellos',
    ),
    DashboardWidgetId.habitat => tr(
      context,
      'Companion habitat',
      'Hábitat del compañero',
    ),
    DashboardWidgetId.rooms => tr(
      context,
      'Digital Rooms shortcut',
      'Acceso a salas digitales',
    ),
    DashboardWidgetId.yumeCountdown => tr(
      context,
      'Yumeship countdowns',
      'Cuentas atrás de yumeships',
    ),
    DashboardWidgetId.schoolToday => tr(
      context,
      'School today',
      'Hoy en clase',
    ),
    DashboardWidgetId.pollsToday => tr(context, 'Polls', 'Encuestas'),
    _ => id,
  };
}

(IconData, String) quickActionMeta(BuildContext context, String id) {
  final l10n = context.l10n;
  return switch (id) {
    QuickActionId.switchFront => (AppIcons.swapHoriz, l10n.quickActionSwitch),
    QuickActionId.logMood => (AppIcons.navMood, l10n.homeQuickLogMood),
    QuickActionId.logBody => (AppIcons.peopleOutline, l10n.quickActionLogBody),
    QuickActionId.startLocation => (
      AppIcons.navLocations,
      l10n.homeQuickStartLocation,
    ),
    QuickActionId.clockIn => (AppIcons.navWork, l10n.workClockIn),
    QuickActionId.journal => (AppIcons.navJournal, l10n.quickActionJournal),
    QuickActionId.dictionary => (
      AppIcons.navDictionary,
      l10n.quickActionDictionary,
    ),
    QuickActionId.achievements => (
      AppIcons.navAchievements,
      l10n.navAchievements,
    ),
    QuickActionId.event => (AppIcons.navCalendar, l10n.calendarNewEvent),
    QuickActionId.birthday => (AppIcons.cake, l10n.quickActionBirthday),
    QuickActionId.contact => (AppIcons.navContacts, l10n.contactsNew),
    QuickActionId.cycle => (AppIcons.navCycle, l10n.cycleLogToday),
    QuickActionId.insights => (AppIcons.navInsights, l10n.insightsTitle),
    QuickActionId.timeline => (
      AppIcons.navTimelineSystem,
      l10n.timelineSystemTitle,
    ),
    QuickActionId.importCenter => (AppIcons.navImport, l10n.importCenterTitle),
    _ => (AppIcons.add, id),
  };
}

void runQuickAction(BuildContext context, WidgetRef ref, String id) {
  final now = DateTime.now();
  switch (id) {
    case QuickActionId.switchFront:
      AddFrontSessionSheet.show(context);
    case QuickActionId.logMood:
    case QuickActionId.logBody:
      showLogMoodSheet(context);
    case QuickActionId.startLocation:
      HomeNowSection.pickLocation(context, ref);
    case QuickActionId.clockIn:
      HomeNowSection.pickJob(context, ref);
    case QuickActionId.journal:
      showJournalEditor(context);
    case QuickActionId.dictionary:
      showTermEditor(context);
    case QuickActionId.achievements:
      context.push(AppRoutePaths.achievements);
    case QuickActionId.event:
      showEditEventSheet(context);
    case QuickActionId.birthday:
    case QuickActionId.contact:
      showContactEditor(context);
    case QuickActionId.cycle:
      showCycleDaySheet(context, DateTime(now.year, now.month, now.day));
    case QuickActionId.insights:
      context.push(AppRoutePaths.insights);
    case QuickActionId.timeline:
      context.push(AppRoutePaths.systemTimeline);
    case QuickActionId.importCenter:
      context.push(AppRoutePaths.importCenter);
  }
}

/// Home: the sections the system arranged in Home Studio (or the Primary
/// fronter's own layout), with the older dashboard cards among them.
class HomeDashboard extends ConsumerWidget {
  const HomeDashboard({super.key}) : sliver = false;

  /// The same sections as a lazily built sliver list, so sections below the
  /// fold aren't built or laid out until they scroll into view.
  const HomeDashboard.sliver({super.key}) : sliver = true;

  final bool sliver;

  static const _fullWidth = {
    HomeSection.welcome,
    HomeSection.fronting,
    HomeSection.stories,
    HomeSection.dock,
    HomeSection.activity,
    HomeSection.statusBoard,
    DashboardWidgetId.now,
    DashboardWidgetId.frontingRoles,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final layout = ref.watch(effectiveHomeLayoutProvider);
    final owner = ref.watch(homeLayoutOwnerProvider);
    final gap = HomeDensity.gap(layout.density);
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final ids = layout.visible;
    void customize() => showHomeStudio(context, owner: owner);

    bool half(String id) =>
        wide && !_fullWidth.contains(id) && layout.sizeOf(id) != HomeSize.large;

    final children = <Widget>[
      const AppUpdateBanner(),
      const WhatsNewLauncher(),
      const CareHomeBanners(),
    ];
    // Low-capacity mode: just who's fronting and the basics.
    if (ref.watch(lowCapacityProvider)) {
      if (ids.contains(HomeSection.fronting)) {
        children.add(Padding(
          padding: EdgeInsets.only(bottom: gap),
          child: _sectionFor(context, HomeSection.fronting, layout, customize),
        ));
      }
      children.add(const LowCapacityHomeCard());
    }
    for (var i = 0; i < (ref.watch(lowCapacityProvider) ? 0 : ids.length); i++) {
      final id = ids[i];
      final w = _sectionFor(context, id, layout, customize);
      if (half(id) && i + 1 < ids.length && half(ids[i + 1])) {
        final next = _sectionFor(context, ids[i + 1], layout, customize);
        children.add(Padding(
          padding: EdgeInsets.only(bottom: gap),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: RepaintBoundary(child: w)),
              SizedBox(width: gap + 2),
              Expanded(child: RepaintBoundary(child: next)),
            ],
          ),
        ));
        i++;
        continue;
      }
      children.add(Padding(
        padding: EdgeInsets.only(bottom: gap),
        child: RepaintBoundary(child: w),
      ));
    }
    if (!ids.contains(HomeSection.welcome) && !ref.watch(lowCapacityProvider)) {
      children.add(Align(
        alignment: Alignment.centerRight,
        child: HubPill(
          tr(context, 'Customize Home', 'Personalizar inicio'),
          icon: PhosphorIcons.slidersHorizontal(),
          onTap: customize,
        ),
      ));
    }
    const padding = EdgeInsets.fromLTRB(16, 4, 16, 4);
    if (sliver) {
      return SliverPadding(
        padding: padding,
        sliver: SliverList(delegate: SliverChildListDelegate(children)),
      );
    }
    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }

  Widget _sectionFor(
    BuildContext context,
    String id,
    HomeLayout layout,
    VoidCallback customize,
  ) {
    final title = homeSectionTitle(context, id, layout);
    final size = layout.sizeOf(id);
    return switch (id) {
      HomeSection.welcome => HomeWelcome(onCustomize: customize),
      HomeSection.fronting => FrontingHero(
        style: size == HomeSize.compact ? FrontingStyle.compact : layout.frontingStyle,
        title: title,
      ),
      HomeSection.statusBoard => HomeStatusBoard(title: title),
      HomeSection.dock => HomeDock(title: layout.titles[id], size: size, onEdit: customize),
      HomeSection.today => TodayGlance(title: title, size: size),
      HomeSection.upcoming => UpcomingCard(title: title, size: size),
      HomeSection.motto => const MottoCard(),
      HomeSection.music => const HomeMusicBar(),
      HomeSection.activity => ActivityTimelineCard(title: title, size: size),
      HomeSection.discord => DiscordHomeCard(title: layout.titles[id]),
      DashboardWidgetId.now => const HomeNowSection(showQuickChips: false),
      DashboardWidgetId.howWeFeel => const _HowWeFeelWidget(),
      DashboardWidgetId.insight => const _InsightWidget(),
      DashboardWidgetId.stats => const _StatsWidget(),
      DashboardWidgetId.sleep => const _SleepWidget(),
      DashboardWidgetId.cycle => const _CycleWidget(),
      DashboardWidgetId.birthdays => const _BirthdaysWidget(),
      DashboardWidgetId.events => const _EventsWidget(),
      DashboardWidgetId.achievements => const _AchievementsWidget(),
      DashboardWidgetId.journal => const _JournalWidget(),
      DashboardWidgetId.stories => const StoriesRow(),
      DashboardWidgetId.statuses => StatusesDashboardCard(
        onOpenAll: () => context.push('/statuses'),
      ),
      DashboardWidgetId.hydration => NrHydrationCard(
        onOpen: () => context.push('/nutrition'),
      ),
      DashboardWidgetId.availability => AvailabilityNowCard(
        onOpen: () => context.push('/availability'),
      ),
      DashboardWidgetId.automation => AutomationDashboardCard(
        onOpen: () => context.push('/automations'),
      ),
      DashboardWidgetId.frontingRoles => const FrontingRolesStrip(),
      DashboardWidgetId.health => const HealthHomeCard(),
      DashboardWidgetId.fitness => const FxHomeCard(),
      DashboardWidgetId.companion => const CompanionHomeCard(),
      DashboardWidgetId.memoryOfDay => const MemoryOfDayHomeCard(),
      DashboardWidgetId.wrapped => const WrappedHomeCard(),
      DashboardWidgetId.passportStamps => const StampsHomeCard(),
      DashboardWidgetId.habitat => const HabitatHomeCard(),
      DashboardWidgetId.rooms => const DigitalRoomsHomeCard(),
      DashboardWidgetId.yumeCountdown => const YumeCountdownHomeCard(),
      DashboardWidgetId.schoolToday => const SchoolHomeCard(),
      DashboardWidgetId.pollsToday => const PollsHomeCard(),
      _ => const SizedBox.shrink(),
    };
  }
}

class _HowWeFeelWidget extends StatelessWidget {
  const _HowWeFeelWidget();

  @override
  Widget build(BuildContext context) =>
      HowWeFeelCard(onTap: () => context.push(AppRoutePaths.mood));
}

DateTime _today() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

class _InsightWidget extends ConsumerWidget {
  const _InsightWidget();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final insight = ref.watch(dailyInsightProvider(_today()));
    if (insight == null) return const SizedBox.shrink();
    final m = insight.today.averageMood;
    return PrismSurface(
      onTap: () => context.push(AppRoutePaths.insights),
      child: Row(
        children: [
          if (m != null) ...[
            MoodFace(level: m, size: 32),
            const SizedBox(width: 10),
          ] else ...[
            Icon(AppIcons.navInsights, color: theme.colorScheme.primary),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.insightsTitle, style: theme.textTheme.titleSmall),
                Text(
                  insight.patterns.isEmpty
                      ? (insight.today.checkIns == 0
                            ? l10n.insightsSuggestCheckIn
                            : l10n.dashboardInsightNoPatterns)
                      : l10n.dashboardInsightPatterns(insight.patterns.length),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right, color: theme.colorScheme.onSurfaceVariant),
        ],
      ),
    );
  }
}

class _StatsWidget extends ConsumerWidget {
  const _StatsWidget();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final t = ref.watch(dailyInsightProvider(_today()))?.today;
    if (t == null) return const SizedBox.shrink();
    Widget stat(String v, String label) => Expanded(
      child: Column(
        children: [
          Text(
            v,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            label,
            textAlign: TextAlign.center,
            style: theme.textTheme.labelSmall,
          ),
        ],
      ),
    );
    return PrismSurface(
      onTap: () => context.push(AppRoutePaths.systemTimeline),
      child: Row(
        children: [
          stat('${t.switches}', l10n.dashboardStatSwitches),
          stat('${t.frontSeconds.length}', l10n.dashboardStatFronted),
          stat(
            Duration(seconds: t.coFrontSeconds).toRoundedString(),
            l10n.dashboardStatCoFront,
          ),
          stat('${t.checkIns}', l10n.moodStatCheckIns),
        ],
      ),
    );
  }
}

class _SleepWidget extends ConsumerWidget {
  const _SleepWidget();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final t = ref.watch(dailyInsightProvider(_today()))?.today;
    return PrismSurface(
      onTap: () => context.push(AppRoutePaths.sleep),
      child: Row(
        children: [
          Icon(AppIcons.bedtimeOutlined, color: theme.colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              t?.sleep == null
                  ? l10n.dashboardNoSleep
                  : l10n.insightsGlanceSleep(t!.sleep!.toExactString()),
              style: theme.textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}

class _CycleWidget extends StatelessWidget {
  const _CycleWidget();

  @override
  Widget build(BuildContext context) => const CxHomeCard();
}

class _BirthdaysWidget extends ConsumerWidget {
  const _BirthdaysWidget();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final today = _today();
    final contacts = upcomingContactBirthdays(
      ref.watch(contactsProvider).value ?? const [],
      today,
      days: 14,
    );
    final members =
        ref.watch(userVisibleMemberListProvider).value ?? const <Member>[];
    final prefer = ref.watch(memberNamePreferDisplayProvider);
    final items = <(DateTime, String)>[
      for (final u in contacts)
        (
          u.date,
          u.turning == null
              ? u.contact.displayName
              : l10n.calendarBirthdayTurning(u.contact.displayName, u.turning!),
        ),
      for (final m in members)
        if (parseBirthday(m.birthday) case final b?)
          for (final d in [
            DateTime(today.year, b.month, b.day),
            DateTime(today.year + 1, b.month, b.day),
          ])
            if (!d.isBefore(today) &&
                d.isBefore(today.add(const Duration(days: 14))))
              (d, m.effectiveName(preferDisplayName: prefer)),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    return PrismSurface(
      onTap: () => context.push(AppRoutePaths.contacts),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.dashboardWidgetBirthdays,
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: 4),
          if (items.isEmpty)
            Text(l10n.dashboardNoBirthdays, style: theme.textTheme.bodySmall)
          else
            for (final (d, name) in items.take(4))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Icon(AppIcons.cake, size: 16, color: Colors.pinkAccent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(name, style: theme.textTheme.bodyMedium),
                    ),
                    Text(
                      d == today
                          ? l10n.calendarToday
                          : DateFormat.MMMd(context.dateLocale).format(d),
                      style: theme.textTheme.labelMedium,
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

class _EventsWidget extends ConsumerWidget {
  const _EventsWidget();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final data = ref.watch(calendarDataProvider);
    final today = _today();
    final occ =
        data?.occurrencesBetween(today, today.add(const Duration(days: 2))) ??
        const [];
    return PrismSurface(
      onTap: () => context.push(AppRoutePaths.calendar),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.dashboardWidgetEvents, style: theme.textTheme.titleSmall),
          const SizedBox(height: 4),
          if (occ.isEmpty)
            Text(l10n.dashboardNoEvents, style: theme.textTheme.bodySmall)
          else
            for (final o in occ.take(4))
              InkWell(
                onTap: () => showEventDetailSheet(context, o),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Icon(
                        AppIcons.navCalendar,
                        size: 16,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          o.event.title,
                          style: theme.textTheme.bodyMedium,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        o.isAllDay
                            ? l10n.calendarAllDay
                            : '${o.start.day != today.day ? '${DateFormat.E(context.dateLocale).format(o.start)} ' : ''}'
                                  '${context.formatTime(o.start)}',
                        style: theme.textTheme.labelMedium,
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

class _AchievementsWidget extends ConsumerWidget {
  const _AchievementsWidget();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    ref.watch(achievementRecorderProvider);
    final progress = ref.watch(achievementProgressProvider).value;
    if (progress == null) return const SizedBox.shrink();
    final unlocked = progress.where((p) => p.unlocked).length;
    final next = [
      for (final p in progress)
        if (!p.unlocked) p,
    ]..sort((a, b) => b.fraction.compareTo(a.fraction));
    return PrismSurface(
      onTap: () => context.push(AppRoutePaths.achievements),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.navAchievements,
                  style: theme.textTheme.titleSmall,
                ),
              ),
              Text(
                '$unlocked / ${progress.length}',
                style: theme.textTheme.labelLarge,
              ),
            ],
          ),
          for (final p in next.take(2)) ...[
            const SizedBox(height: 8),
            Text(
              achievementTitle(l10n, p.def),
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 4),
            TrackerBar(
              value: p.fraction,
              color: achievementTierColor(p.def.tier),
            ),
          ],
        ],
      ),
    );
  }
}

class _JournalWidget extends ConsumerWidget {
  const _JournalWidget();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final entries =
        ref.watch(trackerKindProvider(TrackerKind.journalEntry)).value ??
        const [];
    final stats = JournalStats.of(entries, DateTime.now());
    final latest = entries.where((e) => !e.isPrivate).firstOrNull;
    return PrismSurface(
      onTap: () => context.push(AppRoutePaths.journal),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(l10n.navJournal, style: theme.textTheme.titleSmall),
              ),
              Text(
                l10n.journalDays(stats.currentStreak),
                style: theme.textTheme.labelLarge,
              ),
            ],
          ),
          const SizedBox(height: 4),
          if (latest == null)
            Text(l10n.journalEmptyTitle, style: theme.textTheme.bodySmall)
          else
            Text(
              latest.title.isEmpty ? (latest.body ?? '') : latest.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium,
            ),
          const SizedBox(height: 8),
          PrismButton(
            label: l10n.journalNewEntry,
            icon: AppIcons.add,
            density: PrismControlDensity.compact,
            onPressed: () => showJournalEditor(context),
          ),
        ],
      ),
    );
  }
}
