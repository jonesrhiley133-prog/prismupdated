import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:prism_plurality/core/features/feature_state.dart';
import 'package:prism_plurality/core/services/local_notification_service.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/finance/providers/finance_providers.dart';
import 'package:prism_plurality/features/finance/utils/finance.dart';
import 'package:prism_plurality/shared/notify.dart';

/// One scheduled finance reminder.
class FinReminder {
  const FinReminder({required this.at, required this.title, required this.body});
  final DateTime at;
  final String title;
  final String body;
}

/// One budget alert to show now. [key] is remembered so the same alert for
/// the same budget period is never shown twice.
class FinBudgetAlert {
  const FinBudgetAlert({required this.key, required this.title, required this.body});
  final String key;
  final String title;
  final String body;
}

DateTime _at9(DateTime d) => DateTime(d.year, d.month, d.day, 9);

/// Reminders for upcoming bills, subscription renewals and trial ends.
/// Only active items, only future times, never more than [max].
///
/// With [discreet] the text has no amounts; with [locked] it doesn't even
/// name the item, since Finance is behind a lock.
List<FinReminder> planFinanceReminders({
  required List<TrackerRecord> recurring,
  required List<TrackerRecord> txns,
  required FinanceSettings s,
  required String Function(int cents) money,
  required DateTime now,
  int max = 400,
}) {
  if (!s.billReminders) return const [];
  final out = <FinReminder>[];
  final discreet = s.hideAmountsInNotifications || s.lock;
  for (final r in recurring) {
    final kind = recurKind(r);
    if (kind == RecurKind.income || !recurActive(r)) continue;
    final name = s.lock ? null : r.title.trim();
    final label = (name == null || name.isEmpty) ? null : name;
    final days = r.integer(FinField.remindDays) ?? s.remindDays;

    final trial = trialEnd(r);
    if (kind == RecurKind.subscription && trial != null) {
      final at = _at9(trial.subtract(Duration(days: days.clamp(0, 30))));
      if (at.isAfter(now)) {
        out.add(FinReminder(
          at: at,
          title: 'Trial ending',
          body: label == null ? 'A free trial ends soon.' : 'The $label trial ends soon.',
        ));
      }
    }

    final v = billView(r, txns, now);
    final due = v.due;
    if (due == null || v.state == BillState.paid || (v.paid > 0 && v.outstanding <= 0)) continue;
    final amount = discreet || v.outstanding <= 0 ? '' : ' (${money(v.outstanding)})';
    final noun = kind == RecurKind.subscription ? 'renewal' : 'bill';
    final what = label ?? (kind == RecurKind.subscription ? 'A subscription' : 'A bill');
    if (days > 0) {
      final ahead = _at9(due.subtract(Duration(days: days.clamp(1, 30))));
      if (ahead.isAfter(now)) {
        out.add(FinReminder(
          at: ahead,
          title: kind == RecurKind.subscription ? 'Upcoming renewal' : 'Bill coming up',
          body: '$what$amount is due in $days ${days == 1 ? 'day' : 'days'}.',
        ));
      }
    }
    final onDay = _at9(due);
    if (onDay.isAfter(now)) {
      out.add(FinReminder(
        at: onDay,
        title: kind == RecurKind.subscription ? 'Renewal today' : 'Bill due today',
        body: label == null ? 'A $noun is due today$amount.' : '$label is due today$amount.',
      ));
    }
  }
  out.sort((a, b) => a.at.compareTo(b.at));
  return out.length > max ? out.sublist(0, max) : out;
}

/// Budgets that have reached 80% or gone over in their current period.
List<FinBudgetAlert> planBudgetAlerts({
  required List<TrackerRecord> budgets,
  required List<TrackerRecord> txns,
  required FinanceSettings s,
  required DateTime now,
}) {
  if (!s.budgetAlerts) return const [];
  final out = <FinBudgetAlert>[];
  for (final b in budgets) {
    if (b.flag(FinField.archived)) continue;
    final st = budgetStatus(b, txns, now);
    if (st.available <= 0) continue;
    final level = st.over ? 'over' : (st.approaching ? 'near' : null);
    if (level == null) continue;
    final period = dueKey(st.window.$1);
    final name = s.lock ? null : b.title.trim();
    final label = (name == null || name.isEmpty) ? 'A budget' : 'Your $name budget';
    out.add(FinBudgetAlert(
      key: '${b.id}|$period|$level',
      title: st.over ? 'Budget over its limit' : 'Budget almost used',
      body: st.over
          ? '$label has gone past its limit for this period.'
          : '$label is ${(st.fraction * 100).round()}% used for this period.',
    ));
  }
  return out;
}

