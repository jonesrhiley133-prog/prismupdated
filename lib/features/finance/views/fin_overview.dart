part of 'finance_screen.dart';

const _income = Color(0xFF2E9E5B);

/// "+$12.00" / "-$12.00" coloured by direction.
Widget _signedAmount(BuildContext context, FinView v, TrackerRecord t, {TextStyle? style}) {
  final type = txnType(t);
  final theme = Theme.of(context);
  final cur = t.str(FinField.currency) ?? v.currencies[t.str(FinField.account)];
  final text = v.moneyIn(t.amount ?? 0, cur);
  final inflow = TxnType.inflow(type) ||
      (type == TxnType.adjustment && (t.integer(FinField.sign) ?? 1) > 0);
  final neutral = type == TxnType.transfer || TxnType.goalOnly(type);
  final hide = v.ref.watch(financeHideAmountsProvider).value ?? false;
  return Text(
    hide || neutral ? text : '${inflow ? '+' : '−'}$text',
    style: (style ?? theme.textTheme.titleSmall)?.copyWith(
      fontWeight: FontWeight.w700,
      color: neutral ? theme.colorScheme.onSurfaceVariant : (inflow ? _income : theme.colorScheme.error),
    ),
  );
}

String _relDate(BuildContext context, DateTime d) {
  final now = DateTime.now();
  final day = DateTime(d.year, d.month, d.day);
  final today = DateTime(now.year, now.month, now.day);
  final diff = today.difference(day).inDays;
  final time = DateFormat.jm(context.dateLocale).format(d);
  if (diff == 0) return tr(context, 'Today, $time', 'Hoy, $time');
  if (diff == 1) return tr(context, 'Yesterday, $time', 'Ayer, $time');
  if (diff == -1) return tr(context, 'Tomorrow', 'Mañana');
  return DateFormat.yMMMd(context.dateLocale).format(d);
}

/// A transaction row in the reference style (badge, title, category,
/// signed amount, date, overflow).
class _TxnRow extends ConsumerWidget {
  const _TxnRow({
    required this.view,
    required this.txn,
    this.selected = false,
    this.selecting = false,
    this.onSelect,
  });

