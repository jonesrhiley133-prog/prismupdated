part of 'finance_screen.dart';

extension on _FinanceScreenState {
  List<Widget> _settingsTab(BuildContext context, FinView v) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final s = v.settings;
    final hide = ref.watch(financeHideAmountsProvider).value ?? false;
    Future<void> set(Map<String, Object?> m) => updateFinanceSettings(ref, m);
    Widget group(String title, IconData icon, List<Widget> children) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: HubCard(
        title: title,
        icon: icon,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      ),
    );
    final modules = s.overviewModules;
    return [
      group(l10n.finCurrency, PhosphorIcons.currencyCircleDollar(), [
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final c in commonCurrencies)
            PrismChip(
              label: c,
              selected: v.base == c,
              onTap: () => ref.read(appPreferenceRepositoryProvider).set(financeCurrencyPreference, c),
            ),
        ]),
        const SizedBox(height: 8),
        Text(l10n.finCurrencyHelp, style: theme.textTheme.bodySmall),
        Text(
          tr(context, 'Accounts can use their own currency. Amounts in different currencies are never converted or added together.',
              'Las cuentas pueden usar su propia moneda. Nunca se convierten ni se suman importes de monedas distintas.'),
          style: theme.textTheme.bodySmall,
        ),
        TrackerLabel(tr(context, 'Default range', 'Periodo predeterminado')),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final r in FinRange.values.where((r) => r != FinRange.custom))
            PrismChip(label: finRangeLabel(context, r), selected: s.range == r.name, onTap: () => set({'range': r.name})),
        ]),
      ]),
      group(tr(context, 'Privacy', 'Privacidad'), AppIcons.privateLock, [
        PrismSwitchRow(
          title: l10n.finHideAmounts,
          subtitle: tr(context, 'Shows •••• instead of amounts everywhere in Finance.', 'Muestra •••• en lugar de importes en Finanzas.'),
          value: hide,
          onChanged: (b) => ref.read(appPreferenceRepositoryProvider).set(financeHideAmountsPreference, b),
        ),
        PrismSwitchRow(
          title: tr(context, 'Lock Finance', 'Bloquear Finanzas'),
          subtitle: tr(context, 'Ask for the app PIN (or biometrics) each time Finance opens.', 'Pide el PIN de la app (o biometría) al abrir Finanzas.'),
          value: s.lock,
          onChanged: (b) async {
            if (b && !await ref.read(pinLockServiceProvider).isPinSet()) {
              if (context.mounted) {
                PrismToast.error(context, message: tr(context, 'Set an app PIN first in Settings › Security.', 'Configura primero un PIN en Ajustes › Seguridad.'));
              }
              return;
            }
            await set({'lock': b});
            _set(() => _unlocked = true);
          },
        ),
        PrismSwitchRow(
          title: tr(context, 'Discreet notifications', 'Notificaciones discretas'),
          subtitle: tr(context, 'Leave amounts and names out of finance notifications.', 'Omite importes y nombres en las notificaciones.'),
          value: s.hideAmountsInNotifications,
          onChanged: (b) => set({'quietNotifications': b}),
        ),
        PrismSwitchRow(
          title: tr(context, 'Offer the current fronter as “responsible”', 'Sugerir a quien está al frente como responsable'),
          subtitle: tr(context, 'A suggestion chip only — nothing is ever filled in automatically.', 'Solo un chip de sugerencia; nunca se rellena solo.'),
          value: s.suggestFronter,
          onChanged: (b) => set({'suggestFronter': b}),
        ),
        Text(
          tr(context, 'Finance records are private by default and never appear in shared activity unless you turn it on below.',
              'Los registros de Finanzas son privados por defecto y no aparecen en la actividad compartida salvo que lo actives abajo.'),
          style: theme.textTheme.bodySmall,
        ),
      ]),
      group(tr(context, 'Reminders & alerts', 'Recordatorios y alertas'), PhosphorIcons.bell(), [
        PrismSwitchRow(
          title: tr(context, 'Bill & renewal reminders', 'Recordatorios de facturas y renovaciones'),
          value: s.billReminders,
          onChanged: (b) => set({'billReminders': b}),
        ),
        PrismSwitchRow(
          title: tr(context, 'Budget alerts', 'Alertas de presupuesto'),
          subtitle: tr(context, 'When a budget reaches 80% and when it goes over.', 'Al llegar al 80% y al superarlo.'),
          value: s.budgetAlerts,
          onChanged: (b) => set({'budgetAlerts': b}),
        ),
        TrackerLabel(tr(context, 'Default reminder', 'Recordatorio predeterminado')),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final d in const [0, 1, 2, 3, 7])
            PrismChip(
              label: d == 0 ? tr(context, 'On the day', 'El mismo día') : tr(context, '$d days before', '$d días antes'),
              selected: s.remindDays == d,
              onTap: () => set({'remindDays': d}),
            ),
        ]),
      ]),
      group(tr(context, 'Connections', 'Conexiones'), PhosphorIcons.plugs(), [
        PrismSwitchRow(
          title: tr(context, 'Show money dates in the main calendar', 'Mostrar fechas de dinero en el calendario'),
          subtitle: tr(context, 'Paydays, bills and renewals.', 'Cobros, facturas y renovaciones.'),
          value: s.showInCalendar,
          onChanged: (b) => set({'showInCalendar': b}),
        ),
        PrismSwitchRow(
          title: tr(context, 'Show transactions in the Home timeline', 'Mostrar movimientos en la línea de tiempo de Inicio'),
          value: s.showInTimeline,
          onChanged: (b) => set({'showInTimeline': b}),
        ),
      ]),
      group(tr(context, 'Overview layout', 'Diseño del resumen'), PhosphorIcons.squaresFour(), [
        Text(tr(context, 'Turn sections on or off and reorder them.', 'Activa, desactiva y reordena secciones.'), style: theme.textTheme.bodySmall),
        const SizedBox(height: 6),
        for (final m in [...modules, ...allOverviewModules.where((x) => !modules.contains(x))])
          Row(
            children: [
              Expanded(
                child: PrismSwitchRow(
                  title: _moduleLabel(context, m),
                  value: modules.contains(m),
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  onChanged: (b) => set({'overview': b ? [...modules, m] : [...modules]..remove(m)}),
                ),
              ),
              if (modules.contains(m)) ...[
                PrismIconButton(
                  icon: PhosphorIcons.caretUp(),
                  size: 36,
                  tooltip: tr(context, 'Move up', 'Subir'),
                  enabled: modules.indexOf(m) > 0,
                  onPressed: () {
                    final l = [...modules];
                    final i = l.indexOf(m);
                    l..removeAt(i)..insert(i - 1, m);
                    set({'overview': l});
                  },
                ),
                PrismIconButton(
                  icon: PhosphorIcons.caretDown(),
                  size: 36,
                  tooltip: tr(context, 'Move down', 'Bajar'),
                  enabled: modules.indexOf(m) < modules.length - 1,
                  onPressed: () {
                    final l = [...modules];
                    final i = l.indexOf(m);
                    l..removeAt(i)..insert(i + 1, m);
                    set({'overview': l});
                  },
                ),
              ],
            ],
          ),
        PrismButton(label: tr(context, 'Restore default layout', 'Restaurar diseño'), onPressed: () => set({'overview': null})),
        TrackerLabel(tr(context, 'Banner image', 'Imagen de cabecera')),
        Wrap(spacing: 8, runSpacing: 8, children: [
          PrismButton(
            label: s.record?.str('banner') == null ? tr(context, 'Choose banner', 'Elegir cabecera') : tr(context, 'Replace', 'Cambiar'),
            icon: PhosphorIcons.image(),
            onPressed: () async {
              final id = await PrismMedia.pickImage(ref, spec: PrismCropSpec.banner);
              if (id != null) await set({'banner': id});
            },
          ),
          if (s.record?.str('banner') != null) ...[
            PrismButton(
              label: tr(context, 'Crop', 'Recortar'),
              icon: PhosphorIcons.crop(),
              onPressed: () async {
                final id = await PrismMedia.recropImage(ref, s.record!.str('banner')!, spec: PrismCropSpec.banner);
                if (id != null) await set({'banner': id});
              },
            ),
            PrismButton(label: tr(context, 'Remove', 'Quitar'), icon: AppIcons.close, onPressed: () => set({'banner': null})),
          ],
        ]),
        const SizedBox(height: 8),
        _MottoField(initial: s.record?.str('motto') ?? '', onSave: (t) => set({'motto': t.isEmpty ? null : t})),
      ]),
      group(tr(context, 'Categories', 'Categorías'), PhosphorIcons.tag(), [
        Text(tr(context, 'Tap a category to change its icon or colour, or hide it from pickers. Existing transactions keep their category.',
            'Toca una categoría para cambiar su icono o color, u ocultarla. Los movimientos conservan su categoría.'), style: theme.textTheme.bodySmall),
        const SizedBox(height: 8),
        for (final (title, list, income) in [
          (l10n.finExpense, [...expenseCategories, ...s.categories.where((c) => !c.income).map((c) => c.key)], false),
          (l10n.finIncome, [...incomeCategories, ...s.categories.where((c) => c.income).map((c) => c.key)], true),
        ]) ...[
          TrackerLabel(title),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final c in list)
              PrismChip(
                label: finCategoryLabel(l10n, c, settings: s),
                selected: !s.hiddenCategories.contains(c),
                selectedColor: finCategoryColor(c, settings: s),
                avatar: Icon(finCategoryIcon(c, settings: s), size: 14),
                onTap: () => _editCategory(context, v, c, income),
              ),
            PrismChip(
              label: tr(context, 'New', 'Nueva'),
              selected: false,
              avatar: Icon(AppIcons.add, size: 14),
              onTap: () => _editCategory(context, v, null, income),
            ),
          ]),
        ],
      ]),
      group(tr(context, 'Import, export & backup', 'Importar, exportar y copia'), PhosphorIcons.fileArrowDown(), [
        PrismListRow(
          leading: Icon(PhosphorIcons.fileCsv()),
          title: Text(tr(context, 'Export all transactions (CSV)', 'Exportar todos los movimientos (CSV)')),
          onTap: () => _shareText(context, 'prism-transactions.csv', txnsToCsv(v.allTxns, {for (final a in v.accounts) a.id: a.title})),
        ),
        PrismListRow(
          leading: Icon(PhosphorIcons.downloadSimple()),
          title: Text(tr(context, 'Import transactions (CSV)', 'Importar movimientos (CSV)')),
          subtitle: Text(tr(context, 'Columns: date, amount, and optionally type, title, category, account, merchant, tags, notes. Duplicates are skipped.',
              'Columnas: date, amount y opcionalmente type, title, category, account, merchant, tags, notes. Se omiten duplicados.')),
          onTap: () => importTxnCsv(context, ref),
        ),
        PrismListRow(
          leading: Icon(PhosphorIcons.bracketsCurly()),
          title: Text(tr(context, 'Full finance backup (JSON)', 'Copia completa de finanzas (JSON)')),
          subtitle: Text(tr(context, 'Accounts, transactions, budgets, goals, bills, subscriptions, income, wishlist and settings.',
              'Cuentas, movimientos, presupuestos, metas, facturas, suscripciones, ingresos, deseos y ajustes.')),
          onTap: () {
            final kinds = [
              TrackerKind.financeAccount, TrackerKind.financeTxn, TrackerKind.financeBudget, TrackerKind.financeGoal,
              TrackerKind.financeRecurring, TrackerKind.financeWish, TrackerKind.financeSettings,
            ];
            final all = ref.read(trackerRecordsProvider).value ?? const <TrackerRecord>[];
            final data = {
              'version': 1,
              'exportedAt': DateTime.now().toIso8601String(),
              'currency': v.base,
              'records': [
                for (final r in all)
                  if (kinds.contains(r.kind))
                    {
                      'id': r.id, 'kind': r.kind, 'title': r.title, 'body': r.body, 'amount': r.amount,
                      'occurredAt': r.occurredAt?.toIso8601String(), 'memberId': r.memberId, 'tags': r.tags,
                      'data': r.fields, 'createdAt': r.createdAt.toIso8601String(),
                    },
              ],
            };
            _shareText(context, 'prism-finance-backup.json', const JsonEncoder.withIndent('  ').convert(data));
          },
        ),
        const SizedBox(height: 6),
        Row(children: [
          const Expanded(child: SizedBox()),
          FeatureDataAction(featureId: 'finance'),
        ]),
        Text(
          tr(context, 'Prism is a personal record-keeper, not a bank. It never connects to accounts or moves real money.',
              'Prism es un registro personal, no un banco. Nunca se conecta a cuentas ni mueve dinero real.'),
          style: theme.textTheme.bodySmall,
        ),
      ]),
    ];
  }

  Future<void> _editCategory(BuildContext context, FinView v, String? key, bool income) async {
    final l10n = context.l10n;
    final s = v.settings;
    final builtIn = key != null && (expenseCategories.contains(key) || incomeCategories.contains(key));
    final custom = key == null ? null : s.categories.where((c) => c.key == key).firstOrNull;
    final name = TextEditingController(text: custom?.label ?? '');
    String? icon = custom?.icon ?? (key == null ? null : s.styleOverrides[key]?['icon'] as String?);
    int? color = custom?.color ?? (key == null ? null : (s.styleOverrides[key]?['color'] as num?)?.toInt());
    var hidden = key != null && s.hiddenCategories.contains(key);
    final ok = await PrismDialog.show<bool>(
      context: context,
      title: key == null ? tr(context, 'New category', 'Nueva categoría') : finCategoryLabel(l10n, key, settings: s),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!builtIn) PrismTextField(controller: name, labelText: tr(ctx, 'Name', 'Nombre'), autofocus: key == null),
              TrackerLabel(tr(ctx, 'Icon', 'Icono')),
              IconChoiceGrid(value: icon, onChanged: (k) => setLocal(() => icon = k), keys: iconChoices.keys.toList()),
              TrackerLabel(tr(ctx, 'Colour', 'Color')),
              ColorChoiceRow(value: color, onChanged: (c) => setLocal(() => color = c), colors: trackerPalette),
              if (key != null)
                PrismSwitchRow(title: tr(ctx, 'Hide from pickers', 'Ocultar en selectores'), value: hidden, onChanged: (b) => setLocal(() => hidden = b)),
            ],
          ),
        ),
      ),
      actions: [
        PrismButton(label: l10n.cancel, onPressed: () => Navigator.of(context, rootNavigator: true).pop(false)),
        PrismButton(label: l10n.save, tone: PrismButtonTone.filled, onPressed: () => Navigator.of(context, rootNavigator: true).pop(true)),
      ],
    );
    final label = name.text.trim();
    name.dispose();
    if (ok != true) return;
    final hiddenList = {...s.hiddenCategories};
    if (key != null) hidden ? hiddenList.add(key) : hiddenList.remove(key);
    if (builtIn) {
      await updateFinanceSettings(ref, {
        'styles': {...s.styleOverrides, key: {'icon': icon, 'color': color}},
        'hiddenCategories': hiddenList.toList(),
      });
    } else {
      if (label.isEmpty) return;
      final k = key ?? label.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');
      final cats = [
        for (final c in s.categories)
          if (c.key != k) c.toJson(),
        FinCategory(key: k, label: label, income: income, icon: icon, color: color).toJson(),
      ];
      await updateFinanceSettings(ref, {'categories': cats, 'hiddenCategories': hiddenList.toList()});
    }
  }
}

