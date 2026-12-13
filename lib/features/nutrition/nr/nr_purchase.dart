// The "Price & payment" section shared by every Nourish logger: what it
// cost, who paid, which account, and whether Finances gets an expense. Shows
// the account balance before and after, and offers existing Finances
// transactions to link instead of creating a duplicate.
import 'package:prism_plurality/shared/widgets/prism_reveal.dart';
import 'package:prism_plurality/shared/utils/animations.dart';
import 'package:prism_plurality/features/finance/providers/finance_providers.dart';
import 'package:prism_plurality/features/finance/utils/finance.dart';
import 'package:prism_plurality/features/finance/views/finance_labels.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_data.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_finance.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_widgets.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// What the purchase section hands back to the logger.
class NrPurchaseDraft {
  const NrPurchaseDraft({this.purchase, this.record = false, this.linkTxnId});

  /// Null when no price was entered.
  final NrPurchase? purchase;

  /// Whether Finances should hold an expense for it.
  final bool record;

  /// An existing Finances transaction to link instead of creating one.
  final String? linkTxnId;
}

/// Which setting decides whether this kind of purchase goes to Finances.
enum NrPurchaseKind { dining, drink, grocery, homemade }

bool nrKindAllowed(NrSettings s, NrPurchaseKind k) => switch (k) {
  NrPurchaseKind.drink => s.finDrinks,
  NrPurchaseKind.grocery => s.finGroceries,
  NrPurchaseKind.homemade => s.finHomemade,
  NrPurchaseKind.dining => true,
};

/// Saves [d] for a new record through the ledger and remembers the account.
Future<TrackerRecord> nrCreateWithPurchase(
  WidgetRef ref, {
  required String kind,
  required String title,
  String? body,
  String? memberId,
  DateTime? at,
  List<String> tags = const [],
  bool isPrivate = false,
  String? parentId,
  required Map<String, Object?> fields,
  required NrPurchaseDraft draft,
}) async {
  final rec = await ref
      .read(nrLedgerProvider)
      .createFood(
        kind: kind,
        title: title,
        body: body,
        memberId: memberId,
        at: at,
        tags: tags,
        isPrivate: isPrivate,
        parentId: parentId,
        fields: fields,
        purchase: draft.purchase,
        record: draft.record,
        linkTxnId: draft.linkTxnId,
      );
  await _remember(ref, draft);
  return rec;
}

/// Saves an edited record (which must still carry its old `fin`).
Future<TrackerRecord> nrSaveWithPurchase(
  WidgetRef ref,
  TrackerRecord edited, {
  required NrPurchaseDraft draft,
  bool removeExpenseIfUnrecorded = false,
}) async {
  final l = ref.read(nrLedgerProvider);
  var rec = await l.saveFood(
    edited,
    purchase: draft.purchase,
    record: draft.record,
    removeExpenseIfUnrecorded: removeExpenseIfUnrecorded,
  );
  if (draft.linkTxnId != null && NrPurchase.fromRecord(rec)?.txnId != draft.linkTxnId) {
    rec = await l.linkExisting(rec, draft.linkTxnId!);
  }
  await _remember(ref, draft);
  return rec;
}

Future<void> _remember(WidgetRef ref, NrPurchaseDraft d) async {
  final s = ref.read(nrSettingsProvider);
  final a = d.purchase?.account;
  if (d.record && s.finRemember && a != null && a != s.finLastAccount) {
    await nrSaveSettings(ref, {'finLastAccount': a});
  }
}

/// Deletes [rec], asking what to do with a linked expense first. Returns
/// false when the person cancelled.
Future<bool> nrDeleteWithPurchase(BuildContext context, WidgetRef ref, TrackerRecord rec) async {
  final p = NrPurchase.fromRecord(rec);
  var choice = NrExpenseOnDelete.keep;
  if (p != null && p.status == NrLinkStatus.linked) {
    final money = nrMoney(ref, p.paid ?? 0);
    final remove = await nrAsk(
      context,
      title: nrL(context, 'Also remove the expense?', '¿Quitar también el gasto?'),
      message: nrL(
        context,
        'This has a $money expense in Finances. Keep it there, or remove it and give the money back to the account balance?',
        'Tiene un gasto de $money en Finanzas. ¿Lo conservas o lo quitas y el saldo vuelve a la cuenta?',
      ),
      yes: nrL(context, 'Remove expense', 'Quitar gasto'),
      no: nrL(context, 'Keep expense', 'Conservar gasto'),
      destructive: true,
    );
    if (remove == null) return false;
    choice = remove ? NrExpenseOnDelete.remove : NrExpenseOnDelete.keep;
  } else {
    final ok = await PrismDialog.confirm(
      context: context,
      title: nrL(context, 'Delete this?', '¿Eliminar esto?'),
      confirmLabel: nrL(context, 'Delete', 'Eliminar'),
      cancelLabel: nrL(context, 'Cancel', 'Cancelar'),
      destructive: true,
    );
    if (!ok) return false;
  }
  await ref.read(nrLedgerProvider).deleteFood(rec, expense: choice);
  return true;
}

