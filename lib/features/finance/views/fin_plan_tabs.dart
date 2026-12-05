part of 'finance_screen.dart';

extension on _FinanceScreenState {
  // ─── Budgets ───────────────────────────────────────────────────────────

  List<Widget> _budgetsTab(BuildContext context, FinView v) {
    final theme = Theme.of(context);
    final states = [...v.budgetStates]..sort((a, b) => b.fraction.compareTo(a.fraction));
    final total = states.fold<int>(0, (s, b) => s + b.available);
    final spent = states.fold<int>(0, (s, b) => s + b.spent);
    final archived = [for (final b in ref.watch(financeBudgetsProvider)) if (isArchived(b)) b];
    return [
      _memberFilter(v),
      HubCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(tr(context, 'Across ${states.length} active budgets', 'En ${states.length} presupuestos activos'), style: theme.textTheme.bodyMedium),
            const SizedBox(height: 4),
            Text('${v.money(spent)} / ${v.money(total)}', style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            FinProgress(fraction: total <= 0 ? 0 : spent / total),
            const SizedBox(height: 6),
            Text(
              [
                tr(context, '${states.where((s) => s.over).length} over', '${states.where((s) => s.over).length} excedidos'),
                tr(context, '${states.where((s) => s.approaching).length} close to the limit', '${states.where((s) => s.approaching).length} cerca del límite'),
              ].join(' · '),
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      if (states.isEmpty) ...[
        _emptyNote(context, tr(context, 'Budgets help you plan, not police. Start from a template:', 'Los presupuestos ayudan a planificar. Empieza con una plantilla:')),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: [
            for (final t in budgetTemplates)
              PrismChip(label: budgetTemplateLabel(context, t.$1), selected: false, onTap: () => showBudgetEditor(context)),
          ],
        ),
        const SizedBox(height: 12),
      ],
      LayoutBuilder(
        builder: (context, c) {
          final cols = c.maxWidth >= 700 ? 2 : 1;
          final w = (c.maxWidth - 12 * (cols - 1)) / cols;
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [for (final s in states) SizedBox(width: w, child: _budgetCard(context, v, s))],
          );
        },
      ),
      const SizedBox(height: 12),
      HubDashedButton(label: tr(context, 'New budget', 'Nuevo presupuesto'), onTap: () => showBudgetEditor(context)),
      if (archived.isNotEmpty) ...[
        TrackerLabel(tr(context, 'Archived', 'Archivados')),
        for (final b in archived)
          PrismListRow(
            leading: Icon(PhosphorIcons.archive()),
            title: Text(_budgetName(context, b, v)),
            trailing: PrismButton(
              label: tr(context, 'Restore', 'Restaurar'),
              density: PrismControlDensity.compact,
              onPressed: () => ref.read(trackerNotifierProvider.notifier).save(b.withFields({FinField.archived: null})),
            ),
          ),
      ],
    ];
  }

