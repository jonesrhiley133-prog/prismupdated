part of 'finance_screen.dart';

Future<void> _shareText(BuildContext context, String name, String text) async {
  try {
    final dir = await getTemporaryDirectory();
    final f = File(p.join(dir.path, name));
    await f.writeAsString(text);
    await SharePlus.instance.share(ShareParams(files: [XFile(f.path)], subject: name));
  } catch (_) {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) {
      PrismToast.show(context, message: tr(context, 'Copied to clipboard', 'Copiado al portapapeles'));
    }
  }
}

String txnsToCsv(Iterable<TrackerRecord> txns, Map<String, String> accounts) {
  final rows = <List<Object?>>[
    csvHeader,
    for (final t in txns)
      [
        txnDate(t).toIso8601String(),
        txnType(t),
        t.title,
        ((t.amount ?? 0) / 100).toStringAsFixed(2),
        t.str(FinField.category),
        t.str(FinField.sub),
        accounts[t.str(FinField.account)],
        accounts[t.str(FinField.toAccount)],
        t.str(FinField.merchant),
        t.str(FinField.method),
        t.tags.join(';'),
        t.body,
      ],
  ];
  return rows.map((r) => r.map(csvCell).join(',')).join('\n');
}

/// Imports a CSV of transactions, matching account names and skipping
/// rows that duplicate existing records.
Future<void> importTxnCsv(BuildContext context, WidgetRef ref) async {
  final picked = await ref.read(prismFileDialogServiceProvider).pickFile(allowedExtensions: const ['csv', 'txt']);
  if (picked == null || !context.mounted) return;
  final text = utf8.decode(await picked.readAsBytes(), allowMalformed: true);
  final (rows, skipped) = csvToTxns(parseCsv(text));
  final existing = {for (final t in ref.read(financeTxnsProvider)) txnFingerprintOf(t)};
  final accounts = {for (final a in ref.read(financeAccountsProvider)) a.title.toLowerCase(): a.id};
  final fresh = [
    for (final r in rows)
      if (!existing.contains(txnFingerprint(r.date, r.type, r.cents, r.title.isEmpty ? (r.merchant ?? '') : r.title))) r,
  ];
  if (!context.mounted) return;
  final ok = await PrismDialog.confirm(
    context: context,
    title: tr(context, 'Import transactions', 'Importar movimientos'),
    message: tr(
      context,
      '${fresh.length} new · ${rows.length - fresh.length} already here · $skipped unreadable rows skipped.',
      '${fresh.length} nuevos · ${rows.length - fresh.length} ya existentes · $skipped filas ilegibles omitidas.',
    ),
    confirmLabel: tr(context, 'Import', 'Importar'),
    cancelLabel: context.l10n.cancel,
  );
  if (!ok || fresh.isEmpty) return;
  final n = ref.read(trackerNotifierProvider.notifier);
  for (final r in fresh) {
    await n.create(
      kind: TrackerKind.financeTxn,
      title: r.title.isEmpty ? (r.merchant ?? r.type) : r.title,
      body: r.notes,
      amount: r.cents,
      occurredAt: r.date,
      tags: r.tags,
      isPrivate: true,
      fields: {
        FinField.type: r.type,
        FinField.category: r.category?.toLowerCase(),
        FinField.sub: r.sub,
        FinField.account: accounts[r.account?.toLowerCase()],
        FinField.toAccount: accounts[r.toAccount?.toLowerCase()],
        FinField.merchant: r.merchant,
        FinField.method: r.method,
        'imported': true,
      },
    );
  }
  if (context.mounted) {
    PrismToast.success(context, message: tr(context, 'Imported ${fresh.length} transactions', '${fresh.length} movimientos importados'));
  }
}

extension on _FinanceScreenState {
  void _set(VoidCallback f) {
    if (mounted) {
      // ignore: invalid_use_of_protected_member
      setState(f);
    }
  }

  // ─── Accounts ──────────────────────────────────────────────────────────

