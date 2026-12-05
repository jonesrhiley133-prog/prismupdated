import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/trackers/tracker_kinds.dart';

/// Field keys inside finance records' `data`.
abstract final class FinField {
  static const type = 'type';
  static const category = 'category';
  static const account = 'account';
  static const toAccount = 'toAccount';
  static const accountType = 'accountType';
  static const saved = 'saved';
  static const color = 'color';
  static const interval = 'interval';
  static const autoAdd = 'autoAdd';
  static const recurringId = 'recurringId';
  static const workJobId = 'workJobId';

  // 0.55 additions — all optional, older records simply lack them.
  static const sub = 'sub';
  static const merchant = 'merchant';
  static const method = 'method';
  static const shared = 'shared';
  static const splits = 'splits';
  static const receipts = 'receipts';
  static const location = 'location';
  static const event = 'event';
  static const budget = 'budget';
  static const goal = 'goal';
  static const sign = 'sign';
  static const reason = 'reason';
  static const currency = 'currency';
  static const due = 'due';
  static const archived = 'archived';
  static const hidden = 'hidden';
  static const image = 'image';
  static const icon = 'icon';
  static const members = 'members';
  static const description = 'description';
  static const rkind = 'rkind';
  static const status = 'status';
  static const variable = 'variable';
  static const trialEnd = 'trialEnd';
  static const remindDays = 'remindDays';
  static const cancelNote = 'cancelNote';
  static const postponed = 'postponed';
  static const source = 'source';
  static const allocation = 'allocation';
  static const period = 'period';
  static const bkind = 'bkind';
  static const start = 'start';
  static const end = 'end';
  static const rollover = 'rollover';
  static const categories = 'categories';
  static const target = 'target';
  static const priority = 'priority';
  static const monthly = 'monthly';
  static const cover = 'cover';
  static const style = 'style';
  static const store = 'store';
  static const link = 'link';
  static const prices = 'prices';
  static const reconciledAt = 'reconciledAt';
  static const reconciledBalance = 'reconciledBalance';
}

abstract final class TxnType {
  static const income = 'income';
  static const expense = 'expense';
  static const transfer = 'transfer';
  static const refund = 'refund';
  static const reimbursement = 'reimbursement';
  static const contribution = 'contribution';
  static const withdrawal = 'withdrawal';
  static const adjustment = 'adjustment';
  static const all = [
    expense,
    income,
    transfer,
    refund,
    reimbursement,
    contribution,
    withdrawal,
    adjustment,
  ];

  /// Money coming into an account.
  static bool inflow(String t) =>
      t == income || t == refund || t == reimbursement;

  /// Types that move a goal's saved amount rather than an account.
  static bool goalOnly(String t) => t == contribution || t == withdrawal;
}

abstract final class RecurInterval {
  static const weekly = 'weekly';
  static const biweekly = 'biweekly';
  static const monthly = 'monthly';
  static const quarterly = 'quarterly';
  static const yearly = 'yearly';
  static const all = [weekly, biweekly, monthly, quarterly, yearly];
}

const expenseCategories = [
  'housing',
  'groceries',
  'dining',
  'transport',
  'utilities',
  'health',
  'personal',
  'entertainment',
  'shopping',
  'education',
  'subscriptions',
  'gifts',
  'pets',
  'travel',
  'debt',
  'other',
];

const incomeCategories = [
  'salary',
  'freelance',
  'benefits',
  'gifts',
  'refunds',
  'interest',
  'other',
];

const accountTypes = [
  'cash',
  'checking',
  'savings',
  'prepaid',
  'wallet',
  'giftcard',
  'shared',
  'personal',
  'credit',
  'investment',
  'custom',
];

String txnType(TrackerRecord t) => t.str(FinField.type) ?? TxnType.expense;

/// Signed effect of [t] on [accountId] (cents).
int effectOn(TrackerRecord t, String accountId) {
  final amount = t.amount ?? 0;
  final type = txnType(t);
  if (type == TxnType.transfer) {
    var v = 0;
    if (t.str(FinField.account) == accountId) v -= amount;
    if (t.str(FinField.toAccount) == accountId) v += amount;
    return v;
  }
  if (t.str(FinField.account) != accountId) return 0;
  if (TxnType.goalOnly(type)) return 0;
  if (type == TxnType.adjustment) {
    return (t.integer(FinField.sign) ?? 1) < 0 ? -amount : amount;
  }
  return TxnType.inflow(type) ? amount : -amount;
}

