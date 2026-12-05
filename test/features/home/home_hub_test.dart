import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:prism_plurality/domain/models/models.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/domain/preferences/dashboard_preferences.dart';
import 'package:prism_plurality/features/calendar/providers/calendar_providers.dart';
import 'package:prism_plurality/features/cycle/providers/cycle_providers.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/habits/providers/habit_providers.dart';
import 'package:prism_plurality/features/home/hub/home_activity.dart';
import 'package:prism_plurality/features/home/hub/home_data.dart';
import 'package:prism_plurality/features/home/hub/home_sections.dart';
import 'package:prism_plurality/features/home/hub/home_studio.dart';
import 'package:prism_plurality/features/insights/providers/insight_providers.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/members/providers/notes_providers.dart';
import 'package:prism_plurality/features/mood/providers/mood_providers.dart';
import 'package:prism_plurality/features/music/services/music_player.dart';
import 'package:prism_plurality/features/settings/providers/settings_providers.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';
import 'package:prism_plurality/features/trackers/tracker_kinds.dart';
import 'package:prism_plurality/l10n/app_localizations.dart';
import 'package:prism_plurality/shared/widgets/prism_toast.dart';

final _now = DateTime.now();

TrackerRecord _rec(String id, String kind,
        {String title = '', DateTime? at, String? member, bool private = false, Map<String, Object?> f = const {}}) =>
    TrackerRecord(
      id: id,
      kind: kind,
      title: title,
      occurredAt: at,
      memberId: member,
      isPrivate: private,
      data: jsonEncode(f),
      createdAt: _now.subtract(const Duration(days: 3)),
      modifiedAt: _now,
    );

final _members = [
  Member(id: 'm-ivy', name: 'Ivy', emoji: '🌿', createdAt: DateTime(2024)),
  Member(id: 'm-oak', name: 'Oak', emoji: '🌳', createdAt: DateTime(2024)),
];

final _sessions = [
  FrontingSession(id: 's1', startTime: _now.subtract(const Duration(hours: 2)), memberId: 'm-ivy'),
  FrontingSession(id: 's2', startTime: _now.subtract(const Duration(hours: 1)), memberId: 'm-oak'),
];

final _records = [
  _rec('j1', TrackerKind.journalEntry, title: 'Morning pages', at: _now.subtract(const Duration(hours: 3)), member: 'm-ivy'),
  _rec('j2', TrackerKind.journalEntry, title: 'Private thoughts', at: _now.subtract(const Duration(hours: 4)), private: true),
  _rec('t1', TrackerKind.financeTxn, title: 'Corner Grocer', at: _now.subtract(const Duration(hours: 5))),
  _rec('st', TrackerKind.statusCurrent, title: 'Focused', member: 'm-ivy', at: _now,
      f: {'type': 'custom', 'icon': 'star', 'color': 0xFF42A5F5}),
];

List<Override> _overrides({List<TrackerRecord>? records, List<FrontingSession>? active}) => [
  trackerRecordsProvider.overrideWith((ref) => Stream.value(records ?? _records)),
  allMembersProvider.overrideWith((ref) => Stream.value(_members)),
  allMemberListProvider.overrideWith((ref) => Stream.value(_members)),
  userVisibleMembersProvider.overrideWithValue(AsyncValue.data(_members)),
  userVisibleMemberListProvider.overrideWithValue(AsyncValue.data(_members)),
  activeSessionsProvider.overrideWith((ref) => Stream.value(active ?? _sessions)),
  activeSessionProvider.overrideWith((ref) => Stream.value(_sessions.first)),
  frontingHistoryProvider.overrideWith((ref, limit) => Stream.value(_sessions)),
  insightFrontingSessionsProvider.overrideWith((ref, day) => Stream.value(_sessions)),
  moodEntriesProvider.overrideWith((ref) => Stream.value(const [])),
  allNotesProvider.overrideWith((ref) => Stream.value(const [])),
  calendarEventsProvider.overrideWith((ref) => Stream.value(const [])),
  cycleEntriesProvider.overrideWith((ref) => Stream.value(const [])),
  todayCompletionsProvider.overrideWith((ref) => Stream.value(const [])),
  activeHabitsProvider.overrideWith((ref) => Stream.value(const [])),
  systemNameProvider.overrideWithValue('Sample System'),
  currentTrackProvider.overrideWithValue(null),
  dashboardWidgetsSourceOverride,
];

/// Keeps the older card list off the database in tests.
final dashboardWidgetsSourceOverride = legacyDashboardIdsProvider.overrideWithValue(DashboardWidgetId.defaults);

Widget _app(Widget child, {List<TrackerRecord>? records}) => ProviderScope(
  overrides: _overrides(records: records),
  child: MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: const [Locale('en')],
    builder: (context, c) => PrismToastHost(child: c!),
    home: Scaffold(body: SingleChildScrollView(padding: const EdgeInsets.all(16), child: child)),
  ),
);

