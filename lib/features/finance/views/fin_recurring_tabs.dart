part of 'finance_screen.dart';

/// Records a (possibly partial) bill payment after the user confirms the
/// amount and account. Nothing is posted without confirmation.
Future<void> _payBill(BuildContext context, FinView v, BillView b) async {
  final l10n = context.l10n;
  final ref = v.ref;
  final amount = TextEditingController(text: ((b.bill.flag(FinField.variable) ? b.amount : b.outstanding) / 100).toStringAsFixed(2));
  String? account = b.bill.str(FinField.account);
  final ok = await PrismDialog.show<bool>(
    context: context,
    title: tr(context, 'Pay ${b.bill.title}', 'Pagar ${b.bill.title}'),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (b.paid > 0)
            Text(tr(ctx, 'Already paid ${v.money(b.paid)} of ${v.money(b.amount)}.', 'Ya pagado ${v.money(b.paid)} de ${v.money(b.amount)}.')),
          MoneyField(
            controller: amount,
            label: l10n.finAmount,
            helper: b.bill.flag(FinField.variable)
                ? tr(ctx, 'Enter what you actually paid.', 'Introduce lo que pagaste realmente.')
                : tr(ctx, 'Less than the full amount records a partial payment.', 'Menos del total registra un pago parcial.'),
          ),
          TrackerLabel(l10n.finAccount),
          Wrap(spacing: 6, runSpacing: 6, children: [
            PrismChip(label: l10n.finNoAccount, selected: account == null, onTap: () => setLocal(() => account = null)),
            for (final a in v.activeAccounts) PrismChip(label: a.title, selected: account == a.id, onTap: () => setLocal(() => account = a.id)),
          ]),
          const SizedBox(height: 8),
          Text(tr(ctx, 'This adds an expense transaction.', 'Esto añade un movimiento de gasto.'), style: Theme.of(ctx).textTheme.bodySmall),
        ],
      ),
    ),
    actions: [
      PrismButton(label: l10n.cancel, onPressed: () => Navigator.of(context, rootNavigator: true).pop(false)),
      PrismButton(label: tr(context, 'Record payment', 'Registrar pago'), tone: PrismButtonTone.filled, onPressed: () => Navigator.of(context, rootNavigator: true).pop(true)),
    ],
  );
  final cents = MoneyField.read(amount);
  amount.dispose();
  if (ok != true || cents == null || cents <= 0) return;
  await ref.read(financeBillActionsProvider).pay(b.bill, cents, paidAt: DateTime.now(), accountId: account, alreadyPaid: b.paid);
  if (context.mounted) PrismToast.success(context, message: tr(context, 'Payment recorded', 'Pago registrado'));
}

extension on _FinanceScreenState {
  // ─── Bills ─────────────────────────────────────────────────────────────