/// Opening balance ([TrackerRecord.amount]) plus every transaction.
int accountBalance(TrackerRecord account, Iterable<TrackerRecord> txns) {
  var b = account.amount ?? 0;
  for (final t in txns) {
    b += effectOn(t, account.id);
  }
  return b;
}

DateTime _monthStart(DateTime d) => DateTime(d.year, d.month);

class MonthTotals {
  const MonthTotals({
    required this.month,
    required this.income,
    required this.expenses,
    required this.byCategory,
  });

  final DateTime month;
  final int income;
  final int expenses;

  /// Expense category → cents.
  final Map<String, int> byCategory;

  int get net => income - expenses;

  /// Share of income kept, 0–1, or null without income.
  double? get savingsRate =>
      income <= 0 ? null : (net / income).clamp(-1, 1).toDouble();
}

/// Income/expense totals for the month containing [month]. Transfers are
/// neither income nor spending.
MonthTotals monthTotals(Iterable<TrackerRecord> txns, DateTime month) {
  final start = _monthStart(month);
  return periodTotals(txns, start, DateTime(start.year, start.month + 1));
}

/// Totals for `[start, end)`. Refunds reduce spending in their category;
/// reimbursements count as income; transfers, adjustments and goal
/// contributions/withdrawals are neither.
MonthTotals periodTotals(
  Iterable<TrackerRecord> txns,
  DateTime start,
  DateTime end,
) {
  var income = 0, expenses = 0;
  final byCat = <String, int>{};
  for (final t in txns) {
    final d = t.occurredAt ?? t.createdAt;
    if (d.isBefore(start) || !d.isBefore(end)) continue;
    final a = t.amount ?? 0;
    switch (txnType(t)) {
      case TxnType.income || TxnType.reimbursement:
        income += a;
      case TxnType.expense:
        expenses += a;
        for (final (c, v) in txnCategoryShares(t)) {
          byCat[c] = (byCat[c] ?? 0) + v;
        }
      case TxnType.refund:
        expenses -= a;
        for (final (c, v) in txnCategoryShares(t)) {
          byCat[c] = (byCat[c] ?? 0) - v;
        }
    }
  }
  return MonthTotals(
    month: start,
    income: income,
    expenses: expenses,
    byCategory: byCat,
  );
}

/// One part of a split transaction.
class TxnSplit {
  const TxnSplit({required this.category, required this.amount, this.memberId, this.note});

  final String category;
  final int amount;
  final String? memberId;
  final String? note;

  Map<String, Object?> toJson() => {
    'category': category,
    'amount': amount,
    if (memberId != null) 'member': memberId,
    if (note != null && note!.isNotEmpty) 'note': note,
  };

  static TxnSplit? fromJson(Object? v) {
    if (v is! Map) return null;
    final c = v['category'], a = v['amount'];
    if (c is! String || a is! num) return null;
    return TxnSplit(
      category: c,
      amount: a.toInt(),
      memberId: v['member'] as String?,
      note: v['note'] as String?,
    );
  }
}

List<TxnSplit> txnSplits(TrackerRecord t) {
  final raw = t.fields[FinField.splits];
  if (raw is! List) return const [];
  return [for (final x in raw) ?TxnSplit.fromJson(x)];
}

/// (category, cents) shares of [t]: its splits when they add up, otherwise
/// the whole amount in its category. Any unsplit remainder stays in the
/// main category so totals always match the amount.
List<(String, int)> txnCategoryShares(TrackerRecord t) {
  final a = t.amount ?? 0;
  final main = t.str(FinField.category) ?? 'other';
  final splits = txnSplits(t);
  if (splits.isEmpty) return [(main, a)];
  final out = <(String, int)>[];
  var used = 0;
  for (final s in splits) {
    out.add((s.category, s.amount));
    used += s.amount;
  }
  if (used < a) out.add((main, a - used));
  return out;
}

/// The last [count] months ending with [now]'s month, oldest first.
List<MonthTotals> monthHistory(
  Iterable<TrackerRecord> txns,
  DateTime now, {
  int count = 6,
}) => [
  for (var i = count - 1; i >= 0; i--)
    monthTotals(txns, DateTime(now.year, now.month - i)),
];

class BudgetStatus {
  const BudgetStatus({
    required this.budget,
    required this.category,
    required this.limit,
    required this.spent,
  });

  final TrackerRecord budget;
  final String category;
  final int limit;
  final int spent;

  int get remaining => limit - spent;
  double get fraction => limit <= 0 ? 1 : spent / limit;
  bool get over => spent > limit;
}

