import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:prism_plurality/domain/models/contact.dart';
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/contacts/providers/contact_providers.dart';
import 'package:prism_plurality/features/dissociation/dx_data.dart';
import 'package:prism_plurality/features/dissociation/dx_notifications.dart';
import 'package:prism_plurality/features/dissociation/dx_screen.dart';
import 'package:prism_plurality/features/dissociation/dx_timeline.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/subsystems/hub/subsystem_data.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';
import 'package:prism_plurality/l10n/app_localizations.dart';

final _t0 = DateTime(2026, 12, 8, 15);

TrackerRecord _rec(
  String id,
  String kind,
  Map<String, Object?> fields, {
  DateTime? at,
  DateTime? end,
  bool private = false,
  String? body,
}) => TrackerRecord(
  id: id,
  kind: kind,
  title: '',
  body: body,
  occurredAt: at,
  endedAt: end,
  isPrivate: private,
  createdAt: at ?? _t0,
  modifiedAt: at ?? _t0,
).withFields(fields);

DxEntry _entry(
  String id, {
  required DateTime at,
  DateTime? end,
  List<String> exp = const ['dp.self'],
  String status = 'complete',
  Map<String, Object?> extra = const {},
  bool private = false,
}) => DxEntry(
  _rec(
    id,
    DxKind.entry,
    {'v': 1, 'status': status, 'exp': exp, ...extra},
    at: at,
    end: end,
    private: private,
  ),
);

DxSettings _settings(Map<String, Object?> f) => DxSettings(_rec('s', DxKind.settings, f));

void main() {
  testWidgets('the start date and time picker is visible and sets the time', (tester) async {
    tester.view.physicalSize = const Size(400, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          for (final k in DxKind.all)
            trackerKindProvider(k).overrideWith((ref) => const AsyncValue.data(<TrackerRecord>[])),
          allMembersProvider.overrideWith((ref) => Stream.value(const <Member>[])),
          currentFronterProvider.overrideWith((ref) => Stream.value(null)),
          contactsProvider.overrideWith((ref) => Stream.value(const <Contact>[])),
          subsystemsProvider.overrideWithValue(const []),
          memberNamePreferDisplayProvider.overrideWithValue(false),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const DissociationScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byTooltip('Quick log'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Started'));
    await tester.pumpAndSettle();
    final now = DateTime.now();
    final day = now.day > 1 ? now.day - 1 : now.day;
    // Regression: the picker used to open below the screen edge.
    await tester.tap(find.text('$day').last, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('OK'), findsOneWidget);
    await tester.tap(find.text('OK').last);
    await tester.pumpAndSettle();
    expect(find.text(now.day > 1 ? 'Yesterday' : 'Today', findRichText: true), findsNothing);
    expect(find.textContaining(now.day > 1 ? 'Yesterday ·' : 'Today ·'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