  List<Widget> _billsTab(BuildContext context, FinView v) {
    final theme = Theme.of(context);
    final groups = <BillState, List<BillView>>{};
    for (final b in v.bills) {
      (groups[b.state] ??= []).add(b);
    }
    for (final g in groups.values) {
      g.sort((a, b) => (a.due ?? DateTime(9999)).compareTo(b.due ?? DateTime(9999)));
    }
    final (ms, me) = rangeBounds(FinRange.month, v.now);
    final paidThisMonth = [
      for (final t in v.allTxns)
        if (t.str(FinField.recurringId) != null &&
            v.bills.any((b) => b.bill.id == t.str(FinField.recurringId)) &&
            inRange(txnDate(t), (ms, me)))
          t,
    ];
    final dueTotal = v.bills.where((b) => b.state != BillState.cancelled).fold<int>(0, (s, b) => s + monthlyEquivalent(b.bill));
    return [
      HubPair(
        minWidth: 480,
        left: HubCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr(context, 'Bills per month', 'Facturas al mes'), style: theme.textTheme.bodyMedium),
            Text(v.money(dueTotal), style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
            Text(tr(context, 'Monthly equivalent of active bills', 'Equivalente mensual de facturas activas'), style: theme.textTheme.bodySmall),
          ]),
        ),
        right: HubCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr(context, 'Paid this month', 'Pagado este mes'), style: theme.textTheme.bodyMedium),
            Text(v.money(paidThisMonth.fold(0, (s, t) => s + (t.amount ?? 0))),
                style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
            Text(tr(context, '${paidThisMonth.length} payments', '${paidThisMonth.length} pagos'), style: theme.textTheme.bodySmall),
          ]),
        ),
      ),
      const SizedBox(height: 12),
      if (v.bills.isEmpty) ...[
        _emptyNote(context, tr(context, 'Add rent, phone, utilities — anything that comes around again.', 'Añade alquiler, teléfono, suministros: lo que se repite.')),
      ],
      for (final st in const [BillState.overdue, BillState.partial, BillState.dueSoon, BillState.upcoming, BillState.cancelled])
        if (groups[st] != null) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 6, 4, 8),
            child: Text(billStateLabel(context, st), style: theme.textTheme.titleSmall?.copyWith(
                color: st == BillState.overdue ? theme.colorScheme.error : null)),
          ),
          for (final b in groups[st]!) _billCard(context, v, b),
        ],
      if (paidThisMonth.isNotEmpty) ...[
        Padding(padding: const EdgeInsets.fromLTRB(4, 6, 4, 8), child: Text(tr(context, 'Paid this month', 'Pagadas este mes'), style: theme.textTheme.titleSmall)),
        for (final t in paidThisMonth) _TxnRow(view: v, txn: t),
      ],
      const SizedBox(height: 8),
      HubDashedButton(label: tr(context, 'Add bill', 'Añadir factura'), onTap: () => showRecurringEditor(context)),
    ];
  }

  Widget _billCard(BuildContext context, FinView v, BillView b) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final r = b.bill;
    final bad = b.state == BillState.overdue;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: HubCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                HubIconBadge(finCategoryIcon(r.str(FinField.category) ?? 'utilities', settings: v.settings),
                    color: bad ? theme.colorScheme.error : null),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(r.title, style: theme.textTheme.titleMedium),
                      Text(
                        [
                          financeIntervalLabel(l10n, r.str(FinField.interval) ?? RecurInterval.monthly),
                          if (b.due != null && b.state != BillState.cancelled)
                            tr(context, 'Due ${DateFormat.MMMEd(context.dateLocale).format(b.due!)}', 'Vence ${DateFormat.MMMEd(context.dateLocale).format(b.due!)}'),
                          if (r.flag(FinField.variable)) tr(context, 'Varies', 'Variable'),
                          if (r.flag(FinField.autoAdd)) tr(context, 'Auto-adds', 'Automática'),
                        ].join(' · '),
                        style: theme.textTheme.bodySmall?.copyWith(color: bad ? theme.colorScheme.error : null),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(v.money(b.state == BillState.partial ? b.outstanding : b.amount),
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                    if (b.state == BillState.partial)
                      Text(tr(context, '${v.money(b.paid)} paid', '${v.money(b.paid)} pagado'), style: theme.textTheme.labelSmall),
                  ],
                ),
              ],
            ),
            if (b.state != BillState.cancelled) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  PrismButton(
                    label: tr(context, 'Mark paid', 'Marcar pagada'),
                    icon: AppIcons.check,
                    tone: PrismButtonTone.filled,
                    density: PrismControlDensity.compact,
                    onPressed: () => _payBill(context, v, b),
                  ),
                  PrismButton(
                    label: tr(context, 'Postpone', 'Aplazar'),
                    icon: PhosphorIcons.clockCounterClockwise(),
                    density: PrismControlDensity.compact,
                    onPressed: () async {
                      final d = await showPrismDatePicker(
                        context: context,
                        initialDate: (b.due ?? DateTime.now()).add(const Duration(days: 7)),
                        firstDate: DateTime.now().subtract(const Duration(days: 365)),
                        lastDate: DateTime.now().add(const Duration(days: 730)),
                      );
                      if (d != null) await ref.read(financeBillActionsProvider).postpone(r, d);
                    },
                  ),
                  PrismButton(
                    label: tr(context, 'Skip this one', 'Saltar esta'),
                    icon: PhosphorIcons.skipForward(),
                    density: PrismControlDensity.compact,
                    onPressed: () => ref.read(financeRecurringRunnerProvider).skipOccurrence(r, b.due ?? DateTime.now()),
                  ),
                  PrismIconButton(
                    icon: AppIcons.moreVert,
                    tooltip: tr(context, 'More', 'Más'),
                    onPressed: () => showHubActions(context, title: r.title, actions: [
                      HubAction(AppIcons.edit, tr(context, 'Edit', 'Editar'), () => showRecurringEditor(context, editing: r)),
                      HubAction(PhosphorIcons.clockCounterClockwise(), tr(context, 'Payment history', 'Historial de pagos'), () => _billHistory(context, v, b)),
                      HubAction(PhosphorIcons.prohibit(), tr(context, 'Cancel bill', 'Cancelar factura'),
                          () => ref.read(financeBillActionsProvider).setStatus(r, RecurStatus.cancelled), destructive: true),
                    ]),
                  ),
                ],
              ),
            ] else
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: PrismButton(
                  label: tr(context, 'Reactivate', 'Reactivar'),
                  density: PrismControlDensity.compact,
                  onPressed: () => ref.read(financeBillActionsProvider).setStatus(r, RecurStatus.active),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _billHistory(BuildContext context, FinView v, BillView b) {
    final postponed = (b.bill.fields[FinField.postponed] as List?) ?? const [];
    PrismSheet.showFullScreen(
      context: context,
      builder: (ctx, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Text(b.bill.title, style: Theme.of(ctx).textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(tr(ctx, '${b.payments.length} payments · ${v.money(b.payments.fold(0, (s, t) => s + (t.amount ?? 0)))} total',
              '${b.payments.length} pagos · ${v.money(b.payments.fold(0, (s, t) => s + (t.amount ?? 0)))} en total')),
          if (postponed.isNotEmpty) ...[
            TrackerLabel(tr(ctx, 'Postponed', 'Aplazada')),
            for (final p in postponed)
              if (p is Map) Text('${p['from']} → ${p['to']}'),
          ],
          TrackerLabel(tr(ctx, 'Payments', 'Pagos')),
          if (b.payments.isEmpty) _emptyNote(ctx, tr(ctx, 'No payments recorded yet.', 'Aún no hay pagos.')),
          for (final t in b.payments) _TxnRow(view: v, txn: t),
        ],
      ),
    );
  }

  // ─── Subscriptions ─────────────────────────────────────────────────────

  List<Widget> _subscriptionsTab(BuildContext context, FinView v) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final subs = [...v.subscriptions]..sort((a, b) {
      final s = (recurActive(a) ? 0 : 1).compareTo(recurActive(b) ? 0 : 1);
      return s != 0 ? s : (a.occurredAt ?? DateTime(9999)).compareTo(b.occurredAt ?? DateTime(9999));
    });
    final active = subs.where(recurActive).toList();
    final monthly = active.fold<int>(0, (s, r) => s + monthlyEquivalent(r));
    return [
      HubPair(
        minWidth: 480,
        left: HubCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr(context, 'Monthly', 'Mensual'), style: theme.textTheme.bodyMedium),
            Text(v.money(monthly), style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
            Text(tr(context, '${active.length} active', '${active.length} activas'), style: theme.textTheme.bodySmall),
          ]),
        ),
        right: HubCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr(context, 'Per year', 'Al año'), style: theme.textTheme.bodyMedium),
            Text(v.money(monthly * 12), style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
            Text(tr(context, 'If nothing changes', 'Si nada cambia'), style: theme.textTheme.bodySmall),
          ]),
        ),
      ),
      const SizedBox(height: 12),
      if (subs.isEmpty) _emptyNote(context, tr(context, 'Streaming, apps, memberships — track them all here.', 'Streaming, apps, membresías: todo aquí.')),
      for (final r in subs)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: HubCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    HubIconBadge(finCategoryIcon(r.str(FinField.category) ?? 'subscriptions', settings: v.settings),
                        color: recurActive(r) ? null : theme.colorScheme.outline),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(r.title, style: theme.textTheme.titleMedium),
                          Text(
                            [
                              financeIntervalLabel(l10n, r.str(FinField.interval) ?? RecurInterval.monthly),
                              if (recurActive(r) && r.occurredAt != null)
                                tr(context, 'Renews ${DateFormat.MMMd(context.dateLocale).format(r.occurredAt!)}', 'Se renueva ${DateFormat.MMMd(context.dateLocale).format(r.occurredAt!)}'),
                              if (!recurActive(r)) recurStatusLabel(context, recurStatus(r)),
                            ].join(' · '),
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(v.money(r.amount ?? 0), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                        Text(tr(context, '${v.money(monthlyEquivalent(r))}/mo · ${v.money(annualEquivalent(r))}/yr',
                            '${v.money(monthlyEquivalent(r))}/mes · ${v.money(annualEquivalent(r))}/año'), style: theme.textTheme.labelSmall),
                      ],
                    ),
                  ],
                ),
                if (trialEnd(r) != null && recurActive(r))
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: HubPill(
                      tr(context, 'Trial ends ${DateFormat.MMMd(context.dateLocale).format(trialEnd(r)!)}', 'Prueba termina ${DateFormat.MMMd(context.dateLocale).format(trialEnd(r)!)}'),
                      icon: PhosphorIcons.hourglass(),
                    ),
                  ),
                if (r.str(FinField.cancelNote) != null)
                  Padding(padding: const EdgeInsets.only(top: 6), child: Text(r.str(FinField.cancelNote)!, style: theme.textTheme.bodySmall)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (recurStatus(r) == RecurStatus.active)
                      PrismButton(label: tr(context, 'Pause', 'Pausar'), icon: PhosphorIcons.pause(), density: PrismControlDensity.compact,
                          onPressed: () => ref.read(financeBillActionsProvider).setStatus(r, RecurStatus.paused))
                    else
                      PrismButton(label: tr(context, 'Resume', 'Reanudar'), icon: PhosphorIcons.play(), density: PrismControlDensity.compact,
                          onPressed: () => ref.read(financeBillActionsProvider).setStatus(r, RecurStatus.active)),
                    if (recurStatus(r) != RecurStatus.cancelled)
                      PrismButton(
                        label: tr(context, 'Cancel', 'Cancelar'),
                        icon: PhosphorIcons.prohibit(),
                        density: PrismControlDensity.compact,
                        onPressed: () async {
                          final c = TextEditingController();
                          final ok = await PrismDialog.show<bool>(
                            context: context,
                            title: tr(context, 'Cancel ${r.title}?', '¿Cancelar ${r.title}?'),
                            builder: (_) => PrismTextField(controller: c, labelText: tr(context, 'Notes (how you cancelled, refunds…)', 'Notas (cómo cancelaste, reembolsos…)')),
                            actions: [
                              PrismButton(label: context.l10n.cancel, onPressed: () => Navigator.of(context, rootNavigator: true).pop(false)),
                              PrismButton(label: tr(context, 'Mark cancelled', 'Marcar cancelada'), tone: PrismButtonTone.filled,
                                  onPressed: () => Navigator.of(context, rootNavigator: true).pop(true)),
                            ],
                          );
                          final note = c.text.trim();
                          c.dispose();
                          if (ok == true) await ref.read(financeBillActionsProvider).setStatus(r, RecurStatus.cancelled, note: note);
                        },
                      ),
                    PrismButton(label: tr(context, 'Edit', 'Editar'), icon: AppIcons.edit, density: PrismControlDensity.compact,
                        onPressed: () => showRecurringEditor(context, editing: r)),
                  ],
                ),
              ],
            ),
          ),
        ),
      HubDashedButton(label: tr(context, 'Add subscription', 'Añadir suscripción'), onTap: () => showRecurringEditor(context, kind: RecurKind.subscription)),
    ];
  }

  // ─── Income ────────────────────────────────────────────────────────────

  List<Widget> _incomeTab(BuildContext context, FinView v) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final inc = [
      for (final t in v.txns)
        if ((txnType(t) == TxnType.income || txnType(t) == TxnType.reimbursement) && inRange(txnDate(t), v.bounds)) t,
    ]..sort((a, b) => txnDate(b).compareTo(txnDate(a)));
    final byCat = <String, int>{};
    for (final t in inc) {
      final c = t.str(FinField.category) ?? 'other';
      byCat[c] = (byCat[c] ?? 0) + (t.amount ?? 0);
    }
    final expected = [
      for (final r in v.incomeSourcesList)
        for (final d in occurrencesBetween(r, v.bounds.$1, v.bounds.$2)) (d, r),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    final expectedTotal = expected.fold<int>(0, (s, e) => s + (e.$2.amount ?? 0));
    return [
      _memberFilter(v),
      _rangeBar(context, v),
      const SizedBox(height: 8),
      HubPair(
        minWidth: 480,
        left: HubCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr(context, 'Received', 'Recibido'), style: theme.textTheme.bodyMedium),
            Text(v.money(v.totals.income), style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, color: _income)),
            Text(v.rangeLabel(context), style: theme.textTheme.bodySmall),
          ]),
        ),
        right: HubCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr(context, 'Still expected', 'Aún esperado'), style: theme.textTheme.bodyMedium),
            Text(v.money(expectedTotal), style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
            Text(tr(context, '${expected.length} expected payments', '${expected.length} cobros previstos'), style: theme.textTheme.bodySmall),
          ]),
        ),
      ),
      const SizedBox(height: 12),
      HubCard(
        title: tr(context, 'Income sources', 'Fuentes de ingresos'),
        icon: PhosphorIcons.briefcase(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (v.incomeSourcesList.isEmpty)
              _emptyNote(context, tr(context, 'Add a paycheck, allowance or scholarship to plan around it.', 'Añade un sueldo, paga o beca para planificar.')),
            for (final r in v.incomeSourcesList)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: HubInset(
                  onTap: () => showRecurringEditor(context, editing: r),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(children: [
                        HubIconBadge(PhosphorIcons.arrowDownLeft(), color: _income, size: 38),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(r.title, style: theme.textTheme.titleSmall),
                            Text(
                              [
                                incomeSourceLabel(context, r.str(FinField.source) ?? 'custom'),
                                financeIntervalLabel(l10n, r.str(FinField.interval) ?? RecurInterval.monthly),
                                if (recurActive(r) && r.occurredAt != null)
                                  tr(context, 'Next ${DateFormat.MMMd(context.dateLocale).format(r.occurredAt!)}', 'Próximo ${DateFormat.MMMd(context.dateLocale).format(r.occurredAt!)}'),
                                if (!recurActive(r)) recurStatusLabel(context, recurStatus(r)),
                              ].join(' · '),
                              style: theme.textTheme.bodySmall,
                            ),
                          ]),
                        ),
                        Text(v.money(r.amount ?? 0), style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                      ]),
                      if (incomeAllocations(r).isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Wrap(spacing: 6, runSpacing: 6, children: [
                          for (final a in incomeAllocations(r))
                            HubPill('${a.label} · ${a.percent}% · ${v.money(((r.amount ?? 0) * a.percent / 100).round())}'),
                        ]),
                      ],
                      if (recurActive(r) && r.occurredAt != null && !r.occurredAt!.isAfter(v.now)) ...[
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: PrismButton(
                            label: tr(context, 'Received it', 'Recibido'),
                            icon: AppIcons.check,
                            density: PrismControlDensity.compact,
                            onPressed: () => ref.read(financeRecurringRunnerProvider).postOccurrence(r, r.occurredAt!),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            HubDashedButton(label: tr(context, 'Add income source', 'Añadir fuente'), onTap: () => showRecurringEditor(context, kind: RecurKind.income)),
          ],
        ),
      ),
      const SizedBox(height: 12),
      const _WorkEarningsCard(),
      if (byCat.isNotEmpty)
        HubCard(
          title: tr(context, 'By category', 'Por categoría'),
          icon: PhosphorIcons.tag(),
          child: Column(children: [
            for (final e in byCat.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  Icon(finCategoryIcon(e.key, settings: v.settings), size: 18),
                  const SizedBox(width: 8),
                  Expanded(child: Text(finCategoryLabel(l10n, e.key, settings: v.settings))),
                  Text(v.money(e.value)),
                ]),
              ),
          ]),
        ),
      const SizedBox(height: 12),
      HubCard(
        title: tr(context, 'Income history', 'Historial de ingresos'),
        icon: PhosphorIcons.clockCounterClockwise(),
        trailing: PrismIconButton(
          icon: AppIcons.add,
          tooltip: tr(context, 'Log income', 'Registrar ingreso'),
          onPressed: () => showTxnEditor(context, type: TxnType.income),
        ),
        child: inc.isEmpty
            ? _emptyNote(context, tr(context, 'No income in ${v.rangeLabel(context)}.', 'Sin ingresos en ${v.rangeLabel(context)}.'))
            : Column(children: [for (final t in inc.take(50)) _TxnRow(view: v, txn: t)]),
      ),
    ];
  }
}