String _moduleLabel(BuildContext c, String m) => switch (m) {
  'balance' => tr(c, 'Assets, owed, budgets & savings', 'Activos, deudas, presupuestos y ahorros'),
  'cashflow' => tr(c, 'Income, spending & net', 'Ingresos, gastos y neto'),
  'obligations' => tr(c, 'Coming up', 'Próximamente'),
  'budgets' => tr(c, 'Spending chart & budgets', 'Gráfico de gastos y presupuestos'),
  'savings' => tr(c, 'Savings goals', 'Metas de ahorro'),
  'accounts' => tr(c, 'Account balances', 'Saldos de cuentas'),
  'recent' => tr(c, 'Recent transactions', 'Movimientos recientes'),
  'categories' => tr(c, 'Spending by category', 'Gasto por categoría'),
  'wishlist' => tr(c, 'Wishlist', 'Deseos'),
  'work' => tr(c, 'Work earnings', 'Ganancias del trabajo'),
  _ => m,
};

class _MottoField extends StatefulWidget {
  const _MottoField({required this.initial, required this.onSave});
  final String initial;
  final ValueChanged<String> onSave;

  @override
  State<_MottoField> createState() => _MottoFieldState();
}

class _MottoFieldState extends State<_MottoField> {
  late final _c = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PrismTextField(
    controller: _c,
    labelText: tr(context, 'Banner note (optional)', 'Nota de cabecera (opcional)'),
    hintText: tr(context, 'e.g. Plan, save, grow', 'p. ej. Planifica, ahorra, crece'),
    onSubmitted: widget.onSave,
    onChanged: (_) {},
    textInputAction: TextInputAction.done,
  );
}