class NrPurchaseSection extends ConsumerStatefulWidget {
  const NrPurchaseSection({
    super.key,
    this.initial,
    required this.onChanged,
    required this.kind,
    this.merchant,
    this.date,
    this.memberId,
    this.suggestedSubtotal,
    this.startOpen = false,
  });

  /// The purchase being edited (keeps its reference and link).
  final NrPurchase? initial;
  final ValueChanged<NrPurchaseDraft> onChanged;
  final NrPurchaseKind kind;

  /// Restaurant or store name, used when the merchant is left blank.
  final String? merchant;

  /// The record's date; the expense keeps it unless changed here.
  final DateTime? date;
  final String? memberId;

  /// A subtotal worked out elsewhere (order lines); used while the price
  /// field is untouched.
  final int? suggestedSubtotal;
  final bool startOpen;

  @override
  ConsumerState<NrPurchaseSection> createState() => _NrPurchaseSectionState();
}

class _NrPurchaseSectionState extends ConsumerState<NrPurchaseSection> {
  late final NrPurchase? _i = widget.initial;
  late bool _open = widget.startOpen || _i != null;
  late String _payer = _i?.payer ?? NrPayer.me;
  late final _subtotal = TextEditingController(text: nrCentsText(_i?.subtotal));
  late final _tax = TextEditingController(text: _cents(_i?.tax));
  late final _tip = TextEditingController(text: _cents(_i?.tip));
  late final _delivery = TextEditingController(text: _cents(_i?.delivery));
  late final _service = TextEditingController(text: _cents(_i?.service));
  late final _discount = TextEditingController(text: _cents(_i?.discount));
  late final _paid = TextEditingController(text: nrCentsText(_i?.paidOverride));
  late final _merchant = TextEditingController(text: _i?.merchant);
  late final _method = TextEditingController(text: _i?.method);
  late final _note = TextEditingController(text: _i?.note);
  late String? _account = _i?.account;
  late String _category = _i?.category ?? _defaultCategory();
  late String? _sub = _i?.sub;
  late DateTime? _date = _i?.date;
  late List<String> _receipts = [...?_i?.receipts];
  late bool _record = _initialRecord();
  bool _subtotalTouched = false;
  bool _extras = false;
  String? _link;

  static String _cents(int? c) => c == null || c == 0 ? '' : nrCentsText(c);

  String _defaultCategory() {
    final s = ref.read(nrSettingsProvider);
    return widget.kind == NrPurchaseKind.grocery ? s.finGroceryCategory : s.finCategory;
  }

  bool _initialRecord() {
    if (_i != null) return _i.status == NrLinkStatus.linked || _i.status == NrLinkStatus.pending;
    final s = ref.read(nrSettingsProvider);
    if (s.finMode == NrFinMode.never || !nrKindAllowed(s, widget.kind)) return false;
    return true;
  }

  @override
  void initState() {
    super.initState();
    _account ??= _validAccount(ref.read(nrSettingsProvider).preferredAccount);
    _extras = (_i?.tax ?? 0) + (_i?.tip ?? 0) + (_i?.delivery ?? 0) + (_i?.service ?? 0) + (_i?.discount ?? 0) > 0;
    WidgetsBinding.instance.addPostFrameCallback((_) => _emit());
  }

  String? _validAccount(String? id) {
    if (id == null) return null;
    final accts = nrPayAccounts(ref.read(financeAccountsProvider));
    return accts.any((a) => a.id == id) ? id : null;
  }