  List<Widget> _accountsTab(BuildContext context, FinView v) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final shown = _showArchived ? v.accounts : v.activeAccounts;
    final byType = <String, List<TrackerRecord>>{};
    for (final a in shown) {
      (byType[a.str(FinField.accountType) ?? 'checking'] ??= []).add(a);
    }
    return [
      HubCard(
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr(context, 'Net worth across accounts', 'Patrimonio en cuentas'), style: theme.textTheme.bodyMedium),
                  Text(v.money(v.available), style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                  Text(
                    tr(context, '${v.money(v.assets)} assets · ${v.money(v.owed)} owed', '${v.money(v.assets)} activos · ${v.money(v.owed)} adeudado'),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            PrismButton(
              label: tr(context, 'Transfer', 'Transferir'),
              icon: PhosphorIcons.arrowsLeftRight(),
              onPressed: () => showTxnEditor(context, type: TxnType.transfer),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      for (final type in accountTypes)
        if (byType[type] != null) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
            child: Text(finAccountTypeLabel(context, l10n, type), style: theme.textTheme.titleSmall),
          ),
          for (final a in byType[type]!) _accountCard(context, v, a),
        ],
      for (final type in byType.keys)
        if (!accountTypes.contains(type)) ...[
          for (final a in byType[type]!) _accountCard(context, v, a),
        ],
      if (shown.isEmpty) _emptyNote(context, tr(context, 'No accounts yet. Cash, a bank account, a gift card — anything that holds money.', 'Aún no hay cuentas. Efectivo, banco, tarjeta regalo: lo que guarde dinero.')),
      const SizedBox(height: 8),
      HubDashedButton(label: tr(context, 'Add account', 'Añadir cuenta'), onTap: () => showAccountEditor(context)),
      if (v.accounts.any(isArchived))
        PrismSwitchRow(
          title: tr(context, 'Show archived accounts', 'Mostrar cuentas archivadas'),
          value: _showArchived,
          onChanged: (b) => _set(() => _showArchived = b),
        ),
    ];
  }

