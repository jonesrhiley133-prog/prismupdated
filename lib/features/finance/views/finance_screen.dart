import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:prism_plurality/core/database/database_providers.dart';
import 'package:prism_plurality/core/services/files/prism_file_dialog_service.dart';
import 'package:prism_plurality/features/settings/providers/pin_lock_providers.dart';
import 'package:prism_plurality/domain/preferences/finance_preferences.dart';
import 'package:prism_plurality/features/finance/hub/finance_charts.dart';
import 'package:prism_plurality/features/finance/providers/finance_providers.dart';
import 'package:prism_plurality/features/finance/utils/finance.dart';
import 'package:prism_plurality/features/finance/views/finance_editors.dart';
import 'package:prism_plurality/features/finance/views/finance_labels.dart';
import 'package:prism_plurality/features/links/models/record_ref.dart';
import 'package:prism_plurality/features/links/widgets/related_records.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/settings/views/feature_data_screen.dart';
import 'package:prism_plurality/features/work/providers/work_providers.dart';
import 'package:prism_plurality/features/work/utils/money.dart';
import 'package:prism_plurality/features/work/utils/work_stats.dart';
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/utils/prism_image_picker.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';

part 'fin_overview.dart';
part 'fin_money_tabs.dart';
part 'fin_plan_tabs.dart';
part 'fin_recurring_tabs.dart';
part 'fin_insight_tabs.dart';
part 'fin_settings_tab.dart';

enum FinTab {
  overview,
  accounts,
  transactions,
  budgets,
  savings,
  bills,
  subscriptions,
  income,
  calendar,
  reports,
  wishlist,
  settings,
}

String finTabLabel(BuildContext c, FinTab t) => switch (t) {
  FinTab.overview => tr(c, 'Overview', 'Resumen'),
  FinTab.accounts => tr(c, 'Accounts', 'Cuentas'),
  FinTab.transactions => tr(c, 'Transactions', 'Movimientos'),
  FinTab.budgets => tr(c, 'Budgets', 'Presupuestos'),
  FinTab.savings => tr(c, 'Savings', 'Ahorros'),
  FinTab.bills => tr(c, 'Bills', 'Facturas'),
  FinTab.subscriptions => tr(c, 'Subscriptions', 'Suscripciones'),
  FinTab.income => tr(c, 'Income', 'Ingresos'),
  FinTab.calendar => tr(c, 'Calendar', 'Calendario'),
  FinTab.reports => tr(c, 'Reports', 'Informes'),
  FinTab.wishlist => tr(c, 'Wishlist', 'Deseos'),
  FinTab.settings => tr(c, 'Settings', 'Ajustes'),
};

IconData finTabIcon(FinTab t) => switch (t) {
  FinTab.overview => PhosphorIcons.squaresFour(),
  FinTab.accounts => PhosphorIcons.bank(),
  FinTab.transactions => PhosphorIcons.arrowsLeftRight(),
  FinTab.budgets => PhosphorIcons.chartPie(),
  FinTab.savings => PhosphorIcons.piggyBank(),
  FinTab.bills => PhosphorIcons.receipt(),
  FinTab.subscriptions => PhosphorIcons.repeat(),
  FinTab.income => PhosphorIcons.arrowDownLeft(),
  FinTab.calendar => PhosphorIcons.calendarBlank(),
  FinTab.reports => PhosphorIcons.chartBar(),
  FinTab.wishlist => PhosphorIcons.star(),
  FinTab.settings => PhosphorIcons.gear(),
};

/// Everything a tab needs to render, computed once per build.
class FinView {
  FinView({
    required this.ref,
    required this.range,
    required this.bounds,
    required this.member,
    required this.now,
  });

  final WidgetRef ref;
  final FinRange range;
  final (DateTime, DateTime) bounds;
  final String? member;
  final DateTime now;

  bool _mine(TrackerRecord r) => member == null || r.memberId == member;