  @override
  void didUpdateWidget(NrPurchaseSection old) {
    super.didUpdateWidget(old);
    if (old.suggestedSubtotal != widget.suggestedSubtotal && !_subtotalTouched) {
      _subtotal.text = nrCentsText(widget.suggestedSubtotal);
      if (widget.suggestedSubtotal != null) _open = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _emit());
    } else if (old.merchant != widget.merchant || old.date != widget.date) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _emit());
    }
  }

  @override
  void dispose() {
    for (final c in [_subtotal, _tax, _tip, _delivery, _service, _discount, _paid, _merchant, _method, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  NrPurchase? _build() {
    if (!_open) return null;
    final sub = nrParseMoney(_subtotal.text) ?? (_subtotalTouched ? null : widget.suggestedSubtotal);
    final paid = nrParseMoney(_paid.text);
    if (sub == null && paid == null) return null;
    final s = ref.read(nrSettingsProvider);
    final m = _merchant.text.trim().isNotEmpty ? _merchant.text.trim() : widget.merchant;
    final base = _i ?? NrPurchase.create();
    final currency = _account == null ? null : ref.read(financeAccountCurrencyProvider)[_account];
    return NrPurchase.fromJson({
      ...base.toJson(),
      'payer': _payer,
      'subtotal': sub ?? paid,
      'tax': s.finTaxTip ? (nrParseMoney(_tax.text) ?? 0) : 0,
      'tip': s.finTaxTip ? (nrParseMoney(_tip.text) ?? 0) : 0,
      'delivery': s.finDelivery ? (nrParseMoney(_delivery.text) ?? 0) : 0,
      'service': nrParseMoney(_service.text) ?? 0,
      'discount': nrParseMoney(_discount.text) ?? 0,
      'paid': paid,
      'account': _account,
      'category': _category,
      'sub': _sub,
      'currency': currency,
      'merchant': m,
      'date': _date?.toIso8601String(),
      'receipts': _receipts,
      'note': _note.text.trim().isEmpty ? null : _note.text.trim(),
      'member': widget.memberId,
      'method': _method.text.trim().isEmpty ? null : _method.text.trim(),
    });
  }

  void _emit() {
    if (!mounted) return;
    final p = _build();
    final s = ref.read(nrSettingsProvider);
    final allowed = s.finMode != NrFinMode.never || _i?.status == NrLinkStatus.linked;
    widget.onChanged(
      NrPurchaseDraft(
        purchase: p,
        record: p != null && allowed && _record && p.wantsRecord,
        linkTxnId: _record ? _link : null,
      ),
    );
  }

  void _set(VoidCallback f) {
    setState(f);
    _emit();
  }

  Widget _money(TextEditingController c, String label, {bool touchSubtotal = false}) => PrismTextField(
    controller: c,
    labelText: label,
    isDense: true,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    onChanged: (_) {
      if (touchSubtotal) _subtotalTouched = true;
      _set(() {});
    },
  );

  // Opening "Add price & payment" grows into the full form smoothly.
  @override
  Widget build(BuildContext context) => AnimatedSize(
    duration: MediaQuery.of(context).disableAnimations ? Duration.zero : Anim.md,
    curve: Curves.easeOutCubic,
    alignment: Alignment.topCenter,
    child: _body(context),
  );

  Widget _body(BuildContext context) {
    final t = Theme.of(context);
    final cs = t.colorScheme;
    final s = ref.watch(nrSettingsProvider);
    final money = ref.watch(financeMoneyFormatterProvider);
    if (!_open) {
      return Align(
        alignment: Alignment.centerLeft,
        child: PrismButton(
          label: nrL(context, 'Add price & payment', 'Añadir precio y pago'),
          icon: Icons.payments_outlined,
          onPressed: () => _set(() => _open = true),
        ),
      );
    }
    final accounts = nrPayAccounts(ref.watch(financeAccountsProvider));
    final txns = ref.watch(financeTxnsProvider);
    final fs = ref.watch(financeSettingsProvider);
    final p = _build();
    final paid = p?.paid;
    final recordable = NrPayer.records(_payer);
    final canRecord = s.finMode != NrFinMode.never || _i?.status == NrLinkStatus.linked;
    final acct = accounts.where((a) => a.id == _account).firstOrNull;
    final preview = acct != null && paid != null && _record && recordable
        ? nrBalancePreview(acct, txns, paid, excludeTxnId: _i?.txnId ?? _link)
        : null;
    final when = _date ?? widget.date ?? DateTime.now();
    final candidates = paid == null || !_record || !recordable || _i?.status == NrLinkStatus.linked
        ? const <TrackerRecord>[]
        : NrLedger.matchCandidates(txns, amount: paid, date: when, account: _account).take(3).toList();
    final cats = [
      ...expenseCategories,
      for (final c in fs.categories)
        if (!c.income && !expenseCategories.contains(c.key)) c.key,
    ];
    return PrismSurface(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.payments_outlined, color: cs.primary, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(nrL(context, 'Price & payment', 'Precio y pago'), style: t.textTheme.titleSmall),
              ),
              if (_i?.status == NrLinkStatus.linked)
                _Status(icon: Icons.link, text: nrL(context, 'Linked to Finances', 'Vinculado a Finanzas')),
              if (_i?.status == NrLinkStatus.missing)
                _Status(
                  icon: Icons.link_off,
                  text: nrL(context, 'Expense was deleted', 'El gasto se eliminó'),
                  error: true,
                ),
              PrismIconButton(
                icon: Icons.close,
                size: 32,
                tooltip: nrL(context, 'Remove price', 'Quitar precio'),
                onPressed: () => _set(() {
                  _open = false;
                  _subtotal.clear();
                  _paid.clear();
                }),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final (k, en, es) in const [
                (NrPayer.me, 'I paid', 'Pagué yo'),
                (NrPayer.shared, 'Shared', 'Compartido'),
                (NrPayer.other, 'Someone else paid', 'Pagó otra persona'),
                (NrPayer.gift, 'Gift', 'Regalo'),
                (NrPayer.recorded, 'Already in Finances', 'Ya en Finanzas'),
                (NrPayer.none, "Don't record", 'No registrar'),
              ])
                PrismChip(label: nrL(context, en, es), selected: _payer == k, onTap: () => _set(() => _payer = k)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _money(_subtotal, nrL(context, 'Price', 'Precio'), touchSubtotal: true)),
              const SizedBox(width: 8),
              Expanded(
                child: _money(
                  _paid,
                  _payer == NrPayer.shared
                      ? nrL(context, 'Your share paid', 'Tu parte pagada')
                      : nrL(context, 'Amount actually paid', 'Importe pagado'),
                ),
              ),
            ],
          ),
          if (widget.suggestedSubtotal != null && !_subtotalTouched)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                nrL(context, 'Price adds up from the items above.', 'El precio suma los artículos de arriba.'),
                style: t.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: PrismButton(label: nrL(context, 'Tax, tip, fees and discounts', 'Impuestos, propina, cargos y descuentos'), onPressed: () => setState(() => _extras = !_extras), icon: _extras ? Icons.expand_less : Icons.expand_more, density: PrismControlDensity.compact),
          ),
          PrismReveal(open: _extras, child: LayoutBuilder(
              builder: (context, c) {
                final w = c.maxWidth >= 420 ? (c.maxWidth - 16) / 3 : (c.maxWidth - 8) / 2;
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (s.finTaxTip) SizedBox(width: w, child: _money(_tax, nrL(context, 'Tax', 'Impuesto'))),
                    if (s.finTaxTip) SizedBox(width: w, child: _money(_tip, nrL(context, 'Tip', 'Propina'))),
                    if (s.finDelivery)
                      SizedBox(width: w, child: _money(_delivery, nrL(context, 'Delivery', 'Envío'))),
                    SizedBox(width: w, child: _money(_service, nrL(context, 'Service fee', 'Cargo por servicio'))),
                    SizedBox(width: w, child: _money(_discount, nrL(context, 'Discount', 'Descuento'))),
                  ],
                );
              },
            )),
          if (p != null && p.total != null && p.total != p.paid)
            Text(
              nrL(
                context,
                'Bill total ${money(p.total!)} · you paid ${money(p.paid ?? 0)}',
                'Total ${money(p.total!)} · pagaste ${money(p.paid ?? 0)}',
              ),
              style: t.textTheme.bodySmall,
            )
          else if (p?.paid != null)
            Text(
              nrL(context, 'Total ${money(p!.paid!)}', 'Total ${money(p.paid!)}'),
              style: t.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
          if (!recordable)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                switch (_payer) {
                  NrPayer.recorded => nrL(
                    context,
                    'Nothing new is added to Finances. Link the existing transaction below if you like.',
                    'No se añade nada nuevo a Finanzas. Puedes vincular la transacción existente.',
                  ),
                  NrPayer.none => nrL(
                    context,
                    'The price is kept here only.',
                    'El precio se guarda solo aquí.',
                  ),
                  _ => nrL(
                    context,
                    'No money left your accounts, so nothing goes to Finances.',
                    'No salió dinero de tus cuentas; no se añade nada a Finanzas.',
                  ),
                },
                style: t.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
              ),
            ),
          if (_payer == NrPayer.recorded) _linkPicker(context, txns, paid, when, money),
          if (recordable && canRecord) ...[
            const SizedBox(height: 6),
            PrismSwitchRow(
              padding: const EdgeInsets.symmetric(vertical: 6),
              title: nrL(context, 'Add as an expense in Finances', 'Añadir como gasto en Finanzas'),
              subtitle: s.finMode == NrFinMode.ask && _i == null
                  ? nrL(context, 'You decide each time (change in settings)', 'Decides cada vez (cámbialo en ajustes)')
                  : null,
              value: _record,
              onChanged: (v) => _set(() => _record = v),
            ),
          ] else if (recordable && !canRecord)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                nrL(
                  context,
                  'Finance linking is off in Nourish settings.',
                  'La vinculación con Finanzas está desactivada en los ajustes.',
                ),
                style: t.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
              ),
            ),
          if (_record && recordable && canRecord) ...[
            const SizedBox(height: 6),
            if (accounts.isEmpty)
              Text(
                nrL(
                  context,
                  'No accounts in Finances yet. The expense is recorded without an account; add one in Finances to track a balance.',
                  'Aún no hay cuentas en Finanzas. El gasto se registra sin cuenta; añade una para ver el saldo.',
                ),
                style: t.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
              )
            else
              PrismSelect<String?>(
                labelText: nrL(context, 'Payment account', 'Cuenta de pago'),
                value: _account,
                items: [
                  PrismSelectItem(value: null, label: nrL(context, 'No account', 'Sin cuenta')),
                  for (final a in accounts)
                    PrismSelectItem(
                      value: a.id,
                      label: a.title,
                      subtitle: money(accountBalance(a, txns)),
                      leading: Icon(finAccountTypeIcon(a.str(FinField.accountType) ?? 'checking'), size: 18),
                    ),
                ],
                onChanged: (v) => _set(() => _account = v),
              ),
            if (preview != null) ...[
              const SizedBox(height: 8),
              _BalancePreview(
                name: acct!.title,
                before: preview.before,
                after: preview.after,
                credit: nrIsCredit(acct),
                money: money,
              ),
            ],
            const SizedBox(height: 8),
            PrismSelect<String>(
              labelText: nrL(context, 'Category', 'Categoría'),
              value: cats.contains(_category) ? _category : 'dining',
              items: [
                for (final c in cats)
                  PrismSelectItem(value: c, label: finCategoryLabel(context.l10n, c, settings: fs)),
              ],
              onChanged: (v) => _set(() => _category = v ?? 'dining'),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: PrismTextField(
                    controller: _merchant,
                    isDense: true,
                    labelText: nrL(context, 'Merchant', 'Comercio'),
                    hintText: widget.merchant,
                    onChanged: (_) => _set(() {}),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: PrismTextField(
                    controller: _method,
                    isDense: true,
                    labelText: nrL(context, 'Paid with (optional)', 'Pagado con (opcional)'),
                    hintText: nrL(context, 'Card, cash…', 'Tarjeta, efectivo…'),
                    onChanged: (_) => _set(() {}),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            PrismTextField(
              initialValue: _sub,
              isDense: true,
              labelText: nrL(context, 'Subcategory (optional)', 'Subcategoría (opcional)'),
              onChanged: (v) => _set(() => _sub = v.trim().isEmpty ? null : v.trim()),
            ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: PrismButton(label: _date == null
                      ? nrL(context, 'Purchase date: same as the log', 'Fecha de compra: la del registro')
                      : nrL(context, 'Purchase date: ${nrDate(context, _date!)}', 'Fecha: ${nrDate(context, _date!)}'), onPressed: () async {
                  final d = await showPrismDatePicker(
                    context: context,
                    firstDate: DateTime(2000),
                    lastDate: DateTime.now().add(const Duration(days: 30)),
                    initialDate: when,
                  );
                  if (d != null) _set(() => _date = DateTime(d.year, d.month, d.day, when.hour, when.minute));
                }, icon: Icons.event_outlined, density: PrismControlDensity.compact),
            ),
            for (final c in candidates)
              _Candidate(
                txn: c,
                selected: _link == c.id,
                money: money,
                onTap: () => _set(() => _link = _link == c.id ? null : c.id),
              ),
          ],
          const SizedBox(height: 6),
          TrackerLabel(nrL(context, 'Receipt', 'Recibo')),
          MediaAttachRow(
            ids: _receipts,
            allowVideo: false,
            allowAudio: false,
            owner: widget.memberId,
            onChanged: (v) => _set(() => _receipts = v),
          ),
          const SizedBox(height: 6),
          PrismTextField(
            controller: _note,
            isDense: true,
            labelText: nrL(context, 'Payment note (optional)', 'Nota del pago (opcional)'),
            onChanged: (_) => _set(() {}),
          ),
        ],
      ),
    );
  }

  Widget _linkPicker(
    BuildContext context,
    List<TrackerRecord> txns,
    int? paid,
    DateTime when,
    String Function(int) money,
  ) {
    final c = paid == null
        ? const <TrackerRecord>[]
        : NrLedger.matchCandidates(txns, amount: paid, date: when, days: 7).take(4).toList();
    if (c.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(
          nrL(
            context,
            'No matching unlinked transaction found near this date.',
            'No hay transacciones sin vincular que coincidan cerca de esta fecha.',
          ),
          style: Theme.of(context).textTheme.bodySmall,
        ),
      );
    }
    return Column(
      children: [
        for (final x in c)
          _Candidate(
            txn: x,
            selected: _link == x.id,
            money: money,
            onTap: () => _set(() {
              _link = _link == x.id ? null : x.id;
              _record = _link != null;
              if (_link != null) _payer = NrPayer.me;
            }),
          ),
      ],
    );
  }
}

