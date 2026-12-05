import 'package:flutter/material.dart';

import 'package:prism_plurality/features/finance/utils/finance.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import 'package:prism_plurality/features/finance/providers/finance_providers.dart';
import 'package:prism_plurality/l10n/app_localizations.dart';
import 'package:prism_plurality/shared/icon_choices.dart';
import 'package:prism_plurality/shared/l10n/tr.dart';

/// Built-in category keys are translated; custom ones show as typed.
String financeCategoryLabel(AppLocalizations l10n, String key) => switch (key) {
  'housing' => l10n.finCatHousing,
  'groceries' => l10n.finCatGroceries,
  'dining' => l10n.finCatDining,
  'transport' => l10n.finCatTransport,
  'utilities' => l10n.finCatUtilities,
  'health' => l10n.finCatHealth,
  'personal' => l10n.finCatPersonal,
  'entertainment' => l10n.finCatEntertainment,
  'shopping' => l10n.finCatShopping,
  'education' => l10n.finCatEducation,
  'subscriptions' => l10n.finCatSubscriptions,
  'gifts' => l10n.finCatGifts,
  'pets' => l10n.finCatPets,
  'travel' => l10n.finCatTravel,
  'debt' => l10n.finCatDebt,
  'salary' => l10n.finCatSalary,
  'freelance' => l10n.finCatFreelance,
  'benefits' => l10n.finCatBenefits,
  'refunds' => l10n.finCatRefunds,
  'interest' => l10n.finCatInterest,
  'other' => l10n.finCatOther,
  _ => key,
};

String financeAccountTypeLabel(AppLocalizations l10n, String key) =>
    switch (key) {
      'cash' => l10n.finAccCash,
      'checking' => l10n.finAccChecking,
      'savings' => l10n.finAccSavings,
      'credit' => l10n.finAccCredit,
      'investment' => l10n.finAccInvestment,
      _ => key,
    };

/// Labels for account types added in 0.55 (falls back to the l10n ones).
String finAccountTypeLabel(BuildContext c, AppLocalizations l10n, String key) =>
    switch (key) {
      'prepaid' => tr(c, 'Prepaid card', 'Tarjeta prepago'),
      'wallet' => tr(c, 'Digital wallet', 'Monedero digital'),
      'giftcard' => tr(c, 'Gift card', 'Tarjeta regalo'),
      'shared' => tr(c, 'Shared system funds', 'Fondos compartidos'),
      'personal' => tr(c, 'Personal alter funds', 'Fondos personales'),
      'custom' => tr(c, 'Custom', 'Personalizada'),
      _ => financeAccountTypeLabel(l10n, key),
    };

IconData finAccountTypeIcon(String key) => switch (key) {
  'cash' => PhosphorIcons.money(),
  'checking' => PhosphorIcons.bank(),
  'savings' => PhosphorIcons.piggyBank(),
  'prepaid' => PhosphorIcons.creditCard(),
  'wallet' => PhosphorIcons.deviceMobile(),
  'giftcard' => PhosphorIcons.gift(),
  'shared' => PhosphorIcons.users(),
  'personal' => PhosphorIcons.user(),
  'credit' => PhosphorIcons.creditCard(),
  'investment' => PhosphorIcons.chartLine(),
  _ => PhosphorIcons.wallet(),
};

String finTypeLabel(BuildContext c, AppLocalizations l10n, String type) =>
    switch (type) {
      TxnType.refund => tr(c, 'Refund', 'Reembolso'),
      TxnType.reimbursement => tr(c, 'Reimbursement', 'Reintegro'),
      TxnType.contribution => tr(c, 'Savings contribution', 'Aporte al ahorro'),
      TxnType.withdrawal => tr(c, 'Savings withdrawal', 'Retiro del ahorro'),
      TxnType.adjustment => tr(c, 'Adjustment', 'Ajuste'),
      _ => financeTypeLabel(l10n, type),
    };

IconData finTypeIcon(String type) => switch (type) {
  TxnType.income => PhosphorIcons.arrowDownLeft(),
  TxnType.transfer => PhosphorIcons.arrowsLeftRight(),
  TxnType.refund => PhosphorIcons.arrowCounterClockwise(),
  TxnType.reimbursement => PhosphorIcons.handCoins(),
  TxnType.contribution => PhosphorIcons.piggyBank(),
  TxnType.withdrawal => PhosphorIcons.arrowUpRight(),
  TxnType.adjustment => PhosphorIcons.sliders(),
  _ => PhosphorIcons.arrowUpRight(),
};

