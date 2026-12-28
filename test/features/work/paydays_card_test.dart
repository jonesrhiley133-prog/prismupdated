import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/domain/models/work.dart';
import 'package:prism_plurality/features/work/center/work_calc.dart';
import 'package:prism_plurality/features/work/center/work_data.dart';
import 'package:prism_plurality/features/work/center/work_paydays.dart';
import 'package:prism_plurality/l10n/app_localizations.dart';

TrackerRecord rec(String kind, Map<String, Object?> f) => TrackerRecord(
  id: kind,
  kind: kind,
  data: jsonEncode(f),
  createdAt: DateTime(2026),
  modifiedAt: DateTime(2026),
);

Future<void> pump(WidgetTester tester, {Map<String, Object?> pay = const {}, Map<String, Object?> settings = const {}}) async {
  final job = Job(id: 'j', name: 'Café', hourlyRateCents: 2000, createdAt: DateTime(2026), modifiedAt: DateTime(2026));
  final profile = JobProfile(job, rec(WorkKind.job, {'job': 'j', 'pay': pay}));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        jobProfilesProvider.overrideWithValue([profile]),
        jobProfileByIdProvider.overrideWithValue({'j': profile}),
        workSettingsProvider.overrideWithValue(WorkSettings(rec(WorkKind.settings, settings))),
        paychecksProvider.overrideWithValue(const []),
        workInputsProvider.overrideWithValue(
          const WorkInputs(sessions: [], extras: {}, rules: {}, schedule: [], metas: {}, firstWeekday: 1, timeOff: [], ptoInEstimates: false),
        ),
      ],
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(body: SingleChildScrollView(child: WorkPaydaysCard())),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('asks for the last payday first', (tester) async {
    await pump(tester);
    expect(find.text('When did you last get paid?'), findsOneWidget);
    expect(find.text('Set my last payday'), findsOneWidget);
  });

  testWidgets('plans paydays and take-home with a state', (tester) async {
    final last = dayKey(addDays(dayOf(DateTime.now()), -3));
    await pump(tester, pay: {'lastPaid': last, 'amount': 200000}, settings: {'taxState': 'CA'});
    expect(find.text('Next payday'), findsOneWidget);
    expect(find.text('Scheduled paychecks'), findsOneWidget);
    expect(find.text('California income tax'), findsOneWidget);
    expect(find.text('State Disability Insurance (SDI)'), findsOneWidget);
    expect(find.textContaining('in 11 days · for'), findsOneWidget);
    expect(find.textContaining('California · Single'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
