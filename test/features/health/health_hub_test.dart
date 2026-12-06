import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:prism_plurality/domain/models/models.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/contacts/providers/contact_providers.dart';
import 'package:prism_plurality/features/health/health_export.dart';
import 'package:prism_plurality/features/health/health_model.dart';
import 'package:prism_plurality/features/health/health_screen.dart';
import 'package:prism_plurality/features/health/hub/health_appts.dart';
import 'package:prism_plurality/features/health/hub/health_digest.dart';
import 'package:prism_plurality/features/health/hub/health_hub_data.dart';
import 'package:prism_plurality/features/health/hub/health_notifications.dart';
import 'package:prism_plurality/features/health/hub/health_overview.dart';
import 'package:prism_plurality/features/health/hub/health_templates.dart';
import 'package:prism_plurality/features/health/symptom_catalog.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/mood/providers/mood_providers.dart';
import 'package:prism_plurality/features/sleep_log/providers/sleep_log_providers.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';
import 'package:prism_plurality/features/trackers/tracker_kinds.dart';
import 'package:prism_plurality/l10n/app_localizations.dart';
import 'package:prism_plurality/shared/widgets/prism_toast.dart';

// Fictional data only.
final _now = DateTime.now();
final _today = DateTime(_now.year, _now.month, _now.day);

TrackerRecord _rec(String id, String kind, {String title = '', String? body, String? parent, DateTime? at, Map<String, Object?> f = const {}}) => TrackerRecord(
  id: id,
  kind: kind,
  title: title,
  body: body,
  parentId: parent,
  occurredAt: at,
  data: jsonEncode(f),
  createdAt: (at ?? _now).subtract(const Duration(minutes: 1)),
  modifiedAt: _now,
);

final _shared = const Attribution(scope: HealthScope.system, visibility: HealthVisibility.system).toFields();
final _ivy = const Attribution(subjects: ['m-ivy'], author: 'm-ivy').toFields();

final _records = [
  _rec('c1', TrackerKind.healthCheckin, title: 'Headache', at: _today.add(const Duration(hours: 9)), f: {
    ..._ivy,
    'symptoms': [
      HealthSymptom(id: 's1', termId: 'headache', label: 'Headache', category: SymptomCategory.head, severity: Severity.moderate).toJson(),
      HealthSymptom(id: 's2', label: 'Dizziness', category: SymptomCategory.general, severity: Severity.mild).toJson(),
    ],
  }),
  _rec('c2', TrackerKind.healthCheckin, title: 'Cough', at: _today.subtract(const Duration(days: 2)), f: {
    ..._shared,
    'symptoms': [HealthSymptom(id: 's3', label: 'Cough', category: SymptomCategory.breathing, severity: Severity.mild).toJson()],
  }),
  _rec('c3', TrackerKind.healthCheckin, title: 'Cough', at: _today.subtract(const Duration(days: 9)), f: {
    ..._shared,
    'symptoms': [HealthSymptom(id: 's4', label: 'Cough', category: SymptomCategory.breathing).toJson()],
  }),
  _rec('fu1', TrackerKind.healthFollowup, parent: 'c2', at: _today.subtract(const Duration(days: 1)), f: {..._shared, 'status': OngoingUpdate.better}),
  _rec('med1', TrackerKind.healthMed, title: 'Examplamine', f: {
    ..._shared,
    'strength': '10 mg',
    'form': MedForm.tablet,
    'times': [const MedTime(minutes: 8 * 60).toJson(), const MedTime(minutes: 20 * 60).toJson()],
    'supply': 6,
    'perDose': 1,
  }),
  _rec('med2', TrackerKind.healthMed, title: 'Sample drops', f: {..._shared, 'form': MedForm.drops, 'asNeeded': true}),
  _rec('ev1', TrackerKind.healthMedEvent, title: 'Examplamine', parent: 'med1', at: _today.add(const Duration(hours: 8, minutes: 10)), f: {
    ..._shared,
    'author': 'm-oak',
    'medId': 'med1',
    'status': MedStatus.taken,
    'scheduled': _today.add(const Duration(hours: 8)).toUtc().toIso8601String(),
  }),
  _rec('ap1', TrackerKind.healthAppt, title: 'Check-up visit', at: _today.add(const Duration(days: 3, hours: 14)), f: {
    ..._shared,
    'type': ApptType.primary,
    'provider': 'Dr. Example',
    'facility': 'Sample Clinic',
    'questions': ['Ask about the cough'],
    'checklist': [{'t': 'Bring card', 'd': true}, {'t': 'Write questions', 'd': false}],
  }),
  _rec('ms1', TrackerKind.healthMeasure, title: 'Temperature', at: _today.add(const Duration(hours: 7)), f: {..._ivy, 'type': MeasureType.temperature, 'value': 37.2, 'unit': '°C'}),
  _rec('dc1', TrackerKind.healthDoc, title: 'Test results', at: _today, f: {..._ivy, 'kind': DocKind.lab, 'tags': ['blood']}),
  _rec('cd1', TrackerKind.healthCondition, title: 'Seasonal sniffles', f: {..._ivy, 'source': ConditionSource.observed}),
  _rec('ep1', TrackerKind.healthEpisode, title: 'Winter cold', at: _today.subtract(const Duration(days: 3)), f: {..._shared, 'state': 'open'}),
];

