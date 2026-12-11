// Nourish ↔ Finances: one shared ledger.
//
// A priced meal, drink, restaurant order or grocery trip keeps a "purchase"
// map in its `fin` field. When the purchase should be recorded, Finances gets
// one real transaction (kind finance.txn) that carries the same reference id
// (`nourishRef`). Balances, budgets and spending summaries in Finances are all
// computed from transactions, so that single record updates everything.
//
// Writes are made safe by reconciliation rather than one database
// transaction: the food record is saved first with status `pending` and the
// full purchase, then the expense is created, then the status becomes
// `linked`. If the app stops in between, [NrLedger.reconcile] finishes the job
// and never creates a second expense, because it always looks for an existing
// transaction with the reference first.
//
// Nothing here moves real money: these are Prism's own records.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'package:prism_plurality/core/database/database_providers.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/finance/utils/finance.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';
import 'package:prism_plurality/features/trackers/tracker_kinds.dart';

/// Who paid for something.
abstract final class NrPayer {
  static const me = 'me';
  static const other = 'other';
  static const shared = 'shared';
  static const gift = 'gift';
  static const recorded = 'recorded';
  static const none = 'none';
  static const all = [me, shared, other, gift, recorded, none];

  /// Whether Prism should hold a Finances record for this payer.
  static bool records(String p) => p == me || p == shared;
}

/// Link state of a purchase.
abstract final class NrLinkStatus {
  /// Saved here; the expense is still being written (or must be retried).
  static const pending = 'pending';

  /// The expense exists in Finances.
  static const linked = 'linked';

  /// Was linked, but the expense was deleted in Finances.
  static const missing = 'missing';

  /// No Finances record (paid by someone else, gift, opted out…).
  static const none = 'none';
}

/// Transaction fields that tie an expense to Nourish.
abstract final class NrTxnField {
  static const ref = 'nourishRef';
  static const id = 'nourishId';
  static const kind = 'nourishKind';
  static const role = 'nourishRole';
  static const source = 'source';
  static const sourceValue = 'nourish';
}

/// A price paid for food or drink, and how it reaches Finances.
class NrPurchase {
  const NrPurchase({
    required this.ref,
    this.payer = NrPayer.me,
    this.status = NrLinkStatus.none,
    this.txnId,
    this.subtotal,
    this.tax = 0,
    this.tip = 0,
    this.delivery = 0,
    this.service = 0,
    this.discount = 0,
    this.paidOverride,
    this.account,
    this.category = 'dining',
    this.sub,
    this.currency,
    this.merchant,
    this.date,
    this.receipts = const [],
    this.note,
    this.memberId,
    this.method,
    this.refunds = const [],
  });

  /// Persistent reference shared with the Finances record.
  final String ref;
  final String payer;
  final String status;
  final String? txnId;

  /// Price of the food before extras (cents). Null = no price entered.
  final int? subtotal;
  final int tax;
  final int tip;
  final int delivery;
  final int service;
  final int discount;

  /// What the user actually paid, when it differs from the computed total
  /// (a shared bill, a coupon…). Only this amount reaches Finances.
  final int? paidOverride;
  final String? account;
  final String category;
  final String? sub;
  final String? currency;
  final String? merchant;

  /// Purchase date; the food record's own time when null.
  final DateTime? date;
  final List<String> receipts;
  final String? note;
  final String? memberId;

  /// Cash, debit, credit, wallet… (free text, shown in Finances).
  final String? method;

  /// Refunds and reimbursements recorded against this purchase.
  final List<NrRefund> refunds;

  /// Total the bill came to.
  int? get total =>
      subtotal == null ? null : (subtotal! + tax + tip + delivery + service - discount).clamp(0, 1 << 40);

  /// Amount that leaves the user's pocket.
  int? get paid => paidOverride ?? total;

  bool get hasPrice => (paid ?? 0) > 0;
  bool get wantsRecord => NrPayer.records(payer) && hasPrice;