  late final money = ref.watch(financeMoneyFormatterProvider);
  late final moneyIn = ref.watch(financeMoneyInProvider);
  late final base = ref.watch(financeCurrencyProvider).value ?? 'USD';
  late final settings = ref.watch(financeSettingsProvider);
  late final allTxns = ref.watch(financeTxnsProvider);
  late final txns = [for (final t in allTxns) if (_mine(t)) t];
  late final baseTxns = [
    for (final t in ref.watch(financeBaseTxnsProvider))
      if (_mine(t)) t,
  ];
  late final accounts = ref.watch(financeAccountsProvider);
  late final activeAccounts = [for (final a in accounts) if (!isArchived(a)) a];
  late final currencies = ref.watch(financeAccountCurrencyProvider);
  late final budgets = [
    for (final b in ref.watch(financeBudgetsProvider))
      if (!isArchived(b) && _mine(b)) b,
  ];
  late final goals = [
    for (final g in ref.watch(financeGoalsProvider))
      if (!isArchived(g) && (_mine(g) || g.memberId == null)) g,
  ];
  late final recurring = ref.watch(financeRecurringProvider);
  late final wishes = ref.watch(financeWishesProvider);
  late final totals = periodTotals(baseTxns, bounds.$1, bounds.$2);

  int balanceOf(TrackerRecord a) => accountBalance(a, allTxns);

  /// Accounts that count towards the headline balance: active, visible,
  /// in the Finance currency.
  late final countedAccounts = [
    for (final a in activeAccounts)
      if (!a.flag(FinField.hidden) && (currencies[a.id] ?? base) == base) a,
  ];
  late final available = countedAccounts.fold<int>(
    0,
    (s, a) => s + balanceOf(a),
  );
  late final assets = countedAccounts.fold<int>(
    0,
    (s, a) => s + (balanceOf(a) > 0 ? balanceOf(a) : 0),
  );
  late final owed = countedAccounts.fold<int>(
    0,
    (s, a) => s + (balanceOf(a) < 0 ? -balanceOf(a) : 0),
  );
  late final allocatedSavings = goals.fold<int>(
    0,
    (s, g) => s + goalSaved(g, allTxns),
  );
  late final budgetStates = [for (final b in budgets) budgetStatus(b, baseTxns, now)];
  late final availableBudget = budgetStates.fold<int>(
    0,
    (s, b) => s + (b.remaining > 0 ? b.remaining : 0),
  );
  late final bills = [
    for (final r in recurring)
      if (recurKind(r) == RecurKind.bill) billView(r, allTxns, now),
  ];
  late final subscriptions = [
    for (final r in recurring)
      if (recurKind(r) == RecurKind.subscription) r,
  ];
  late final incomeSourcesList = [
    for (final r in recurring)
      if (recurKind(r) == RecurKind.income) r,
  ];

  /// Bills and active subscriptions due in the next [days] days (plus
  /// anything overdue).
  List<(DateTime, TrackerRecord, BillView?)> upcoming({int days = 14}) {
    final end = DateTime(now.year, now.month, now.day + days + 1);
    final out = <(DateTime, TrackerRecord, BillView?)>[];
    for (final b in bills) {
      if (b.state == BillState.cancelled || b.due == null) continue;
      if (b.due!.isBefore(end)) out.add((b.due!, b.bill, b));
    }
    for (final s in subscriptions) {
      if (!recurActive(s) || s.occurredAt == null) continue;
      if (s.occurredAt!.isBefore(end)) out.add((s.occurredAt!, s, null));
    }
    out.sort((a, b) => a.$1.compareTo(b.$1));
    return out;
  }

  String rangeLabel(BuildContext context) {
    final loc = context.dateLocale;
    final (s, e) = bounds;
    final last = e.subtract(const Duration(days: 1));
    return switch (range) {
      FinRange.month => DateFormat.yMMMM(loc).format(s),
      FinRange.year => DateFormat.y(loc).format(s),
      FinRange.quarter => 'Q${(s.month - 1) ~/ 3 + 1} ${s.year}',
      _ =>
        '${DateFormat.MMMd(loc).format(s)} – ${DateFormat.MMMd(loc).format(last)}',
    };
  }
}

class FinanceScreen extends ConsumerStatefulWidget {
  const FinanceScreen({super.key, this.showBackButton = false, this.initialTab});

  final bool showBackButton;
  final FinTab? initialTab;

