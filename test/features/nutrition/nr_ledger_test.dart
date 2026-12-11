import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:prism_plurality/core/database/database_providers.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/domain/repositories/entity_repository.dart';
import 'package:prism_plurality/features/finance/utils/finance.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_catalog.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_data.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_finance.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';
import 'package:prism_plurality/features/trackers/tracker_kinds.dart';

class _Repo implements EntityRepository<TrackerRecord> {
  final rows = <TrackerRecord>[];
  @override
  Stream<List<TrackerRecord>> watchAll() async* {
    yield [...rows];
  }

  @override
  Future<List<TrackerRecord>> getAll() async => [...rows];
  @override
  Future<TrackerRecord?> getById(String id) async => rows.where((r) => r.id == id).firstOrNull;
  @override
  Future<void> create(TrackerRecord item) async => rows.add(item);
  @override
  Future<void> update(TrackerRecord item) async => rows[rows.indexWhere((r) => r.id == item.id)] = item;
  @override
  Future<void> delete(String id) async => rows.removeWhere((r) => r.id == id);
}

TrackerRecord _account(String id, int opening, {String type = 'checking'}) {
  final t = DateTime(2026, 1, 1);
  return TrackerRecord(
    id: id,
    kind: TrackerKind.financeAccount,
    title: id,
    body: '',
    amount: opening,
    data: jsonEncode({FinField.accountType: type}),
    createdAt: t,
    modifiedAt: t,
  );
}

TrackerRecord _txn(String id, int cents, DateTime at, {String? account}) => TrackerRecord(
  id: id,
  kind: TrackerKind.financeTxn,
  title: 'Imported',
  body: '',
  amount: cents,
  occurredAt: at,
  data: jsonEncode({FinField.type: TxnType.expense, FinField.account: ?account}),
  createdAt: at,
  modifiedAt: at,
);

typedef _H = ({ProviderContainer c, _Repo repo, NrLedger l});

_H _harness() {
  final repo = _Repo();
  final c = ProviderContainer(overrides: [trackerRecordRepositoryProvider.overrideWithValue(repo)]);
  c.listen(trackerRecordsProvider, (_, _) {});
  return (c: c, repo: repo, l: c.read(nrLedgerProvider));
}

List<TrackerRecord> _txns(_Repo r) => [
  for (final x in r.rows)
    if (x.kind == TrackerKind.financeTxn) x,
];
TrackerRecord _byId(_Repo r, String id) => r.rows.firstWhere((x) => x.id == id);
int _bal(_Repo r, String acct) => accountBalance(_byId(r, acct), _txns(r));