final _members = [
  Member(id: 'm-ivy', name: 'Ivy', emoji: '🌿', createdAt: DateTime(2024)),
  Member(id: 'm-oak', name: 'Oak', emoji: '🌳', createdAt: DateTime(2024)),
];

List<Override> _overrides() => [
  trackerRecordsProvider.overrideWith((ref) => Stream.value(_records)),
  allMembersProvider.overrideWith((ref) => Stream.value(_members)),
  allMemberListProvider.overrideWith((ref) => Stream.value(_members)),
  userVisibleMembersProvider.overrideWithValue(AsyncValue.data(_members)),
  userVisibleMemberListProvider.overrideWithValue(AsyncValue.data(_members)),
  healthViewerProvider.overrideWithValue('m-ivy'),
  memberNamePreferDisplayProvider.overrideWithValue(false),
  moodEntriesProvider.overrideWith((ref) => Stream.value(const [])),
  sleepLogSessionsProvider.overrideWith((ref) => Stream.value(const [])),
  contactsProvider.overrideWith((ref) => Stream.value(const [])),
];

Widget _app(Widget child) => ProviderScope(
  overrides: _overrides(),
  child: MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: const [Locale('en')],
    builder: (context, c) => PrismToastHost(child: c!),
    home: Scaffold(body: child),
  ),
);

