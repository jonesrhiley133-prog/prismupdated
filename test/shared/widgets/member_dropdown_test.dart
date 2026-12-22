import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_plurality/core/database/database_providers.dart';
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/l10n/app_localizations.dart';
import 'package:prism_plurality/shared/widgets/member_dropdown.dart';

import '../../helpers/fake_repositories.dart';

Member _m(String id, String name) => Member(id: id, name: name, createdAt: DateTime(2026, 1, 1));

final _members = [for (var i = 0; i < 20; i++) _m('m$i', 'Member $i')];

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(500, 1000);
  addTearDown(tester.view.reset);
  final repo = FakeMemberRepository()..seed(_members);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [memberRepositoryProvider.overrideWithValue(repo)],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: const [Locale('en')],
        home: Scaffold(body: Padding(padding: const EdgeInsets.all(16), child: Align(alignment: Alignment.topCenter, child: child))),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows a compact field instead of every member', (tester) async {
    await _pump(tester, MemberDropdown.multi(selected: const {}, onChanged: (_) {}, members: _members, noneLabel: 'Everyone'));
    expect(find.text('Everyone'), findsOneWidget);
    expect(find.text('Member 7'), findsNothing);
  });

  testWidgets('multi: opens, searches, and toggles without closing', (tester) async {
    var picked = <String>{};
    await _pump(
      tester,
      StatefulBuilder(
        builder: (context, set) => MemberDropdown.multi(selected: picked, onChanged: (v) => set(() => picked = v), members: _members),
      ),
    );
    await tester.tap(find.byType(MemberDropdown));
    await tester.pumpAndSettle();
    expect(find.text('Member 0'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '13');
    await tester.pumpAndSettle();
    expect(find.text('Member 0'), findsNothing);
    await tester.tap(find.text('Member 13'));
    await tester.pumpAndSettle();
    expect(picked, {'m13'});
    expect(find.text('Done'), findsOneWidget);

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Done'), findsNothing);
    expect(find.text('Member 13'), findsOneWidget);
  });

  testWidgets('exclusive options clear members and vice versa', (tester) async {
    var picked = <String>{'m1', 'm2'};
    await _pump(
      tester,
      StatefulBuilder(
        builder: (context, set) => MemberDropdown.multi(
          selected: picked,
          onChanged: (v) => set(() => picked = v),
          members: _members.take(5).toList(),
          options: const [MemberDropdownOption(id: 'unknown', label: 'Unknown')],
        ),
      ),
    );
    await tester.tap(find.byType(MemberDropdown));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Unknown').last);
    await tester.pumpAndSettle();
    expect(picked, {'unknown'});
    await tester.tap(find.text('Member 3').last);
    await tester.pumpAndSettle();
    expect(picked, {'m3'});
  });

  testWidgets('single: picking closes the menu; none row clears', (tester) async {
    String? value = 'm2';
    await _pump(
      tester,
      StatefulBuilder(
        builder: (context, set) => MemberDropdown.single(value: value, onChanged: (v) => set(() => value = v), members: _members.take(4).toList(), noneLabel: 'Whole system'),
      ),
    );
    expect(find.text('Member 2'), findsOneWidget);
    await tester.tap(find.byType(MemberDropdown));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Member 0').last);
    await tester.pumpAndSettle();
    expect(value, 'm0');
    expect(find.text('Member 3'), findsNothing);

    await tester.tap(find.byType(MemberDropdown));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Whole system').last);
    await tester.pumpAndSettle();
    expect(value, isNull);
  });
}