  Widget _accountCard(BuildContext context, FinView v, TrackerRecord a) {
    final theme = Theme.of(context);
    final color = a.integer(FinField.color);
    final members = a.strings(FinField.members);
    final prefer = ref.watch(memberNamePreferDisplayProvider);
    final allMembers = ref.watch(allMembersProvider).value ?? const [];
    final names = [
      for (final m in allMembers)
        if (members.contains(m.id)) m.effectiveName(preferDisplayName: prefer),
    ];
    final hist = balanceHistory(a, v.allTxns, v.now, days: 30).map((e) => e.$2).toList();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: HubCard(
        background: a.str(FinField.image),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _openAccount(context, v, a),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  _accountBadge(a, size: 44),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(a.title, style: theme.textTheme.titleMedium),
                        Text(
                          [
                            if (isArchived(a)) tr(context, 'Archived', 'Archivada'),
                            if (a.flag(FinField.hidden)) tr(context, 'Not in totals', 'Fuera de totales'),
                            if (v.currencies[a.id] != v.base) v.currencies[a.id]!,
                            if (names.isNotEmpty) names.join(', '),
                          ].join(' · '),
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  Text(v.moneyIn(v.balanceOf(a), v.currencies[a.id]),
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                ],
              ),
              if (hist.toSet().length > 1) ...[
                const SizedBox(height: 8),
                FinLineChart(
                  points: hist,
                  height: 44,
                  color: color == null ? theme.colorScheme.primary : Color(color),
                  semanticSummary: tr(context, '30-day balance from ${v.money(hist.first)} to ${v.money(hist.last)}',
                      'Saldo de 30 días de ${v.money(hist.first)} a ${v.money(hist.last)}'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _openAccount(BuildContext context, FinView v, TrackerRecord account) {
    PrismSheet.showFullScreen(
      context: context,
      builder: (ctx, scroll) => _AccountProfile(accountId: account.id, scroll: scroll, member: _member),
    );
  }

  // ─── Transactions ──────────────────────────────────────────────────────

  List<TrackerRecord> _filteredTxns(FinView v) {
    final q = _query.trim().toLowerCase();
    final accounts = {for (final a in v.accounts) a.id: a.title.toLowerCase()};
    final out = [
      for (final t in v.txns)
        if ((_txnTypes.isEmpty || _txnTypes.contains(txnType(t))) &&
            (_txnAccount == null || t.str(FinField.account) == _txnAccount || t.str(FinField.toAccount) == _txnAccount) &&
            (_txnCategory == null || txnCategoryShares(t).any((s) => s.$1 == _txnCategory)) &&
            (!_onlyShared || t.flag(FinField.shared)) &&
            (q.isEmpty ||
                t.title.toLowerCase().contains(q) ||
                (t.body ?? '').toLowerCase().contains(q) ||
                (t.str(FinField.merchant) ?? '').toLowerCase().contains(q) ||
                (t.str(FinField.category) ?? '').toLowerCase().contains(q) ||
                (t.str(FinField.sub) ?? '').toLowerCase().contains(q) ||
                (accounts[t.str(FinField.account)] ?? '').contains(q) ||
                t.tags.any((g) => g.toLowerCase().contains(q)) ||
                ((t.amount ?? 0) / 100).toStringAsFixed(2).contains(q)))
          t,
    ];
    switch (_sort) {
      case 'oldest':
        out.sort((a, b) => txnDate(a).compareTo(txnDate(b)));
      case 'high':
        out.sort((a, b) => (b.amount ?? 0).compareTo(a.amount ?? 0));
      case 'low':
        out.sort((a, b) => (a.amount ?? 0).compareTo(b.amount ?? 0));
      default:
        out.sort((a, b) => txnDate(b).compareTo(txnDate(a)));
    }
    return out;
  }

  List<Widget> _transactionsTab(BuildContext context, FinView v) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final list = _filteredTxns(v);
    final shown = list.take(_txnLimit).toList();
    final selecting = _selected.isNotEmpty;
    final dateGrouped = _sort == 'newest' || _sort == 'oldest';
    final cats = {for (final t in v.txns) ?t.str(FinField.category)}.toList()..sort();
    Widget pad(Widget w) => Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1100),
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: w),
      ),
    );
    final head = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HubSearchField(
          controller: _search,
          hint: tr(context, 'Search title, merchant, tag, amount…', 'Buscar título, comercio, etiqueta, importe…'),
          onChanged: (s) => _set(() {
            _query = s;
            _txnLimit = 60;
          }),
        ),
        const SizedBox(height: 8),
        _memberFilter(v),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final t in TxnType.all)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: PrismChip(
                    label: finTypeLabel(context, l10n, t),
                    selected: _txnTypes.contains(t),
                    avatar: Icon(finTypeIcon(t), size: 14),
                    onTap: () => _set(() => _txnTypes.contains(t) ? _txnTypes.remove(t) : _txnTypes.add(t)),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            PrismPopupMenu<String?>(
              tooltip: l10n.finAccount,
              icon: PhosphorIcons.bank(),
              items: [
                PrismMenuItem(value: null, label: tr(context, 'All accounts', 'Todas las cuentas'), icon: PhosphorIcons.bank()),
                for (final a in v.accounts) PrismMenuItem(value: a.id, label: a.title, icon: finAccountTypeIcon(a.str(FinField.accountType) ?? '')),
              ],
              onSelected: (a) => _set(() => _txnAccount = a),
            ),
            PrismPopupMenu<String?>(
              tooltip: l10n.finCategory,
              icon: PhosphorIcons.tag(),
              items: [
                PrismMenuItem(value: null, label: tr(context, 'All categories', 'Todas las categorías'), icon: PhosphorIcons.tag()),
                for (final c in cats)
                  PrismMenuItem(value: c, label: finCategoryLabel(l10n, c, settings: v.settings), icon: finCategoryIcon(c, settings: v.settings)),
              ],
              onSelected: (c) => _set(() => _txnCategory = c),
            ),
            PrismPopupMenu<String>(
              tooltip: tr(context, 'Sort', 'Ordenar'),
              icon: PhosphorIcons.sortAscending(),
              items: [
                PrismMenuItem(value: 'newest', label: tr(context, 'Newest first', 'Más recientes'), icon: PhosphorIcons.sortDescending()),
                PrismMenuItem(value: 'oldest', label: tr(context, 'Oldest first', 'Más antiguos'), icon: PhosphorIcons.sortAscending()),
                PrismMenuItem(value: 'high', label: tr(context, 'Largest amount', 'Mayor importe'), icon: PhosphorIcons.arrowUp()),
                PrismMenuItem(value: 'low', label: tr(context, 'Smallest amount', 'Menor importe'), icon: PhosphorIcons.arrowDown()),
              ],
              onSelected: (s) => _set(() => _sort = s),
            ),
            PrismChip(
              label: tr(context, 'Shared only', 'Solo compartidos'),
              selected: _onlyShared,
              onTap: () => _set(() => _onlyShared = !_onlyShared),
            ),
            if (_txnAccount != null)
              HubPill(v.accounts.where((a) => a.id == _txnAccount).firstOrNull?.title ?? '', icon: AppIcons.close,
                  onTap: () => _set(() => _txnAccount = null)),
            if (_txnCategory != null)
              HubPill(finCategoryLabel(l10n, _txnCategory!, settings: v.settings), icon: AppIcons.close,
                  onTap: () => _set(() => _txnCategory = null)),
            PrismPopupMenu<String>(
              tooltip: tr(context, 'Import / export', 'Importar / exportar'),
              icon: PhosphorIcons.fileCsv(),
              items: [
                PrismMenuItem(value: 'export', label: tr(context, 'Export these as CSV', 'Exportar estos a CSV'), icon: PhosphorIcons.export()),
                PrismMenuItem(value: 'import', label: tr(context, 'Import CSV', 'Importar CSV'), icon: PhosphorIcons.downloadSimple()),
              ],
              onSelected: (s) async {
                if (s == 'export') {
                  await _shareText(context, 'prism-transactions.csv', txnsToCsv(list, {for (final a in v.accounts) a.id: a.title}));
                } else {
                  await importTxnCsv(context, ref);
                }
              },
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (selecting) _bulkBar(context, v, list),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            tr(context, '${list.length} transactions · long-press to select', '${list.length} movimientos · mantén pulsado para seleccionar'),
            style: theme.textTheme.bodySmall,
          ),
        ),
      ],
    );
    final items = <Widget>[];
    String? lastDay;
    for (final t in shown) {
      final d = txnDate(t);
      final key = dueKey(d);
      if (dateGrouped && key != lastDay) {
        lastDay = key;
        var dayNet = 0;
        for (final x in list) {
          if (dueKey(txnDate(x)) != key) continue;
          final ty = txnType(x);
          if (TxnType.inflow(ty)) dayNet += x.amount ?? 0;
          if (ty == TxnType.expense) dayNet -= x.amount ?? 0;
        }
        items.add(Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 6),
          child: Row(
            children: [
              Expanded(child: Text(DateFormat.yMMMMEEEEd(context.dateLocale).format(d), style: theme.textTheme.titleSmall)),
              Text(v.money(dayNet), style: theme.textTheme.labelMedium),
            ],
          ),
        ));
      }
      items.add(_TxnRow(
        view: v,
        txn: t,
        selecting: selecting,
        selected: _selected.contains(t.id),
        onSelect: () => _set(() => _selected.contains(t.id) ? _selected.remove(t.id) : _selected.add(t.id)),
      ));
    }
    return [
      SliverToBoxAdapter(child: pad(head)),
      if (list.isEmpty)
        SliverToBoxAdapter(
          child: pad(Column(children: [
            _emptyNote(context, v.txns.isEmpty
                ? tr(context, 'No transactions yet.', 'Aún no hay movimientos.')
                : tr(context, 'Nothing matches these filters.', 'Nada coincide con estos filtros.')),
            HubDashedButton(label: tr(context, 'Add transaction', 'Añadir movimiento'), onTap: () => showTxnEditor(context)),
          ])),
        ),
      SliverList.builder(itemCount: items.length, itemBuilder: (context, i) => pad(items[i])),
      if (list.length > shown.length)
        SliverToBoxAdapter(
          child: pad(Padding(
            padding: const EdgeInsets.only(top: 8),
            child: PrismButton(
              label: tr(context, 'Show more (${list.length - shown.length} left)', 'Mostrar más (quedan ${list.length - shown.length})'),
              onPressed: () => _set(() => _txnLimit += 100),
            ),
          )),
        ),
    ];
  }

  Widget _bulkBar(BuildContext context, FinView v, List<TrackerRecord> list) {
    final l10n = context.l10n;
    final chosen = [for (final t in v.allTxns) if (_selected.contains(t.id)) t];
    final n = ref.read(trackerNotifierProvider.notifier);
    Future<void> apply(TrackerRecord Function(TrackerRecord) f) async {
      for (final t in chosen) {
        await n.save(f(t));
      }
      _set(_selected.clear);
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: HubInset(
        child: Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(tr(context, '${chosen.length} selected', '${chosen.length} seleccionados')),
            PrismButton(
              label: tr(context, 'All', 'Todos'),
              density: PrismControlDensity.compact,
              onPressed: () => _set(() => _selected.addAll(list.map((t) => t.id))),
            ),
            PrismButton(
              label: l10n.finCategory,
              icon: PhosphorIcons.tag(),
              density: PrismControlDensity.compact,
              onPressed: () {
                final cats = {...expenseCategories, ...incomeCategories, for (final c in v.settings.categories) c.key};
                showHubActions(context, title: l10n.finCategory, actions: [
                  for (final c in cats)
                    HubAction(finCategoryIcon(c, settings: v.settings), finCategoryLabel(l10n, c, settings: v.settings),
                        () => apply((t) => t.withFields({FinField.category: c}))),
                ]);
              },
            ),
            PrismButton(
              label: l10n.finAccount,
              icon: PhosphorIcons.bank(),
              density: PrismControlDensity.compact,
              onPressed: () => showHubActions(context, title: l10n.finAccount, actions: [
                for (final a in v.activeAccounts)
                  HubAction(finAccountTypeIcon(a.str(FinField.accountType) ?? ''), a.title,
                      () => apply((t) => txnType(t) == TxnType.transfer ? t : t.withFields({FinField.account: a.id}))),
              ]),
            ),
            PrismButton(
              label: tr(context, 'Shared', 'Compartido'),
              icon: PhosphorIcons.users(),
              density: PrismControlDensity.compact,
              onPressed: () => apply((t) => t.withFields({FinField.shared: t.flag(FinField.shared) ? null : true})),
            ),
            PrismButton(
              label: tr(context, 'Add tag', 'Añadir etiqueta'),
              icon: PhosphorIcons.hash(),
              density: PrismControlDensity.compact,
              onPressed: () async {
                final c = TextEditingController();
                final ok = await PrismDialog.show<bool>(
                  context: context,
                  title: tr(context, 'Add tag', 'Añadir etiqueta'),
                  builder: (_) => PrismTextField(controller: c, autofocus: true),
                  actions: [
                    PrismButton(label: l10n.cancel, onPressed: () => Navigator.of(context, rootNavigator: true).pop(false)),
                    PrismButton(label: l10n.save, tone: PrismButtonTone.filled, onPressed: () => Navigator.of(context, rootNavigator: true).pop(true)),
                  ],
                );
                final tag = c.text.trim();
                c.dispose();
                if (ok == true && tag.isNotEmpty) await apply((t) => t.copyWith(tags: [...t.tags, tag]));
              },
            ),
            PrismButton(
              label: tr(context, 'Export', 'Exportar'),
              icon: PhosphorIcons.export(),
              density: PrismControlDensity.compact,
              onPressed: () => _shareText(context, 'prism-transactions.csv', txnsToCsv(chosen, {for (final a in v.accounts) a.id: a.title})),
            ),
            PrismButton(
              label: l10n.trackerDelete,
              icon: AppIcons.delete,
              tone: PrismButtonTone.destructive,
              density: PrismControlDensity.compact,
              onPressed: () async {
                final ok = await PrismDialog.confirm(
                  context: context,
                  title: tr(context, 'Delete ${chosen.length} transactions?', '¿Eliminar ${chosen.length} movimientos?'),
                  confirmLabel: l10n.trackerDelete,
                  cancelLabel: l10n.cancel,
                  destructive: true,
                );
                if (!ok) return;
                for (final t in chosen) {
                  await n.delete(t.id);
                }
                _set(_selected.clear);
              },
            ),
            PrismIconButton(icon: AppIcons.close, tooltip: l10n.cancel, onPressed: () => _set(_selected.clear)),
          ],
        ),
      ),
    );
  }
}