void main() {
  final when = DateTime(2026, 5, 2, 12, 30);

  test('restaurant order → linked expense → balance 150.00 − 12.49 = 137.51', () async {
    final h = _harness();
    h.repo.rows.add(_account('checking', 15000));
    final order = [
      const NrOrderItem(name: 'Chicken box', price: 1049),
      const NrOrderItem(name: 'Lemonade', size: 'Large', price: 200),
    ];
    final p = NrPurchase.create().copyWith(
      subtotal: nrItemsSubtotal(order),
      account: 'checking',
      merchant: 'Example Chicken',
    );
    expect(p.paid, 1249);
    final preview = nrBalancePreview(_byId(h.repo, 'checking'), _txns(h.repo), p.paid!);
    expect(preview.before, 15000);
    expect(preview.after, 13751);

    final meal = await h.l.createFood(
      kind: NrKind.meal,
      title: 'Lunch',
      at: when,
      fields: {
        'rest': 'local',
        'items': [for (final i in order) i.toJson()],
      },
      purchase: p,
      record: true,
    );
    final fin = NrPurchase.fromRecord(meal)!;
    expect(fin.status, NrLinkStatus.linked);
    expect(_txns(h.repo), hasLength(1));
    final txn = _txns(h.repo).single;
    expect(txn.id, fin.txnId);
    expect(txn.amount, 1249);
    expect(txn.str(NrTxnField.ref), fin.ref);
    expect(txn.str(FinField.category), 'dining');
    expect(txn.occurredAt, when);
    expect(_bal(h.repo, 'checking'), 13751);

    // Edit: price goes up with a tip → the same expense changes.
    final edited = await h.l.saveFood(_byId(h.repo, meal.id), purchase: fin.copyWith(tip: 200), record: true);
    expect(_txns(h.repo), hasLength(1));
    expect(_txns(h.repo).single.id, txn.id);
    expect(_txns(h.repo).single.amount, 1449);
    expect(NrPurchase.fromRecord(edited)!.ref, fin.ref);
    expect(_bal(h.repo, 'checking'), 13551);

    // Reconcile never duplicates.
    expect(await h.l.reconcile(), 0);
    expect(await h.l.reconcile(), 0);
    expect(_txns(h.repo), hasLength(1));
  });

  test('pending purchase is finished by reconcile exactly once', () async {
    final h = _harness();
    h.repo.rows.add(_account('cash', 5000, type: 'cash'));
    final p = NrPurchase.create().copyWith(subtotal: 500, account: 'cash', status: NrLinkStatus.pending);
    // Simulate an interrupted write: food saved, expense not yet created.
    final notifier = h.c.read(trackerNotifierProvider.notifier);
    await notifier.create(kind: NrKind.meal, title: 'Snack', occurredAt: when, fields: {'fin': p.toJson()});
    expect(_txns(h.repo), isEmpty);
    expect(await h.l.reconcile(), 1);
    expect(_txns(h.repo), hasLength(1));
    expect(await h.l.reconcile(), 0);
    expect(_txns(h.repo), hasLength(1));
    expect(_bal(h.repo, 'cash'), 4500);
  });

  test('linking an existing imported transaction does not duplicate', () async {
    final h = _harness();
    h.repo.rows
      ..add(_account('checking', 10000))
      ..add(_txn('bank1', 899, when, account: 'checking'));
    final cands = NrLedger.matchCandidates(_txns(h.repo), amount: 899, date: when, account: 'checking');
    expect(cands.map((t) => t.id), ['bank1']);
    final meal = await h.l.createFood(
      kind: NrKind.meal,
      title: 'Burrito',
      at: when,
      fields: const {},
      purchase: NrPurchase.create().copyWith(subtotal: 899, account: 'checking'),
      record: true,
      linkTxnId: 'bank1',
    );
    expect(_txns(h.repo), hasLength(1));
    expect(NrPurchase.fromRecord(meal)!.txnId, 'bank1');
    expect(_bal(h.repo, 'checking'), 9101);

    // A second meal cannot claim the same transaction.
    final other = await h.l.createFood(
      kind: NrKind.meal,
      title: 'Other',
      at: when,
      fields: const {},
      purchase: NrPurchase.create().copyWith(subtotal: 899, account: 'checking'),
    );
    expect(() => h.l.linkExisting(other, 'bank1'), throwsStateError);
  });

  test('link existing after an expense was created removes the duplicate', () async {
    final h = _harness();
    h.repo.rows
      ..add(_account('checking', 10000))
      ..add(_txn('bank1', 700, when, account: 'checking'));
    final meal = await h.l.createFood(
      kind: NrKind.meal,
      title: 'Pho',
      at: when,
      fields: const {},
      purchase: NrPurchase.create().copyWith(subtotal: 700, account: 'checking'),
      record: true,
    );
    expect(_txns(h.repo), hasLength(2));
    await h.l.linkExisting(meal, 'bank1');
    expect(_txns(h.repo).map((t) => t.id), ['bank1']);
    expect(_bal(h.repo, 'checking'), 9300);
  });

  test('delete meal: keep vs remove expense; delete expense keeps meal', () async {
    final h = _harness();
    h.repo.rows.add(_account('checking', 10000));
    Future<TrackerRecord> make() => h.l.createFood(
      kind: NrKind.meal,
      title: 'Tacos',
      at: when,
      fields: const {},
      purchase: NrPurchase.create().copyWith(subtotal: 1000, account: 'checking'),
      record: true,
    );
    final a = await make();
    await h.l.deleteFood(a, expense: NrExpenseOnDelete.keep);
    expect(_txns(h.repo), hasLength(1));
    expect(_txns(h.repo).single.str(NrTxnField.ref), isNull);
    expect(_bal(h.repo, 'checking'), 9000);

    final b = await make();
    expect(_txns(h.repo), hasLength(2));
    await h.l.deleteFood(_byId(h.repo, b.id), expense: NrExpenseOnDelete.remove);
    expect(_txns(h.repo), hasLength(1));
    expect(_bal(h.repo, 'checking'), 9000);

    // Deleting the expense in Finances leaves the meal, marked missing.
    final c = await make();
    final txnId = NrPurchase.fromRecord(c)!.txnId!;
    h.repo.rows.removeWhere((r) => r.id == txnId);
    expect(await h.l.reconcile(), 1);
    expect(NrPurchase.fromRecord(_byId(h.repo, c.id))!.status, NrLinkStatus.missing);
    expect(_txns(h.repo), hasLength(1));
  });

  test('shared bill records only the amount paid; gifts record nothing', () async {
    final h = _harness();
    h.repo.rows.add(_account('checking', 10000));
    await h.l.createFood(
      kind: NrKind.meal,
      title: 'Pizza night',
      at: when,
      fields: const {},
      purchase: NrPurchase.create(
        payer: NrPayer.shared,
      ).copyWith(subtotal: 3000, paidOverride: 1000, account: 'checking'),
      record: true,
    );
    expect(_txns(h.repo).single.amount, 1000);
    expect(_txns(h.repo).single.flag(FinField.shared), isTrue);
    final gift = await h.l.createFood(
      kind: NrKind.meal,
      title: 'Birthday lunch',
      at: when,
      fields: const {},
      purchase: NrPurchase.create(payer: NrPayer.gift).copyWith(subtotal: 2000, account: 'checking'),
      record: true,
    );
    expect(_txns(h.repo), hasLength(1));
    expect(NrPurchase.fromRecord(gift)!.status, NrLinkStatus.none);
    expect(_bal(h.repo, 'checking'), 9000);
  });

  test('refund returns money; credit card purchase increases what is owed', () async {
    final h = _harness();
    h.repo.rows
      ..add(_account('checking', 10000))
      ..add(_account('card', 0, type: 'credit'));
    final meal = await h.l.createFood(
      kind: NrKind.meal,
      title: 'Wrong order',
      at: when,
      fields: const {},
      purchase: NrPurchase.create().copyWith(subtotal: 1500, account: 'checking'),
      record: true,
    );
    await h.l.addRefund(meal, amount: 1500, date: when.add(const Duration(days: 1)));
    expect(_txns(h.repo), hasLength(2));
    expect(_bal(h.repo, 'checking'), 10000);

    await h.l.createFood(
      kind: NrKind.drink,
      title: 'Iced coffee',
      at: when,
      fields: const {'bev': 'iced_coffee', 'ml': 470},
      purchase: NrPurchase.create().copyWith(subtotal: 525, account: 'card'),
      record: true,
    );
    expect(nrIsCredit(_byId(h.repo, 'card')), isTrue);
    expect(_bal(h.repo, 'card'), -525);
    expect(_bal(h.repo, 'checking'), 10000);
  });

  test('turning recording off detaches or removes the expense', () async {
    final h = _harness();
    h.repo.rows.add(_account('checking', 10000));
    final meal = await h.l.createFood(
      kind: NrKind.meal,
      title: 'Bagel',
      at: when,
      fields: const {},
      purchase: NrPurchase.create().copyWith(subtotal: 300, account: 'checking'),
      record: true,
    );
    final fin = NrPurchase.fromRecord(meal)!;
    await h.l.saveFood(
      meal,
      purchase: fin.copyWith(payer: NrPayer.other),
      record: true,
      removeExpenseIfUnrecorded: true,
    );
    expect(_txns(h.repo), isEmpty);
    expect(_bal(h.repo, 'checking'), 10000);
  });

  test('spending summary reads from Finances transactions', () async {
    final h = _harness();
    h.repo.rows.add(_account('checking', 10000));
    await h.l.createFood(
      kind: NrKind.meal,
      title: 'Ramen',
      at: when,
      fields: const {},
      purchase: NrPurchase.create().copyWith(subtotal: 1200, account: 'checking', merchant: 'Noodle Bar'),
      record: true,
    );
    final s = nrSpending(_txns(h.repo), (DateTime(2026, 5), DateTime(2026, 6)), const NrSettings(null));
    expect(s.dining, 1200);
    expect(s.total, 1200);
    expect(s.byMerchant['Noodle Bar'], 1200);
  });

  test('catalog sizes and data honesty', () {
    expect(nrFoodSeeds.length, greaterThanOrEqualTo(150));
    expect(nrDrinkSeeds.length, greaterThanOrEqualTo(60));
    expect({for (final s in nrFoodSeeds) s.key}.length, nrFoodSeeds.length);
    expect({for (final s in nrDrinkSeeds) s.key}.length, nrDrinkSeeds.length);
    expect({for (final c in nrChains) c.key}.length, nrChains.length);
    // Legacy drink ids still resolve.
    final tpls = [for (final s in nrDrinkSeeds) NrDrinkTpl(key: s.key, seed: s)];
    for (final id in ['water', 'tea', 'coffee', 'juice', 'milk', 'sparkling', 'smoothie', 'soda']) {
      expect(nrDrinkTpl(tpls, id), isNotNull, reason: id);
    }
  });
}
