import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/finance/hub/finance_notifications.dart';
import 'package:prism_plurality/features/finance/providers/finance_providers.dart';
import 'package:prism_plurality/features/finance/utils/finance.dart';
import 'package:prism_plurality/features/trackers/tracker_kinds.dart';

final _now = DateTime(2026, 3, 10, 12);

TrackerRecord _rec(String id, String kind,
        {String title = '', int? amount, DateTime? at, Map<String, Object?> f = const {}}) =>
    TrackerRecord(
      id: id,
      kind: kind,
      title: title,
      amount: amount,
      occurredAt: at,
      data: jsonEncode(f),
      createdAt: _now.subtract(const Duration(days: 60)),
      modifiedAt: _now,
    );

FinanceSettings _settings(Map<String, Object?> f) =>
    FinanceSettings(_rec('s', TrackerKind.financeSettings, f: f));

String _money(int c) => '\$${(c / 100).toStringAsFixed(2)}';

void main() {
  final bill = _rec('r1', TrackerKind.financeRecurring, title: 'Phone plan', amount: 3000,
      at: DateTime(2026, 3, 15), f: {FinField.rkind: RecurKind.bill, FinField.type: TxnType.expense});
  final paused = _rec('r2', TrackerKind.financeRecurring, title: 'Gym', amount: 2000,
      at: DateTime(2026, 3, 14),
      f: {FinField.rkind: RecurKind.subscription, FinField.status: RecurStatus.paused});
  final income = _rec('r3', TrackerKind.financeRecurring, title: 'Wages', amount: 50000,
      at: DateTime(2026, 3, 13), f: {FinField.rkind: RecurKind.income, FinField.type: TxnType.income});

  test('bill reminders: active bills only, discreet by default', () {
    final plan = planFinanceReminders(
        recurring: [bill, paused, income], txns: const [], s: _settings({}), money: _money, now: _now);
    expect(plan, hasLength(2)); // 2 days ahead + due day
    expect(plan.first.at, DateTime(2026, 3, 13, 9));
    expect(plan.first.body, contains('Phone plan'));
    expect(plan.any((p) => p.body.contains(r'$')), isFalse);
  });

  test('amounts shown only when allowed; lock hides names', () {
    final open = planFinanceReminders(recurring: [bill], txns: const [],
        s: _settings({'quietNotifications': false}), money: _money, now: _now);
    expect(open.first.body, contains(r'$30.00'));
    final locked = planFinanceReminders(recurring: [bill], txns: const [],
        s: _settings({'quietNotifications': false, 'lock': true}), money: _money, now: _now);
    expect(locked.any((p) => p.body.contains('Phone') || p.body.contains(r'$')), isFalse);
  });

  test('reminders off produces nothing; paid bill skipped', () {
    expect(planFinanceReminders(recurring: [bill], txns: const [],
        s: _settings({'billReminders': false}), money: _money, now: _now), isEmpty);
    final paid = _rec('t1', TrackerKind.financeTxn, amount: 3000, at: _now, f: {
      FinField.type: TxnType.expense,
      FinField.recurringId: 'r1',
      FinField.due: dueKey(DateTime(2026, 3, 15)),
    });
    expect(planFinanceReminders(recurring: [bill], txns: [paid], s: _settings({}), money: _money, now: _now), isEmpty);
  });

  test('budget alerts at 80% and over, keyed per period', () {
    final budget = _rec('b1', TrackerKind.financeBudget, title: 'groceries', amount: 10000);
    TrackerRecord spend(int c) => _rec('x$c', TrackerKind.financeTxn, amount: c, at: _now,
        f: {FinField.type: TxnType.expense, FinField.category: 'groceries'});
    expect(planBudgetAlerts(budgets: [budget], txns: [spend(5000)], s: _settings({}), now: _now), isEmpty);
    final near = planBudgetAlerts(budgets: [budget], txns: [spend(8500)], s: _settings({}), now: _now);
    expect(near.single.key, endsWith('|near'));
    final over = planBudgetAlerts(budgets: [budget], txns: [spend(12000)], s: _settings({}), now: _now);
    expect(over.single.key, endsWith('|over'));
    expect(planBudgetAlerts(budgets: [budget], txns: [spend(12000)],
        s: _settings({'budgetAlerts': false}), now: _now), isEmpty);
  });
}
