part of 'finance_screen.dart';

extension on _FinanceScreenState {
  // ─── Calendar ──────────────────────────────────────────────────────────

  List<Widget> _calendarTab(BuildContext context, FinView v) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final start = _calMonth;
    final end = DateTime(start.year, start.month + 1);
    final events = financeCalendar(
      recurring: v.recurring,
      goals: v.goals,
      budgets: v.budgets,
      wishes: v.wishes,
      from: start,
      to: end,
    );
    final byDay = <int, List<FinEvent>>{};
    for (final e in events) {
      (byDay[e.date.day] ??= []).add(e);
    }
    final firstWeekday = start.weekday; // 1 = Monday
    final days = DateTime(start.year, start.month + 1, 0).day;
    final today = DateTime.now();
    final loc = context.dateLocale;
    final weekdays = [for (var i = 0; i < 7; i++) DateFormat.E(loc).format(DateTime(2024, 1, 1 + i))];
    final shown = _calDay == null
        ? events
        : [for (final e in events) if (e.date.day == _calDay!.day) e];
    Color kindColor(FinEventKind k) => switch (k) {
      FinEventKind.payday => _income,
      FinEventKind.bill => cs.error,
      FinEventKind.renewal => cs.tertiary,
      FinEventKind.trialEnd => cs.tertiary,
      _ => cs.primary,
    };
    return [
      HubCard(
        child: Column(
          children: [
            Row(
              children: [
                PrismIconButton(
                  icon: PhosphorIcons.caretLeft(),
                  tooltip: tr(context, 'Previous month', 'Mes anterior'),
                  onPressed: () => _set(() {
                    _calMonth = DateTime(_calMonth.year, _calMonth.month - 1);
                    _calDay = null;
                  }),
                ),
                Expanded(child: Text(DateFormat.yMMMM(loc).format(start), textAlign: TextAlign.center, style: theme.textTheme.titleMedium)),
                PrismIconButton(
                  icon: PhosphorIcons.caretRight(),
                  tooltip: tr(context, 'Next month', 'Mes siguiente'),
                  onPressed: () => _set(() {
                    _calMonth = DateTime(_calMonth.year, _calMonth.month + 1);
                    _calDay = null;
                  }),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(children: [for (final w in weekdays) Expanded(child: Text(w, textAlign: TextAlign.center, style: theme.textTheme.labelSmall))]),
            const SizedBox(height: 4),
            for (var week = 0; week < ((firstWeekday - 1 + days) / 7).ceil(); week++)
              Row(
                children: [
                  for (var wd = 0; wd < 7; wd++)
                    Expanded(
                      child: Builder(builder: (context) {
                        final day = week * 7 + wd - (firstWeekday - 1) + 1;
                        if (day < 1 || day > days) return const SizedBox(height: 46);
                        final isToday = today.year == start.year && today.month == start.month && today.day == day;
                        final sel = _calDay?.day == day;
                        final evs = byDay[day] ?? const [];
                        return Semantics(
                          button: true,
                          selected: sel,
                          label: '${DateFormat.MMMMd(loc).format(DateTime(start.year, start.month, day))}, ${evs.length} ${tr(context, 'events', 'eventos')}',
                          excludeSemantics: true,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => _set(() => _calDay = sel ? null : DateTime(start.year, start.month, day)),
                            child: Container(
                              height: 46,
                              margin: const EdgeInsets.all(1.5),
                              decoration: BoxDecoration(
                                color: sel ? cs.primaryContainer : (isToday ? lookFillOf(context, cs.surfaceContainerHighest) : null),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text('$day', style: theme.textTheme.labelLarge?.copyWith(fontWeight: isToday ? FontWeight.w800 : null)),
                                  const SizedBox(height: 3),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      for (final e in evs.take(3))
                                        Container(
                                          width: 5,
                                          height: 5,
                                          margin: const EdgeInsets.symmetric(horizontal: 1),
                                          decoration: BoxDecoration(color: kindColor(e.kind), shape: BoxShape.circle),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                ],
              ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      HubCard(
        title: _calDay == null
            ? tr(context, 'This month', 'Este mes')
            : DateFormat.MMMMEEEEd(loc).format(_calDay!),
        icon: PhosphorIcons.listBullets(),
        child: shown.isEmpty
            ? _emptyNote(context, tr(context, 'No paydays, bills, renewals or goal dates here.', 'Sin cobros, facturas, renovaciones ni metas aquí.'))
            : Column(
                children: [
                  for (final e in shown)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: HubInset(
                        onTap: () => _openFinEvent(context, v, e),
                        child: Row(children: [
                          HubIconBadge(finEventIcon(e.kind), color: kindColor(e.kind), size: 38),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(e.title, style: theme.textTheme.titleSmall),
                              Text('${finEventLabel(context, e.kind)} · ${DateFormat.MMMEd(loc).format(e.date)}', style: theme.textTheme.bodySmall),
                            ]),
                          ),
                          if (e.amount != null) Text(v.money(e.amount!), style: theme.textTheme.titleSmall),
                        ]),
                      ),
                    ),
                ],
              ),
      ),
    ];
  }

  void _openFinEvent(BuildContext context, FinView v, FinEvent e) {
    switch (e.kind) {
      case FinEventKind.bill:
        final b = v.bills.where((b) => b.bill.id == e.refId).firstOrNull;
        if (b != null) _payBill(context, v, b);
      case FinEventKind.goal:
        final g = v.goals.where((g) => g.id == e.refId).firstOrNull;
        if (g != null) _showGoalDetail(context, v, g);
      case FinEventKind.budgetReset:
        final s = v.budgetStates.where((s) => s.budget.id == e.refId).firstOrNull;
        if (s != null) _showBudgetDetail(context, v, s);
      case FinEventKind.wish:
        final w = v.wishes.where((w) => w.id == e.refId).firstOrNull;
        if (w != null) showWishEditor(context, editing: w);
      default:
        final r = v.recurring.where((r) => r.id == e.refId).firstOrNull;
        if (r != null) showRecurringEditor(context, editing: r);
    }
  }

  // ─── Reports ───────────────────────────────────────────────────────────

  List<Widget> _reportsTab(BuildContext context, FinView v) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final loc = context.dateLocale;
    final range = v.range == FinRange.custom ? FinRange.month : v.range;
    // Six buckets of the selected range ending with the current one.
    final buckets = <(DateTime, DateTime)>[];
    var a = v.bounds.$1;
    for (var i = 0; i < 6; i++) {
      buckets.insert(0, v.range == FinRange.custom ? v.bounds : rangeBounds(range, a));
      if (v.range == FinRange.custom) break;
      a = shiftRange(range, a, -1);
    }
    String bucketLabel((DateTime, DateTime) b) => switch (range) {
      FinRange.week => DateFormat.Md(loc).format(b.$1),
      FinRange.month => DateFormat.MMM(loc).format(b.$1),
      FinRange.quarter => 'Q${(b.$1.month - 1) ~/ 3 + 1}',
      _ => DateFormat.y(loc).format(b.$1),
    };
    final series = [for (final b in buckets) periodTotals(v.baseTxns, b.$1, b.$2)];
    final cur = v.totals;
    final prevB = v.range == FinRange.custom
        ? (v.bounds.$1.subtract(v.bounds.$2.difference(v.bounds.$1)), v.bounds.$1)
        : rangeBounds(range, shiftRange(range, v.bounds.$1, -1));
    final prev = periodTotals(v.baseTxns, prevB.$1, prevB.$2);
    final inRangeTxns = [for (final t in v.baseTxns) if (inRange(txnDate(t), v.bounds)) t];
    final hasAny = inRangeTxns.isNotEmpty;

    // Cash flow: cumulative net per day of the range.
    final daysN = v.bounds.$2.difference(v.bounds.$1).inDays.clamp(1, 400);
    final dailyNet = List<int>.filled(daysN, 0);
    for (final t in inRangeTxns) {
      final i = txnDate(t).difference(v.bounds.$1).inDays;
      if (i < 0 || i >= daysN) continue;
      final ty = txnType(t);
      if (ty == TxnType.income || ty == TxnType.reimbursement || ty == TxnType.refund) dailyNet[i] += t.amount ?? 0;
      if (ty == TxnType.expense) dailyNet[i] -= t.amount ?? 0;
    }
    final cumulative = <int>[];
    var run = 0;
    for (final d in dailyNet) {
      run += d;
      cumulative.add(run);
    }

    // By account.
    final byAccount = <String, int>{};
    for (final t in inRangeTxns) {
      if (txnType(t) != TxnType.expense) continue;
      final k = t.str(FinField.account) ?? '';
      byAccount[k] = (byAccount[k] ?? 0) + (t.amount ?? 0);
    }
    final accountNames = {for (final x in v.accounts) x.id: x.title};

    // Frequency: top merchants / titles by count.
    final freq = <String, (int, int)>{};
    for (final t in inRangeTxns) {
      if (txnType(t) != TxnType.expense) continue;
      final k = (t.str(FinField.merchant) ?? t.title).trim();
      if (k.isEmpty) continue;
      final f = freq[k] ?? (0, 0);
      freq[k] = (f.$1 + 1, f.$2 + (t.amount ?? 0));
    }
    final topFreq = freq.entries.toList()..sort((x, y) => y.value.$1.compareTo(x.value.$1));

    // Attribution: neutral totals by responsible alter (only when recorded).
    final byMember = <String, int>{};
    var unattributed = 0;
    for (final t in inRangeTxns) {
      if (txnType(t) != TxnType.expense) continue;
      final splits = txnSplits(t);
      if (splits.any((s) => s.memberId != null)) {
        var used = 0;
        for (final s in splits) {
          if (s.memberId != null) byMember[s.memberId!] = (byMember[s.memberId!] ?? 0) + s.amount;
          used += s.amount;
        }
        final rest = (t.amount ?? 0) - used;
        if (t.memberId != null) {
          byMember[t.memberId!] = (byMember[t.memberId!] ?? 0) + rest;
        } else {
          unattributed += rest;
        }
      } else if (t.memberId != null) {
        byMember[t.memberId!] = (byMember[t.memberId!] ?? 0) + (t.amount ?? 0);
      } else {
        unattributed += t.amount ?? 0;
      }
    }

    // Recurring summary.
    final fixed = [
      for (final r in v.recurring)
        if (recurActive(r) && recurKind(r) != RecurKind.income) r,
    ];
    final fixedMonthly = fixed.fold<int>(0, (s, r) => s + monthlyEquivalent(r));
    final expectedIncome = v.incomeSourcesList.where(recurActive).fold<int>(0, (s, r) => s + monthlyEquivalent(r));

    // Total balance history across counted accounts (30 days).
    final totalHist = List<int>.filled(30, 0);
    for (final acc in v.countedAccounts) {
      final h = balanceHistory(acc, v.allTxns, v.now, days: 30);
      for (var i = 0; i < 30; i++) {
        totalHist[i] += h[i].$2;
      }
    }

    String pct(int now, int before) {
      if (before == 0) return now == 0 ? '—' : tr(context, 'new', 'nuevo');
      final d = ((now - before) * 100 / before.abs()).round();
      return '${d >= 0 ? '+' : ''}$d%';
    }

    final catsNow = cur.byCategory;
    final catKeys = {...catsNow.keys, ...prev.byCategory.keys}.toList()
      ..sort((x, y) => (catsNow[y] ?? 0).compareTo(catsNow[x] ?? 0));

    Widget section(String title, IconData icon, Widget child) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: HubCard(title: title, icon: icon, child: child),
    );

    return [
      _memberFilter(v),
      _rangeBar(context, v),
      const SizedBox(height: 8),
      if (!hasAny && v.txns.isEmpty)
        _emptyNote(context, tr(context, 'Reports appear once you’ve recorded some transactions. Nothing here is estimated or invented.',
            'Los informes aparecen cuando registres movimientos. Nada aquí es inventado.')),
      HubPair(
        minWidth: 620,
        leftFlex: 3,
        rightFlex: 2,
        left: section(
          tr(context, 'Income vs. expenses', 'Ingresos vs. gastos'),
          PhosphorIcons.chartBar(),
          FinBarChart(
            groups: [for (var i = 0; i < buckets.length; i++) BarGroup(bucketLabel(buckets[i]), [series[i].income, series[i].expenses < 0 ? 0 : series[i].expenses])],
            colors: [theme.colorScheme.primary, theme.colorScheme.tertiary],
            legend: [l10n.finIncome, tr(context, 'Spending', 'Gastos')],
            format: v.money,
            semanticSummary: [for (var i = 0; i < buckets.length; i++) '${bucketLabel(buckets[i])}: ${v.money(series[i].income)} / ${v.money(series[i].expenses)}'].join('; '),
          ),
        ),
        right: section(
          tr(context, 'Compared with the previous period', 'Comparado con el periodo anterior'),
          PhosphorIcons.arrowsDownUp(),
          Column(
            children: [
              for (final (label, n, b) in [
                (l10n.finIncome, cur.income, prev.income),
                (tr(context, 'Spending', 'Gastos'), cur.expenses, prev.expenses),
                (tr(context, 'Net', 'Neto'), cur.net, prev.net),
              ])
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(children: [
                    Expanded(child: Text(label)),
                    Text(v.money(n), style: theme.textTheme.titleSmall),
                    const SizedBox(width: 8),
                    SizedBox(width: 56, child: Text(pct(n, b), textAlign: TextAlign.end, style: theme.textTheme.labelMedium)),
                  ]),
                ),
              if (cur.savingsRate != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(tr(context, 'Kept ${(cur.savingsRate! * 100).round()}% of income', 'Guardado el ${(cur.savingsRate! * 100).round()}% de los ingresos'),
                      style: theme.textTheme.bodySmall),
                ),
            ],
          ),
        ),
      ),
      section(
        tr(context, 'Cash flow through ${v.rangeLabel(context)}', 'Flujo de caja en ${v.rangeLabel(context)}'),
        PhosphorIcons.chartLine(),
        cumulative.toSet().length <= 1
            ? _emptyNote(context, tr(context, 'No money moved in this range.', 'No hubo movimientos en este periodo.'))
            : FinLineChart(
                points: cumulative,
                color: theme.colorScheme.primary,
                semanticSummary: tr(context, 'Running net from ${v.money(0)} to ${v.money(cumulative.last)}', 'Neto acumulado de ${v.money(0)} a ${v.money(cumulative.last)}'),
              ),
      ),
      HubPair(
        minWidth: 620,
        left: _categoryCard(context, v),
        right: section(
          tr(context, 'Spending by account', 'Gasto por cuenta'),
          PhosphorIcons.bank(),
          byAccount.isEmpty
              ? _emptyNote(context, tr(context, 'No spending in this range.', 'Sin gastos en este periodo.'))
              : Column(children: [
                  for (final e in byAccount.entries.toList()..sort((x, y) => y.value.compareTo(x.value)))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Expanded(child: Text(accountNames[e.key] ?? l10n.finNoAccount)),
                          Text(v.money(e.value)),
                        ]),
                        const SizedBox(height: 4),
                        FinProgress(fraction: e.value / byAccount.values.reduce((x, y) => x > y ? x : y), showPercent: false),
                      ]),
                    ),
                ]),
        ),
      ),
      const SizedBox(height: 12),
      section(
        tr(context, 'Category changes', 'Cambios por categoría'),
        PhosphorIcons.arrowsDownUp(),
        catKeys.isEmpty
            ? _emptyNote(context, tr(context, 'No spending to compare.', 'Sin gastos para comparar.'))
            : Column(children: [
                for (final k in catKeys.take(10))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(children: [
                      Icon(finCategoryIcon(k, settings: v.settings), size: 18, color: finCategoryColor(k, settings: v.settings)),
                      const SizedBox(width: 8),
                      Expanded(child: Text(finCategoryLabel(l10n, k, settings: v.settings))),
                      Text(v.money(catsNow[k] ?? 0)),
                      const SizedBox(width: 8),
                      SizedBox(width: 56, child: Text(pct(catsNow[k] ?? 0, prev.byCategory[k] ?? 0), textAlign: TextAlign.end, style: theme.textTheme.labelMedium)),
                    ]),
                  ),
              ]),
      ),
      HubPair(
        minWidth: 620,
        left: section(
          tr(context, 'Balance history (30 days)', 'Historial de saldo (30 días)'),
          PhosphorIcons.chartLine(),
          v.countedAccounts.isEmpty
              ? _emptyNote(context, tr(context, 'Add accounts to track balances.', 'Añade cuentas para seguir saldos.'))
              : FinLineChart(
                  points: totalHist,
                  color: theme.colorScheme.primary,
                  semanticSummary: tr(context, 'Total balance from ${v.money(totalHist.first)} to ${v.money(totalHist.last)}', 'Saldo total de ${v.money(totalHist.first)} a ${v.money(totalHist.last)}'),
                ),
        ),
        right: section(
          tr(context, 'Budget performance', 'Rendimiento de presupuestos'),
          PhosphorIcons.chartPie(),
          v.budgetStates.isEmpty
              ? _emptyNote(context, tr(context, 'No budgets yet.', 'Aún no hay presupuestos.'))
              : Column(children: [
                  for (final s in v.budgetStates)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${_budgetName(context, s.budget, v)} · ${v.money(s.spent)} / ${v.money(s.available)}'),
                        const SizedBox(height: 4),
                        FinProgress(fraction: s.fraction, color: s.over ? theme.colorScheme.error : null),
                      ]),
                    ),
                ]),
        ),
      ),
      const SizedBox(height: 12),
      HubPair(
        minWidth: 620,
        left: section(
          tr(context, 'Recurring summary', 'Resumen recurrente'),
          PhosphorIcons.repeat(),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr(context, 'Fixed costs: ${v.money(fixedMonthly)} a month (${fixed.length} bills & subscriptions)',
                'Costes fijos: ${v.money(fixedMonthly)} al mes (${fixed.length} facturas y suscripciones)')),
            Text(tr(context, 'Expected income: ${v.money(expectedIncome)} a month', 'Ingresos esperados: ${v.money(expectedIncome)} al mes')),
            if (expectedIncome > 0)
              Text(tr(context, 'Fixed costs use ${(fixedMonthly * 100 / expectedIncome).round()}% of expected income',
                  'Los costes fijos usan el ${(fixedMonthly * 100 / expectedIncome).round()}% de los ingresos esperados'), style: theme.textTheme.bodySmall),
          ]),
        ),
        right: section(
          tr(context, 'Savings progress', 'Progreso de ahorro'),
          PhosphorIcons.piggyBank(),
          v.goals.isEmpty
              ? _emptyNote(context, tr(context, 'No savings goals yet.', 'Aún no hay metas.'))
              : Column(children: [
                  for (final g in v.goals)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${g.title} · ${v.money(goalSaved(g, v.allTxns))} / ${v.money(g.amount ?? 0)}'),
                        const SizedBox(height: 4),
                        FinProgress(fraction: (g.amount ?? 0) <= 0 ? 0 : goalSaved(g, v.allTxns) / g.amount!),
                      ]),
                    ),
                ]),
        ),
      ),
      const SizedBox(height: 12),
      HubPair(
        minWidth: 620,
        left: section(
          tr(context, 'Where you spend most often', 'Dónde gastas más a menudo'),
          PhosphorIcons.storefront(),
          topFreq.isEmpty
              ? _emptyNote(context, tr(context, 'No spending in this range.', 'Sin gastos en este periodo.'))
              : Column(children: [
                  for (final e in topFreq.take(8))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(children: [
                        Expanded(child: Text(e.key, maxLines: 1, overflow: TextOverflow.ellipsis)),
                        Text(tr(context, '${e.value.$1}× · ${v.money(e.value.$2)}', '${e.value.$1}× · ${v.money(e.value.$2)}')),
                      ]),
                    ),
                ]),
        ),
        right: section(
          tr(context, 'Attribution', 'Atribución'),
          PhosphorIcons.users(),
          byMember.isEmpty
              ? _emptyNote(context, tr(context, 'Only shown when someone chose to record who a purchase was for.', 'Solo aparece cuando alguien registra para quién fue una compra.'))
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (final e in byMember.entries.toList()..sort((x, y) => (memberNameFor(ref, x.key) ?? '').compareTo(memberNameFor(ref, y.key) ?? '')))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(children: [
                        Expanded(child: Text(memberNameFor(ref, e.key) ?? '?')),
                        Text(v.money(e.value)),
                      ]),
                    ),
                  if (unattributed > 0)
                    Row(children: [Expanded(child: Text(tr(context, 'Shared / not recorded', 'Compartido / sin registrar'))), Text(v.money(unattributed))]),
                  const SizedBox(height: 6),
                  Text(tr(context, 'Listed alphabetically. This is information, not a scoreboard.', 'En orden alfabético. Es información, no una competición.'),
                      style: theme.textTheme.bodySmall),
                ]),
        ),
      ),
    ];
  }

  // ─── Wishlist ──────────────────────────────────────────────────────────

  List<Widget> _wishlistTab(BuildContext context, FinView v) {
    final theme = Theme.of(context);
    final active = [for (final w in v.wishes) if (!{WishStatus.bought, WishStatus.dropped}.contains(w.str(FinField.status))) w]
      ..sort((a, b) => _prio(a).compareTo(_prio(b)));
    final done = [for (final w in v.wishes) if ({WishStatus.bought, WishStatus.dropped}.contains(w.str(FinField.status))) w];
    final total = active.fold<int>(0, (s, w) => s + (w.amount ?? 0));
    Widget card(TrackerRecord w) {
      final goal = v.goals.where((g) => g.id == w.str(FinField.goal)).firstOrNull;
      final prices = wishPrices(w);
      return HubCard(
        padding: EdgeInsets.zero,
        child: InkWell(
          onTap: () => showWishEditor(context, editing: w),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(
                aspectRatio: 4 / 3,
                child: w.str(FinField.image) != null
                    ? PrismMediaView(id: w.str(FinField.image)!)
                    : ColoredBox(
                        color: lookFillOf(context, theme.colorScheme.surfaceContainerHighest),
                        child: Icon(finCategoryIcon(w.str(FinField.category) ?? 'shopping', settings: v.settings), size: 36),
                      ),
              ),
              Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(w.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleSmall),
                    if (w.amount != null) Text(v.money(w.amount!), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                    Text(
                      [
                        if (w.str(FinField.store) != null) w.str(FinField.store)!,
                        wishStatusLabel(context, w.str(FinField.status) ?? WishStatus.wanted),
                        w.memberId == null ? tr(context, 'Shared', 'Compartido') : (memberNameFor(ref, w.memberId) ?? ''),
                      ].join(' · '),
                      style: theme.textTheme.bodySmall,
                      maxLines: 2,
                    ),
                    if (prices.length > 1)
                      Text(
                        tr(context, 'Was ${v.money(prices[prices.length - 2].$2)}', 'Antes ${v.money(prices[prices.length - 2].$2)}'),
                        style: theme.textTheme.labelSmall,
                      ),
                    if (goal != null && (w.amount ?? 0) > 0) ...[
                      const SizedBox(height: 6),
                      FinProgress(fraction: goalSaved(goal, v.allTxns) / w.amount!),
                    ],
                    if (w.str(FinField.status) != WishStatus.bought && w.str(FinField.status) != WishStatus.dropped) ...[
                      const SizedBox(height: 6),
                      PrismButton(
                        label: tr(context, 'Bought it', 'Comprado'),
                        density: PrismControlDensity.compact,
                        onPressed: () async {
                          await ref.read(trackerNotifierProvider.notifier).save(w.withFields({FinField.status: WishStatus.bought}));
                          if (context.mounted) {
                            await showTxnEditor(
                              context,
                              editing: TrackerRecord(
                                id: '',
                                kind: TrackerKind.financeTxn,
                                title: w.title,
                                amount: w.amount,
                                memberId: w.memberId,
                                createdAt: DateTime.now(),
                                modifiedAt: DateTime.now(),
                              ).withFields({
                                FinField.type: TxnType.expense,
                                FinField.category: w.str(FinField.category) ?? 'shopping',
                                FinField.merchant: w.str(FinField.store),
                                FinField.goal: w.str(FinField.goal),
                              }),
                              duplicate: true,
                            );
                          }
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return [
      HubCard(
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr(context, '${active.length} things you want', '${active.length} cosas que quieres'), style: theme.textTheme.bodyMedium),
              Text(v.money(total), style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
            ]),
          ),
          PrismButton(label: tr(context, 'Add', 'Añadir'), icon: AppIcons.add, onPressed: () => showWishEditor(context)),
        ]),
      ),
      const SizedBox(height: 12),
      if (active.isEmpty) _emptyNote(context, tr(context, 'Keep track of things you’d like, and what they cost.', 'Apunta lo que te gustaría tener y cuánto cuesta.')),
      LayoutBuilder(builder: (context, c) {
        final cols = (c.maxWidth / 200).floor().clamp(2, 5);
        final w = (c.maxWidth - 12 * (cols - 1)) / cols;
        return Wrap(spacing: 12, runSpacing: 12, children: [for (final x in active) SizedBox(width: w, child: card(x))]);
      }),
      if (done.isNotEmpty) ...[
        TrackerLabel(tr(context, 'Bought or let go', 'Comprado o descartado')),
        for (final w in done)
          PrismListRow(
            leading: Icon(w.str(FinField.status) == WishStatus.bought ? PhosphorIcons.checkCircle() : PhosphorIcons.xCircle()),
            title: Text(w.title),
            subtitle: Text(wishStatusLabel(context, w.str(FinField.status)!)),
            onTap: () => showWishEditor(context, editing: w),
          ),
      ],
    ];
  }
}
