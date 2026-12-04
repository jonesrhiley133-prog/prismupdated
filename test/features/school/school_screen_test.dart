import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/contacts/providers/contact_providers.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/habits/providers/habit_providers.dart';
import 'package:prism_plurality/features/locations/providers/location_providers.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/mood/providers/mood_providers.dart';
import 'package:prism_plurality/features/school/hub/school_activities.dart';
import 'package:prism_plurality/features/school/hub/school_classes.dart';
import 'package:prism_plurality/features/school/utils/school.dart';
import 'package:prism_plurality/features/school/views/school_screen.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';
import 'package:prism_plurality/features/trackers/tracker_kinds.dart';
import 'package:prism_plurality/l10n/app_localizations.dart';
import 'package:prism_plurality/shared/widgets/prism_toast.dart';

// Fictional school and data only.
TrackerRecord _r(
  String id,
  String kind, {
  String title = '',
  String? parent,
  DateTime? at,
  Map<String, Object?> f = const {},
}) {
  final t = DateTime(2026, 1, 5);
  return TrackerRecord(
    id: id,
    kind: kind,
    title: title,
    parentId: parent,
    occurredAt: at,
    data: jsonEncode(f),
    createdAt: t,
    modifiedAt: t,
  );
}

List<TrackerRecord> _records() {
  final now = DateTime.now();
  final wd = now.weekday;
  return [
    _r('p1', TrackerKind.schoolProfile, title: 'Brookfield Example High', f: {
      'year': '2026–2027',
      'grade': '10th grade',
      'semester': 'Fall',
      'mascot': '🦉',
      'days': [1, 2, 3, 4, 5, 6, 7],
    }),
    _r('set', TrackerKind.schoolSettings, f: {
      'modules': ['academics', 'marchingBand', 'sports'],
      'activeProfile': 'p1',
      'defaultProfile': 'p1',
    }),
    _r('c1', TrackerKind.schoolClass, title: 'Biology', f: {
      SchoolField.teacher: 'Ms. Rivera',
      SchoolField.room: 'B12',
      SchoolField.credits: 1.0,
      SchoolField.schedule: [ClassMeeting(weekday: wd, startMinute: 23 * 60, endMinute: 23 * 60 + 50).toJson()],
    }),
    _r('a1', TrackerKind.schoolAssignment, title: 'Cell diagram', parent: 'c1', at: now.add(const Duration(days: 1)), f: {
      SchoolField.type: 'homework',
      SchoolField.earned: 18.0,
      SchoolField.possible: 20.0,
    }),
    _r('act1', TrackerKind.schoolActivity, title: 'Example Marching Owls', f: {
      'template': 'marchingBand',
      'instrument': 'Trumpet',
      'section': 'Brass',
      SchoolField.schedule: [ClassMeeting(weekday: wd, startMinute: 23 * 60 + 55, endMinute: 23 * 60 + 59).toJson()],
    }),
  ];
}

List<Override> _overrides() => [
  trackerRecordsProvider.overrideWith((ref) => Stream.value(_records())),
  userVisibleAllMemberListProvider.overrideWithValue(const AsyncValue.data([])),
  frontingHistoryProvider.overrideWith((ref, _) => Stream.value(const [])),
  moodEntriesProvider.overrideWith((ref) => Stream.value(const [])),
  habitsProvider.overrideWith((ref) => Stream.value(const [])),
  contactsProvider.overrideWith((ref) => Stream.value(const [])),
  savedLocationsProvider.overrideWith((ref) => Stream.value(const [])),
];

Widget _app(Widget home) => ProviderScope(
  overrides: _overrides(),
  child: MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: const [Locale('en')],
    builder: (context, child) => PrismToastHost(child: child!),
    home: home,
  ),
);

Future<void> _pump(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
  }

  testWidgets('overview shows the profile, schedule and sections', (tester) async {
    phone(tester);
    await tester.pumpWidget(_app(const SchoolScreen()));
    await _pump(tester);

    expect(find.text('School Life'), findsOneWidget);
    expect(find.text('Brookfield Example High'), findsOneWidget);
    expect(find.textContaining('10th grade'), findsOneWidget);
    for (final t in ['Overview', 'Classes', 'Assignments', 'Study', 'Progress', 'Activities', 'More']) {
      expect(find.text(t), findsWidgets);
    }
    expect(find.text('Start studying'), findsOneWidget);
    expect(find.text('Today’s schedule'), findsOneWidget);
    expect(find.textContaining('Biology'), findsWidgets);
    for (final s in ['Due soon', 'Study tools', 'Extracurricular & sports', 'Academic progress']) {
      await tester.scrollUntilVisible(
        find.text(s),
        300,
        scrollable: find.descendant(of: find.byType(ListView).first, matching: find.byType(Scrollable)).first,
      );
      expect(find.text(s), findsWidgets);
    }
    expect(find.text('Example Marching Owls'), findsOneWidget);
  });

  testWidgets('tabs open classes, assignments, study, progress and more', (tester) async {
    phone(tester);
    await tester.pumpWidget(_app(const SchoolScreen()));
    await _pump(tester);

    await tester.tap(find.text('Classes').first);
    await _pump(tester);
    expect(find.text('Ms. Rivera · B12'), findsNothing); // today row shows times
    expect(find.text('A−'), findsWidgets); // letter grade (90%)

    await tester.tap(find.text('Study').first);
    await _pump(tester);
    expect(find.text('Study timer'), findsOneWidget);
    expect(find.text('Flashcards'), findsOneWidget);

    await tester.ensureVisible(find.text('Progress').first);
    await _pump(tester);
    await tester.tap(find.text('Progress').first);
    await _pump(tester);
    expect(find.text('GPA'), findsWidgets);
    expect(find.text('3.70'), findsWidgets);

    await tester.ensureVisible(find.text('More').first);
    await _pump(tester);
    await tester.tap(find.text('More').first);
    await _pump(tester);
    expect(find.text('Reflections & school journal'), findsOneWidget);
    expect(find.text('Classroom comfort'), findsOneWidget);
  });

  testWidgets('class page shows teacher, grade and sections', (tester) async {
    phone(tester);
    await tester.pumpWidget(_app(const ClassPage(classId: 'c1')));
    await _pump(tester);
    expect(find.text('Biology'), findsWidgets);
    expect(find.textContaining('Ms. Rivera'), findsWidgets);
    expect(find.text('90.0%'), findsWidgets);
    for (final s in ['Attendance', 'Grades', 'Assignments', 'Teacher & room', 'Schedule', 'Notes', 'Connections']) {
      await tester.scrollUntilVisible(find.text(s), 300, scrollable: find.byType(Scrollable).first);
      expect(find.text(s), findsWidgets);
    }
  });

  testWidgets('marching band page has its template sections', (tester) async {
    phone(tester);
    await tester.pumpWidget(_app(const ActivityPage(activityId: 'act1')));
    await _pump(tester);
    expect(find.text('Example Marching Owls'), findsWidgets);
    expect(find.text('Profile'), findsOneWidget);
    expect(find.text('Trumpet'), findsOneWidget);
    for (final s in ['Schedule & sessions', 'Deadlines & tasks', 'Notes', 'Connections']) {
      await tester.scrollUntilVisible(find.text(s), 300, scrollable: find.byType(Scrollable).first);
      expect(find.text(s), findsWidgets);
    }
  });
}