List<BudgetStatus> budgetStatuses(
  Iterable<TrackerRecord> budgets,
  MonthTotals month,
) => [
  for (final b in budgets)
    BudgetStatus(
      budget: b,
      category: b.title,
      limit: b.amount ?? 0,
      spent: month.byCategory[b.title] ?? 0,
    ),
]..sort((a, b) => b.fraction.compareTo(a.fraction));

/// The next due date after [from] for [interval]; month-based intervals
/// keep the day of month, clamped to shorter months.
DateTime advanceDue(DateTime from, String interval) {
  DateTime addMonths(int n) {
    final y = from.year + (from.month - 1 + n) ~/ 12;
    final m = (from.month - 1 + n) % 12 + 1;
    final last = DateTime(y, m + 1, 0).day;
    return DateTime(
      y,
      m,
      from.day > last ? last : from.day,
      from.hour,
      from.minute,
    );
  }

  return switch (interval) {
    RecurInterval.weekly => from.add(const Duration(days: 7)),
    RecurInterval.biweekly => from.add(const Duration(days: 14)),
    RecurInterval.quarterly => addMonths(3),
    RecurInterval.yearly => addMonths(12),
    _ => addMonths(1),
  };
}

/// Due dates of [recurring] up to and including [today] (at most [max]).
List<DateTime> dueOccurrences(
  TrackerRecord recurring,
  DateTime today, {
  int max = 24,
}) {
  var next = recurring.occurredAt;
  if (next == null) return const [];
  final end = DateTime(today.year, today.month, today.day + 1);
  final interval = recurring.str(FinField.interval) ?? RecurInterval.monthly;
  final out = <DateTime>[];
  while (next!.isBefore(end) && out.length < max) {
    out.add(next);
    next = advanceDue(next, interval);
  }
  return out;
}

/// Monthly cost of a recurring item, for the "fixed costs" summary.
int monthlyEquivalent(TrackerRecord recurring) {
  final a = recurring.amount ?? 0;
  return switch (recurring.str(FinField.interval)) {
    RecurInterval.weekly => (a * 52 / 12).round(),
    RecurInterval.biweekly => (a * 26 / 12).round(),
    RecurInterval.quarterly => (a / 3).round(),
    RecurInterval.yearly => (a / 12).round(),
    _ => a,
  };
}

bool isFinanceTxn(TrackerRecord r) => r.kind == TrackerKind.financeTxn;

// ─── Ranges ────────────────────────────────────────────────────────────

enum FinRange { week, month, quarter, year, custom }

/// `[start, end)` of the range containing [anchor].
(DateTime, DateTime) rangeBounds(
  FinRange r,
  DateTime anchor, {
  DateTime? customStart,
  DateTime? customEnd,
}) {
  final d = DateTime(anchor.year, anchor.month, anchor.day);
  switch (r) {
    case FinRange.week:
      final s = d.subtract(Duration(days: d.weekday - 1));
      return (s, s.add(const Duration(days: 7)));
    case FinRange.month:
      return (DateTime(d.year, d.month), DateTime(d.year, d.month + 1));
    case FinRange.quarter:
      final q = (d.month - 1) ~/ 3 * 3 + 1;
      return (DateTime(d.year, q), DateTime(d.year, q + 3));
    case FinRange.year:
      return (DateTime(d.year), DateTime(d.year + 1));
    case FinRange.custom:
      final s = customStart ?? DateTime(d.year, d.month);
      final e = customEnd ?? s.add(const Duration(days: 30));
      return (
        DateTime(s.year, s.month, s.day),
        DateTime(e.year, e.month, e.day + 1),
      );
  }
}

/// Moves [anchor] one range back (-1) or forward (+1).
DateTime shiftRange(FinRange r, DateTime anchor, int step) => switch (r) {
  FinRange.week => anchor.add(Duration(days: 7 * step)),
  FinRange.month => DateTime(anchor.year, anchor.month + step, 1),
  FinRange.quarter => DateTime(anchor.year, anchor.month + 3 * step, 1),
  FinRange.year => DateTime(anchor.year + step, anchor.month, 1),
  FinRange.custom => anchor,
};

DateTime txnDate(TrackerRecord t) => t.occurredAt ?? t.createdAt;

bool inRange(DateTime d, (DateTime, DateTime) r) =>
    !d.isBefore(r.$1) && d.isBefore(r.$2);

// ─── Accounts ──────────────────────────────────────────────────────────

bool isArchived(TrackerRecord r) => r.flag(FinField.archived);