  static NrPurchase? fromRecord(TrackerRecord r) => fromJson(r.fields['fin']);

  static NrPurchase? fromJson(Object? v) {
    if (v is! Map) return null;
    final ref = v['ref'];
    if (ref is! String) return null;
    int? i(String k) => (v[k] as num?)?.toInt();
    List<String> ls(String k) => [
      for (final x in (v[k] as List? ?? const []))
        if (x is String) x,
    ];
    return NrPurchase(
      ref: ref,
      payer: v['payer'] as String? ?? NrPayer.me,
      status: v['status'] as String? ?? NrLinkStatus.none,
      txnId: v['txn'] as String?,
      subtotal: i('subtotal'),
      tax: i('tax') ?? 0,
      tip: i('tip') ?? 0,
      delivery: i('delivery') ?? 0,
      service: i('service') ?? 0,
      discount: i('discount') ?? 0,
      paidOverride: i('paid'),
      account: v['account'] as String?,
      category: v['category'] as String? ?? 'dining',
      sub: v['sub'] as String?,
      currency: v['currency'] as String?,
      merchant: v['merchant'] as String?,
      date: v['date'] is String ? DateTime.tryParse(v['date'] as String) : null,
      receipts: ls('receipts'),
      note: v['note'] as String?,
      memberId: v['member'] as String?,
      method: v['method'] as String?,
      refunds: [for (final x in (v['refunds'] as List? ?? const [])) ?NrRefund.fromJson(x)],
    );
  }

  Map<String, Object?> toJson() => {
    'ref': ref,
    'payer': payer,
    'status': status,
    'txn': ?txnId,
    'subtotal': ?subtotal,
    if (tax != 0) 'tax': tax,
    if (tip != 0) 'tip': tip,
    if (delivery != 0) 'delivery': delivery,
    if (service != 0) 'service': service,
    if (discount != 0) 'discount': discount,
    'paid': ?paidOverride,
    'account': ?account,
    'category': category,
    'sub': ?sub,
    'currency': ?currency,
    'merchant': ?merchant,
    'date': ?date?.toIso8601String(),
    if (receipts.isNotEmpty) 'receipts': receipts,
    'note': ?note,
    'member': ?memberId,
    'method': ?method,
    if (refunds.isNotEmpty) 'refunds': [for (final r in refunds) r.toJson()],
  };

  NrPurchase copyWith({
    String? payer,
    String? status,
    String? txnId,
    bool clearTxn = false,
    int? subtotal,
    bool clearSubtotal = false,
    int? tax,
    int? tip,
    int? delivery,
    int? service,
    int? discount,
    int? paidOverride,
    bool clearPaid = false,
    String? account,
    bool clearAccount = false,
    String? category,
    String? sub,
    String? currency,
    String? merchant,
    DateTime? date,
    List<String>? receipts,
    String? note,
    String? memberId,
    String? method,
    List<NrRefund>? refunds,
  }) => NrPurchase(
    ref: ref,
    payer: payer ?? this.payer,
    status: status ?? this.status,
    txnId: clearTxn ? null : (txnId ?? this.txnId),
    subtotal: clearSubtotal ? null : (subtotal ?? this.subtotal),
    tax: tax ?? this.tax,
    tip: tip ?? this.tip,
    delivery: delivery ?? this.delivery,
    service: service ?? this.service,
    discount: discount ?? this.discount,
    paidOverride: clearPaid ? null : (paidOverride ?? this.paidOverride),
    account: clearAccount ? null : (account ?? this.account),
    category: category ?? this.category,
    sub: sub ?? this.sub,
    currency: currency ?? this.currency,
    merchant: merchant ?? this.merchant,
    date: date ?? this.date,
    receipts: receipts ?? this.receipts,
    note: note ?? this.note,
    memberId: memberId ?? this.memberId,
    method: method ?? this.method,
    refunds: refunds ?? this.refunds,
  );