/// Built-in category icons.
IconData finCategoryIcon(String key, {FinanceSettings? settings}) {
  final custom = settings?.categories.where((c) => c.key == key).firstOrNull;
  final override = settings?.styleOverrides[key]?['icon'] as String?;
  final k = custom?.icon ?? override;
  if (k != null && iconChoices.containsKey(k)) return iconChoices[k]!;
  return switch (key) {
    'housing' => PhosphorIcons.house(),
    'groceries' => PhosphorIcons.shoppingCart(),
    'dining' => PhosphorIcons.forkKnife(),
    'transport' => PhosphorIcons.bus(),
    'utilities' => PhosphorIcons.lightbulb(),
    'health' => PhosphorIcons.heartbeat(),
    'personal' => PhosphorIcons.user(),
    'entertainment' => PhosphorIcons.filmStrip(),
    'shopping' => PhosphorIcons.shoppingBag(),
    'education' => PhosphorIcons.graduationCap(),
    'subscriptions' => PhosphorIcons.repeat(),
    'gifts' => PhosphorIcons.gift(),
    'pets' => PhosphorIcons.pawPrint(),
    'travel' => PhosphorIcons.airplane(),
    'debt' => PhosphorIcons.creditCard(),
    'salary' => PhosphorIcons.briefcase(),
    'freelance' => PhosphorIcons.laptop(),
    'benefits' => PhosphorIcons.handHeart(),
    'refunds' => PhosphorIcons.arrowCounterClockwise(),
    'interest' => PhosphorIcons.percent(),
    _ => PhosphorIcons.tag(),
  };
}

/// Category colour honouring the user's overrides/custom categories.
Color finCategoryColor(String key, {FinanceSettings? settings}) {
  final custom = settings?.categories.where((c) => c.key == key).firstOrNull;
  final override = (settings?.styleOverrides[key]?['color'] as num?)?.toInt();
  final v = custom?.color ?? override;
  return v != null ? Color(v) : financeCategoryColor(key);
}

/// Category label honouring custom categories.
String finCategoryLabel(AppLocalizations l10n, String key, {FinanceSettings? settings}) {
  final custom = settings?.categories.where((c) => c.key == key).firstOrNull;
  return custom?.label ?? financeCategoryLabel(l10n, key);
}

String budgetPeriodLabel(BuildContext c, String p) => switch (p) {
  BudgetPeriod.weekly => tr(c, 'Weekly', 'Semanal'),
  BudgetPeriod.yearly => tr(c, 'Yearly', 'Anual'),
  BudgetPeriod.custom => tr(c, 'Custom dates', 'Fechas personalizadas'),
  BudgetPeriod.once => tr(c, 'One-time', 'Una vez'),
  _ => tr(c, 'Monthly', 'Mensual'),
};

String budgetKindLabel(BuildContext c, String k) => switch (k) {
  BudgetKind.project => tr(c, 'Project', 'Proyecto'),
  BudgetKind.event => tr(c, 'Event', 'Evento'),
  BudgetKind.school => tr(c, 'School', 'Escuela'),
  BudgetKind.extracurricular => tr(c, 'Extracurricular', 'Extraescolar'),
  BudgetKind.general => tr(c, 'General', 'General'),
  _ => tr(c, 'Category', 'Categoría'),
};

String budgetTemplateLabel(BuildContext c, String k) => switch (k) {
  'groceries' => tr(c, 'Groceries', 'Supermercado'),
  'transport' => tr(c, 'Transportation', 'Transporte'),
  'entertainment' => tr(c, 'Entertainment', 'Entretenimiento'),
  'schoolSupplies' => tr(c, 'School supplies', 'Material escolar'),
  'extracurricular' => tr(c, 'Extracurricular', 'Extraescolares'),
  'gifts' => tr(c, 'Gifts', 'Regalos'),
  'subscriptions' => tr(c, 'Subscriptions', 'Suscripciones'),
  'personal' => tr(c, 'Personal spending', 'Gastos personales'),
  _ => tr(c, 'General spending', 'Gasto general'),
};

String incomeSourceLabel(BuildContext c, String k) => switch (k) {
  'employment' => tr(c, 'Employment', 'Empleo'),
  'allowance' => tr(c, 'Allowance', 'Paga'),
  'gifts' => tr(c, 'Gifts', 'Regalos'),
  'reimbursement' => tr(c, 'Reimbursements', 'Reintegros'),
  'freelance' => tr(c, 'Freelance', 'Autónomo'),
  'scholarship' => tr(c, 'Scholarship', 'Beca'),
  _ => tr(c, 'Other', 'Otro'),
};