/// End-of-day balances for each of the last [days] days ending [today].
List<(DateTime, int)> balanceHistory(
  TrackerRecord account,
  Iterable<TrackerRecord> txns,
  DateTime today, {
  int days = 30,
}) {
  final relevant = [
    for (final t in txns)
      if (effectOn(t, account.id) != 0) t,
  ]..sort((a, b) => txnDate(a).compareTo(txnDate(b)));
  final first = DateTime(today.year, today.month, today.day - days + 1);
  var bal = account.amount ?? 0;
  var i = 0;
  while (i < relevant.length && txnDate(relevant[i]).isBefore(first)) {
    bal += effectOn(relevant[i++], account.id);
  }
  final out = <(DateTime, int)>[];
  for (var k = 0; k < days; k++) {
    final day = DateTime(first.year, first.month, first.day + k);
    final next = DateTime(day.year, day.month, day.day + 1);
    while (i < relevant.length && txnDate(relevant[i]).isBefore(next)) {
      bal += effectOn(relevant[i++], account.id);
    }
    out.add((day, bal));
  }
  return out;
}

/// The signed adjustment that brings [current] to [actual].
int reconcileDelta(int current, int actual) => actual - current;

// ─── Budgets ───────────────────────────────────────────────────────────

abstract final class BudgetPeriod {
  static const weekly = 'weekly';
  static const monthly = 'monthly';
  static const yearly = 'yearly';
  static const custom = 'custom';
  static const once = 'once';
  static const all = [weekly, monthly, yearly, custom, once];
}

abstract final class BudgetKind {
  static const category = 'category';
  static const project = 'project';
  static const event = 'event';
  static const school = 'school';
  static const extracurricular = 'extracurricular';
  static const general = 'general';
  static const all = [category, project, event, school, extracurricular, general];
}

/// Built-in budget templates: (key, budget kind, categories).
const budgetTemplates = <(String, String, List<String>)>[
  ('groceries', BudgetKind.category, ['groceries']),
  ('transport', BudgetKind.category, ['transport']),
  ('entertainment', BudgetKind.category, ['entertainment']),
  ('schoolSupplies', BudgetKind.school, ['education']),
  ('extracurricular', BudgetKind.extracurricular, ['education', 'entertainment']),
  ('gifts', BudgetKind.category, ['gifts']),
  ('subscriptions', BudgetKind.category, ['subscriptions']),
  ('personal', BudgetKind.category, ['personal']),
  ('general', BudgetKind.general, []),
];

DateTime? _date(String? iso) => iso == null ? null : DateTime.tryParse(iso);

/// `[start, end)` of [budget]'s period containing [now].
(DateTime, DateTime) budgetWindow(TrackerRecord budget, DateTime now) {
  final p = budget.str(FinField.period) ?? BudgetPeriod.monthly;
  switch (p) {
    case BudgetPeriod.weekly:
      return rangeBounds(FinRange.week, now);
    case BudgetPeriod.yearly:
      return rangeBounds(FinRange.year, now);
    case BudgetPeriod.custom || BudgetPeriod.once:
      final s = _date(budget.str(FinField.start)) ?? budget.createdAt;
      final e = _date(budget.str(FinField.end));
      return (
        DateTime(s.year, s.month, s.day),
        e == null
            ? DateTime(9999)
            : DateTime(e.year, e.month, e.day + 1),
      );
    default:
      return rangeBounds(FinRange.month, now);
  }
}

/// Categories a budget tracks: its `categories` list, else its title
/// (how budgets were stored before 0.55). A general budget with no
/// categories tracks all spending.
List<String> budgetCategories(TrackerRecord b) {
  final list = b.strings(FinField.categories);
  if (list.isNotEmpty) return list;
  if (b.str(FinField.bkind) == BudgetKind.general) return const [];
  if (b.str(FinField.bkind) != null &&
      b.str(FinField.bkind) != BudgetKind.category) {
    return const [];
  }
  return [b.title];
}

int _budgetSpent(
  TrackerRecord b,
  Iterable<TrackerRecord> txns,
  (DateTime, DateTime) w,
) {
  final cats = budgetCategories(b).toSet();
  final kind = b.str(FinField.bkind);
  final trackAll = kind == BudgetKind.general && cats.isEmpty;
  var spent = 0;
  for (final t in txns) {
    final type = txnType(t);
    if (type != TxnType.expense && type != TxnType.refund) continue;
    if (!inRange(txnDate(t), w)) continue;
    final sign = type == TxnType.refund ? -1 : 1;
    if (t.str(FinField.budget) == b.id) {
      spent += sign * (t.amount ?? 0);
      continue;
    }
    if (t.str(FinField.budget) != null) continue;
    if (trackAll) {
      spent += sign * (t.amount ?? 0);
      continue;
    }
    for (final (c, v) in txnCategoryShares(t)) {
      if (cats.contains(c)) spent += sign * v;
    }
  }
  return spent;
}

