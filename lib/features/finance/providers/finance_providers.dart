import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:prism_plurality/core/database/database_providers.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/domain/preferences/finance_preferences.dart';
import 'package:prism_plurality/features/finance/utils/finance.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';
import 'package:prism_plurality/features/trackers/tracker_kinds.dart';
import 'package:prism_plurality/features/work/utils/money.dart';

final financeCurrencyProvider = StreamProvider<String>(
  (ref) => ref
      .watch(appPreferenceRepositoryProvider)
      .watch(financeCurrencyPreference),
);

final financeHideAmountsProvider = StreamProvider<bool>(
  (ref) => ref
      .watch(appPreferenceRepositoryProvider)
      .watch(financeHideAmountsPreference),
);

/// Formats cents in the Finance currency, or a mask when amounts are
/// hidden.
final financeMoneyFormatterProvider = Provider<String Function(int cents)>((
  ref,
) {
  final code = ref.watch(financeCurrencyProvider).value ?? 'USD';
  final hide = ref.watch(financeHideAmountsProvider).value ?? false;
  return (cents) => hide ? '••••' : formatMoneyCents(cents, code);
});

List<TrackerRecord> _kind(Ref ref, String kind) =>
    ref.watch(trackerKindProvider(kind)).value ?? const [];

final financeTxnsProvider = Provider<List<TrackerRecord>>(
  (ref) => _kind(ref, TrackerKind.financeTxn),
);
final financeAccountsProvider = Provider<List<TrackerRecord>>(
  (ref) =>
      [..._kind(ref, TrackerKind.financeAccount)]
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder)),
);
final financeBudgetsProvider = Provider<List<TrackerRecord>>(
  (ref) => _kind(ref, TrackerKind.financeBudget),
);
final financeGoalsProvider = Provider<List<TrackerRecord>>(
  (ref) => _kind(ref, TrackerKind.financeGoal),
);
final financeRecurringProvider = Provider<List<TrackerRecord>>(
  (ref) => [..._kind(ref, TrackerKind.financeRecurring)]
    ..sort(
      (a, b) =>
          (a.occurredAt ?? a.createdAt).compareTo(b.occurredAt ?? b.createdAt),
    ),
);

/// Records due recurring transactions. Items with auto-add on are posted
/// automatically (catching up missed periods); the rest stay "due" until
/// the user adds or skips them.
class FinanceRecurringRunner {
  FinanceRecurringRunner(this._notifier);

  final TrackerNotifier _notifier;

  Future<int> postDue(
    Iterable<TrackerRecord> recurring,
    DateTime today, {
    bool onlyAuto = true,
  }) async {
    var posted = 0;
    for (final r in recurring) {
      if (onlyAuto && !r.flag(FinField.autoAdd)) continue;
      if (!recurActive(r)) continue;
      final due = dueOccurrences(r, today);
      if (due.isEmpty) continue;
      for (final d in due) {
        await postOccurrence(r, d);
        posted++;
      }
    }
    return posted;
  }

  Future<void> postOccurrence(TrackerRecord r, DateTime due) async {
    await _notifier.create(
      kind: TrackerKind.financeTxn,
      title: r.title,
      amount: r.amount,
      occurredAt: due,
      fields: {
        FinField.type: r.str(FinField.type) ?? TxnType.expense,
        FinField.category: r.str(FinField.category),
        FinField.account: r.str(FinField.account),
        FinField.toAccount: r.str(FinField.toAccount),
        FinField.recurringId: r.id,
        FinField.due: dueKey(due),
      },
      memberId: r.memberId,
    );
    await skipOccurrence(r, due);
  }

  /// Moves the next due date past [due] without posting.
  Future<void> skipOccurrence(TrackerRecord r, DateTime due) => _notifier.save(
    r.copyWith(
      occurredAt: advanceDue(
        due,
        r.str(FinField.interval) ?? RecurInterval.monthly,
      ),
    ),
  );
}

