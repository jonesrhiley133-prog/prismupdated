import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:prism_plurality/domain/models/models.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/finance/providers/finance_providers.dart';
import 'package:prism_plurality/features/finance/utils/finance.dart';
import 'package:prism_plurality/features/finance/views/finance_screen.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/fronting_roles/roles_data.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';
import 'package:prism_plurality/features/trackers/tracker_kinds.dart';
import 'package:prism_plurality/features/work/providers/work_providers.dart';
import 'package:prism_plurality/l10n/app_localizations.dart';
import 'package:prism_plurality/shared/widgets/prism_toast.dart';

// Fictional data only.
final _now = DateTime.now();
final _members = [
  Member(id: 'm-ivy', name: 'Ivy Example', createdAt: _now),
  Member(id: 'm-oak', name: 'Oak Example', createdAt: _now),
];

TrackerRecord _rec(
  String id,
  String kind, {
  String title = '',
  int? amount,
  DateTime? at,
  String? member,
  Map<String, Object?> f = const {},
}) => TrackerRecord(
  id: id,
  kind: kind,
  title: title,
  amount: amount,
  occurredAt: at,
  memberId: member,
  data: jsonEncode(f),
  createdAt: _now.subtract(const Duration(days: 60)),
  modifiedAt: _now,
);

final _records = [
  _rec('acc-cash', TrackerKind.financeAccount, title: 'Pocket Cash', amount: 5000, f: {FinField.accountType: 'cash'}),
  _rec('acc-chk', TrackerKind.financeAccount, title: 'Sample Checking', amount: 20000, f: {FinField.accountType: 'checking', FinField.color: 0xFF42A5F5}),
  _rec('t1', TrackerKind.financeTxn, title: 'Paycheck', amount: 82000, at: _now.subtract(const Duration(days: 1)),
      f: {FinField.type: TxnType.income, FinField.category: 'salary', FinField.account: 'acc-chk'}),
  _rec('t2', TrackerKind.financeTxn, title: 'Corner Grocer', amount: 5628, at: _now, member: 'm-oak',
      f: {FinField.type: TxnType.expense, FinField.category: 'groceries', FinField.account: 'acc-chk'}),
  _rec('t3', TrackerKind.financeTxn, title: 'Bus pass', amount: 4000, at: _now.subtract(const Duration(days: 40)),
      f: {FinField.type: TxnType.expense, FinField.category: 'transport', FinField.account: 'acc-cash'}),
  _rec('t4', TrackerKind.financeTxn, title: 'Move to cash', amount: 1000, at: _now,
      f: {FinField.type: TxnType.transfer, FinField.account: 'acc-chk', FinField.toAccount: 'acc-cash'}),
  _rec('b1', TrackerKind.financeBudget, title: 'groceries', amount: 20000),
  _rec('g1', TrackerKind.financeGoal, title: 'Emergency Fund', amount: 100000, f: {FinField.saved: 15000}),
  _rec('r1', TrackerKind.financeRecurring, title: 'Phone plan', amount: 3000, at: _now.add(const Duration(days: 2)),
      f: {FinField.rkind: RecurKind.bill, FinField.interval: RecurInterval.monthly, FinField.type: TxnType.expense}),
  _rec('r2', TrackerKind.financeRecurring, title: 'Music streaming', amount: 1099, at: _now.add(const Duration(days: 5)),
      f: {FinField.rkind: RecurKind.subscription, FinField.interval: RecurInterval.monthly, FinField.type: TxnType.expense}),
  _rec('r3', TrackerKind.financeRecurring, title: 'Part-time job', amount: 82000, at: _now.add(const Duration(days: 9)),
      f: {FinField.rkind: RecurKind.income, FinField.interval: RecurInterval.biweekly, FinField.type: TxnType.income}),
  _rec('w1', TrackerKind.financeWish, title: 'Headphones', amount: 12000, f: {FinField.status: WishStatus.wanted}),
];

List<Override> _overrides() => [
  trackerRecordsProvider.overrideWith((ref) => Stream.value(_records)),
  financeCurrencyProvider.overrideWith((ref) => Stream.value('USD')),
  financeHideAmountsProvider.overrideWith((ref) => Stream.value(false)),
  workSessionsProvider.overrideWith((ref) => Stream.value(const [])),
  allMembersProvider.overrideWith((ref) => Stream.value(_members)),
  userVisibleMemberListProvider.overrideWithValue(AsyncValue.data(_members)),
  userVisibleAllMemberListProvider.overrideWithValue(AsyncValue.data(_members)),
  primaryFronterIdProvider.overrideWithValue('m-ivy'),
  activeSessionProvider.overrideWith((ref) => Stream.value(null)),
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

  for (final size in const [Size(1080, 2400), Size(2560, 1600)]) {
    testWidgets('every finance tab renders (${size.width.toInt()} wide)', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      for (final tab in FinTab.values) {
        await tester.pumpWidget(_app(FinanceScreen(key: ValueKey(tab), initialTab: tab)));
        await _pump(tester);
        expect(tester.takeException(), isNull, reason: 'tab $tab');
      }
      await tester.pumpWidget(_app(const FinanceScreen()));
      await _pump(tester);
      expect(find.text('Finance'), findsWidgets);
      expect(find.text('Account balances'), findsOneWidget);
      // 200 + 50 opening + 820 income - 56.28 groceries - 40 bus (transfer nets to zero)
      expect(find.text(r'$973.72'), findsWidgets);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