Future<void> _pump(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('layout data', () {
    test('migration keeps the older cards, their order and what was hidden', () {
      final legacy = [DashboardWidgetId.events, DashboardWidgetId.now, DashboardWidgetId.stories];
      final l = migrateLegacyLayout(legacy);
      final visible = l.visible;
      expect(visible.indexOf(DashboardWidgetId.events), lessThan(visible.indexOf(DashboardWidgetId.now)));
      expect(visible, contains(HomeSection.fronting));
      expect(visible, isNot(contains(DashboardWidgetId.journal)));
      expect(visible, isNot(contains(DashboardWidgetId.stats)));
      expect(l.order.toSet(), HomeSection.all.toSet());
    });

    test('there are at least 12 presets and each is a full, valid layout', () {
      expect(HomePreset.all.length, greaterThanOrEqualTo(12));
      for (final p in HomePreset.all) {
        final l = presetLayout(p);
        expect(l.order.toSet(), HomeSection.all.toSet(), reason: p);
        expect(l.visible, isNotEmpty, reason: p);
        expect(l.preset, p);
      }
    });

    test('export and import round-trip; junk and unknown ids are handled', () {
      final l = presetLayout(HomePreset.cozy).copyWith(titles: {HomeSection.motto: 'Our words'});
      final back = importHomeLayout(exportHomeLayout(l))!;
      expect(back.visible, l.visible);
      expect(back.titles[HomeSection.motto], 'Our words');
      expect(back.density, HomeDensity.spacious);
      expect(importHomeLayout('not json'), isNull);
      final partial = HomeLayout.fromJson({'order': ['welcome', 'nonsense'], 'hidden': []})!;
      expect(partial.visible, ['welcome']);
      expect(partial.order.toSet(), HomeSection.all.toSet());
    });

    test('moving and hiding marks the layout custom', () {
      final l = presetLayout(HomePreset.minimal);
      expect(l.moved(0, 2).preset, isNull);
      expect(l.toggled(HomeSection.welcome).visible, isNot(contains(HomeSection.welcome)));
    });
  });

  group('activity', () {
    test('finance stays out unless allowed; private entries hide', () {
      List<ActivityItem> build({required bool finance, required bool hide}) => buildActivity(
        sessions: _sessions,
        moods: const [],
        notes: const [],
        records: _records,
        kinds: {...ActivityKind.all},
        hideSensitive: hide,
        financeAllowed: finance,
      );
      expect(build(finance: false, hide: true).any((a) => a.kind == ActivityKind.finance), isFalse);
      expect(build(finance: true, hide: true).any((a) => a.kind == ActivityKind.finance), isTrue);
      expect(build(finance: false, hide: true).any((a) => a.title == 'Private thoughts'), isFalse);
      expect(build(finance: false, hide: false).any((a) => a.title == 'Private thoughts' && a.sensitive), isTrue);
      final items = build(finance: false, hide: true);
      for (var i = 1; i < items.length; i++) {
        expect(items[i - 1].at.isBefore(items[i].at), isFalse);
      }
    });
  });

  for (final size in const [Size(1080, 2400), Size(2560, 1600)]) {
    testWidgets('Home sections render (${size.width.toInt()} wide)', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      for (final style in FrontingStyle.values) {
        await tester.pumpWidget(_app(FrontingHero(key: ValueKey(style), style: style, title: 'Currently fronting')));
        await _pump(tester);
        expect(tester.takeException(), isNull, reason: style);
        expect(find.textContaining('Ivy'), findsWidgets, reason: style);
      }
      await tester.pumpWidget(_app(Column(children: [
        HomeWelcome(onCustomize: () {}),
        const HomeStatusBoard(title: 'Status board'),
        HomeDock(onEdit: () {}),
        const TodayGlance(title: 'Today'),
        const UpcomingCard(title: 'Upcoming'),
        const MottoCard(),
        const HomeMusicBar(),
        const ActivityTimelineCard(title: 'Activity'),
      ])));
      await _pump(tester);
      expect(tester.takeException(), isNull);
      expect(find.textContaining('Sample System'), findsWidgets);
      expect(find.text('Morning pages · Ivy'), findsOneWidget);
      expect(find.textContaining('Corner Grocer'), findsNothing);
      expect(find.textContaining('Private thoughts'), findsNothing);
      expect(find.text('Nothing playing'), findsOneWidget);

      await tester.pumpWidget(_app(const SizedBox(height: 2000, child: HomeStudio())));
      await _pump(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('Home Studio'), findsOneWidget);
      expect(find.text('Fully Custom'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('nobody recorded: the card says so and guesses nobody', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        ..._overrides(active: const []),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: const [Locale('en')],
        home: const Scaffold(body: FrontingHero(style: FrontingStyle.hero, title: 'Currently fronting')),
      ),
    ));
    await _pump(tester);
    expect(find.text('No one is recorded as fronting.'), findsOneWidget);
    expect(find.text('Ivy'), findsNothing);
  });
}