final financeRecurringRunnerProvider = Provider<FinanceRecurringRunner>(
  (ref) => FinanceRecurringRunner(ref.read(trackerNotifierProvider.notifier)),
);

final financeWishesProvider = Provider<List<TrackerRecord>>(
  (ref) => [..._kind(ref, TrackerKind.financeWish)]
    ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder)),
);

/// A user-defined category (built-ins are translated in finance_labels).
class FinCategory {
  const FinCategory({
    required this.key,
    required this.label,
    required this.income,
    this.icon,
    this.color,
    this.parent,
  });

  final String key;
  final String label;
  final bool income;
  final String? icon;
  final int? color;

  /// Parent category key, for subcategories.
  final String? parent;

  Map<String, Object?> toJson() => {
    'key': key,
    'label': label,
    'income': income,
    'icon': ?icon,
    'color': ?color,
    'parent': ?parent,
  };

  static FinCategory? fromJson(Object? v) {
    if (v is! Map || v['key'] is! String) return null;
    return FinCategory(
      key: v['key'] as String,
      label: (v['label'] as String?) ?? v['key'] as String,
      income: v['income'] == true,
      icon: v['icon'] as String?,
      color: (v['color'] as num?)?.toInt(),
      parent: v['parent'] as String?,
    );
  }
}

/// Finance settings live in one synced record (kind `finance.settings`).
class FinanceSettings {
  const FinanceSettings(this.record);

  final TrackerRecord? record;

  Map<String, dynamic> get _f => record?.fields ?? const {};
  bool _b(String k, bool d) => _f[k] is bool ? _f[k] as bool : d;

  /// Offer the current fronter as the responsible alter (never applied
  /// automatically).
  bool get suggestFronter => _b('suggestFronter', false);
  bool get lock => _b('lock', false);
  bool get budgetAlerts => _b('budgetAlerts', true);
  bool get billReminders => _b('billReminders', true);
  bool get hideAmountsInNotifications => _b('quietNotifications', true);
  bool get showInCalendar => _b('showInCalendar', false);
  bool get showInTimeline => _b('showInTimeline', false);
  int get remindDays => (_f['remindDays'] as num?)?.toInt() ?? 2;
  String get range => _f['range'] as String? ?? 'month';
  List<String> get overviewModules {
    final v = _f['overview'];
    return v is List ? [for (final x in v) if (x is String) x] : defaultOverviewModules;
  }

  List<FinCategory> get categories {
    final v = _f['categories'];
    return v is List ? [for (final x in v) ?FinCategory.fromJson(x)] : const [];
  }

  /// Built-in category keys the user hid from pickers.
  List<String> get hiddenCategories {
    final v = _f['hiddenCategories'];
    return v is List ? [for (final x in v) if (x is String) x] : const [];
  }

  /// Per-category colour/icon overrides for built-ins: key → {icon,color}.
  Map<String, Map<String, Object?>> get styleOverrides {
    final v = _f['styles'];
    if (v is! Map) return const {};
    return {
      for (final e in v.entries)
        if (e.key is String && e.value is Map)
          e.key as String: Map<String, Object?>.from(e.value as Map),
    };
  }
}

const defaultOverviewModules = [
  'balance',
  'cashflow',
  'obligations',
  'budgets',
  'savings',
  'accounts',
  'recent',
];

const allOverviewModules = [
  ...defaultOverviewModules,
  'categories',
  'wishlist',
  'work',
];

final financeSettingsProvider = Provider<FinanceSettings>((ref) {
  final list = _kind(ref, TrackerKind.financeSettings);
  return FinanceSettings(list.isEmpty ? null : list.first);
});