class BudgetPeriodStatus {
  const BudgetPeriodStatus({
    required this.budget,
    required this.window,
    required this.limit,
    required this.spent,
    required this.carried,
  });

  final TrackerRecord budget;
  final (DateTime, DateTime) window;
  final int limit;
  final int spent;

  /// Rolled over from the previous period (may be negative).
  final int carried;

  int get available => limit + carried;
  int get remaining => available - spent;
  double get fraction => available <= 0 ? (spent > 0 ? 1.5 : 0) : spent / available;
  bool get over => spent > available;
  bool get approaching => !over && fraction >= 0.8;

  /// Next reset, or null for one-time/open-ended budgets.
  DateTime? get renews => window.$2.year >= 9999 ||
          budget.str(FinField.period) == BudgetPeriod.once
      ? null
      : window.$2;
}

BudgetPeriodStatus budgetStatus(
  TrackerRecord b,
  Iterable<TrackerRecord> txns,
  DateTime now,
) {
  final w = budgetWindow(b, now);
  final limit = b.amount ?? 0;
  var carried = 0;
  final p = b.str(FinField.period) ?? BudgetPeriod.monthly;
  if (b.flag(FinField.rollover) &&
      (p == BudgetPeriod.weekly ||
          p == BudgetPeriod.monthly ||
          p == BudgetPeriod.yearly)) {
    final prev = budgetWindow(b, w.$1.subtract(const Duration(days: 1)));
    if (!prev.$2.isBefore(b.createdAt)) {
      carried = limit - _budgetSpent(b, txns, prev);
    }
  }
  return BudgetPeriodStatus(
    budget: b,
    window: w,
    limit: limit,
    spent: _budgetSpent(b, txns, w),
    carried: carried,
  );
}

// ─── Goals ─────────────────────────────────────────────────────────────

/// A goal's saved amount: its starting `saved` plus contributions minus
/// withdrawals linked to it.
int goalSaved(TrackerRecord goal, Iterable<TrackerRecord> txns) {
  var s = goal.integer(FinField.saved) ?? 0;
  for (final t in txns) {
    if (t.str(FinField.goal) != goal.id) continue;
    switch (txnType(t)) {
      case TxnType.contribution:
        s += t.amount ?? 0;
      case TxnType.withdrawal:
        s -= t.amount ?? 0;
    }
  }
  return s;
}

/// Contributions/withdrawals for [goal], newest first.
List<TrackerRecord> goalHistory(TrackerRecord goal, Iterable<TrackerRecord> txns) =>
    [
      for (final t in txns)
        if (t.str(FinField.goal) == goal.id && TxnType.goalOnly(txnType(t))) t,
    ]..sort((a, b) => txnDate(b).compareTo(txnDate(a)));

/// An *estimated* completion date from the planned monthly contribution,
/// or the last 90 days' pace. Null when there's no pace to go on.
DateTime? goalEstimate(
  TrackerRecord goal,
  Iterable<TrackerRecord> txns,
  DateTime now,
) {
  final target = goal.amount ?? 0;
  final saved = goalSaved(goal, txns);
  if (target <= 0) return null;
  if (saved >= target) return now;
  var perMonth = goal.integer(FinField.monthly) ?? 0;
  if (perMonth <= 0) {
    final since = now.subtract(const Duration(days: 90));
    var net = 0;
    for (final t in goalHistory(goal, txns)) {
      if (txnDate(t).isBefore(since)) continue;
      net += txnType(t) == TxnType.contribution ? (t.amount ?? 0) : -(t.amount ?? 0);
    }
    perMonth = (net / 3).round();
  }
  if (perMonth <= 0) return null;
  final months = ((target - saved) / perMonth).ceil();
  return DateTime(now.year, now.month + months, now.day);
}

/// Milestones (25/50/75/100%) reached by [saved] of [target].
List<int> goalMilestones(int saved, int target) => [
  for (final m in const [25, 50, 75, 100])
    if (target > 0 && saved * 100 >= target * m) m,
];

// ─── Bills, subscriptions, income ──────────────────────────────────────

abstract final class RecurKind {
  static const bill = 'bill';
  static const subscription = 'subscription';
  static const income = 'income';
}