  final FinView view;
  final TrackerRecord txn;
  final bool selected;
  final bool selecting;
  final VoidCallback? onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final type = txnType(txn);
    final cat = txn.str(FinField.category);
    final settings = view.settings;
    final icon = cat != null ? finCategoryIcon(cat, settings: settings) : finTypeIcon(type);
    final color = cat != null ? finCategoryColor(cat, settings: settings) : theme.colorScheme.primary;
    final accounts = {for (final a in view.accounts) a.id: a.title};
    final subtitle = <String>[
      if (cat != null) finCategoryLabel(l10n, cat, settings: settings) else finTypeLabel(context, l10n, type),
      if (type == TxnType.transfer)
        '${accounts[txn.str(FinField.account)] ?? '?'} → ${accounts[txn.str(FinField.toAccount)] ?? '?'}'
      else if (accounts[txn.str(FinField.account)] != null)
        accounts[txn.str(FinField.account)]!,
      if (txn.flag(FinField.shared)) tr(context, 'Shared', 'Compartido'),
      if (txnSplits(txn).isNotEmpty) tr(context, 'Split', 'Dividido'),
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: HubInset(
        onTap: selecting ? onSelect : () => _showTxnDetail(context, ref, view, txn),
        padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
        child: GestureDetector(
          onLongPress: onSelect,
          child: Row(
            children: [
              if (selecting)
                Checkbox(value: selected, onChanged: (_) => onSelect?.call())
              else
                HubIconBadge(icon, color: color, size: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(txn.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleSmall),
                    Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _signedAmount(context, view, txn),
                  Text(_relDate(context, txnDate(txn)), style: theme.textTheme.labelSmall),
                ],
              ),
              PrismIconButton(
                icon: AppIcons.moreVert,
                size: 36,
                tooltip: tr(context, 'More', 'Más'),
                onPressed: () => _txnMenu(context, ref, txn),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

void _txnMenu(BuildContext context, WidgetRef ref, TrackerRecord t) {
  showHubActions(context, title: t.title, actions: [
    HubAction(AppIcons.edit, tr(context, 'Edit', 'Editar'), () => showTxnEditor(context, editing: t)),
    HubAction(AppIcons.copy, tr(context, 'Duplicate', 'Duplicar'), () => showTxnEditor(context, editing: t, duplicate: true)),
    HubAction(AppIcons.delete, tr(context, 'Delete', 'Eliminar'), () async {
      final ok = await PrismDialog.confirm(
        context: context,
        title: context.l10n.finDeleteTxn,
        confirmLabel: context.l10n.trackerDelete,
        cancelLabel: context.l10n.cancel,
        destructive: true,
      );
      if (ok) await ref.read(trackerNotifierProvider.notifier).delete(t.id);
    }, destructive: true),
  ]);
}

Future<void> _showTxnDetail(BuildContext context, WidgetRef ref, FinView v, TrackerRecord t) {
  final l10n = context.l10n;
  final theme = Theme.of(context);
  final type = txnType(t);
  final accounts = {for (final a in v.accounts) a.id: a.title};
  final goals = {for (final g in ref.read(financeGoalsProvider)) g.id: g.title};
  final budgets = {for (final b in ref.read(financeBudgetsProvider)) b.id: b.title};
  Widget row(String k, String? val) => val == null || val.isEmpty
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 130, child: Text(k, style: theme.textTheme.bodySmall)),
              Expanded(child: Text(val)),
            ],
          ),
        );
  return PrismSheet.showFullScreen(
    context: context,
    builder: (ctx, scroll) => Consumer(
      builder: (ctx, ref, _) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Text(t.title, style: theme.textTheme.headlineSmall),
          const SizedBox(height: 4),
          _signedAmount(ctx, v, t, style: theme.textTheme.headlineMedium),
          const SizedBox(height: 12),
          row(tr(ctx, 'Type', 'Tipo'), finTypeLabel(ctx, l10n, type)),
          row(tr(ctx, 'When', 'Cuándo'), DateFormat.yMMMEd(ctx.dateLocale).add_jm().format(txnDate(t))),
          row(l10n.finCategory, t.str(FinField.category) == null ? null : finCategoryLabel(l10n, t.str(FinField.category)!, settings: v.settings)),
          row(tr(ctx, 'Subcategory', 'Subcategoría'), t.str(FinField.sub)),
          row(tr(ctx, 'Merchant', 'Comercio'), t.str(FinField.merchant)),
          row(l10n.finAccount, accounts[t.str(FinField.account)]),
          row(l10n.finToAccount, accounts[t.str(FinField.toAccount)]),
          row(tr(ctx, 'Goal', 'Meta'), goals[t.str(FinField.goal)]),
          row(tr(ctx, 'Budget', 'Presupuesto'), budgets[t.str(FinField.budget)]),
          row(tr(ctx, 'Payment method', 'Método de pago'), t.str(FinField.method) == null ? null : paymentMethodLabel(ctx, t.str(FinField.method)!)),
          row(tr(ctx, 'Responsible', 'Responsable'), memberNameFor(ref, t.memberId)),
          row(tr(ctx, 'Recorded by', 'Registrado por'), memberNameFor(ref, t.str('recordedBy'))),
          row(tr(ctx, 'Shared', 'Compartido'), t.flag(FinField.shared) ? tr(ctx, 'Yes', 'Sí') : null),
          row(tr(ctx, 'Explanation', 'Explicación'), t.str(FinField.reason)),
          row(tr(ctx, 'Tags', 'Etiquetas'), t.tags.join(', ')),
          row(l10n.finNote, t.body),
          for (final s in txnSplits(t))
            row(tr(ctx, 'Split', 'Parte'),
                '${finCategoryLabel(l10n, s.category, settings: v.settings)} · ${v.money(s.amount)}${s.memberId == null ? '' : ' · ${memberNameFor(ref, s.memberId) ?? ''}'}'),
          if (t.strings(FinField.receipts).isNotEmpty) ...[
            TrackerLabel(tr(ctx, 'Receipts', 'Recibos')),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final r in t.strings(FinField.receipts))
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(width: 110, height: 110, child: PrismMediaView(id: r)),
                  ),
              ],
            ),
          ],
          RelatedRecordsSection(self: RecordRef(RecordRef.rec, t.id)),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              PrismButton(label: tr(ctx, 'Edit', 'Editar'), icon: AppIcons.edit, onPressed: () {
                Navigator.of(ctx).pop();
                showTxnEditor(context, editing: t);
              }),
              PrismButton(label: tr(ctx, 'Duplicate', 'Duplicar'), icon: AppIcons.copy, onPressed: () {
                Navigator.of(ctx).pop();
                showTxnEditor(context, editing: t, duplicate: true);
              }),
            ],
          ),
        ],
      ),
    ),
  );
}