  @override
  ConsumerState<FinanceScreen> createState() => _FinanceScreenState();
}

class _FinanceScreenState extends ConsumerState<FinanceScreen> {
  late FinTab _tab = widget.initialTab ?? FinTab.overview;
  FinRange? _range;
  DateTime _anchor = DateTime.now();
  DateTime? _customStart;
  DateTime? _customEnd;
  String? _member;
  bool _postedRecurring = false;
  bool _unlocked = false;

  // Transactions tab state lives here so it survives tab switches.
  final _search = TextEditingController();
  String _query = '';
  final Set<String> _txnTypes = {};
  String? _txnAccount;
  String? _txnCategory;
  bool _onlyShared = false;
  String _sort = 'newest';
  final Set<String> _selected = {};
  int _txnLimit = 60;
  bool _showArchived = false;
  int _chartMonths = 6;
  DateTime _calMonth = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime? _calDay;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _postAutoRecurring(List<TrackerRecord> recurring) {
    if (_postedRecurring) return;
    _postedRecurring = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(financeRecurringRunnerProvider).postDue(recurring, DateTime.now());
    });
  }

  void _go(FinTab t) => setState(() {
    _tab = t;
    _selected.clear();
  });

  FinRange get _effectiveRange =>
      _range ??
      FinRange.values.firstWhere(
        (r) => r.name == ref.read(financeSettingsProvider).range,
        orElse: () => FinRange.month,
      );

  @override
  Widget build(BuildContext context) {
    final records = ref.watch(trackerRecordsProvider);
    final settings = ref.watch(financeSettingsProvider);
    if (records.hasValue) _postAutoRecurring(ref.watch(financeRecurringProvider));
    if (settings.lock && !_unlocked) {
      return PrismPageScaffold(
        bodyPadding: EdgeInsets.zero,
        body: _FinanceLockGate(onUnlocked: () => setState(() => _unlocked = true), showBack: widget.showBackButton),
      );
    }
    final range = _effectiveRange;
    final view = FinView(
      ref: ref,
      range: range,
      bounds: rangeBounds(range, _anchor, customStart: _customStart, customEnd: _customEnd),
      member: _member,
      now: DateTime.now(),
    );
    return PrismPageScaffold(
      bodyPadding: EdgeInsets.zero,
      body: LayoutBuilder(
        builder: (context, c) {
          final wide = c.maxWidth >= 1000;
          final scroll = CustomScrollView(
            slivers: [
              SliverToBoxAdapter(child: _header(context, view)),
              if (!wide) SliverToBoxAdapter(child: _tabStrip(context)),
              ..._content(context, view),
              SliverPadding(padding: EdgeInsets.only(bottom: NavBarInset.of(context) + 24)),
            ],
          );
          if (!wide) return scroll;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(width: 232, child: _sidebar(context)),
              Expanded(child: scroll),
            ],
          );
        },
      ),
    );
  }

  Widget _header(BuildContext context, FinView v) {
    final hide = ref.watch(financeHideAmountsProvider).value ?? false;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1100),
        child: HubHeader(
          title: context.l10n.navFinance,
          subtitle: tr(context, 'Money • Budgets • Goals • Tracking', 'Dinero • Presupuestos • Metas • Seguimiento'),
          onBack: widget.showBackButton ? () => Navigator.of(context).maybePop() : null,
          actions: [
            HubRoundButton(
              icon: hide ? AppIcons.privateEyeSlash : AppIcons.visibility,
              tooltip: hide ? context.l10n.finShowAmounts : context.l10n.finHideAmounts,
              onTap: () => ref.read(appPreferenceRepositoryProvider).set(financeHideAmountsPreference, !hide),
            ),
            HubRoundButton(
              icon: PhosphorIcons.chartBar(),
              tooltip: finTabLabel(context, FinTab.reports),
              onTap: () => _go(FinTab.reports),
            ),
            HubRoundButton(
              icon: AppIcons.add,
              filled: true,
              tooltip: tr(context, 'Add', 'Añadir'),
              onTap: () => _addForTab(context),
            ),
          ],
        ),
      ),
    );
  }

  void _addForTab(BuildContext context) {
    switch (_tab) {
      case FinTab.accounts:
        showAccountEditor(context);
      case FinTab.budgets:
        showBudgetEditor(context);
      case FinTab.savings:
        showGoalEditor(context);
      case FinTab.bills:
        showRecurringEditor(context);
      case FinTab.subscriptions:
        showRecurringEditor(context, kind: RecurKind.subscription);
      case FinTab.income:
        showRecurringEditor(context, kind: RecurKind.income);
      case FinTab.wishlist:
        showWishEditor(context);
      default:
        showHubActions(
          context,
          title: tr(context, 'Add', 'Añadir'),
          actions: [
            HubAction(finTypeIcon(TxnType.expense), finTypeLabel(context, context.l10n, TxnType.expense), () => showTxnEditor(context)),
            HubAction(finTypeIcon(TxnType.income), finTypeLabel(context, context.l10n, TxnType.income),
                () => showTxnEditor(context, type: TxnType.income)),
            HubAction(finTypeIcon(TxnType.transfer), finTypeLabel(context, context.l10n, TxnType.transfer),
                () => showTxnEditor(context, type: TxnType.transfer)),
            HubAction(PhosphorIcons.bank(), tr(context, 'Account', 'Cuenta'), () => showAccountEditor(context)),
            HubAction(PhosphorIcons.chartPie(), tr(context, 'Budget', 'Presupuesto'), () => showBudgetEditor(context)),
            HubAction(PhosphorIcons.piggyBank(), tr(context, 'Savings goal', 'Meta de ahorro'), () => showGoalEditor(context)),
            HubAction(PhosphorIcons.receipt(), tr(context, 'Bill', 'Factura'), () => showRecurringEditor(context)),
            HubAction(PhosphorIcons.repeat(), tr(context, 'Subscription', 'Suscripción'),
                () => showRecurringEditor(context, kind: RecurKind.subscription)),
            HubAction(PhosphorIcons.star(), tr(context, 'Wishlist item', 'Deseo'), () => showWishEditor(context)),
          ],
        );
    }
  }

  Widget _tabStrip(BuildContext context) {
    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          for (final t in FinTab.values)
            Padding(
              padding: const EdgeInsets.only(right: 6, bottom: 6),
              child: PrismChip(
                label: finTabLabel(context, t),
                selected: _tab == t,
                avatar: Icon(finTabIcon(t), size: 14),
                onTap: () => _go(t),
              ),
            ),
        ],
      ),
    );
  }

  Widget _sidebar(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(12, MediaQuery.paddingOf(context).top + 84, 0, NavBarInset.of(context) + 12),
      child: ListView(
        children: [
          for (final t in FinTab.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Material(
                color: _tab == t ? cs.primaryContainer : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => _go(t),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                    child: Row(
                      children: [
                        Icon(finTabIcon(t), size: 20, color: _tab == t ? cs.onPrimaryContainer : null),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            finTabLabel(context, t),
                            style: TextStyle(
                              color: _tab == t ? cs.onPrimaryContainer : null,
                              fontWeight: _tab == t ? FontWeight.w600 : null,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Range selector (week/month/quarter/year/custom + previous/next).
  Widget _rangeBar(BuildContext context, FinView v) {
    final range = v.range;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final r in FinRange.values)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: PrismChip(
                    label: finRangeLabel(context, r),
                    selected: range == r,
                    onTap: () async {
                      if (r == FinRange.custom) {
                        final s = await showPrismDatePicker(
                          context: context,
                          initialDate: _customStart ?? DateTime.now().subtract(const Duration(days: 30)),
                          firstDate: DateTime(1990),
                          lastDate: DateTime.now().add(const Duration(days: 3650)),
                        );
                        if (s == null || !context.mounted) return;
                        final e = await showPrismDatePicker(
                          context: context,
                          initialDate: _customEnd ?? DateTime.now(),
                          firstDate: s,
                          lastDate: DateTime.now().add(const Duration(days: 3650)),
                        );
                        if (e == null) return;
                        setState(() {
                          _customStart = s;
                          _customEnd = e;
                          _range = r;
                        });
                      } else {
                        setState(() {
                          _range = r;
                          _anchor = DateTime.now();
                        });
                      }
                    },
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            if (range != FinRange.custom)
              PrismIconButton(
                icon: PhosphorIcons.caretLeft(),
                tooltip: tr(context, 'Previous', 'Anterior'),
                onPressed: () => setState(() => _anchor = shiftRange(range, _anchor, -1)),
              ),
            Expanded(
              child: Text(
                v.rangeLabel(context),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            if (range != FinRange.custom)
              PrismIconButton(
                icon: AppIcons.chevronRight,
                tooltip: tr(context, 'Next', 'Siguiente'),
                onPressed: () => setState(() => _anchor = shiftRange(range, _anchor, 1)),
              ),
          ],
        ),
      ],
    );
  }

  Widget _memberFilter(FinView v) => TrackerMemberFilter(
    value: _member,
    onChanged: (m) => setState(() => _member = m),
    onlyIds: {for (final t in v.allTxns) ?t.memberId},
  );

  List<Widget> _content(BuildContext context, FinView v) {
    Widget box(List<Widget> children) => SliverToBoxAdapter(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: SectionSwitcher(
              id: _tab,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
            ),
          ),
        ),
      ),
    );
    return switch (_tab) {
      FinTab.overview => [box(_overview(context, v))],
      FinTab.accounts => [box(_accountsTab(context, v))],
      FinTab.transactions => _transactionsTab(context, v),
      FinTab.budgets => [box(_budgetsTab(context, v))],
      FinTab.savings => [box(_savingsTab(context, v))],
      FinTab.bills => [box(_billsTab(context, v))],
      FinTab.subscriptions => [box(_subscriptionsTab(context, v))],
      FinTab.income => [box(_incomeTab(context, v))],
      FinTab.calendar => [box(_calendarTab(context, v))],
      FinTab.reports => [box(_reportsTab(context, v))],
      FinTab.wishlist => [box(_wishlistTab(context, v))],
      FinTab.settings => [box(_settingsTab(context, v))],
    };
  }
}

/// Asks for the app PIN before showing Finance (when Finance lock is on).
class _FinanceLockGate extends ConsumerStatefulWidget {
  const _FinanceLockGate({required this.onUnlocked, required this.showBack});

  final VoidCallback onUnlocked;
  final bool showBack;

  @override
  ConsumerState<_FinanceLockGate> createState() => _FinanceLockGateState();
}

class _FinanceLockGateState extends ConsumerState<_FinanceLockGate> {
  final _pin = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    if (_busy) return;
    setState(() => _busy = true);
    final svc = ref.read(pinLockServiceProvider);
    final hasPin = await svc.isPinSet();
    final ok = !hasPin || await svc.verifyStoredPin(_pin.text);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      widget.onUnlocked();
    } else {
      setState(() => _error = tr(context, 'That PIN doesn’t match.', 'Ese PIN no coincide.'));
    }
  }

  Future<void> _bio() async {
    final svc = ref.read(pinLockServiceProvider);
    if (await svc.isBiometricAvailable() && await svc.authenticateBiometric()) {
      widget.onUnlocked();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        HubHeader(
          title: context.l10n.navFinance,
          onBack: widget.showBack ? () => Navigator.of(context).maybePop() : null,
        ),
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(AppIcons.privateLock, size: 40, color: theme.colorScheme.primary),
                    const SizedBox(height: 12),
                    Text(
                      tr(context, 'Finance is locked', 'Finanzas está bloqueado'),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 16),
                    PrismTextField(
                      controller: _pin,
                      labelText: tr(context, 'App PIN', 'PIN de la app'),
                      obscureText: true,
                      keyboardType: TextInputType.number,
                      errorText: _error,
                      onSubmitted: (_) => _check(),
                      autofocus: true,
                    ),
                    const SizedBox(height: 12),
                    PrismButton(
                      label: tr(context, 'Unlock', 'Desbloquear'),
                      tone: PrismButtonTone.filled,
                      onPressed: _check,
                    ),
                    const SizedBox(height: 8),
                    PrismButton(
                      label: tr(context, 'Use biometrics', 'Usar biometría'),
                      icon: PhosphorIcons.fingerprint(),
                      onPressed: _bio,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
