import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:prism_plurality/domain/models/location.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/habits/providers/habit_providers.dart';
import 'package:prism_plurality/features/locations/hub/location_profile.dart';
import 'package:prism_plurality/features/locations/providers/location_providers.dart';
import 'package:prism_plurality/features/locations/views/locations_screen.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/mood/providers/mood_providers.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';
import 'package:prism_plurality/features/trackers/tracker_kinds.dart';
import 'package:prism_plurality/l10n/app_localizations.dart';
import 'package:prism_plurality/shared/widgets/prism_toast.dart';

// Fictional places only.
final _t0 = DateTime(2026, 3, 2, 9, 0);
final _places = [
  SavedLocation(
    id: 'p1',
    name: 'Maple Street Library',
    emoji: '📚',
    address: '12 Fictional Lane, Exampleton',
    isFavorite: true,
    createdAt: _t0,
    modifiedAt: _t0,
  ),
  SavedLocation(
    id: 'p2',
    name: 'Willow Park',
    emoji: '🌳',
    createdAt: _t0,
    modifiedAt: _t0,
  ),
];

TrackerRecord _meta(String place, Map<String, Object?> f) => TrackerRecord(
  id: 'm-$place',
  kind: TrackerKind.locationPlace,
  data: jsonEncode({'placeId': place, ...f}),
  createdAt: _t0,
  modifiedAt: _t0,
);

List<Override> _overrides({bool active = true}) {
  final now = DateTime.now();
  final sessions = [
    if (active)
      LocationSession(
        id: 's-now',
        locationId: 'p1',
        startedAt: now.subtract(const Duration(minutes: 42)),
        createdAt: now,
        modifiedAt: now,
      ),
    LocationSession(
      id: 's-1',
      locationId: 'p2',
      startedAt: now.subtract(const Duration(hours: 5)),
      endedAt: now.subtract(const Duration(hours: 4)),
      note: 'Fed the ducks',
      createdAt: now,
      modifiedAt: now,
    ),
  ];
  return [
    savedLocationsProvider.overrideWith((ref) => Stream.value(_places)),
    locationSessionsProvider.overrideWith((ref) => Stream.value(sessions)),
    trackerRecordsProvider.overrideWith(
      (ref) => Stream.value([
        _meta('p1', {'category': 'education', 'lat': 51.5, 'lng': -0.12}),
        _meta('p2', {'category': 'outdoors'}),
      ]),
    ),
    userVisibleAllMemberListProvider.overrideWithValue(
      const AsyncValue.data([]),
    ),
    frontingHistoryProvider.overrideWith((ref, _) => Stream.value(const [])),
    moodEntriesProvider.overrideWith((ref) => Stream.value(const [])),
    habitsProvider.overrideWith((ref) => Stream.value(const [])),
  ];
}

Widget _app(Widget home, {bool active = true}) => ProviderScope(
  overrides: _overrides(active: active),
  child: MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: const [Locale('en')],
    builder: (context, child) => PrismToastHost(child: child!),
    home: home,
  ),
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('overview shows the current place, actions and visits', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(const LocationsScreen()));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('CURRENT LOCATION'), findsOneWidget);
    expect(find.text('Maple Street Library'), findsWidgets);
    expect(find.text('Arrived'), findsOneWidget);
    expect(find.text('By hand'), findsOneWidget);
    expect(find.text('Automatic logging off'), findsOneWidget);
    for (final a in ['Log visit', 'Change location', 'Auto-log off', 'Save place']) {
      expect(find.text(a), findsOneWidget);
    }
    expect(find.text('Saved places'), findsOneWidget);
  });

  testWidgets('tabs switch between places, timeline, map and settings', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(const LocationsScreen()));
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text('Places'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('★ Favourites'), findsOneWidget);
    expect(find.textContaining('Education'), findsWidgets);
    expect(find.textContaining('Outdoors'), findsWidgets);

    await tester.tap(find.text('Timeline').first);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Fed the ducks'), findsOneWidget);
    expect(find.text('Calendar'), findsOneWidget);

    await tester.tap(find.text('Settings'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Log visits automatically'), findsOneWidget);
    expect(find.text('Clear all location history'), findsOneWidget);
  });

  testWidgets('no current visit offers to pick a place', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(const LocationsScreen(), active: false));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Not at a saved place'), findsOneWidget);
    expect(find.text('I’m at…'), findsOneWidget);
  });

  testWidgets('place profile shows its sections', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(const LocationProfileScreen(placeId: 'p2')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Willow Park'), findsWidgets);
    for (final s in [
      'Appearance',
      'Details',
      'Visit history',
      'Headmates',
      'Comfort',
      'Memories',
      'Automation',
      'Privacy',
    ]) {
      await tester.scrollUntilVisible(
        find.text(s),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text(s), findsOneWidget);
    }
  });
}