extension on _FinanceScreenState {
  List<Widget> _overview(BuildContext context, FinView v) {
    final modules = v.settings.overviewModules;
    final out = <Widget>[_balanceBanner(context, v), const SizedBox(height: 12), _quickActions(context), const SizedBox(height: 12)];
    out.add(_memberFilter(v));
    out.add(_rangeBar(context, v));
    out.add(const SizedBox(height: 8));
    // Modules render in the user's order; pairs follow the reference layout
    // when both halves are enabled.
    final shown = <String>{};
    void add(Widget w) => out..add(w)..add(const SizedBox(height: 12));
    for (final m in modules) {
      if (shown.contains(m)) continue;
      shown.add(m);
      switch (m) {
        case 'accounts' || 'cashflow':
          final other = m == 'accounts' ? 'cashflow' : 'accounts';
          if (modules.contains(other)) {
            shown.add(other);
            add(HubPair(left: _accountsCard(context, v), right: _periodCard(context, v), minWidth: 560));
          } else {
            add(m == 'accounts' ? _accountsCard(context, v) : _periodCard(context, v));
          }
        case 'balance':
          add(_assetsCard(context, v));
        case 'budgets':
          add(HubPair(left: _spendingChartCard(context, v), right: _budgetsCard(context, v), leftFlex: 3, rightFlex: 2, minWidth: 620));
        case 'categories' || 'savings':
          final other = m == 'categories' ? 'savings' : 'categories';
          if (modules.contains(other)) {
            shown.add(other);
            add(HubPair(left: _categoryCard(context, v), right: _goalsCard(context, v), leftFlex: 3, rightFlex: 2, minWidth: 620));
          } else {
            add(m == 'categories' ? _categoryCard(context, v) : _goalsCard(context, v));
          }
        case 'obligations':
          add(_obligationsCard(context, v));
        case 'recent':
          add(_recentCard(context, v));
        case 'wishlist':
          add(_wishPreview(context, v));
        case 'work':
          out.add(const _WorkEarningsCard());
      }
    }
    return out;
  }