  static NrPurchase create({String payer = NrPayer.me, String category = 'dining'}) =>
      NrPurchase(ref: const Uuid().v4(), payer: payer, category: category);
}

/// Money back for a purchase (a refund from the shop, or someone paying
/// their share back).
class NrRefund {
  const NrRefund({
    required this.ref,
    required this.amount,
    required this.date,
    this.type = TxnType.refund,
    this.txnId,
    this.note,
  });
  final String ref;
  final int amount;
  final DateTime date;

  /// [TxnType.refund] or [TxnType.reimbursement].
  final String type;
  final String? txnId;
  final String? note;

  static NrRefund? fromJson(Object? v) {
    if (v is! Map || v['ref'] is! String || v['amount'] is! num) return null;
    return NrRefund(
      ref: v['ref'] as String,
      amount: (v['amount'] as num).toInt(),
      date: DateTime.tryParse(v['date'] as String? ?? '') ?? DateTime.now(),
      type: v['type'] as String? ?? TxnType.refund,
      txnId: v['txn'] as String?,
      note: v['note'] as String?,
    );
  }

  Map<String, Object?> toJson() => {
    'ref': ref,
    'amount': amount,
    'date': date.toIso8601String(),
    'type': type,
    'txn': ?txnId,
    'note': ?note,
  };
}

/// What [NrLedger.deleteFood] should do with a linked expense.
enum NrExpenseOnDelete { keep, remove }

/// Writes and keeps in step the Finances records behind Nourish purchases.
class NrLedger {
  NrLedger(this.ref);
  final Ref ref;

  TrackerNotifier get _t => ref.read(trackerNotifierProvider.notifier);
  Future<List<TrackerRecord>> _all() => ref.read(trackerRecordRepositoryProvider).getAll();

  /// The expense (role "expense") carrying [nourishRef], if any.
  static TrackerRecord? findExpense(Iterable<TrackerRecord> all, String nourishRef) {
    for (final r in all) {
      if (r.kind == TrackerKind.financeTxn &&
          r.str(NrTxnField.ref) == nourishRef &&
          (r.str(NrTxnField.role) ?? 'expense') == 'expense') {
        return r;
      }
    }
    return null;
  }

  /// Expenses close to [amount] around [date] that are not linked to
  /// anything yet: candidates to link instead of creating a duplicate
  /// (an imported bank transaction, or one typed into Finances by hand).
  static List<TrackerRecord> matchCandidates(
    Iterable<TrackerRecord> all, {
    required int amount,
    required DateTime date,
    String? account,
    int days = 3,
  }) {
    final out = <TrackerRecord>[];
    for (final r in all) {
      if (r.kind != TrackerKind.financeTxn) continue;
      if (txnType(r) != TxnType.expense) continue;
      if (r.str(NrTxnField.ref) != null) continue;
      if ((r.amount ?? 0) != amount) continue;
      if (account != null && r.str(FinField.account) != null && r.str(FinField.account) != account) continue;
      final d = r.occurredAt ?? r.createdAt;
      if (d.difference(date).inDays.abs() > days) continue;
      out.add(r);
    }
    out.sort(
      (a, b) => ((a.occurredAt ?? a.createdAt).difference(date).abs()).compareTo(
        (b.occurredAt ?? b.createdAt).difference(date).abs(),
      ),
    );
    return out;
  }

  Map<String, Object?> _txnFields(NrPurchase p, TrackerRecord food) => {
    FinField.type: TxnType.expense,
    FinField.category: p.category,
    FinField.sub: p.sub,
    FinField.account: p.account,
    FinField.merchant: p.merchant,
    FinField.method: p.method,
    FinField.currency: p.currency,
    FinField.receipts: p.receipts.isEmpty ? null : p.receipts,
    FinField.shared: p.payer == NrPayer.shared ? true : null,
    NrTxnField.ref: p.ref,
    NrTxnField.id: food.id,
    NrTxnField.kind: food.kind,
    NrTxnField.role: 'expense',
    NrTxnField.source: NrTxnField.sourceValue,
  };