/// Writes [changes] into the settings record, creating it on first use.
Future<void> updateFinanceSettings(
  WidgetRef ref,
  Map<String, Object?> changes,
) async {
  final n = ref.read(trackerNotifierProvider.notifier);
  final rec = ref.read(financeSettingsProvider).record;
  if (rec == null) {
    await n.create(
      kind: TrackerKind.financeSettings,
      title: 'Finance settings',
      fields: changes,
      isPrivate: true,
    );
  } else {
    await n.save(rec.withFields(changes));
  }
}

/// Account id → ISO currency (defaulting to the Finance currency).
final financeAccountCurrencyProvider = Provider<Map<String, String>>((ref) {
  final base = ref.watch(financeCurrencyProvider).value ?? 'USD';
  return {
    for (final a in ref.watch(financeAccountsProvider))
      a.id: a.str(FinField.currency) ?? base,
  };
});

/// Transactions in the Finance currency — the ones safe to add together.
/// Records in other currencies are kept and shown, never converted.
final financeBaseTxnsProvider = Provider<List<TrackerRecord>>((ref) {
  final base = ref.watch(financeCurrencyProvider).value ?? 'USD';
  final cur = ref.watch(financeAccountCurrencyProvider);
  return [
    for (final t in ref.watch(financeTxnsProvider))
      if ((t.str(FinField.currency) ??
              cur[t.str(FinField.account)] ??
              base) ==
          base)
        t,
  ];
});

/// Formats cents in a given currency, honouring the hide toggle.
final financeMoneyInProvider =
    Provider<String Function(int cents, String? currency)>((ref) {
      final code = ref.watch(financeCurrencyProvider).value ?? 'USD';
      final hide = ref.watch(financeHideAmountsProvider).value ?? false;
      return (cents, currency) =>
          hide ? '••••' : formatMoneyCents(cents, currency ?? code);
    });

/// Bill actions shared by the Bills tab, calendar and notifications.
class FinanceBillActions {
  FinanceBillActions(this._notifier);

  final TrackerNotifier _notifier;

  /// Records a payment towards the bill's current due date. When it
  /// covers the amount (or the bill is variable) the due date advances.
  Future<void> pay(
    TrackerRecord bill,
    int cents, {
    required DateTime paidAt,
    String? accountId,
    int alreadyPaid = 0,
  }) async {
    final due = bill.occurredAt ?? paidAt;
    await _notifier.create(
      kind: TrackerKind.financeTxn,
      title: bill.title,
      amount: cents,
      occurredAt: paidAt,
      memberId: bill.memberId,
      fields: {
        FinField.type: bill.str(FinField.type) ?? TxnType.expense,
        FinField.category: bill.str(FinField.category) ?? 'utilities',
        FinField.account: accountId ?? bill.str(FinField.account),
        FinField.recurringId: bill.id,
        FinField.due: dueKey(due),
        FinField.shared: bill.flag(FinField.shared) ? true : null,
      },
    );
    final full =
        bill.flag(FinField.variable) || alreadyPaid + cents >= (bill.amount ?? 0);
    if (full) {
      await _notifier.save(
        bill.copyWith(
          occurredAt: advanceDue(
            due,
            bill.str(FinField.interval) ?? RecurInterval.monthly,
          ),
        ),
      );
    }
  }

  Future<void> postpone(TrackerRecord bill, DateTime to) {
    final from = bill.occurredAt;
    final history = [
      ...((bill.fields[FinField.postponed] as List?) ?? const []),
      if (from != null) {'from': dueKey(from), 'to': dueKey(to)},
    ];
    return _notifier.save(
      bill.copyWith(occurredAt: to).withFields({FinField.postponed: history}),
    );
  }

  Future<void> setStatus(TrackerRecord r, String status, {String? note}) =>
      _notifier.save(
        r.withFields({
          FinField.status: status == RecurStatus.active ? null : status,
          if (note != null) FinField.cancelNote: note.isEmpty ? null : note,
        }),
      );
}

final financeBillActionsProvider = Provider<FinanceBillActions>(
  (ref) => FinanceBillActions(ref.read(trackerNotifierProvider.notifier)),
);