abstract final class RecurStatus {
  static const active = 'active';
  static const paused = 'paused';
  static const cancelled = 'cancelled';
}

String recurKind(TrackerRecord r) =>
    r.str(FinField.rkind) ??
    (r.str(FinField.type) == TxnType.income ? RecurKind.income : RecurKind.bill);

String recurStatus(TrackerRecord r) => r.str(FinField.status) ?? RecurStatus.active;

bool recurActive(TrackerRecord r) => recurStatus(r) == RecurStatus.active;

enum BillState { upcoming, dueSoon, overdue, partial, paid, cancelled }

class BillView {
  const BillView({
    required this.bill,
    required this.due,
    required this.paid,
    required this.state,
    required this.payments,
  });

  final TrackerRecord bill;

  /// The current open occurrence (its next due date).
  final DateTime? due;

  /// Paid so far towards [due].
  final int paid;
  final BillState state;

  /// Every payment ever recorded for this bill, newest first.
  final List<TrackerRecord> payments;

  int get amount => bill.amount ?? 0;
  int get outstanding => (amount - paid).clamp(0, 1 << 62);
}

String _dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String dueKey(DateTime d) => _dayKey(d);

BillView billView(
  TrackerRecord bill,
  Iterable<TrackerRecord> txns,
  DateTime now, {
  int soonDays = 3,
}) {
  final payments = [
    for (final t in txns)
      if (t.str(FinField.recurringId) == bill.id) t,
  ]..sort((a, b) => txnDate(b).compareTo(txnDate(a)));
  final due = bill.occurredAt;
  if (recurStatus(bill) == RecurStatus.cancelled || due == null) {
    return BillView(
      bill: bill,
      due: due,
      paid: 0,
      state: BillState.cancelled,
      payments: payments,
    );
  }
  final key = _dayKey(due);
  var paid = 0;
  for (final p in payments) {
    if (p.str(FinField.due) == key) paid += p.amount ?? 0;
  }
  final today = DateTime(now.year, now.month, now.day);
  final dueDay = DateTime(due.year, due.month, due.day);
  final state = paid > 0 && paid < (bill.amount ?? 0) && !bill.flag(FinField.variable)
      ? BillState.partial
      : dueDay.isBefore(today)
      ? BillState.overdue
      : dueDay.difference(today).inDays <= soonDays
      ? BillState.dueSoon
      : BillState.upcoming;
  return BillView(
    bill: bill,
    due: due,
    paid: paid,
    state: state,
    payments: payments,
  );
}

/// Occurrences of [r] in `[from, to)` (projected forward from its next
/// due date; paused/cancelled items have none).
List<DateTime> occurrencesBetween(
  TrackerRecord r,
  DateTime from,
  DateTime to, {
  int max = 60,
}) {
  if (!recurActive(r)) return const [];
  var next = r.occurredAt;
  if (next == null) return const [];
  final interval = r.str(FinField.interval) ?? RecurInterval.monthly;
  final out = <DateTime>[];
  var guard = 0;
  while (next!.isBefore(to) && out.length < max && guard++ < 1000) {
    if (!next.isBefore(from)) out.add(next);
    next = advanceDue(next, interval);
  }
  return out;
}

int annualEquivalent(TrackerRecord r) => monthlyEquivalent(r) * 12;

DateTime? trialEnd(TrackerRecord r) => _date(r.str(FinField.trialEnd));

const incomeSources = [
  'employment',
  'allowance',
  'gifts',
  'reimbursement',
  'freelance',
  'scholarship',
  'custom',
];

/// A planned split of an income amount, e.g. 20% to a goal.
class IncomeAllocation {
  const IncomeAllocation(this.label, this.percent, {this.goalId, this.budgetId});

  final String label;
  final int percent;
  final String? goalId;
  final String? budgetId;

  Map<String, Object?> toJson() => {
    'label': label,
    'percent': percent,
    'goal': ?goalId,
    'budget': ?budgetId,
  };

  static IncomeAllocation? fromJson(Object? v) {
    if (v is! Map || v['label'] is! String || v['percent'] is! num) return null;
    return IncomeAllocation(
      v['label'] as String,
      (v['percent'] as num).toInt(),
      goalId: v['goal'] as String?,
      budgetId: v['budget'] as String?,
    );
  }
}

List<IncomeAllocation> incomeAllocations(TrackerRecord r) {
  final raw = r.fields[FinField.allocation];
  if (raw is! List) return const [];
  return [for (final x in raw) ?IncomeAllocation.fromJson(x)];
}