  Widget _balanceBanner(BuildContext context, FinView v) {
    final theme = Theme.of(context);
    final hide = ref.watch(financeHideAmountsProvider).value ?? false;
    final banner = v.settings.record?.str('banner');
    final motto = v.settings.record?.str('motto');
    final otherCurrencies = {
      for (final a in v.activeAccounts)
        if ((v.currencies[a.id] ?? v.base) != v.base) v.currencies[a.id]!,
    };
    return HubCard(
      background: banner,
      padding: const EdgeInsets.fromLTRB(18, 16, 12, 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                HubPill(tr(context, 'System finances', 'Finanzas del sistema')),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          v.money(v.available),
                          style: theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                    PrismIconButton(
                      icon: hide ? AppIcons.privateEyeSlash : AppIcons.visibility,
                      tooltip: hide ? context.l10n.finShowAmounts : context.l10n.finHideAmounts,
                      onPressed: () => ref.read(appPreferenceRepositoryProvider).set(financeHideAmountsPreference, !hide),
                    ),
                  ],
                ),
                Text(tr(context, 'Available balance', 'Saldo disponible'), style: theme.textTheme.bodyLarge),
                if (v.countedAccounts.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      tr(context, 'Add an account to see a balance.', 'Añade una cuenta para ver un saldo.'),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                if (otherCurrencies.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      tr(context, 'Accounts in ${otherCurrencies.join(', ')} are shown separately, not converted.',
                          'Las cuentas en ${otherCurrencies.join(', ')} se muestran aparte, sin convertir.'),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
              ],
            ),
          ),
          if (motto != null && motto.isNotEmpty)
            Flexible(
              child: Padding(
                padding: const EdgeInsets.only(left: 8, top: 4),
                child: Text(
                  '“$motto”',
                  textAlign: TextAlign.right,
                  style: theme.textTheme.titleMedium?.copyWith(fontStyle: FontStyle.italic),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _quickActions(BuildContext context) => HubTileGrid(
    columns: 4,
    tiles: [
      HubTile(icon: PhosphorIcons.plusCircle(), label: tr(context, 'Add transaction', 'Añadir movimiento'), onTap: () => showTxnEditor(context)),
      HubTile(icon: PhosphorIcons.chartPie(), label: tr(context, 'Set budget', 'Crear presupuesto'), onTap: () => _go(FinTab.budgets)),
      HubTile(icon: PhosphorIcons.target(), label: tr(context, 'Savings goals', 'Metas de ahorro'), onTap: () => _go(FinTab.savings)),
      HubTile(icon: PhosphorIcons.calendarBlank(), label: tr(context, 'Bills & subscriptions', 'Facturas y suscripciones'), onTap: () => _go(FinTab.bills)),
    ],
  );

  Widget _accountsCard(BuildContext context, FinView v) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    return HubCard(
      title: tr(context, 'Account balances', 'Saldos de cuentas'),
      icon: PhosphorIcons.bank(),
      onOpen: () => _go(FinTab.accounts),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final a in v.activeAccounts.take(4))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: HubInset(
                onTap: () => _openAccount(context, v, a),
                child: Row(
                  children: [
                    _accountBadge(a),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(a.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleSmall),
                          Text(finAccountTypeLabel(context, l10n, a.str(FinField.accountType) ?? 'checking'),
                              style: theme.textTheme.bodySmall),
                        ],
                      ),
                    ),
                    Text(v.moneyIn(v.balanceOf(a), v.currencies[a.id]),
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            ),
          Center(child: HubDashedButton(label: tr(context, 'Add account', 'Añadir cuenta'), onTap: () => showAccountEditor(context))),
        ],
      ),
    );
  }

  Widget _periodCard(BuildContext context, FinView v) {
    final theme = Theme.of(context);
    final t = v.totals;
    Widget line(IconData icon, Color c, String label, int cents, {bool bold = false}) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: HubInset(
        child: Row(
          children: [
            Icon(icon, color: c, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text(label)),
            Text(v.money(cents),
                style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700, color: bold ? (cents >= 0 ? _income : theme.colorScheme.error) : null)),
          ],
        ),
      ),
    );
    return HubCard(
      title: switch (v.range) {
        FinRange.week => tr(context, 'This week', 'Esta semana'),
        FinRange.month => tr(context, 'This month', 'Este mes'),
        FinRange.quarter => tr(context, 'This quarter', 'Este trimestre'),
        FinRange.year => tr(context, 'This year', 'Este año'),
        FinRange.custom => tr(context, 'This range', 'Este periodo'),
      },
      icon: PhosphorIcons.clock(),
      trailing: HubPill(v.rangeLabel(context)),
      child: Column(
        children: [
          line(PhosphorIcons.arrowDown(), _income, context.l10n.finIncome, t.income),
          line(PhosphorIcons.arrowUp(), theme.colorScheme.error, tr(context, 'Spent', 'Gastado'), t.expenses),
          line(PhosphorIcons.stack(), theme.colorScheme.primary, tr(context, 'Net cash flow', 'Flujo neto'), t.net, bold: true),
        ],
      ),
    );
  }

  Widget _assetsCard(BuildContext context, FinView v) {
    final theme = Theme.of(context);
    Widget cell(String label, int cents, IconData icon) => Expanded(
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: HubInset(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 18, color: theme.colorScheme.primary),
              const SizedBox(height: 4),
              FittedBox(child: Text(v.money(cents), style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
              Text(label, style: theme.textTheme.bodySmall, maxLines: 2),
            ],
          ),
        ),
      ),
    );
    return HubCard(
      title: tr(context, 'Where things stand', 'Situación'),
      icon: PhosphorIcons.scales(),
      child: Column(
        children: [
          Row(children: [
            cell(tr(context, 'Assets', 'Activos'), v.assets, PhosphorIcons.wallet()),
            cell(tr(context, 'Owed', 'Adeudado'), v.owed, PhosphorIcons.creditCard()),
          ]),
          Row(children: [
            cell(tr(context, 'Left in budgets', 'Restante en presupuestos'), v.availableBudget, PhosphorIcons.chartPie()),
            cell(tr(context, 'Set aside for goals', 'Apartado para metas'), v.allocatedSavings, PhosphorIcons.piggyBank()),
          ]),
        ],
      ),
    );
  }

  Widget _spendingChartCard(BuildContext context, FinView v) {
    final now = DateTime.now();
    final hist = monthHistory(v.baseTxns, now, count: _chartMonths);
    final loc = context.dateLocale;
    final income = Theme.of(context).colorScheme.primary;
    final spend = Theme.of(context).colorScheme.tertiary;
    final hasData = hist.any((h) => h.income > 0 || h.expenses > 0);
    final summary = [
      for (final h in hist)
        '${DateFormat.MMM(loc).format(h.month)}: ${tr(context, 'income', 'ingresos')} ${v.money(h.income)}, ${tr(context, 'spending', 'gastos')} ${v.money(h.expenses)}',
    ].join('; ');
    return HubCard(
      title: tr(context, 'Spending overview', 'Resumen de gastos'),
      icon: PhosphorIcons.chartBar(),
      trailing: SizedBox(width: 156, child: PrismSegmentedControl<int>(
        segments: const [
          PrismSegment(value: 6, label: '6M'),
          PrismSegment(value: 3, label: '3M'),
          PrismSegment(value: 1, label: '1M'),
        ],
        selected: _chartMonths,
        onChanged: (m) => _set(() => _chartMonths = m),
      )),
      child: hasData
          ? FinBarChart(
              groups: [for (final h in hist) BarGroup(DateFormat.MMM(loc).format(h.month), [h.income, h.expenses < 0 ? 0 : h.expenses])],
              colors: [income, spend],
              legend: [context.l10n.finIncome, tr(context, 'Spending', 'Gastos')],
              format: (c) => v.money(c),
              semanticSummary: summary,
            )
          : _emptyNote(context, tr(context, 'Nothing recorded in these months yet.', 'Aún no hay nada registrado en estos meses.')),
    );
  }

  Widget _budgetsCard(BuildContext context, FinView v) {
    final theme = Theme.of(context);
    final states = [...v.budgetStates]..sort((a, b) => b.fraction.compareTo(a.fraction));
    return HubCard(
      title: tr(context, 'Budgets', 'Presupuestos'),
      icon: PhosphorIcons.chartPie(),
      onOpen: () => _go(FinTab.budgets),
      child: states.isEmpty
          ? Column(children: [
              _emptyNote(context, tr(context, 'No budgets yet.', 'Aún no hay presupuestos.')),
              HubDashedButton(label: tr(context, 'Set a budget', 'Crear presupuesto'), onTap: () => showBudgetEditor(context)),
            ])
          : Column(
              children: [
                for (final s in states.take(3))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: HubInset(
                      onTap: () => _showBudgetDetail(context, v, s),
                      child: Row(
                        children: [
                          HubIconBadge(_budgetIcon(s.budget, v), size: 38,
                              color: s.over ? theme.colorScheme.error : null),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(_budgetName(context, s.budget, v), maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleSmall),
                                Text('${v.money(s.spent)} / ${v.money(s.available)}', style: theme.textTheme.bodySmall),
                                const SizedBox(height: 4),
                                FinProgress(fraction: s.fraction, color: s.over ? theme.colorScheme.error : null),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _categoryCard(BuildContext context, FinView v) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final entries = v.totals.byCategory.entries.where((e) => e.value > 0).toList()..sort((a, b) => b.value.compareTo(a.value));
    final total = entries.fold<int>(0, (s, e) => s + e.value);
    final top = entries.take(5).toList();
    final rest = entries.skip(5).fold<int>(0, (s, e) => s + e.value);
    final rows = [
      for (final e in top) (finCategoryLabel(l10n, e.key, settings: v.settings), e.value, finCategoryColor(e.key, settings: v.settings)),
      if (rest > 0) (tr(context, 'Everything else', 'Todo lo demás'), rest, theme.colorScheme.outline),
    ];
    final summary = rows.map((r) => '${r.$1} ${(r.$2 * 100 / (total == 0 ? 1 : total)).round()}%').join(', ');
    return HubCard(
      title: tr(context, 'Spending by category', 'Gasto por categoría'),
      icon: PhosphorIcons.tag(),
      child: total <= 0
          ? _emptyNote(context, tr(context, 'No spending in ${v.rangeLabel(context)}.', 'Sin gastos en ${v.rangeLabel(context)}.'))
          : Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 16,
              runSpacing: 12,
              children: [
                FinDonut(
                  values: [for (final r in rows) r.$2],
                  colors: [for (final r in rows) r.$3],
                  center: v.money(total),
                  caption: tr(context, 'Total spent', 'Total gastado'),
                  semanticSummary: '${tr(context, 'Spending by category', 'Gasto por categoría')}: $summary',
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 160, maxWidth: 260),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final r in rows)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(
                            children: [
                              Container(width: 10, height: 10, decoration: BoxDecoration(color: r.$3, shape: BoxShape.circle)),
                              const SizedBox(width: 8),
                              Expanded(child: Text(r.$1, maxLines: 1, overflow: TextOverflow.ellipsis)),
                              Text('${(r.$2 * 100 / total).round()}%', style: theme.textTheme.labelMedium),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _goalsCard(BuildContext context, FinView v) {
    final theme = Theme.of(context);
    final goals = [...v.goals]..sort((a, b) => _prio(a).compareTo(_prio(b)));
    return HubCard(
      title: tr(context, 'Savings goals', 'Metas de ahorro'),
      icon: PhosphorIcons.target(),
      onOpen: () => _go(FinTab.savings),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final g in goals.take(2))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: HubInset(
                onTap: () => _showGoalDetail(context, v, g),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Icon(PhosphorIcons.flag(), size: 20, color: Color(g.integer(FinField.color) ?? theme.colorScheme.primary.toARGB32())),
                      const SizedBox(width: 8),
                      Expanded(child: Text(g.title, style: theme.textTheme.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis)),
                    ]),
                    const SizedBox(height: 4),
                    Text('${v.money(goalSaved(g, v.allTxns))} / ${v.money(g.amount ?? 0)}', style: theme.textTheme.bodySmall),
                    const SizedBox(height: 6),
                    FinProgress(
                      fraction: (g.amount ?? 0) <= 0 ? 0 : goalSaved(g, v.allTxns) / g.amount!,
                      color: Color(g.integer(FinField.color) ?? theme.colorScheme.primary.toARGB32()),
                    ),
                  ],
                ),
              ),
            ),
          if (goals.isEmpty) _emptyNote(context, tr(context, 'No savings goals yet.', 'Aún no hay metas.')),
          Center(child: HubDashedButton(label: tr(context, 'New goal', 'Nueva meta'), onTap: () => showGoalEditor(context))),
        ],
      ),
    );
  }

  Widget _obligationsCard(BuildContext context, FinView v) {
    final theme = Theme.of(context);
    final items = v.upcoming();
    final total = items.fold<int>(0, (s, i) => s + (i.$3?.outstanding ?? i.$2.amount ?? 0));
    return HubCard(
      title: tr(context, 'Coming up (14 days)', 'Próximos 14 días'),
      icon: PhosphorIcons.calendarCheck(),
      onOpen: () => _go(FinTab.calendar),
      trailing: items.isEmpty ? null : HubPill(v.money(total)),
      child: items.isEmpty
          ? _emptyNote(context, tr(context, 'No bills or renewals due soon.', 'No hay facturas ni renovaciones próximas.'))
          : Column(
              children: [
                for (final (d, r, b) in items.take(5))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: HubInset(
                      onTap: b == null ? () => showRecurringEditor(context, editing: r) : () => _payBill(context, v, b),
                      child: Row(
                        children: [
                          HubIconBadge(b == null ? PhosphorIcons.repeat() : PhosphorIcons.receipt(), size: 38,
                              color: b?.state == BillState.overdue ? theme.colorScheme.error : null),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(r.title, style: theme.textTheme.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                                Text(
                                  '${DateFormat.MMMEd(context.dateLocale).format(d)}${b == null ? '' : ' · ${billStateLabel(context, b.state)}'}',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: b?.state == BillState.overdue ? theme.colorScheme.error : null,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(v.money(b?.outstanding ?? r.amount ?? 0), style: theme.textTheme.titleSmall),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _recentCard(BuildContext context, FinView v) {
    final recent = [...v.txns]..sort((a, b) => txnDate(b).compareTo(txnDate(a)));
    return HubCard(
      title: tr(context, 'Recent transactions', 'Movimientos recientes'),
      icon: PhosphorIcons.arrowsLeftRight(),
      onOpen: () => _go(FinTab.transactions),
      openLabel: tr(context, 'View all', 'Ver todo'),
      child: recent.isEmpty
          ? Column(children: [
              _emptyNote(context, tr(context, 'No transactions yet.', 'Aún no hay movimientos.')),
              HubDashedButton(label: tr(context, 'Add transaction', 'Añadir movimiento'), onTap: () => showTxnEditor(context)),
            ])
          : Column(children: [for (final t in recent.take(5)) _TxnRow(view: v, txn: t)]),
    );
  }

  Widget _wishPreview(BuildContext context, FinView v) {
    final theme = Theme.of(context);
    final items = [
      for (final w in v.wishes)
        if ((w.str(FinField.status) ?? WishStatus.wanted) != WishStatus.bought &&
            w.str(FinField.status) != WishStatus.dropped)
          w,
    ];
    return HubCard(
      title: tr(context, 'Wishlist', 'Deseos'),
      icon: PhosphorIcons.star(),
      onOpen: () => _go(FinTab.wishlist),
      child: items.isEmpty
          ? _emptyNote(context, tr(context, 'Nothing on the wishlist.', 'Nada en la lista de deseos.'))
          : SizedBox(
              height: 92,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final w in items.take(8))
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: SizedBox(
                        width: 150,
                        child: HubInset(
                          onTap: () => showWishEditor(context, editing: w),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(w.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleSmall),
                              const Spacer(),
                              if (w.amount != null) Text(v.money(w.amount!), style: theme.textTheme.bodySmall),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}

Widget _emptyNote(BuildContext context, String text) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 10),
  child: Text(
    text,
    textAlign: TextAlign.center,
    style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
  ),
);

int _prio(TrackerRecord g) => switch (g.str(FinField.priority)) {
  'high' => 0,
  'low' => 2,
  _ => 1,
};

Widget _accountBadge(TrackerRecord a, {double size = 40}) {
  final img = a.str(FinField.image);
  final color = a.integer(FinField.color);
  final iconKey = a.str(FinField.icon);
  if (img != null) {
    return ClipOval(child: SizedBox(width: size, height: size, child: PrismMediaView(id: img)));
  }
  return HubIconBadge(
    iconKey != null && iconChoices.containsKey(iconKey)
        ? iconChoices[iconKey]!
        : finAccountTypeIcon(a.str(FinField.accountType) ?? 'checking'),
    color: color == null ? null : Color(color),
    size: size,
  );
}

IconData _budgetIcon(TrackerRecord b, FinView v) {
  final cats = budgetCategories(b);
  if (cats.length == 1) return finCategoryIcon(cats.first, settings: v.settings);
  return switch (b.str(FinField.bkind)) {
    BudgetKind.school => PhosphorIcons.graduationCap(),
    BudgetKind.event => PhosphorIcons.calendarStar(),
    BudgetKind.project => PhosphorIcons.kanban(),
    BudgetKind.extracurricular => PhosphorIcons.basketball(),
    _ => PhosphorIcons.chartPie(),
  };
}

/// Pre-0.55 budgets stored a category key as their title; show it nicely.
String _budgetName(BuildContext context, TrackerRecord b, FinView v) {
  if (b.str(FinField.bkind) == null && b.strings(FinField.categories).isEmpty) {
    return finCategoryLabel(context.l10n, b.title, settings: v.settings);
  }
  return b.title;
}

class _WorkEarningsCard extends ConsumerWidget {
  const _WorkEarningsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final sessions = ref.watch(workSessionsProvider).value ?? const [];
    final jobs = ref.watch(jobByIdProvider);
    if (sessions.isEmpty) return const SizedBox.shrink();
    final now = DateTime.now();
    final from = DateTime(now.year, now.month);
    final stats = WorkStats.of(sessions, now: now, from: from, to: DateTime(now.year, now.month + 1));
    final monthKey = DateFormat('yyyy-MM').format(from);
    final txns = ref.watch(financeTxnsProvider);
    final rows = [
      for (final e in stats.byJob.entries)
        if (e.value.earningsCents > 0) e,
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: HubCard(
        title: l10n.finWorkEarnings,
        icon: AppIcons.navWork,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final e in rows)
              Builder(
                builder: (context) {
                  final job = jobs[e.key];
                  final recorded = txns.any((t) => t.str(FinField.workJobId) == '${e.key}:$monthKey');
                  final amount = formatMoneyCents(e.value.earningsCents, job?.currencyCode ?? 'USD');
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        Expanded(child: Text(job?.name ?? '?')),
                        Text(amount),
                        const SizedBox(width: 8),
                        PrismButton(
                          label: recorded ? l10n.finRecorded : l10n.finRecord,
                          density: PrismControlDensity.compact,
                          enabled: !recorded,
                          onPressed: () => ref.read(trackerNotifierProvider.notifier).create(
                            kind: TrackerKind.financeTxn,
                            title: job?.name ?? l10n.navWork,
                            amount: e.value.earningsCents,
                            occurredAt: now,
                            isPrivate: true,
                            fields: {
                              FinField.type: TxnType.income,
                              FinField.category: 'salary',
                              FinField.workJobId: '${e.key}:$monthKey',
                            },
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            Text(l10n.finWorkEarningsHelp, style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