  String _txnTitle(NrPurchase p, TrackerRecord food) {
    final m = p.merchant?.trim();
    if (m != null && m.isNotEmpty) return m;
    return food.title.isEmpty ? 'Food' : food.title;
  }

  String? _txnBody(NrPurchase p, TrackerRecord food) {
    final parts = <String>[
      if (p.merchant != null && food.title.isNotEmpty && food.title != p.merchant) food.title,
      if (p.note != null && p.note!.trim().isNotEmpty) p.note!.trim(),
    ];
    return parts.isEmpty ? null : parts.join('\n');
  }

  DateTime _when(NrPurchase p, TrackerRecord food) => p.date ?? food.occurredAt ?? food.createdAt;

  /// Creates [kind] with [fields] (and [purchase] when given), then records
  /// its expense when the purchase wants one. Returns the saved record.
  Future<TrackerRecord> createFood({
    required String kind,
    required String title,
    String? body,
    String? memberId,
    DateTime? at,
    List<String> tags = const [],
    bool isPrivate = false,
    String? parentId,
    required Map<String, Object?> fields,
    NrPurchase? purchase,
    bool record = false,
    String? linkTxnId,
  }) async {
    final p = purchase?.copyWith(
      status: (record || linkTxnId != null) && (purchase.wantsRecord || linkTxnId != null)
          ? NrLinkStatus.pending
          : NrLinkStatus.none,
      clearTxn: true,
    );
    final food = await _t.create(
      kind: kind,
      title: title,
      body: body,
      memberId: memberId,
      occurredAt: at ?? DateTime.now(),
      tags: tags,
      isPrivate: isPrivate,
      parentId: parentId,
      fields: {...fields, 'fin': p?.toJson()},
    );
    if (p == null || p.status != NrLinkStatus.pending) return food;
    if (linkTxnId != null) return linkExisting(food, linkTxnId);
    return _finish(food);
  }

  /// Ensures a pending purchase has exactly one expense, then marks it
  /// linked. Safe to call repeatedly.
  Future<TrackerRecord> _finish(TrackerRecord food) async {
    final p = NrPurchase.fromRecord(food);
    if (p == null || p.status != NrLinkStatus.pending) return food;
    if (!p.wantsRecord) {
      final next = food.withFields({'fin': p.copyWith(status: NrLinkStatus.none, clearTxn: true).toJson()});
      await _t.save(next);
      return next;
    }
    final all = await _all();
    var txn = findExpense(all, p.ref);
    if (txn == null) {
      txn = await _t.create(
        kind: TrackerKind.financeTxn,
        title: _txnTitle(p, food),
        body: _txnBody(p, food),
        amount: p.paid,
        occurredAt: _when(p, food),
        memberId: p.memberId ?? food.memberId,
        fields: _txnFields(p, food),
      );
    } else {
      txn = await _syncTxn(txn, p, food);
    }
    final next = food.withFields({'fin': p.copyWith(status: NrLinkStatus.linked, txnId: txn.id).toJson()});
    await _t.save(next);
    return next;
  }

  Future<TrackerRecord> _syncTxn(TrackerRecord txn, NrPurchase p, TrackerRecord food) async {
    final next = txn
        .copyWith(
          title: _txnTitle(p, food),
          body: _txnBody(p, food),
          amount: p.paid,
          occurredAt: _when(p, food),
          memberId: p.memberId ?? food.memberId,
        )
        .withFields(_txnFields(p, food));
    await _t.save(next);
    return next;
  }