// ─── Wishlist ──────────────────────────────────────────────────────────

abstract final class WishStatus {
  static const wanted = 'wanted';
  static const saving = 'saving';
  static const bought = 'bought';
  static const dropped = 'dropped';
  static const all = [wanted, saving, bought, dropped];
}

/// User-entered price history, oldest first: (date, cents).
List<(DateTime, int)> wishPrices(TrackerRecord w) {
  final raw = w.fields[FinField.prices];
  if (raw is! List) return const [];
  final out = <(DateTime, int)>[];
  for (final x in raw) {
    if (x is Map && x['d'] is String && x['c'] is num) {
      final d = DateTime.tryParse(x['d'] as String);
      if (d != null) out.add((d, (x['c'] as num).toInt()));
    }
  }
  out.sort((a, b) => a.$1.compareTo(b.$1));
  return out;
}

// ─── Calendar ──────────────────────────────────────────────────────────

enum FinEventKind { payday, bill, renewal, trialEnd, goal, budgetReset, wish }

class FinEvent {
  const FinEvent(this.date, this.kind, this.title, {this.amount, this.refId});

  final DateTime date;
  final FinEventKind kind;
  final String title;
  final int? amount;
  final String? refId;
}

/// Every money date in `[from, to)`, sorted.
List<FinEvent> financeCalendar({
  required Iterable<TrackerRecord> recurring,
  required Iterable<TrackerRecord> goals,
  required Iterable<TrackerRecord> budgets,
  required Iterable<TrackerRecord> wishes,
  required DateTime from,
  required DateTime to,
}) {
  final out = <FinEvent>[];
  for (final r in recurring) {
    final k = recurKind(r);
    final ev = switch (k) {
      RecurKind.income => FinEventKind.payday,
      RecurKind.subscription => FinEventKind.renewal,
      _ => FinEventKind.bill,
    };
    for (final d in occurrencesBetween(r, from, to)) {
      out.add(FinEvent(d, ev, r.title, amount: r.amount, refId: r.id));
    }
    final te = trialEnd(r);
    if (te != null && inRange(te, (from, to)) && recurActive(r)) {
      out.add(FinEvent(te, FinEventKind.trialEnd, r.title, refId: r.id));
    }
  }
  for (final g in goals) {
    final d = g.occurredAt;
    if (d != null && inRange(d, (from, to)) && !isArchived(g)) {
      out.add(FinEvent(d, FinEventKind.goal, g.title, amount: g.amount, refId: g.id));
    }
  }
  for (final b in budgets) {
    if (isArchived(b)) continue;
    final p = b.str(FinField.period) ?? BudgetPeriod.monthly;
    if (p == BudgetPeriod.custom || p == BudgetPeriod.once) continue;
    var w = budgetWindow(b, from);
    var guard = 0;
    while (w.$2.isBefore(to) && guard++ < 60) {
      if (!w.$2.isBefore(from)) {
        out.add(FinEvent(w.$2, FinEventKind.budgetReset, b.title, refId: b.id));
      }
      w = budgetWindow(b, w.$2);
    }
  }
  for (final w in wishes) {
    final d = w.occurredAt;
    final st = w.str(FinField.status) ?? WishStatus.wanted;
    if (d != null && inRange(d, (from, to)) && st != WishStatus.bought && st != WishStatus.dropped) {
      out.add(FinEvent(d, FinEventKind.wish, w.title, amount: w.amount, refId: w.id));
    }
  }
  out.sort((a, b) => a.date.compareTo(b.date));
  return out;
}

// ─── CSV ───────────────────────────────────────────────────────────────

String csvCell(Object? v) {
  final s = '${v ?? ''}';
  return s.contains(RegExp(r'[",\n]')) ? '"${s.replaceAll('"', '""')}"' : s;
}