class _Status extends StatelessWidget {
  const _Status({required this.icon, required this.text, this.error = false});
  final IconData icon;
  final String text;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final c = error ? cs.error : cs.primary;
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: c),
          const SizedBox(width: 4),
          Text(text, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: c)),
        ],
      ),
    );
  }
}

class _BalancePreview extends StatelessWidget {
  const _BalancePreview({
    required this.name,
    required this.before,
    required this.after,
    required this.credit,
    required this.money,
  });
  final String name;
  final int before;
  final int after;
  final bool credit;
  final String Function(int) money;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final cs = t.colorScheme;
    final label = credit ? nrL(context, '$name · owed', '$name · adeudado') : name;
    final b = credit ? -before : before, a = credit ? -after : after;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(PrismShapes.of(context).radius(12)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: t.textTheme.labelMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(
                  credit
                      ? nrL(context, 'Card balance goes up', 'El saldo de la tarjeta sube')
                      : nrL(context, 'Balance after this expense', 'Saldo después de este gasto'),
                  style: t.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
          Text(money(b), style: t.textTheme.bodyMedium),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Icon(Icons.arrow_forward, size: 16, color: cs.onSurfaceVariant),
          ),
          Text(money(a), style: t.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _Candidate extends StatelessWidget {
  const _Candidate({required this.txn, required this.selected, required this.money, required this.onTap});
  final TrackerRecord txn;
  final bool selected;
  final String Function(int) money;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = txn.occurredAt ?? txn.createdAt;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: PrismSurface(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        tone: selected ? PrismSurfaceTone.accent : PrismSurfaceTone.subtle,
        onTap: onTap,
        child: Row(
          children: [
            Icon(selected ? Icons.link : Icons.add_link, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                selected
                    ? nrL(
                        context,
                        'Will link: ${txn.title} · ${nrShortDate(context, d)}',
                        'Se vinculará: ${txn.title} · ${nrShortDate(context, d)}',
                      )
                    : nrL(
                        context,
                        'Already in Finances? ${txn.title} · ${nrShortDate(context, d)}',
                        '¿Ya está en Finanzas? ${txn.title} · ${nrShortDate(context, d)}',
                      ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Text(money(txn.amount ?? 0)),
          ],
        ),
      ),
    );
  }
}