Future<void> _pump(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

List<Medication> _meds() => [for (final r in _records) if (r.kind == TrackerKind.healthMed) Medication(r)];
List<MedEvent> _events() => [for (final r in _records) if (r.kind == TrackerKind.healthMedEvent) MedEvent(r)];

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('data', () {
    test('dose agenda matches events to scheduled times; supply only counts', () {
      final slots = doseSchedule(_meds(), _events(), _today);
      expect(slots.length, 2, reason: 'as-needed meds are not scheduled');
      expect(slots.first.event?.status, MedStatus.taken);
      expect(slots.last.event, isNull);
      expect(_meds().first.daysLeft(), 3);
    });

    test('a second taken dose near the first is flagged as a possible duplicate', () {
      final dup = possibleDuplicate(_events(), 'med1', _today.add(const Duration(hours: 8, minutes: 40)));
      expect(dup?.author, 'm-oak');
      expect(possibleDuplicate(_events(), 'med1', _today.add(const Duration(hours: 13))), isNull);
    });

    test('a correction replaces the event it corrects without deleting it', () {
      final fix = MedEvent(_rec('ev2', TrackerKind.healthMedEvent, parent: 'med1', at: _now, f: {
        'medId': 'med1',
        'status': MedStatus.skipped,
        'corrects': 'ev1',
        'scheduled': _today.add(const Duration(hours: 8)).toUtc().toIso8601String(),
      }));
      final slots = doseSchedule(_meds(), [..._events(), fix], _today);
      expect(slots.first.event?.status, MedStatus.skipped);
    });

    test('digest counts what was logged and never scores', () {
      final checkins = [for (final r in _records) if (r.kind == TrackerKind.healthCheckin) r];
      final d = buildHealthDigest(
        now: _today.add(const Duration(hours: 12)),
        checkins: checkins,
        meds: _meds(),
        medEvents: _events(),
        appts: [for (final r in _records) if (r.kind == TrackerKind.healthAppt) Appointment(r)],
        measurements: [for (final r in _records) if (r.kind == TrackerKind.healthMeasure) Measurement(r)],
      );
      expect(d.symptomsToday, 2);
      expect(d.painToday, Severity.moderate);
      expect(d.temperature, '37.2 °C');
      expect(d.doses, (taken: 1, scheduled: 2));
      expect(d.nextAppt?.title, 'Check-up visit');
      expect(d.week.length, 7);
      expect(d.breakdown[SymptomCategory.breathing], 1);
      expect(d.checklist.length, 5);
      expect(d.insights.map((i) => i.en).join(' '), isNot(contains('score')));
    });

    test('there are 25+ templates with unique ids; conditional fields hide', () {
      expect(builtInTemplates.length, greaterThanOrEqualTo(25));
      expect(builtInTemplates.map((t) => t.id).toSet().length, builtInTemplates.length);
      final migraine = builtInTemplates.firstWhere((t) => t.id == 'migraine');
      final aura = migraine.fields.firstWhere((f) => f.id == 'auraKind');
      expect(aura.visible({}), isFalse);
      expect(aura.visible({'aura': true}), isTrue);
      final round = TemplateField.fromJson(aura.toJson());
      expect(round?.showIf, aura.showIf);
    });

    test('21 symptom categories and a catalog for each', () {
      expect(SymptomCategory.values.length, greaterThanOrEqualTo(21));
      for (final c in SymptomCategory.values) {
        if (c == SymptomCategory.other) continue;
        expect(symptomCatalog.where((t) => t.category == c), isNotEmpty, reason: c.name);
      }
    });

    test('visit summary only includes what was chosen', () {
      final a = Appointment(_records.firstWhere((r) => r.id == 'ap1'));
      final text = buildVisitSummary(appt: a, parts: {'questions', 'meds'}, checkins: const [], meds: _meds(), conditions: const [], es: false);
      expect(text, contains('Ask about the cough'));
      expect(text, contains('Examplamine'));
      expect(text, isNot(contains('RECENT SYMPTOMS')));
    });

    test('reminders skip recorded doses, follow up once, and stay private', () {
      final appts = [for (final r in _records) if (r.kind == TrackerKind.healthAppt) Appointment(r)];
      final early = _today.add(const Duration(hours: 6));
      final priv = planHealthReminders(meds: _meds(), events: _events(), appts: appts, settings: const HealthSettings(null), now: early, days: 1);
      final doses = priv.where((p) => p.kind == 'dose').toList();
      expect(doses.length, 1, reason: 'the 8:00 dose is already recorded');
      expect(doses.single.at.hour, 20);
      expect(priv.where((p) => p.kind == 'followup').single.at, _today.add(const Duration(hours: 20, minutes: 10)));
      expect(priv.any((p) => p.kind == 'refill'), isTrue);
      expect(priv.any((p) => p.kind == 'appt'), isTrue);
      final all = priv.map((p) => '${p.title} ${p.body}').join(' ');
      expect(all, isNot(contains('Examplamine')));
      expect(all, isNot(contains('Check-up')));
      final open = planHealthReminders(
        meds: _meds(),
        events: _events(),
        appts: appts,
        settings: HealthSettings(_rec('hs', TrackerKind.healthSettings, f: {'privateNotify': false, 'apptReminders': false})),
        now: early,
        days: 1,
      );
      expect(open.map((p) => p.title), contains('Examplamine'));
      expect(open.any((p) => p.kind == 'appt'), isFalse);
      expect(open.map((p) => p.body).join(' '), isNot(matches(RegExp(r'\btake\b', caseSensitive: false))));
    });

    test('export CSV escapes cells and PDF text stays in Latin-1', () {
      final csv = healthRowsCsv([HealthExportRow('dose', DateTime.utc(2026, 1, 2), 'A, "B"', notes: 'line\nbreak')]);
      expect(csv.split('\n').first, 'section,at,item,detail,value,who,notes');
      expect(csv, contains('"A, ""B"""'));
      expect(csv, contains('"line\nbreak"'));
      expect(pdfSafe('■ Fever • 38° → better’'), "# Fever - 38° -> better'");
    });

    test('updates read the raw status, so richer statuses survive', () {
      final c2 = _records.firstWhere((r) => r.id == 'c2');
      final fus = [for (final r in _records) if (r.kind == TrackerKind.healthFollowup) r];
      expect(latestUpdate(c2, fus), OngoingUpdate.better);
    });
  });

  for (final size in const [Size(1080, 2400), Size(2560, 1600)]) {
    final w = size.width.toInt();
    testWidgets('every Health section renders ($w wide)', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 2.5;
      addTearDown(t.view.reset);
      for (final s in HealthSection.values) {
        await t.pumpWidget(_app(HealthScreen(key: ValueKey(s), tab: s.name)));
        await _pump(t);
        expect(t.takeException(), isNull, reason: s.name);
      }
      await t.pumpWidget(_app(const HealthScreen(key: ValueKey('ov'))));
      await _pump(t);
      expect(find.text('How are you feeling today?'), findsOneWidget);
      expect(find.text('Today’s Health'), findsWidgets);
      expect(find.text('Quick Log'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets('medications page shows the agenda and the duplicate data', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.5;
    addTearDown(t.view.reset);
    await t.pumpWidget(_app(const HealthScreen(tab: 'meds')));
    await _pump(t);
    expect(find.text('Examplamine'), findsWidgets);
    expect(find.text('Morning'), findsOneWidget);
    expect(find.text('As needed'), findsWidgets);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('calendar shows Health appointments only on their day', (t) async {
    await t.pumpWidget(_app(Column(children: [CalendarHealthForDay(day: _today.add(const Duration(days: 3)))])));
    await _pump(t);
    expect(find.text('Check-up visit'), findsOneWidget);
    await t.pumpWidget(_app(Column(children: [CalendarHealthForDay(day: _today)])));
    await _pump(t);
    expect(find.text('Check-up visit'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });
}