/// Keeps Finance notifications in step with the records: reschedules bill
/// reminders when anything changes and shows each budget alert once.
class FinanceNotificationScheduler {
  FinanceNotificationScheduler(this.ref);
  final Ref ref;
  Timer? _debounce;
  Timer? _tick;
  bool _busy = false;
  String? _sig;

  static const _deliveredKey = 'finance.notify.delivered';
  static const _slotKey = 'finance.notify.slot';

  void start() {
    void kick() {
      _debounce?.cancel();
      _debounce = Timer(const Duration(seconds: 3), _run);
    }

    ref.listen(financeRecurringProvider, (_, _) => kick(), fireImmediately: true);
    ref.listen(financeBudgetsProvider, (_, _) => kick());
    ref.listen(financeTxnsProvider, (_, _) => kick());
    ref.listen(financeSettingsProvider, (_, _) => kick());
    _tick = Timer.periodic(const Duration(hours: 1), (_) => kick());
  }

  void dispose() {
    _debounce?.cancel();
    _tick?.cancel();
  }

  Future<void> _run() async {
    if (kIsWeb || _busy) return;
    _busy = true;
    try {
      await _schedule();
      await _alerts();
    } catch (e) {
      debugPrint('[Finance] notifications failed: $e');
    } finally {
      _busy = false;
    }
  }

  Future<void> _schedule() async {
    final on = isFeatureOn(ref, 'finance');
    final plan = on
        ? planFinanceReminders(
            recurring: ref.read(financeRecurringProvider),
            txns: ref.read(financeTxnsProvider),
            s: ref.read(financeSettingsProvider),
            money: ref.read(financeMoneyFormatterProvider),
            now: DateTime.now(),
          )
        : const <FinReminder>[];
    final sig = plan.map((p) => '${p.at.millisecondsSinceEpoch}${p.title}${p.body}').join('|');
    if (sig == _sig) return;
    _sig = sig;
    final svc = ref.read(localNotificationServiceProvider);
    await svc.cancelRange(PrismNotify.financeBase, 500);
    final details = PrismNotify.details('prism_finance', 'Finance');
    for (final (i, p) in plan.take(500).indexed) {
      await svc.scheduleOneShot(
        id: PrismNotify.financeBase + i,
        title: p.title,
        body: p.body,
        scheduledFor: p.at,
        details: details,
      );
    }
  }

  Future<void> _alerts() async {
    if (!isFeatureOn(ref, 'finance')) return;
    final alerts = planBudgetAlerts(
      budgets: ref.read(financeBudgetsProvider),
      txns: ref.read(financeBaseTxnsProvider),
      s: ref.read(financeSettingsProvider),
      now: DateTime.now(),
    );
    final prefs = await SharedPreferences.getInstance();
    final delivered = (prefs.getStringList(_deliveredKey) ?? const <String>[]).toList();
    final fresh = [for (final a in alerts) if (!delivered.contains(a.key)) a];
    if (fresh.isEmpty) return;
    final svc = ref.read(localNotificationServiceProvider);
    final details = PrismNotify.details('prism_finance', 'Finance');
    final slot = prefs.getInt(_slotKey) ?? 0;
    for (final (i, a) in fresh.take(5).indexed) {
      await svc.showImmediate(
        id: PrismNotify.financeBase + 500 + (slot + i) % 500,
        title: a.title,
        body: a.body,
        details: details,
      );
    }
    delivered.addAll(fresh.map((a) => a.key));
    await prefs.setStringList(
      _deliveredKey,
      delivered.length > 400 ? delivered.sublist(delivered.length - 400) : delivered,
    );
    await prefs.setInt(_slotKey, (slot + fresh.length) % 500);
  }
}

final financeNotificationSchedulerProvider = Provider<FinanceNotificationScheduler>((ref) {
  final s = FinanceNotificationScheduler(ref)..start();
  ref.onDispose(s.dispose);
  return s;
});

/// Starts Finance notifications a little after launch.
final financeBootProvider = Provider<void>((ref) {
  final t = Timer(const Duration(seconds: 12), () {
    if (!ref.mounted || !isFeatureOn(ref, 'finance')) return;
    ref.read(financeNotificationSchedulerProvider);
  });
  ref.onDispose(t.cancel);
});