  /// Saves an edited food record and keeps its expense in step: price,
  /// account, date and category changes update the same transaction; a
  /// purchase that no longer needs a record asks the caller (through
  /// [onNoLongerRecorded]) whether to remove the old expense.
  Future<TrackerRecord> saveFood(
    TrackerRecord edited, {
    NrPurchase? purchase,
    bool record = false,
    bool removeExpenseIfUnrecorded = false,
  }) async {
    final before = NrPurchase.fromRecord(edited);
    final all = await _all();
    final existing = before == null ? null : findExpense(all, before.ref);

    if (purchase == null) {
      // Price removed altogether.
      if (existing != null && removeExpenseIfUnrecorded) await _t.delete(existing.id, children: false);
      if (existing != null && !removeExpenseIfUnrecorded) await _detach(existing);
      final next = edited.withFields({'fin': null});
      await _t.save(next);
      return next;
    }

    // Keep the original reference so the same expense is updated.
    var p = before == null ? purchase : NrPurchase.fromJson({...purchase.toJson(), 'ref': before.ref})!;
    final wants = record && p.wantsRecord;
    if (existing != null && wants) {
      p = p.copyWith(status: NrLinkStatus.linked, txnId: existing.id);
      final next = edited.withFields({'fin': p.toJson()});
      await _t.save(next);
      await _syncTxn(existing, p, next);
      return next;
    }
    if (existing != null && !wants) {
      if (removeExpenseIfUnrecorded) {
        await _t.delete(existing.id, children: false);
      } else {
        await _detach(existing);
      }
      final next = edited.withFields({'fin': p.copyWith(status: NrLinkStatus.none, clearTxn: true).toJson()});
      await _t.save(next);
      return next;
    }
    if (wants) {
      final next = edited.withFields({
        'fin': p.copyWith(status: NrLinkStatus.pending, clearTxn: true).toJson(),
      });
      await _t.save(next);
      return _finish(next);
    }
    final next = edited.withFields({'fin': p.copyWith(status: NrLinkStatus.none, clearTxn: true).toJson()});
    await _t.save(next);
    return next;
  }

  /// Links [food]'s purchase to a transaction that already exists in
  /// Finances (e.g. imported from a bank) instead of creating a new one.
  Future<TrackerRecord> linkExisting(TrackerRecord food, String txnId) async {
    final p = NrPurchase.fromRecord(food) ?? NrPurchase.create();
    final all = await _all();
    final txn = all.where((r) => r.id == txnId).firstOrNull;
    if (txn == null) return _finish(food);
    final prior = txn.str(NrTxnField.ref);
    if (prior != null && prior != p.ref) {
      throw StateError('That transaction is already linked to another food record.');
    }
    // An expense created earlier for this purchase would now be a duplicate.
    final dup = findExpense(all, p.ref);
    if (dup != null && dup.id != txn.id) await _t.delete(dup.id, children: false);
    await _t.save(
      txn.withFields({
        NrTxnField.ref: p.ref,
        NrTxnField.id: food.id,
        NrTxnField.kind: food.kind,
        NrTxnField.role: 'expense',
      }),
    );
    final next = food.withFields({
      'fin': p
          .copyWith(
            status: NrLinkStatus.linked,
            txnId: txn.id,
            paidOverride: txn.amount,
            account: txn.str(FinField.account),
            payer: NrPayer.records(p.payer) ? p.payer : NrPayer.me,
          )
          .toJson(),
    });
    await _t.save(next);
    return next;
  }

  /// Removes the Nourish tags from an expense so it stands on its own.
  Future<void> _detach(TrackerRecord txn) => _t.save(
    txn.withFields({NrTxnField.ref: null, NrTxnField.id: null, NrTxnField.kind: null, NrTxnField.role: null}),
  );