String wishStatusLabel(BuildContext c, String k) => switch (k) {
  WishStatus.saving => tr(c, 'Saving up', 'Ahorrando'),
  WishStatus.bought => tr(c, 'Bought', 'Comprado'),
  WishStatus.dropped => tr(c, 'No longer wanted', 'Ya no lo quiero'),
  _ => tr(c, 'Wanted', 'Deseado'),
};

String recurStatusLabel(BuildContext c, String k) => switch (k) {
  RecurStatus.paused => tr(c, 'Paused', 'En pausa'),
  RecurStatus.cancelled => tr(c, 'Cancelled', 'Cancelada'),
  _ => tr(c, 'Active', 'Activa'),
};

String billStateLabel(BuildContext c, BillState s) => switch (s) {
  BillState.dueSoon => tr(c, 'Due soon', 'Vence pronto'),
  BillState.overdue => tr(c, 'Overdue', 'Vencida'),
  BillState.partial => tr(c, 'Partly paid', 'Pagada en parte'),
  BillState.paid => tr(c, 'Paid', 'Pagada'),
  BillState.cancelled => tr(c, 'Cancelled', 'Cancelada'),
  BillState.upcoming => tr(c, 'Upcoming', 'Próxima'),
};

String finEventLabel(BuildContext c, FinEventKind k) => switch (k) {
  FinEventKind.payday => tr(c, 'Payday', 'Día de cobro'),
  FinEventKind.bill => tr(c, 'Bill due', 'Factura'),
  FinEventKind.renewal => tr(c, 'Renewal', 'Renovación'),
  FinEventKind.trialEnd => tr(c, 'Trial ends', 'Fin de prueba'),
  FinEventKind.goal => tr(c, 'Goal date', 'Fecha de meta'),
  FinEventKind.budgetReset => tr(c, 'Budget resets', 'Reinicio de presupuesto'),
  FinEventKind.wish => tr(c, 'Wishlist date', 'Fecha deseada'),
};

IconData finEventIcon(FinEventKind k) => switch (k) {
  FinEventKind.payday => PhosphorIcons.arrowDownLeft(),
  FinEventKind.bill => PhosphorIcons.receipt(),
  FinEventKind.renewal => PhosphorIcons.repeat(),
  FinEventKind.trialEnd => PhosphorIcons.hourglass(),
  FinEventKind.goal => PhosphorIcons.flag(),
  FinEventKind.budgetReset => PhosphorIcons.arrowClockwise(),
  FinEventKind.wish => PhosphorIcons.star(),
};

String finRangeLabel(BuildContext c, FinRange r) => switch (r) {
  FinRange.week => tr(c, 'Week', 'Semana'),
  FinRange.month => tr(c, 'Month', 'Mes'),
  FinRange.quarter => tr(c, 'Quarter', 'Trimestre'),
  FinRange.year => tr(c, 'Year', 'Año'),
  FinRange.custom => tr(c, 'Custom', 'Personalizado'),
};

String financeIntervalLabel(AppLocalizations l10n, String key) => switch (key) {
  RecurInterval.weekly => l10n.finEveryWeek,
  RecurInterval.biweekly => l10n.finEveryTwoWeeks,
  RecurInterval.quarterly => l10n.finEveryQuarter,
  RecurInterval.yearly => l10n.finEveryYear,
  _ => l10n.finEveryMonth,
};

String financeTypeLabel(AppLocalizations l10n, String type) => switch (type) {
  TxnType.income => l10n.finIncome,
  TxnType.transfer => l10n.finTransfer,
  _ => l10n.finExpense,
};

Color financeTypeColor(ThemeData theme, String type) => switch (type) {
  TxnType.income ||
  TxnType.refund ||
  TxnType.reimbursement => const Color(0xFF2E9E5B),
  TxnType.transfer ||
  TxnType.contribution ||
  TxnType.withdrawal ||
  TxnType.adjustment => theme.colorScheme.onSurfaceVariant,
  _ => theme.colorScheme.error,
};

/// Stable colour per category for charts.
Color financeCategoryColor(String key) {
  const palette = [
    Color(0xFF7E57C2),
    Color(0xFF42A5F5),
    Color(0xFF26A69A),
    Color(0xFF66BB6A),
    Color(0xFFFFCA28),
    Color(0xFFFFA726),
    Color(0xFFEF5350),
    Color(0xFFEC407A),
    Color(0xFF8D6E63),
    Color(0xFF78909C),
  ];
  final i = [...expenseCategories, ...incomeCategories].indexOf(key);
  return palette[(i >= 0 ? i : key.hashCode.abs()) % palette.length];
}