/// Parses CSV text into rows (handles quotes, escaped quotes, CRLF).
List<List<String>> parseCsv(String text) {
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var quoted = false;
  for (var i = 0; i < text.length; i++) {
    final ch = text[i];
    if (quoted) {
      if (ch == '"') {
        if (i + 1 < text.length && text[i + 1] == '"') {
          cell.write('"');
          i++;
        } else {
          quoted = false;
        }
      } else {
        cell.write(ch);
      }
    } else if (ch == '"') {
      quoted = true;
    } else if (ch == ',') {
      row.add(cell.toString());
      cell.clear();
    } else if (ch == '\n' || ch == '\r') {
      if (ch == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
      row.add(cell.toString());
      cell.clear();
      if (row.any((c) => c.isNotEmpty)) rows.add(row);
      row = <String>[];
    } else {
      cell.write(ch);
    }
  }
  row.add(cell.toString());
  if (row.any((c) => c.isNotEmpty)) rows.add(row);
  return rows;
}

/// Parses "12.34", "-1,234.50", "€12,50" into cents; null if not a number.
int? parseMoneyCents(String raw) {
  var s = raw.replaceAll(RegExp(r'[^0-9,.\-]'), '');
  if (s.isEmpty) return null;
  final lastComma = s.lastIndexOf(','), lastDot = s.lastIndexOf('.');
  if (lastComma > lastDot) {
    s = s.replaceAll('.', '').replaceAll(',', '.');
  } else {
    s = s.replaceAll(',', '');
  }
  final v = double.tryParse(s);
  return v == null ? null : (v * 100).round();
}

const csvHeader = [
  'date',
  'type',
  'title',
  'amount',
  'category',
  'subcategory',
  'account',
  'to_account',
  'merchant',
  'payment_method',
  'tags',
  'notes',
];

/// A transaction parsed from CSV, before it's saved.
class CsvTxn {
  const CsvTxn({
    required this.date,
    required this.type,
    required this.title,
    required this.cents,
    this.category,
    this.sub,
    this.account,
    this.toAccount,
    this.merchant,
    this.method,
    this.tags = const [],
    this.notes,
  });

  final DateTime date;
  final String type;
  final String title;
  final int cents;
  final String? category, sub, account, toAccount, merchant, method, notes;
  final List<String> tags;
}

/// Maps rows with a header to transactions. Negative amounts without a
/// type column become expenses; positive become income.
(List<CsvTxn>, int skipped) csvToTxns(List<List<String>> rows) {
  if (rows.isEmpty) return (const [], 0);
  final head = [for (final h in rows.first) h.trim().toLowerCase().replaceAll(' ', '_')];
  int col(List<String> names) {
    for (final n in names) {
      final i = head.indexOf(n);
      if (i >= 0) return i;
    }
    return -1;
  }

  final cDate = col(['date', 'occurred_at', 'posted', 'transaction_date']);
  final cAmount = col(['amount', 'value', 'cents']);
  if (cDate < 0 || cAmount < 0) return (const [], rows.length - 1);
  final cType = col(['type', 'kind']);
  final cTitle = col(['title', 'description', 'name', 'payee']);
  final cCat = col(['category']);
  final cSub = col(['subcategory', 'sub_category']);
  final cAcc = col(['account', 'from_account']);
  final cTo = col(['to_account']);
  final cMerch = col(['merchant', 'store']);
  final cMethod = col(['payment_method', 'method']);
  final cTags = col(['tags']);
  final cNotes = col(['notes', 'note', 'memo']);
  String? at(List<String> r, int i) {
    if (i < 0 || i >= r.length) return null;
    final v = r[i].trim();
    return v.isEmpty ? null : v;
  }

  final out = <CsvTxn>[];
  var skipped = 0;
  for (final r in rows.skip(1)) {
    final d = DateTime.tryParse(at(r, cDate) ?? '');
    final c = parseMoneyCents(at(r, cAmount) ?? '');
    if (d == null || c == null || c == 0) {
      skipped++;
      continue;
    }
    var type = at(r, cType)?.toLowerCase();
    if (type == null || !TxnType.all.contains(type)) {
      type = c < 0 ? TxnType.expense : TxnType.income;
    }
    out.add(
      CsvTxn(
        date: d,
        type: type,
        title: at(r, cTitle) ?? '',
        cents: c.abs(),
        category: at(r, cCat),
        sub: at(r, cSub),
        account: at(r, cAcc),
        toAccount: at(r, cTo),
        merchant: at(r, cMerch),
        method: at(r, cMethod),
        tags: (at(r, cTags) ?? '')
            .split(RegExp(r'[;|]'))
            .map((t) => t.trim())
            .where((t) => t.isNotEmpty)
            .toList(),
        notes: at(r, cNotes),
      ),
    );
  }
  return (out, skipped);
}

/// A fingerprint for spotting duplicates: same day, type, amount and title.
String txnFingerprint(DateTime d, String type, int cents, String title) =>
    '${_dayKey(d)}|$type|$cents|${title.trim().toLowerCase()}';

String txnFingerprintOf(TrackerRecord t) =>
    txnFingerprint(txnDate(t), txnType(t), t.amount ?? 0, t.title);