  Widget _budgetCard(BuildContext context, FinView v, BudgetPeriodStatus s) {
    final theme = Theme.of(context);
    final b = s.budget;
    final warn = s.over ? theme.colorScheme.error : (s.approaching ? theme.colorScheme.tertiary : null);
    return HubCard(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _showBudgetDetail(context, v, s),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                HubIconBadge(_budgetIcon(b, v), color: warn),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_budgetName(context, b, v), style: theme.textTheme.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                      Text(
                        [
                          budgetPeriodLabel(context, b.str(FinField.period) ?? BudgetPeriod.monthly),
                          if (b.str(FinField.bkind) != null) budgetKindLabel(context, b.str(FinField.bkind)!),
                          b.flag(FinField.shared) || b.memberId == null
                              ? tr(context, 'Shared', 'Compartido')
                              : (memberNameFor(ref, b.memberId) ?? ''),
                        ].join(' · '),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (s.over)
                  HubPill(tr(context, 'Over', 'Excedido'), color: theme.colorScheme.error)
                else if (s.approaching)
                  HubPill(tr(context, 'Close', 'Cerca'), color: theme.colorScheme.tertiary),
              ],
            ),
            const SizedBox(height: 10),
            Text('${v.money(s.spent)} ${tr(context, 'of', 'de')} ${v.money(s.available)}', style: theme.textTheme.titleSmall),
            const SizedBox(height: 6),
            FinProgress(fraction: s.fraction, color: warn),
            const SizedBox(height: 6),
            Text(
              [
                s.remaining >= 0
                    ? tr(context, '${v.money(s.remaining)} left', 'Quedan ${v.money(s.remaining)}')
                    : tr(context, '${v.money(-s.remaining)} over', '${v.money(-s.remaining)} de más'),
                if (s.carried != 0) tr(context, '${v.money(s.carried)} rolled over', '${v.money(s.carried)} acumulado'),
                if (s.renews != null)
                  tr(context, 'Renews ${DateFormat.MMMd(context.dateLocale).format(s.renews!)}', 'Se renueva ${DateFormat.MMMd(context.dateLocale).format(s.renews!)}'),
              ].join(' · '),
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  void _showBudgetDetail(BuildContext context, FinView v, BudgetPeriodStatus s) {
    final b = s.budget;
    final cats = budgetCategories(b).toSet();
    final txns = [
      for (final t in v.baseTxns)
        if ((txnType(t) == TxnType.expense || txnType(t) == TxnType.refund) &&
            inRange(txnDate(t), s.window) &&
            (t.str(FinField.budget) == b.id ||
                (t.str(FinField.budget) == null &&
                    ((cats.isEmpty && b.str(FinField.bkind) == BudgetKind.general) ||
                        txnCategoryShares(t).any((x) => cats.contains(x.$1))))))
          t,
    ]..sort((x, y) => txnDate(y).compareTo(txnDate(x)));
    PrismSheet.showFullScreen(
      context: context,
      builder: (ctx, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Text(_budgetName(ctx, b, v), style: Theme.of(ctx).textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text('${v.money(s.spent)} / ${v.money(s.available)}', style: Theme.of(ctx).textTheme.titleLarge),
          const SizedBox(height: 8),
          FinProgress(fraction: s.fraction, color: s.over ? Theme.of(ctx).colorScheme.error : null),
          const SizedBox(height: 8),
          Text(
            '${DateFormat.yMMMd(ctx.dateLocale).format(s.window.$1)} – ${s.window.$2.year >= 9999 ? '…' : DateFormat.yMMMd(ctx.dateLocale).format(s.window.$2.subtract(const Duration(days: 1)))}',
          ),
          const SizedBox(height: 12),
          Wrap(spacing: 8, children: [
            PrismButton(label: tr(ctx, 'Edit', 'Editar'), icon: AppIcons.edit, onPressed: () {
              Navigator.of(ctx).pop();
              showBudgetEditor(context, editing: b);
            }),
            PrismButton(label: tr(ctx, 'Archive', 'Archivar'), icon: PhosphorIcons.archive(), onPressed: () {
              Navigator.of(ctx).pop();
              ref.read(trackerNotifierProvider.notifier).save(b.withFields({FinField.archived: true}));
            }),
          ]),
          TrackerLabel(tr(ctx, 'Linked transactions (${txns.length})', 'Movimientos vinculados (${txns.length})')),
          if (txns.isEmpty) _emptyNote(ctx, tr(ctx, 'Nothing counted yet this period.', 'Aún no hay nada en este periodo.')),
          for (final t in txns.take(100)) _TxnRow(view: v, txn: t),
        ],
      ),
    );
  }

  // ─── Savings ───────────────────────────────────────────────────────────

  List<Widget> _savingsTab(BuildContext context, FinView v) {
    final theme = Theme.of(context);
    final goals = [...v.goals]..sort((a, b) => _prio(a).compareTo(_prio(b)));
    final target = goals.fold<int>(0, (s, g) => s + (g.amount ?? 0));
    final archived = [for (final g in ref.watch(financeGoalsProvider)) if (isArchived(g)) g];
    return [
      HubCard(
        child: Row(
          children: [
            FinRing(fraction: target <= 0 ? 0 : v.allocatedSavings / target, size: 72),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr(context, 'Saved across ${goals.length} goals', 'Ahorrado en ${goals.length} metas'), style: theme.textTheme.bodyMedium),
                  Text(v.money(v.allocatedSavings), style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                  Text(tr(context, 'of ${v.money(target)}', 'de ${v.money(target)}'), style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      if (goals.isEmpty) _emptyNote(context, tr(context, 'Name something you’re saving for — big or small.', 'Ponle nombre a algo para lo que ahorras.')),
      LayoutBuilder(
        builder: (context, c) {
          final cols = c.maxWidth >= 700 ? 2 : 1;
          final w = (c.maxWidth - 12 * (cols - 1)) / cols;
          return Wrap(spacing: 12, runSpacing: 12, children: [for (final g in goals) SizedBox(width: w, child: _goalCard(context, v, g))]);
        },
      ),
      const SizedBox(height: 12),
      HubDashedButton(label: tr(context, 'New goal', 'Nueva meta'), onTap: () => showGoalEditor(context)),
      if (archived.isNotEmpty) ...[
        TrackerLabel(tr(context, 'Archived', 'Archivadas')),
        for (final g in archived)
          PrismListRow(
            leading: Icon(PhosphorIcons.archive()),
            title: Text(g.title),
            subtitle: Text('${v.money(goalSaved(g, v.allTxns))} / ${v.money(g.amount ?? 0)}'),
            trailing: PrismButton(
              label: tr(context, 'Restore', 'Restaurar'),
              density: PrismControlDensity.compact,
              onPressed: () => ref.read(trackerNotifierProvider.notifier).save(g.withFields({FinField.archived: null})),
            ),
          ),
      ],
    ];
  }

  Widget _goalCard(BuildContext context, FinView v, TrackerRecord g) {
    final theme = Theme.of(context);
    final saved = goalSaved(g, v.allTxns);
    final target = g.amount ?? 0;
    final f = target <= 0 ? 0.0 : saved / target;
    final color = Color(g.integer(FinField.color) ?? theme.colorScheme.primary.toARGB32());
    final est = goalEstimate(g, v.allTxns, v.now);
    final style = g.str(FinField.style) ?? 'bar';
    final ms = goalMilestones(saved, target);
    final progress = switch (style) {
      'ring' => Center(child: FinRing(fraction: f, color: color, size: 84)),
      'steps' => Row(
        children: [
          for (final m in const [25, 50, 75, 100])
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Column(
                  children: [
                    Icon(ms.contains(m) ? PhosphorIcons.checkCircle(PhosphorIconsStyle.fill) : PhosphorIcons.circle(),
                        color: ms.contains(m) ? color : theme.colorScheme.outline),
                    Text('$m%', style: theme.textTheme.labelSmall),
                  ],
                ),
              ),
            ),
        ],
      ),
      _ => FinProgress(fraction: f, color: color),
    };
    return HubCard(
      background: g.str(FinField.cover),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _showGoalDetail(context, v, g),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                HubIconBadge(PhosphorIcons.target(), color: color),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(g.title, style: theme.textTheme.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                      Text(
                        [
                          switch (g.str(FinField.priority)) {
                            'high' => tr(context, 'High priority', 'Prioridad alta'),
                            'low' => tr(context, 'Low priority', 'Prioridad baja'),
                            _ => tr(context, 'Medium priority', 'Prioridad media'),
                          },
                          g.memberId == null ? tr(context, 'Shared', 'Compartida') : (memberNameFor(ref, g.memberId) ?? ''),
                        ].join(' · '),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text('${v.money(saved)} / ${v.money(target)}', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            progress,
            const SizedBox(height: 8),
            Text(
              [
                if (g.occurredAt != null) tr(context, 'Target ${DateFormat.yMMMd(context.dateLocale).format(g.occurredAt!)}', 'Objetivo ${DateFormat.yMMMd(context.dateLocale).format(g.occurredAt!)}'),
                if (saved >= target && target > 0)
                  tr(context, 'Reached!', '¡Conseguida!')
                else if (est != null)
                  tr(context, 'Estimated: ${DateFormat.yMMM(context.dateLocale).format(est)}', 'Estimación: ${DateFormat.yMMM(context.dateLocale).format(est)}'),
              ].join(' · '),
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                PrismButton(
                  label: tr(context, 'Add money', 'Aportar'),
                  icon: AppIcons.add,
                  density: PrismControlDensity.compact,
                  onPressed: () => showTxnEditor(context, type: TxnType.contribution, goalId: g.id),
                ),
                PrismButton(
                  label: tr(context, 'Withdraw', 'Retirar'),
                  icon: PhosphorIcons.arrowUpRight(),
                  density: PrismControlDensity.compact,
                  onPressed: () => showTxnEditor(context, type: TxnType.withdrawal, goalId: g.id),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showGoalDetail(BuildContext context, FinView v, TrackerRecord g) {
    final history = goalHistory(g, v.allTxns);
    final saved = goalSaved(g, v.allTxns);
    final target = g.amount ?? 0;
    final est = goalEstimate(g, v.allTxns, v.now);
    final contributors = <String, int>{};
    for (final t in history) {
      if (txnType(t) != TxnType.contribution || t.memberId == null) continue;
      contributors[t.memberId!] = (contributors[t.memberId!] ?? 0) + (t.amount ?? 0);
    }
    PrismSheet.showFullScreen(
      context: context,
      builder: (ctx, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          if (g.str(FinField.cover) != null)
            ClipRRect(borderRadius: BorderRadius.circular(20), child: SizedBox(height: 150, child: PrismMediaView(id: g.str(FinField.cover)!))),
          const SizedBox(height: 12),
          Text(g.title, style: Theme.of(ctx).textTheme.headlineSmall),
          if (g.body != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(g.body!)),
          const SizedBox(height: 12),
          Text('${v.money(saved)} / ${v.money(target)}', style: Theme.of(ctx).textTheme.titleLarge),
          const SizedBox(height: 8),
          FinProgress(fraction: target <= 0 ? 0 : saved / target),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final m in const [25, 50, 75, 100])
              HubPill('$m%', icon: goalMilestones(saved, target).contains(m) ? PhosphorIcons.check() : PhosphorIcons.circle()),
          ]),
          if (est != null && saved < target)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(tr(ctx, 'Estimated completion: ${DateFormat.yMMMM(ctx.dateLocale).format(est)} (an estimate based on your pace, not a promise).',
                  'Finalización estimada: ${DateFormat.yMMMM(ctx.dateLocale).format(est)} (una estimación según tu ritmo).')),
            ),
          if (g.integer(FinField.monthly) != null)
            Text(tr(ctx, 'Planned: ${v.money(g.integer(FinField.monthly)!)} a month', 'Previsto: ${v.money(g.integer(FinField.monthly)!)} al mes')),
          if (contributors.isNotEmpty) ...[
            TrackerLabel(tr(ctx, 'Contributions by alter', 'Aportes por alter')),
            for (final e in contributors.entries) Text('${memberNameFor(ref, e.key) ?? '?'} · ${v.money(e.value)}'),
          ],
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            PrismButton(label: tr(ctx, 'Add money', 'Aportar'), icon: AppIcons.add, tone: PrismButtonTone.filled, onPressed: () {
              Navigator.of(ctx).pop();
              showTxnEditor(context, type: TxnType.contribution, goalId: g.id);
            }),
            PrismButton(label: tr(ctx, 'Edit', 'Editar'), icon: AppIcons.edit, onPressed: () {
              Navigator.of(ctx).pop();
              showGoalEditor(context, editing: g);
            }),
            PrismButton(label: tr(ctx, 'Archive', 'Archivar'), icon: PhosphorIcons.archive(), onPressed: () {
              Navigator.of(ctx).pop();
              ref.read(trackerNotifierProvider.notifier).save(g.withFields({FinField.archived: true}));
            }),
          ]),
          TrackerLabel(tr(ctx, 'History', 'Historial')),
          if (history.isEmpty) _emptyNote(ctx, tr(ctx, 'No contributions logged yet.', 'Aún no hay aportes.')),
          for (final t in history) _TxnRow(view: v, txn: t),
        ],
      ),
    );
  }
}