/// Full account profile: image, balances, chart, members, linked budgets
/// and goals, history, reconcile.
class _AccountProfile extends ConsumerStatefulWidget {
  const _AccountProfile({required this.accountId, required this.scroll, this.member});

  final String accountId;
  final ScrollController scroll;
  final String? member;

  @override
  ConsumerState<_AccountProfile> createState() => _AccountProfileState();
}

class _AccountProfileState extends ConsumerState<_AccountProfile> {
  int _days = 30;

  Future<void> _reconcile(TrackerRecord a, int current, String? currency) async {
    final l10n = context.l10n;
    final amount = TextEditingController();
    final reason = TextEditingController(text: tr(context, 'Reconciled with statement', 'Conciliado con el extracto'));
    var negative = current < 0;
    final ok = await PrismDialog.show<bool>(
      context: context,
      title: tr(context, 'Reconcile balance', 'Conciliar saldo'),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(tr(ctx, 'Prism shows ${formatMoneyCents(current, currency ?? 'USD')}. Enter the real balance; the difference is saved as an adjustment with your explanation.',
                'Prism muestra ${formatMoneyCents(current, currency ?? 'USD')}. Introduce el saldo real; la diferencia se guarda como ajuste con tu explicación.')),
            const SizedBox(height: 12),
            MoneyField(controller: amount, label: tr(ctx, 'Actual balance', 'Saldo real'), allowZero: true),
            PrismSwitchRow(title: l10n.finOwed, value: negative, onChanged: (b) => setLocal(() => negative = b)),
            PrismTextField(controller: reason, labelText: tr(ctx, 'Explanation', 'Explicación')),
          ],
        ),
      ),
      actions: [
        PrismButton(label: l10n.cancel, onPressed: () => Navigator.of(context, rootNavigator: true).pop(false)),
        PrismButton(label: l10n.save, tone: PrismButtonTone.filled, onPressed: () => Navigator.of(context, rootNavigator: true).pop(true)),
      ],
    );
    final actual = MoneyField.read(amount);
    final why = reason.text.trim();
    amount.dispose();
    reason.dispose();
    if (ok != true || actual == null) return;
    final delta = reconcileDelta(current, actual * (negative ? -1 : 1));
    final n = ref.read(trackerNotifierProvider.notifier);
    if (delta != 0) {
      await n.create(
        kind: TrackerKind.financeTxn,
        title: tr(context, 'Balance adjustment', 'Ajuste de saldo'),
        amount: delta.abs(),
        occurredAt: DateTime.now(),
        isPrivate: true,
        fields: {
          FinField.type: TxnType.adjustment,
          FinField.account: a.id,
          FinField.sign: delta < 0 ? -1 : 1,
          FinField.reason: why.isEmpty ? tr(context, 'Reconciliation', 'Conciliación') : why,
        },
      );
    }
    await n.save(a.withFields({FinField.reconciledAt: DateTime.now().toIso8601String(), FinField.reconciledBalance: actual * (negative ? -1 : 1)}));
    if (mounted) PrismToast.success(context, message: tr(context, 'Balance reconciled', 'Saldo conciliado'));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final a = ref.watch(financeAccountsProvider).where((x) => x.id == widget.accountId).firstOrNull;
    if (a == null) return const SizedBox.shrink();
    final v = FinView(ref: ref, range: FinRange.month, bounds: rangeBounds(FinRange.month, DateTime.now()), member: widget.member, now: DateTime.now());
    final cur = v.currencies[a.id];
    final bal = v.balanceOf(a);
    final hist = balanceHistory(a, v.allTxns, v.now, days: _days);
    final txns = [for (final t in v.allTxns) if (effectOn(t, a.id) != 0 || t.str(FinField.account) == a.id) t]
      ..sort((x, y) => txnDate(y).compareTo(txnDate(x)));
    final budgets = [for (final b in v.budgets) if (txns.any((t) => t.str(FinField.budget) == b.id)) b];
    final goals = [for (final g in ref.watch(financeGoalsProvider)) if (g.str(FinField.account) == a.id) g];
    final members = a.strings(FinField.members);
    final prefer = ref.watch(memberNamePreferDisplayProvider);
    final names = [
      for (final m in ref.watch(allMembersProvider).value ?? const [])
        if (members.contains(m.id)) m.effectiveName(preferDisplayName: prefer),
    ];
    final reconciled = DateTime.tryParse(a.str(FinField.reconciledAt) ?? '');
    return ListView(
      controller: widget.scroll,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        if (a.str(FinField.image) != null)
          ClipRRect(borderRadius: BorderRadius.circular(20), child: SizedBox(height: 140, child: PrismMediaView(id: a.str(FinField.image)!))),
        const SizedBox(height: 12),
        Row(
          children: [
            _accountBadge(a, size: 52),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(a.title, style: theme.textTheme.headlineSmall),
                  Text(finAccountTypeLabel(context, l10n, a.str(FinField.accountType) ?? 'checking'), style: theme.textTheme.bodyMedium),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        HubCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(v.moneyIn(bal, cur), style: theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w800)),
              Text(tr(context, 'Current balance', 'Saldo actual')),
              const SizedBox(height: 8),
              Text(
                [
                  '${tr(context, 'Starting balance', 'Saldo inicial')}: ${v.moneyIn(a.amount ?? 0, cur)}',
                  '${tr(context, 'Currency', 'Moneda')}: ${cur ?? v.base}',
                  if (reconciled != null) '${tr(context, 'Reconciled', 'Conciliado')}: ${DateFormat.yMMMd(context.dateLocale).format(reconciled)}',
                ].join('\n'),
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        HubCard(
          title: tr(context, 'Balance history', 'Historial de saldo'),
          icon: PhosphorIcons.chartLine(),
          trailing: SizedBox(width: 156, child: PrismSegmentedControl<int>(
            segments: const [PrismSegment(value: 30, label: '30d'), PrismSegment(value: 90, label: '90d'), PrismSegment(value: 365, label: '1y')],
            selected: _days,
            onChanged: (d) => setState(() => _days = d),
          )),
          child: SectionSwitcher(id: _days, child: FinLineChart(
            points: [for (final h in hist) h.$2],
            color: a.integer(FinField.color) == null ? theme.colorScheme.primary : Color(a.integer(FinField.color)!),
            semanticSummary: tr(context, 'Balance went from ${v.moneyIn(hist.first.$2, cur)} to ${v.moneyIn(hist.last.$2, cur)} over $_days days',
                'El saldo pasó de ${v.moneyIn(hist.first.$2, cur)} a ${v.moneyIn(hist.last.$2, cur)} en $_days días'),
          )),
        ),
        if (a.str(FinField.description) != null) ...[
          const SizedBox(height: 12),
          Text(a.str(FinField.description)!),
        ],
        if (names.isNotEmpty) ...[
          TrackerLabel(tr(context, 'Assigned alters', 'Alters asignados')),
          Wrap(spacing: 6, runSpacing: 6, children: [for (final n in names) HubPill(n, icon: PhosphorIcons.user())]),
        ],
        if (budgets.isNotEmpty || goals.isNotEmpty) ...[
          TrackerLabel(tr(context, 'Linked budgets & goals', 'Presupuestos y metas vinculados')),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final b in budgets) HubPill(b.title, icon: PhosphorIcons.chartPie()),
            for (final g in goals) HubPill(g.title, icon: PhosphorIcons.target()),
          ]),
        ],
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            PrismButton(label: tr(context, 'Add transaction', 'Añadir movimiento'), icon: AppIcons.add, tone: PrismButtonTone.filled,
                onPressed: () => showTxnEditor(context, accountId: a.id)),
            PrismButton(label: tr(context, 'Transfer', 'Transferir'), icon: PhosphorIcons.arrowsLeftRight(),
                onPressed: () => showTxnEditor(context, type: TxnType.transfer, accountId: a.id)),
            PrismButton(label: tr(context, 'Reconcile', 'Conciliar'), icon: PhosphorIcons.checks(), onPressed: () => _reconcile(a, bal, cur)),
            PrismButton(label: tr(context, 'Edit', 'Editar'), icon: AppIcons.edit, onPressed: () => showAccountEditor(context, editing: a)),
            PrismButton(
              label: isArchived(a) ? tr(context, 'Unarchive', 'Desarchivar') : tr(context, 'Archive', 'Archivar'),
              icon: PhosphorIcons.archive(),
              onPressed: () => ref.read(trackerNotifierProvider.notifier).save(a.withFields({FinField.archived: isArchived(a) ? null : true})),
            ),
          ],
        ),
        TrackerLabel(tr(context, 'History', 'Historial')),
        if (txns.isEmpty) _emptyNote(context, tr(context, 'No transactions in this account yet.', 'Aún no hay movimientos en esta cuenta.')),
        for (final t in txns.take(80)) _TxnRow(view: v, txn: t),
      ],
    );
  }
}