  /// Deletes a food record. Its expense is kept (as a plain Finances
  /// record) or removed as the user chose; refunds follow the same choice.
  Future<void> deleteFood(TrackerRecord food, {NrExpenseOnDelete expense = NrExpenseOnDelete.keep}) async {
    final p = NrPurchase.fromRecord(food);
    if (p != null) {
      final all = await _all();
      final linked = [
        for (final r in all)
          if (r.kind == TrackerKind.financeTxn &&
              r.str(NrTxnField.ref) != null &&
              (r.str(NrTxnField.ref) == p.ref || p.refunds.any((x) => x.ref == r.str(NrTxnField.ref))))
            r,
      ];
      for (final r in linked) {
        if (expense == NrExpenseOnDelete.remove) {
          await _t.delete(r.id, children: false);
        } else {
          await _detach(r);
        }
      }
    }
    await _t.delete(food.id);
  }

  /// Records money coming back for [food]'s purchase.
  Future<TrackerRecord> addRefund(
    TrackerRecord food, {
    required int amount,
    required DateTime date,
    String type = TxnType.refund,
    String? note,
  }) async {
    final p = NrPurchase.fromRecord(food);
    if (p == null) throw StateError('No purchase to refund.');
    final r = NrRefund(ref: const Uuid().v4(), amount: amount, date: date, type: type, note: note);
    TrackerRecord? txn;
    if (p.status == NrLinkStatus.linked) {
      txn = await _t.create(
        kind: TrackerKind.financeTxn,
        title: p.merchant ?? food.title,
        body: note,
        amount: amount,
        occurredAt: date,
        memberId: p.memberId ?? food.memberId,
        fields: {
          FinField.type: type,
          FinField.category: type == TxnType.refund ? p.category : 'refunds',
          FinField.account: p.account,
          FinField.merchant: p.merchant,
          FinField.currency: p.currency,
          NrTxnField.ref: r.ref,
          NrTxnField.id: food.id,
          NrTxnField.kind: food.kind,
          NrTxnField.role: 'refund',
          NrTxnField.source: NrTxnField.sourceValue,
        },
      );
    }
    final withTxn = NrRefund(ref: r.ref, amount: amount, date: date, type: type, note: note, txnId: txn?.id);
    final next = food.withFields({
      'fin': p.copyWith(refunds: [...p.refunds, withTxn]).toJson(),
    });
    await _t.save(next);
    return next;
  }

  /// Finishes interrupted writes and notices expenses deleted in Finances.
  /// Returns how many records were changed.
  Future<int> reconcile() async {
    final all = await _all();
    var changed = 0;
    final byRef = <String, TrackerRecord>{};
    for (final r in all) {
      if (r.kind == TrackerKind.financeTxn && (r.str(NrTxnField.role) ?? 'expense') == 'expense') {
        final k = r.str(NrTxnField.ref);
        if (k != null) byRef.putIfAbsent(k, () => r);
      }
    }
    for (final r in all) {
      if (!r.kind.startsWith('nutri.')) continue;
      final p = NrPurchase.fromRecord(r);
      if (p == null) continue;
      if (p.status == NrLinkStatus.pending) {
        await _finish(r);
        changed++;
      } else if (p.status == NrLinkStatus.linked && byRef[p.ref] == null) {
        // Deleted in Finances: the meal stays; it just loses its link.
        await _t.save(
          r.withFields({'fin': p.copyWith(status: NrLinkStatus.missing, clearTxn: true).toJson()}),
        );
        changed++;
      }
    }
    return changed;
  }
}

final nrLedgerProvider = Provider<NrLedger>(NrLedger.new);

/// Balance of [account] after a purchase of [cents], for the preview.
/// Credit accounts track what is owed: a purchase makes the balance more
/// negative (more owed) rather than touching any other account.
({int before, int after}) nrBalancePreview(
  TrackerRecord account,
  Iterable<TrackerRecord> txns,
  int cents, {
  String? excludeTxnId,
}) {
  final before = accountBalance(account, txns.where((t) => t.id != excludeTxnId));
  return (before: before, after: before - cents);
}

bool nrIsCredit(TrackerRecord account) => account.str(FinField.accountType) == 'credit';
