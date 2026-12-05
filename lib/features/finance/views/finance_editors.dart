import 'package:intl/intl.dart';

import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/finance/providers/finance_providers.dart';
import 'package:prism_plurality/features/finance/utils/finance.dart';
import 'package:prism_plurality/features/finance/views/finance_labels.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/work/utils/money.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/utils/prism_image_picker.dart';

Future<void> _sheet(
  BuildContext context,
  Widget Function(ScrollController) b,
) => PrismSheet.showFullScreen(
  context: context,
  builder: (context, scroll) => b(scroll),
);

String _centsText(int? cents) => cents == null
    ? ''
    : (cents / 100).toStringAsFixed(cents % 100 == 0 ? 0 : 2);

DateTime? _iso(String? s) => s == null ? null : DateTime.tryParse(s);

/// Amount input with validation; reports cents or null.
class MoneyField extends StatelessWidget {
  const MoneyField({
    super.key,
    required this.controller,
    required this.label,
    this.allowZero = false,
    this.helper,
  });

  final TextEditingController controller;
  final String label;
  final bool allowZero;
  final String? helper;

  static int? read(TextEditingController c) => parseMoneyToCents(c.text);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final v = parseMoneyToCents(controller.text);
        final bad =
            controller.text.trim().isNotEmpty &&
            (v == null || (!allowZero && v == 0));
        return PrismTextField(
          controller: controller,
          labelText: label,
          helperText: helper,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          errorText: bad ? context.l10n.finInvalidAmount : null,
        );
      },
    );
  }
}

Widget _deleteButton(
  BuildContext context,
  WidgetRef ref,
  TrackerRecord? e,
  String title, {
  String? message,
}) {
  if (e == null) return const SizedBox.shrink();
  final l10n = context.l10n;
  return Padding(
    padding: const EdgeInsets.only(top: 24),
    child: PrismButton(
      label: l10n.trackerDelete,
      icon: AppIcons.delete,
      tone: PrismButtonTone.destructive,
      onPressed: () async {
        final ok = await PrismDialog.confirm(
          context: context,
          title: title,
          message: message,
          confirmLabel: l10n.trackerDelete,
          cancelLabel: l10n.cancel,
          destructive: true,
        );
        if (!ok) return;
        await ref.read(trackerNotifierProvider.notifier).delete(e.id);
        if (context.mounted) Navigator.of(context).pop();
      },
    ),
  );
}

Widget _dateButton(
  BuildContext context,
  DateTime? value,
  String emptyLabel,
  ValueChanged<DateTime?> onChanged, {
  bool clearable = true,
  DateTime? first,
}) {
  return Wrap(
    spacing: 8,
    runSpacing: 8,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      PrismButton(
        label: value == null
            ? emptyLabel
            : DateFormat.yMMMEd(context.dateLocale).format(value),
        icon: AppIcons.calendarToday,
        density: PrismControlDensity.compact,
        onPressed: () async {
          final d = await showPrismDatePicker(
            context: context,
            initialDate: value ?? DateTime.now(),
            firstDate: first ?? DateTime(1990),
            lastDate: DateTime.now().add(const Duration(days: 365 * 30)),
          );
          if (d != null) onChanged(d);
        },
      ),
      if (clearable && value != null)
        PrismIconButton(
          icon: AppIcons.close,
          size: 36,
          tooltip: tr(context, 'Clear date', 'Quitar fecha'),
          onPressed: () => onChanged(null),
        ),
    ],
  );
}

/// Single-select chips.
Widget _chips<T>(
  List<T> values,
  T? selected,
  String Function(T) label,
  ValueChanged<T> onSelected, {
  IconData Function(T)? icon,
}) {
  return Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final v in values)
        PrismChip(
          label: label(v),
          selected: selected == v,
          avatar: icon == null ? null : Icon(icon(v), size: 14),
          onTap: () => onSelected(v),
        ),
    ],
  );
}

Widget _categoryPicker(
  BuildContext context,
  WidgetRef ref, {
  required bool income,
  required List<String> used,
  required String? selected,
  required ValueChanged<String> onSelected,
}) {
  final l10n = context.l10n;
  final settings = ref.watch(financeSettingsProvider);
  final hidden = settings.hiddenCategories.toSet();
  final builtIn = income ? incomeCategories : expenseCategories;
  final all = <String>[
    for (final c in builtIn)
      if (!hidden.contains(c)) c,
    for (final c in settings.categories)
      if (c.income == income && c.parent == null && !builtIn.contains(c.key))
        c.key,
    for (final u in used)
      if (!builtIn.contains(u) &&
          !settings.categories.any((c) => c.key == u) &&
          !hidden.contains(u))
        u,
  ];
  if (selected != null && !all.contains(selected)) all.add(selected);
  return Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final c in all)
        PrismChip(
          label: finCategoryLabel(l10n, c, settings: settings),
          selected: selected == c,
          selectedColor: finCategoryColor(c, settings: settings),
          avatar: Icon(finCategoryIcon(c, settings: settings), size: 14),
          onTap: () => onSelected(c),
        ),
      PrismChip(
        label: l10n.finCustomCategory,
        selected: false,
        avatar: Icon(AppIcons.add, size: 14),
        onTap: () async {
          final t = await _promptText(context, l10n.finCustomCategory);
          if (t != null && t.isNotEmpty) onSelected(t);
        },
      ),
    ],
  );
}

Future<String?> _promptText(
  BuildContext context,
  String title, {
  String initial = '',
}) async {
  final l10n = context.l10n;
  final c = TextEditingController(text: initial);
  final ok = await PrismDialog.show<bool>(
    context: context,
    title: title,
    builder: (_) => PrismTextField(controller: c, autofocus: true),
    actions: [
      PrismButton(
        label: l10n.cancel,
        onPressed: () => Navigator.of(context, rootNavigator: true).pop(false),
      ),
      PrismButton(
        label: l10n.save,
        tone: PrismButtonTone.filled,
        onPressed: () => Navigator.of(context, rootNavigator: true).pop(true),
      ),
    ],
  );
  final t = c.text.trim();
  c.dispose();
  return ok == true ? t : null;
}

Widget _recordPicker(
  BuildContext context,
  List<TrackerRecord> records,
  String? selected,
  ValueChanged<String?> onSelected, {
  required String noneLabel,
  bool allowNone = true,
}) {
  return Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      if (allowNone)
        PrismChip(
          label: noneLabel,
          selected: selected == null,
          onTap: () => onSelected(null),
        ),
      for (final a in records)
        PrismChip(
          label: a.title,
          selected: selected == a.id,
          onTap: () => onSelected(a.id),
        ),
    ],
  );
}

/// Multi-select of alters (for account owners, goal contributors…).
class FinMemberMultiPicker extends ConsumerWidget {
  const FinMemberMultiPicker({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefer = ref.watch(memberNamePreferDisplayProvider);
    final members = ref.watch(allMembersProvider).value ?? const <Member>[];
    if (members.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final m in members)
          PrismChip(
            label: m.effectiveName(preferDisplayName: prefer),
            selected: selected.contains(m.id),
            onTap: () {
              final next = {...selected};
              next.contains(m.id) ? next.remove(m.id) : next.add(m.id);
              onChanged(next);
            },
          ),
      ],
    );
  }
}

/// "Who" picker that never fills itself in. When the user turned on
/// fronter suggestions, a one-tap chip offers the current fronter.
class _ResponsiblePicker extends ConsumerWidget {
  const _ResponsiblePicker({required this.value, required this.onChanged});

  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final suggest = ref.watch(financeSettingsProvider).suggestFronter;
    final fronter = suggest ? currentFronterId(ref) : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TrackerMemberPicker(
          label: tr(context, 'Responsible alter (optional)', 'Alter responsable (opcional)'),
          noneLabel: tr(context, 'Nobody / shared', 'Nadie / compartido'),
          value: value,
          onChanged: onChanged,
        ),
        if (fronter != null && fronter != value)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: PrismChip(
              label: tr(
                context,
                'Suggest: ${memberNameFor(ref, fronter) ?? ''}',
                'Sugerir: ${memberNameFor(ref, fronter) ?? ''}',
              ),
              selected: false,
              avatar: Icon(PhosphorIcons.sparkle(), size: 14),
              onTap: () => onChanged(fronter),
            ),
          ),
      ],
    );
  }
}

/// Image picker row (cover/icon image) using the shared cropper.
class _ImageRow extends ConsumerWidget {
  const _ImageRow({
    required this.value,
    required this.onChanged,
    required this.label,
    this.spec = PrismCropSpec.banner,
  });

  final String? value;
  final ValueChanged<String?> onChanged;
  final String label;
  final PrismCropSpec spec;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TrackerLabel(label),
        if (value != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(height: 120, child: PrismMediaView(id: value!)),
          ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            PrismButton(
              label: value == null
                  ? tr(context, 'Choose image', 'Elegir imagen')
                  : tr(context, 'Replace', 'Cambiar'),
              icon: PhosphorIcons.image(),
              density: PrismControlDensity.compact,
              onPressed: () async {
                final id = await PrismMedia.pickImage(ref, spec: spec);
                if (id != null) onChanged(id);
              },
            ),
            if (value != null) ...[
              PrismButton(
                label: tr(context, 'Crop', 'Recortar'),
                icon: PhosphorIcons.crop(),
                density: PrismControlDensity.compact,
                onPressed: () async {
                  final id = await PrismMedia.recropImage(ref, value!, spec: spec);
                  if (id != null) onChanged(id);
                },
              ),
              PrismButton(
                label: tr(context, 'Remove', 'Quitar'),
                icon: AppIcons.close,
                density: PrismControlDensity.compact,
                onPressed: () => onChanged(null),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

const _financeIconKeys = [
  'wallet', 'bank', 'piggy', 'card', 'money', 'coins', 'cart', 'bag',
  'car', 'bus', 'receipt', 'gift', 'graduation', 'film', 'tshirt', 'pill',
  'airplane', 'fork', 'bulb', 'phone', 'paw', 'repeat', 'chart', 'tag',
  'wrench', 'barbell', 'ticket', 'globe', 'handCoins', 'vault', 'house',
  'heart', 'star', 'game', 'book', 'music', 'coffee', 'users',
];

const paymentMethods = ['cash', 'card', 'bank', 'wallet', 'giftcard', 'other'];

String paymentMethodLabel(BuildContext c, String k) => switch (k) {
  'cash' => tr(c, 'Cash', 'Efectivo'),
  'card' => tr(c, 'Card', 'Tarjeta'),
  'bank' => tr(c, 'Bank transfer', 'Transferencia'),
  'wallet' => tr(c, 'Digital wallet', 'Monedero digital'),
  'giftcard' => tr(c, 'Gift card', 'Tarjeta regalo'),
  _ => tr(c, 'Other', 'Otro'),
};

// ---------------------------------------------------------------------------
// Transaction
// ---------------------------------------------------------------------------

Future<void> showTxnEditor(
  BuildContext context, {
  TrackerRecord? editing,
  String type = TxnType.expense,
  bool duplicate = false,
  String? goalId,
  String? accountId,
}) => _sheet(
  context,
  (s) => TxnEditorSheet(
    editing: editing,
    initialType: type,
    scroll: s,
    duplicate: duplicate,
    goalId: goalId,
    accountId: accountId,
  ),
);

class TxnEditorSheet extends ConsumerStatefulWidget {
  const TxnEditorSheet({
    super.key,
    this.editing,
    this.initialType = TxnType.expense,
    this.scroll,
    this.duplicate = false,
    this.goalId,
    this.accountId,
  });

  final TrackerRecord? editing;
  final String initialType;
  final ScrollController? scroll;

  /// Prefill from [editing] but save as a new record.
  final bool duplicate;
  final String? goalId;
  final String? accountId;

  @override
  ConsumerState<TxnEditorSheet> createState() => _TxnEditorSheetState();
}

class _SplitRow {
  _SplitRow(this.category, int? cents, this.memberId)
    : amount = TextEditingController(text: _centsText(cents));
  String category;
  final TextEditingController amount;
  String? memberId;
}

class _TxnEditorSheetState extends ConsumerState<TxnEditorSheet> {
  late final TrackerRecord? _src = widget.editing;
  late final TrackerRecord? _e = widget.duplicate ? null : widget.editing;
  late String _type = _src == null ? widget.initialType : txnType(_src);
  late final _amount = TextEditingController(text: _centsText(_src?.amount));
  late final _title = TextEditingController(text: _src?.title ?? '');
  late final _merchant = TextEditingController(
    text: _src?.str(FinField.merchant) ?? '',
  );
  late final _sub = TextEditingController(text: _src?.str(FinField.sub) ?? '');
  late final _note = TextEditingController(text: _src?.body ?? '');
  late final _reason = TextEditingController(
    text: _src?.str(FinField.reason) ?? '',
  );
  late final _tags = TextEditingController(text: _src?.tags.join(', ') ?? '');
  late String? _category = _src?.str(FinField.category);
  late String? _account = _src?.str(FinField.account) ?? widget.accountId;
  late String? _toAccount = _src?.str(FinField.toAccount);
  late String? _goal = _src?.str(FinField.goal) ?? widget.goalId;
  late String? _budget = _src?.str(FinField.budget);
  late String? _method = _src?.str(FinField.method);
  late bool _shared = _src?.flag(FinField.shared) ?? false;
  late int _sign = _src?.integer(FinField.sign) ?? 1;
  late DateTime _date = widget.duplicate
      ? DateTime.now()
      : (_src?.occurredAt ?? DateTime.now());
  late String? _member = _src?.memberId;
  late List<String> _receipts = [...?_src?.strings(FinField.receipts)];
  late final List<_SplitRow> _splits = [
    if (_src != null)
      for (final s in txnSplits(_src)) _SplitRow(s.category, s.amount, s.memberId),
  ];
  String? _repeat;
  bool _saving = false;

  int? get _cents => MoneyField.read(_amount);
  bool get _isTransfer => _type == TxnType.transfer;
  bool get _isGoal => TxnType.goalOnly(_type);
  bool get _hasCategory =>
      !_isTransfer && !_isGoal && _type != TxnType.adjustment;

  int get _splitTotal =>
      _splits.fold(0, (a, s) => a + (MoneyField.read(s.amount) ?? 0));

  bool get _valid =>
      (_cents ?? 0) > 0 &&
      (!_isTransfer ||
          (_account != null && _toAccount != null && _account != _toAccount)) &&
      (!_isGoal || _goal != null) &&
      (_type != TxnType.adjustment ||
          (_account != null && _reason.text.trim().isNotEmpty)) &&
      _splitTotal <= (_cents ?? 0);

  @override
  void dispose() {
    for (final c in [_amount, _title, _merchant, _sub, _note, _reason, _tags]) {
      c.dispose();
    }
    for (final s in _splits) {
      s.amount.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_valid || _saving) return;
    final l10n = context.l10n;
    final title = _title.text.trim().isNotEmpty
        ? _title.text.trim()
        : _merchant.text.trim().isNotEmpty
        ? _merchant.text.trim()
        : _hasCategory
        ? financeCategoryLabel(l10n, _category ?? 'other')
        : finTypeLabel(context, l10n, _type);
    // Duplicate guard: same day, type, amount and title.
    final fp = txnFingerprint(_date, _type, _cents!, title);
    final dupe = ref
        .read(financeTxnsProvider)
        .any((t) => t.id != _e?.id && txnFingerprintOf(t) == fp);
    if (dupe) {
      final ok = await PrismDialog.confirm(
        context: context,
        title: tr(context, 'Possible duplicate', 'Posible duplicado'),
        message: tr(
          context,
          'A transaction with the same date, amount and title already exists. Save anyway?',
          'Ya existe un movimiento con la misma fecha, importe y título. ¿Guardar igualmente?',
        ),
        confirmLabel: l10n.save,
        cancelLabel: l10n.cancel,
      );
      if (!ok || !mounted) return;
    }
    setState(() => _saving = true);
    final splits = [
      for (final s in _splits)
        if ((MoneyField.read(s.amount) ?? 0) > 0)
          TxnSplit(
            category: s.category,
            amount: MoneyField.read(s.amount)!,
            memberId: s.memberId,
          ).toJson(),
    ];
    final fields = <String, Object?>{
      FinField.type: _type,
      FinField.category: _hasCategory ? (_category ?? 'other') : null,
      FinField.sub: _hasCategory && _sub.text.trim().isNotEmpty
          ? _sub.text.trim()
          : null,
      FinField.account: _isGoal ? _account : _account,
      FinField.toAccount: _isTransfer ? _toAccount : null,
      FinField.goal: _isGoal || _type == TxnType.expense ? _goal : null,
      FinField.budget: _hasCategory ? _budget : null,
      FinField.merchant: _merchant.text.trim().isEmpty
          ? null
          : _merchant.text.trim(),
      FinField.method: _method,
      FinField.shared: _shared ? true : null,
      FinField.sign: _type == TxnType.adjustment ? _sign : null,
      FinField.reason: _type == TxnType.adjustment ? _reason.text.trim() : null,
      FinField.receipts: _receipts.isEmpty ? null : _receipts,
      FinField.splits: splits.isEmpty || !_hasCategory ? null : splits,
    };
    final n = ref.read(trackerNotifierProvider.notifier);
    final e = _e;
    if (e == null) {
      await n.create(
        kind: TrackerKind.financeTxn,
        title: title,
        body: _note.text,
        amount: _cents,
        occurredAt: _date,
        memberId: _member,
        tags: parseTagInput(_tags.text),
        fields: fields,
        isPrivate: true,
      );
      if (_repeat != null) {
        await n.create(
          kind: TrackerKind.financeRecurring,
          title: title,
          amount: _cents,
          occurredAt: advanceDue(_date, _repeat!),
          memberId: _member,
          fields: {
            FinField.type: _type == TxnType.income ? TxnType.income : TxnType.expense,
            FinField.category: _category ?? 'other',
            FinField.account: _account,
            FinField.interval: _repeat,
            FinField.rkind: _type == TxnType.income ? RecurKind.income : RecurKind.bill,
          },
        );
      }
    } else {
      await n.save(
        e
            .copyWith(
              title: title,
              body: _note.text,
              amount: _cents,
              occurredAt: _date,
              memberId: _member,
              tags: parseTagInput(_tags.text),
            )
            .withFields(fields),
      );
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final accounts = [
      for (final a in ref.watch(financeAccountsProvider))
        if (!isArchived(a) || a.id == _account || a.id == _toAccount) a,
    ];
    final goals = [
      for (final g in ref.watch(financeGoalsProvider))
        if (!isArchived(g) || g.id == _goal) g,
    ];
    final budgets = [
      for (final b in ref.watch(financeBudgetsProvider))
        if (!isArchived(b) || b.id == _budget) b,
    ];
    final income = TxnType.inflow(_type) && _type != TxnType.refund;
    final used = {
      for (final t in ref.watch(financeTxnsProvider))
        if (TxnType.inflow(txnType(t)) == income) ?t.str(FinField.category),
    }.toList()..sort();
    final base = ref.watch(financeCurrencyProvider).value ?? 'USD';
    final accCurrency = ref.watch(financeAccountCurrencyProvider)[_account];
    return ListenableBuilder(
      listenable: Listenable.merge([
        _amount,
        _reason,
        for (final s in _splits) s.amount,
      ]),
      builder: (context, _) => TrackerEditorScaffold(
        title: _e == null ? l10n.finNewTxn : l10n.finEditTxn,
        canSave: _valid && !_saving,
        onSave: _save,
        scrollController: widget.scroll,
        children: [
          _chips<String>(
            TxnType.all,
            _type,
            (t) => finTypeLabel(context, l10n, t),
            (t) => setState(() {
              _type = t;
              _category = null;
            }),
            icon: finTypeIcon,
          ),
          const SizedBox(height: 12),
          MoneyField(
            controller: _amount,
            label: l10n.finAmount,
            helper: accCurrency != null && accCurrency != base
                ? tr(context, 'In $accCurrency (account currency)', 'En $accCurrency (moneda de la cuenta)')
                : null,
          ),
          const SizedBox(height: 12),
          PrismTextField(
            controller: _title,
            labelText: _type == TxnType.income
                ? l10n.finFrom
                : _isTransfer || _isGoal || _type == TxnType.adjustment
                ? l10n.finDescription
                : l10n.finPayee,
          ),
          if (_hasCategory) ...[
            const SizedBox(height: 12),
            PrismTextField(
              controller: _merchant,
              labelText: tr(context, 'Merchant / store', 'Comercio / tienda'),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _dateButton(context, _date, '', (d) {
                if (d != null) {
                  setState(() => _date = DateTime(d.year, d.month, d.day, _date.hour, _date.minute));
                }
              }, clearable: false),
              PrismButton(
                label: DateFormat.jm(context.dateLocale).format(_date),
                icon: AppIcons.schedule,
                density: PrismControlDensity.compact,
                onPressed: () async {
                  final t = await showPrismTimePicker(
                    context: context,
                    initialTime: TimeOfDay.fromDateTime(_date),
                  );
                  if (t != null) {
                    setState(() => _date = DateTime(_date.year, _date.month, _date.day, t.hour, t.minute));
                  }
                },
              ),
            ],
          ),
          if (_type == TxnType.adjustment) ...[
            TrackerLabel(tr(context, 'Direction', 'Dirección')),
            _chips<int>(
              const [1, -1],
              _sign,
              (v) => v > 0
                  ? tr(context, 'Increase balance', 'Aumentar saldo')
                  : tr(context, 'Decrease balance', 'Reducir saldo'),
              (v) => setState(() => _sign = v),
            ),
            const SizedBox(height: 12),
            PrismTextField(
              controller: _reason,
              labelText: tr(context, 'Explanation (required)', 'Explicación (obligatoria)'),
              helperText: tr(
                context,
                'Adjustments never count as income or spending.',
                'Los ajustes nunca cuentan como ingresos ni gastos.',
              ),
            ),
          ],
          if (_hasCategory) ...[
            TrackerLabel(l10n.finCategory),
            _categoryPicker(
              context,
              ref,
              income: income,
              used: used,
              selected: _category,
              onSelected: (c) => setState(() => _category = c),
            ),
            const SizedBox(height: 12),
            PrismTextField(
              controller: _sub,
              labelText: tr(context, 'Subcategory (optional)', 'Subcategoría (opcional)'),
            ),
          ],
          if (_isGoal) ...[
            TrackerLabel(tr(context, 'Savings goal', 'Meta de ahorro')),
            if (goals.isEmpty)
              Text(tr(context, 'Create a savings goal first.', 'Crea primero una meta de ahorro.'))
            else
              _recordPicker(context, goals, _goal, (g) => setState(() => _goal = g),
                  noneLabel: '', allowNone: false),
          ],
          TrackerLabel(_isTransfer ? l10n.finFromAccount : l10n.finAccount),
          _recordPicker(
            context,
            accounts,
            _account,
            (a) => setState(() => _account = a),
            noneLabel: l10n.finNoAccount,
            allowNone: !_isTransfer && _type != TxnType.adjustment,
          ),
          if (_isTransfer) ...[
            TrackerLabel(l10n.finToAccount),
            _recordPicker(
              context,
              accounts,
              _toAccount,
              (a) => setState(() => _toAccount = a),
              noneLabel: '',
              allowNone: false,
            ),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                accounts.length < 2
                    ? l10n.finTransferNeedsAccounts
                    : tr(context, 'Transfers move money between accounts and never count as income or spending.',
                        'Las transferencias mueven dinero entre cuentas y nunca cuentan como ingresos ni gastos.'),
              ),
            ),
          ],
          if (_hasCategory && _type == TxnType.expense) ...[
            TrackerLabel(tr(context, 'Payment method', 'Método de pago')),
            _chips<String>(paymentMethods, _method, (m) => paymentMethodLabel(context, m),
                (m) => setState(() => _method = _method == m ? null : m)),
          ],
          if (_hasCategory && budgets.isNotEmpty) ...[
            TrackerLabel(tr(context, 'Budget', 'Presupuesto')),
            _recordPicker(context, budgets, _budget, (b) => setState(() => _budget = b),
                noneLabel: tr(context, 'By category', 'Por categoría')),
          ],
          if (_type == TxnType.expense && goals.isNotEmpty) ...[
            TrackerLabel(tr(context, 'For a goal or wishlist item?', '¿Para una meta?')),
            _recordPicker(context, goals, _goal, (g) => setState(() => _goal = g),
                noneLabel: tr(context, 'No', 'No')),
          ],
          const SizedBox(height: 12),
          _ResponsiblePicker(value: _member, onChanged: (v) => setState(() => _member = v)),
          PrismSwitchRow(
            title: tr(context, 'Shared purchase', 'Compra compartida'),
            subtitle: tr(context, 'Paid for the whole system.', 'Pagada para todo el sistema.'),
            value: _shared,
            onChanged: (v) => setState(() => _shared = v),
          ),
          if (_hasCategory) ...[
            TrackerLabel(
              tr(context, 'Split', 'Dividir'),
              trailing: PrismIconButton(
                icon: AppIcons.add,
                size: 36,
                tooltip: tr(context, 'Add split', 'Añadir parte'),
                onPressed: () => setState(
                  () => _splits.add(_SplitRow(_category ?? 'other', null, null)),
                ),
              ),
            ),
            for (final s in _splits) _splitEditor(context, s, income, used),
            if (_splits.isNotEmpty)
              Text(
                _splitTotal > (_cents ?? 0)
                    ? tr(context, 'Splits add up to more than the amount.', 'Las partes superan el importe.')
                    : tr(
                        context,
                        'Unsplit remainder: ${formatMoneyCents((_cents ?? 0) - _splitTotal, base)} stays in the main category.',
                        'Resto sin dividir: ${formatMoneyCents((_cents ?? 0) - _splitTotal, base)} queda en la categoría principal.',
                      ),
                style: TextStyle(
                  color: _splitTotal > (_cents ?? 0) ? Theme.of(context).colorScheme.error : null,
                ),
              ),
          ],
          if (_e == null && (_type == TxnType.expense || _type == TxnType.income)) ...[
            TrackerLabel(tr(context, 'Repeat', 'Repetir')),
            _chips<String?>(
              [null, ...RecurInterval.all],
              _repeat,
              (i) => i == null ? tr(context, 'Once', 'Una vez') : financeIntervalLabel(l10n, i),
              (i) => setState(() => _repeat = i),
            ),
          ],
          const SizedBox(height: 12),
          PrismTextField(controller: _note, labelText: l10n.finNote, maxLines: 4),
          const SizedBox(height: 12),
          PrismTextField(
            controller: _tags,
            labelText: l10n.trackerTags,
            helperText: l10n.trackerTagsHelp,
          ),
          TrackerLabel(tr(context, 'Receipts', 'Recibos')),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final r in _receipts)
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(width: 72, height: 72, child: PrismMediaView(id: r)),
                    ),
                    Positioned(
                      top: 0,
                      right: 0,
                      child: PrismIconButton(
                        icon: AppIcons.close,
                        size: 28,
                        tooltip: tr(context, 'Remove receipt', 'Quitar recibo'),
                        onPressed: () => setState(() => _receipts = [..._receipts]..remove(r)),
                      ),
                    ),
                  ],
                ),
              HublessAddTile(
                label: tr(context, 'Add receipt', 'Añadir recibo'),
                onTap: () async {
                  final ids = await PrismMedia.pickImages(ref);
                  if (ids.isNotEmpty) setState(() => _receipts = [..._receipts, ...ids]);
                },
              ),
            ],
          ),
          _deleteButton(context, ref, _e, l10n.finDeleteTxn),
        ],
      ),
    );
  }

  Widget _splitEditor(BuildContext context, _SplitRow s, bool income, List<String> used) {
    final l10n = context.l10n;
    final settings = ref.watch(financeSettingsProvider);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: PrismSurface(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: MoneyField(controller: s.amount, label: l10n.finAmount)),
                PrismIconButton(
                  icon: AppIcons.delete,
                  tooltip: tr(context, 'Remove split', 'Quitar parte'),
                  onPressed: () => setState(() {
                    _splits.remove(s);
                    s.amount.dispose();
                  }),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final c in {...(income ? incomeCategories : expenseCategories), ...used})
                  PrismChip(
                    label: finCategoryLabel(l10n, c, settings: settings),
                    selected: s.category == c,
                    onTap: () => setState(() => s.category = c),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            TrackerMemberPicker(
              label: tr(context, 'For (optional)', 'Para (opcional)'),
              value: s.memberId,
              onChanged: (v) => setState(() => s.memberId = v),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small square "+" tile.
class HublessAddTile extends StatelessWidget {
  const HublessAddTile({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        child: Material(
          color: cs.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: SizedBox(width: 72, height: 72, child: Icon(PhosphorIcons.imageSquare())),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Account
// ---------------------------------------------------------------------------

Future<void> showAccountEditor(BuildContext context, {TrackerRecord? editing}) =>
    _sheet(context, (s) => AccountEditorSheet(editing: editing, scroll: s));

class AccountEditorSheet extends ConsumerStatefulWidget {
  const AccountEditorSheet({super.key, this.editing, this.scroll});

  final TrackerRecord? editing;
  final ScrollController? scroll;

  @override
  ConsumerState<AccountEditorSheet> createState() => _AccountEditorState();
}

class _AccountEditorState extends ConsumerState<AccountEditorSheet> {
  late final TrackerRecord? _e = widget.editing;
  late final _name = TextEditingController(text: _e?.title ?? '');
  late final _opening = TextEditingController(text: _centsText(_e?.amount?.abs()));
  late final _desc = TextEditingController(text: _e?.str(FinField.description) ?? '');
  late final _currency = TextEditingController(text: _e?.str(FinField.currency) ?? '');
  late bool _negative = (_e?.amount ?? 0) < 0;
  late String _type = _e?.str(FinField.accountType) ?? 'checking';
  late String? _icon = _e?.str(FinField.icon);
  late int? _color = _e?.integer(FinField.color);
  late String? _image = _e?.str(FinField.image);
  late Set<String> _members = {...?_e?.strings(FinField.members)};
  late bool _hidden = _e?.flag(FinField.hidden) ?? false;
  late bool _archived = _e?.flag(FinField.archived) ?? false;

  bool get _currencyOk {
    final c = _currency.text.trim();
    return c.isEmpty || RegExp(r'^[A-Za-z]{3}$').hasMatch(c);
  }

  bool get _valid =>
      _name.text.trim().isNotEmpty &&
      _currencyOk &&
      (_opening.text.trim().isEmpty || MoneyField.read(_opening) != null);

  @override
  void dispose() {
    for (final c in [_name, _opening, _desc, _currency]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final cents = (MoneyField.read(_opening) ?? 0) * (_negative ? -1 : 1);
    final cur = _currency.text.trim().toUpperCase();
    final fields = <String, Object?>{
      FinField.accountType: _type,
      FinField.icon: _icon,
      FinField.color: _color,
      FinField.image: _image,
      FinField.description: _desc.text.trim().isEmpty ? null : _desc.text.trim(),
      FinField.currency: cur.isEmpty ? null : cur,
      FinField.members: _members.isEmpty ? null : _members.toList(),
      FinField.hidden: _hidden ? true : null,
      FinField.archived: _archived ? true : null,
    };
    final n = ref.read(trackerNotifierProvider.notifier);
    final e = _e;
    if (e == null) {
      await n.create(
        kind: TrackerKind.financeAccount,
        title: _name.text,
        amount: cents,
        sortOrder: ref.read(financeAccountsProvider).length,
        fields: fields,
        isPrivate: true,
      );
    } else {
      await n.save(e.copyWith(title: _name.text.trim(), amount: cents).withFields(fields));
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final base = ref.watch(financeCurrencyProvider).value ?? 'USD';
    return ListenableBuilder(
      listenable: Listenable.merge([_name, _opening, _currency]),
      builder: (context, _) => TrackerEditorScaffold(
        title: _e == null ? l10n.finNewAccount : l10n.finEditAccount,
        canSave: _valid,
        onSave: _save,
        scrollController: widget.scroll,
        children: [
          PrismTextField(controller: _name, labelText: l10n.finAccountName, autofocus: _e == null),
          TrackerLabel(l10n.finAccountType),
          _chips<String>(
            accountTypes,
            _type,
            (t) => finAccountTypeLabel(context, l10n, t),
            (t) => setState(() {
              _type = t;
              if (t == 'credit') _negative = true;
            }),
            icon: finAccountTypeIcon,
          ),
          const SizedBox(height: 12),
          MoneyField(controller: _opening, label: l10n.finOpeningBalance, allowZero: true),
          PrismSwitchRow(
            title: l10n.finOwed,
            subtitle: l10n.finOwedHelp,
            value: _negative,
            onChanged: (v) => setState(() => _negative = v),
          ),
          PrismTextField(
            controller: _currency,
            labelText: tr(context, 'Currency (blank = $base)', 'Moneda (vacío = $base)'),
            helperText: tr(context, 'Three-letter code, e.g. EUR. Other currencies are never converted or mixed into totals.',
                'Código de tres letras, p. ej. EUR. Otras monedas nunca se convierten ni se suman.'),
            errorText: _currencyOk ? null : tr(context, 'Use a 3-letter code', 'Usa un código de 3 letras'),
          ),
          const SizedBox(height: 12),
          PrismTextField(controller: _desc, labelText: l10n.finDescription, maxLines: 3),
          TrackerLabel(tr(context, 'Icon', 'Icono')),
          IconChoiceGrid(
            value: _icon,
            onChanged: (k) => setState(() => _icon = k),
            keys: _financeIconKeys,
            color: _color == null ? null : Color(_color!),
          ),
          TrackerLabel(l10n.finColor),
          ColorChoiceRow(value: _color, onChanged: (c) => setState(() => _color = c), colors: trackerPalette),
          _ImageRow(
            value: _image,
            label: tr(context, 'Card image', 'Imagen de tarjeta'),
            onChanged: (v) => setState(() => _image = v),
          ),
          TrackerLabel(tr(context, 'Assigned alters', 'Alters asignados')),
          FinMemberMultiPicker(selected: _members, onChanged: (s) => setState(() => _members = s)),
          const SizedBox(height: 8),
          PrismSwitchRow(
            title: tr(context, 'Hide from totals', 'Ocultar de los totales'),
            subtitle: tr(context, 'Keeps the account but leaves it out of the overview balance.',
                'Mantiene la cuenta pero la excluye del saldo general.'),
            value: _hidden,
            onChanged: (v) => setState(() => _hidden = v),
          ),
          PrismSwitchRow(
            title: tr(context, 'Archived', 'Archivada'),
            subtitle: tr(context, 'History is kept; it disappears from pickers.', 'Se conserva el historial; desaparece de los selectores.'),
            value: _archived,
            onChanged: (v) => setState(() => _archived = v),
          ),
          _deleteButton(context, ref, _e, l10n.finDeleteAccount,
              message: tr(context, 'Transactions stay, but lose their account. Archiving keeps everything.',
                  'Los movimientos se quedan, pero sin cuenta. Archivar lo conserva todo.')),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Budget
// ---------------------------------------------------------------------------

Future<void> showBudgetEditor(BuildContext context, {TrackerRecord? editing}) =>
    _sheet(context, (s) => BudgetEditorSheet(editing: editing, scroll: s));

class BudgetEditorSheet extends ConsumerStatefulWidget {
  const BudgetEditorSheet({super.key, this.editing, this.scroll});

  final TrackerRecord? editing;
  final ScrollController? scroll;

  @override
  ConsumerState<BudgetEditorSheet> createState() => _BudgetEditorState();
}

class _BudgetEditorState extends ConsumerState<BudgetEditorSheet> {
  late final TrackerRecord? _e = widget.editing;
  late final _name = TextEditingController(text: _e?.title ?? '');
  late final _limit = TextEditingController(text: _centsText(_e?.amount));
  late String _period = _e?.str(FinField.period) ?? BudgetPeriod.monthly;
  late String _kind = _e?.str(FinField.bkind) ?? BudgetKind.category;
  late Set<String> _cats = _e == null ? {} : budgetCategories(_e).toSet();
  late DateTime? _start = _iso(_e?.str(FinField.start));
  late DateTime? _end = _iso(_e?.str(FinField.end));
  late bool _rollover = _e?.flag(FinField.rollover) ?? false;
  late bool _shared = _e?.flag(FinField.shared) ?? true;
  late bool _archived = _e?.flag(FinField.archived) ?? false;
  late String? _member = _e?.memberId;

  bool get _valid =>
      _name.text.trim().isNotEmpty &&
      (MoneyField.read(_limit) ?? 0) > 0 &&
      (_period != BudgetPeriod.custom || (_start != null && _end != null && !_end!.isBefore(_start!)));

  @override
  void dispose() {
    _name.dispose();
    _limit.dispose();
    super.dispose();
  }

  void _applyTemplate((String, String, List<String>) t) {
    setState(() {
      _name.text = budgetTemplateLabel(context, t.$1);
      _kind = t.$2;
      _cats = t.$3.toSet();
    });
  }

  Future<void> _save() async {
    final fields = <String, Object?>{
      FinField.period: _period,
      FinField.bkind: _kind,
      FinField.categories: _cats.toList(),
      FinField.start: _start == null ? null : dueKey(_start!),
      FinField.end: _end == null ? null : dueKey(_end!),
      FinField.rollover: _rollover ? true : null,
      FinField.shared: _shared ? true : false,
      FinField.archived: _archived ? true : null,
    };
    final n = ref.read(trackerNotifierProvider.notifier);
    final e = _e;
    if (e == null) {
      await n.create(
        kind: TrackerKind.financeBudget,
        title: _name.text,
        amount: MoneyField.read(_limit),
        memberId: _shared ? null : _member,
        fields: fields,
        isPrivate: true,
      );
    } else {
      await n.save(
        e.copyWith(title: _name.text.trim(), amount: MoneyField.read(_limit), memberId: _shared ? null : _member)
            .withFields(fields),
      );
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final settings = ref.watch(financeSettingsProvider);
    final used = {
      for (final t in ref.watch(financeTxnsProvider))
        if (txnType(t) == TxnType.expense) ?t.str(FinField.category),
    };
    final allCats = {...expenseCategories, ...[for (final c in settings.categories) if (!c.income) c.key], ...used, ..._cats};
    return ListenableBuilder(
      listenable: Listenable.merge([_name, _limit]),
      builder: (context, _) => TrackerEditorScaffold(
        title: _e == null ? l10n.finNewBudget : l10n.finEditBudget,
        canSave: _valid,
        onSave: _save,
        scrollController: widget.scroll,
        children: [
          if (_e == null) ...[
            TrackerLabel(tr(context, 'Start from a template', 'Empezar con una plantilla')),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final t in budgetTemplates)
                  PrismChip(label: budgetTemplateLabel(context, t.$1), selected: false, onTap: () => _applyTemplate(t)),
              ],
            ),
            const SizedBox(height: 12),
          ],
          PrismTextField(controller: _name, labelText: tr(context, 'Budget name', 'Nombre del presupuesto')),
          const SizedBox(height: 12),
          MoneyField(controller: _limit, label: tr(context, 'Limit per period', 'Límite por periodo')),
          TrackerLabel(tr(context, 'Period', 'Periodo')),
          _chips<String>(BudgetPeriod.all, _period, (p) => budgetPeriodLabel(context, p), (p) => setState(() => _period = p)),
          if (_period == BudgetPeriod.custom || _period == BudgetPeriod.once) ...[
            const SizedBox(height: 8),
            _dateButton(context, _start, tr(context, 'Start date', 'Fecha de inicio'), (d) => setState(() => _start = d)),
            const SizedBox(height: 6),
            _dateButton(context, _end, tr(context, 'End date', 'Fecha de fin'), (d) => setState(() => _end = d)),
          ],
          TrackerLabel(tr(context, 'Kind', 'Tipo')),
          _chips<String>(BudgetKind.all, _kind, (k) => budgetKindLabel(context, k), (k) => setState(() => _kind = k)),
          TrackerLabel(tr(context, 'Categories it tracks', 'Categorías que sigue')),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final c in allCats)
                PrismChip(
                  label: finCategoryLabel(l10n, c, settings: settings),
                  selected: _cats.contains(c),
                  avatar: Icon(finCategoryIcon(c, settings: settings), size: 14),
                  onTap: () => setState(() => _cats.contains(c) ? _cats.remove(c) : _cats.add(c)),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              _cats.isEmpty
                  ? (_kind == BudgetKind.general
                      ? tr(context, 'No categories: tracks all spending.', 'Sin categorías: sigue todo el gasto.')
                      : tr(context, 'No categories: only transactions you link to this budget count.',
                          'Sin categorías: solo cuentan los movimientos que vincules.'))
                  : tr(context, 'Transactions linked to this budget always count.', 'Los movimientos vinculados siempre cuentan.'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          PrismSwitchRow(
            title: tr(context, 'Roll over leftovers', 'Acumular lo sobrante'),
            subtitle: tr(context, 'Unspent (or overspent) money carries into the next period.',
                'Lo no gastado (o excedido) pasa al siguiente periodo.'),
            value: _rollover,
            onChanged: (v) => setState(() => _rollover = v),
          ),
          PrismSwitchRow(
            title: tr(context, 'Shared budget', 'Presupuesto compartido'),
            value: _shared,
            onChanged: (v) => setState(() => _shared = v),
          ),
          if (!_shared)
            TrackerMemberPicker(
              label: tr(context, 'Whose budget', 'De quién es'),
              value: _member,
              onChanged: (v) => setState(() => _member = v),
            ),
          if (_e != null)
            PrismSwitchRow(
              title: tr(context, 'Archived', 'Archivado'),
              value: _archived,
              onChanged: (v) => setState(() => _archived = v),
            ),
          _deleteButton(context, ref, _e, l10n.finDeleteBudget),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Savings goal
// ---------------------------------------------------------------------------

Future<void> showGoalEditor(BuildContext context, {TrackerRecord? editing}) =>
    _sheet(context, (s) => GoalEditorSheet(editing: editing, scroll: s));

class GoalEditorSheet extends ConsumerStatefulWidget {
  const GoalEditorSheet({super.key, this.editing, this.scroll});

  final TrackerRecord? editing;
  final ScrollController? scroll;

  @override
  ConsumerState<GoalEditorSheet> createState() => _GoalEditorState();
}

class _GoalEditorState extends ConsumerState<GoalEditorSheet> {
  late final TrackerRecord? _e = widget.editing;
  late final _name = TextEditingController(text: _e?.title ?? '');
  late final _target = TextEditingController(text: _centsText(_e?.amount));
  late final _saved = TextEditingController(text: _centsText(_e?.integer(FinField.saved)));
  late final _monthly = TextEditingController(text: _centsText(_e?.integer(FinField.monthly)));
  late final _desc = TextEditingController(text: _e?.body ?? '');
  late int _color = _e?.integer(FinField.color) ?? trackerPalette[2];
  late DateTime? _deadline = _e?.occurredAt;
  late String? _member = _e?.memberId;
  late String? _account = _e?.str(FinField.account);
  late String? _cover = _e?.str(FinField.cover);
  late String _priority = _e?.str(FinField.priority) ?? 'medium';
  late String _style = _e?.str(FinField.style) ?? 'bar';
  late bool _shared = _e?.flag(FinField.shared) ?? (_e?.memberId == null);
  late Set<String> _contributors = {...?_e?.strings(FinField.members)};
  late bool _archived = _e?.flag(FinField.archived) ?? false;

  bool get _valid => _name.text.trim().isNotEmpty && (MoneyField.read(_target) ?? 0) > 0;

  @override
  void dispose() {
    for (final c in [_name, _target, _saved, _monthly, _desc]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final monthly = MoneyField.read(_monthly);
    final fields = <String, Object?>{
      FinField.saved: MoneyField.read(_saved) ?? 0,
      FinField.color: _color,
      FinField.monthly: monthly == null || monthly <= 0 ? null : monthly,
      FinField.account: _account,
      FinField.cover: _cover,
      FinField.priority: _priority,
      FinField.style: _style,
      FinField.shared: _shared ? true : null,
      FinField.members: _contributors.isEmpty ? null : _contributors.toList(),
      FinField.archived: _archived ? true : null,
    };
    final n = ref.read(trackerNotifierProvider.notifier);
    final e = _e;
    if (e == null) {
      await n.create(
        kind: TrackerKind.financeGoal,
        title: _name.text,
        body: _desc.text,
        amount: MoneyField.read(_target),
        occurredAt: _deadline,
        memberId: _shared ? null : _member,
        fields: fields,
        isPrivate: true,
      );
    } else {
      await n.save(
        e
            .copyWith(
              title: _name.text.trim(),
              body: _desc.text,
              amount: MoneyField.read(_target),
              occurredAt: _deadline,
              memberId: _shared ? null : _member,
            )
            .withFields(fields)
            .copyWith(occurredAt: _deadline),
      );
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final accounts = [for (final a in ref.watch(financeAccountsProvider)) if (!isArchived(a)) a];
    return ListenableBuilder(
      listenable: Listenable.merge([_name, _target]),
      builder: (context, _) => TrackerEditorScaffold(
        title: _e == null ? l10n.finNewGoal : l10n.finEditGoal,
        canSave: _valid,
        onSave: _save,
        scrollController: widget.scroll,
        children: [
          PrismTextField(controller: _name, labelText: l10n.finGoalName),
          const SizedBox(height: 12),
          PrismTextField(controller: _desc, labelText: l10n.finDescription, maxLines: 3),
          const SizedBox(height: 12),
          MoneyField(controller: _target, label: l10n.finGoalTarget),
          const SizedBox(height: 12),
          MoneyField(
            controller: _saved,
            label: l10n.finGoalSaved,
            allowZero: true,
            helper: tr(context, 'Starting amount. Contributions you log are added on top.',
                'Cantidad inicial. Los aportes que registres se suman.'),
          ),
          const SizedBox(height: 12),
          MoneyField(
            controller: _monthly,
            label: tr(context, 'Planned monthly contribution (optional)', 'Aporte mensual previsto (opcional)'),
            allowZero: true,
          ),
          TrackerLabel(l10n.finGoalDeadline),
          _dateButton(context, _deadline, l10n.finNoDeadline, (d) => setState(() => _deadline = d)),
          _ImageRow(value: _cover, label: tr(context, 'Cover image', 'Portada'), onChanged: (v) => setState(() => _cover = v)),
          TrackerLabel(tr(context, 'Linked account', 'Cuenta vinculada')),
          _recordPicker(context, accounts, _account, (a) => setState(() => _account = a), noneLabel: l10n.finNoAccount),
          TrackerLabel(tr(context, 'Priority', 'Prioridad')),
          _chips<String>(const ['high', 'medium', 'low'], _priority, (p) => switch (p) {
                'high' => tr(context, 'High', 'Alta'),
                'low' => tr(context, 'Low', 'Baja'),
                _ => tr(context, 'Medium', 'Media'),
              }, (p) => setState(() => _priority = p)),
          TrackerLabel(tr(context, 'Progress style', 'Estilo de progreso')),
          _chips<String>(const ['bar', 'ring', 'steps'], _style, (p) => switch (p) {
                'ring' => tr(context, 'Ring', 'Anillo'),
                'steps' => tr(context, 'Milestones', 'Hitos'),
                _ => tr(context, 'Bar', 'Barra'),
              }, (p) => setState(() => _style = p)),
          TrackerLabel(l10n.finColor),
          ColorChoiceRow(value: _color, onChanged: (c) => setState(() => _color = c), colors: trackerPalette),
          PrismSwitchRow(
            title: tr(context, 'Shared goal', 'Meta compartida'),
            value: _shared,
            onChanged: (v) => setState(() => _shared = v),
          ),
          if (!_shared)
            TrackerMemberPicker(label: l10n.finWhoseGoal, value: _member, onChanged: (v) => setState(() => _member = v))
          else ...[
            TrackerLabel(tr(context, 'Contributors (optional)', 'Participantes (opcional)')),
            FinMemberMultiPicker(selected: _contributors, onChanged: (s) => setState(() => _contributors = s)),
          ],
          if (_e != null)
            PrismSwitchRow(title: tr(context, 'Archived', 'Archivada'), value: _archived, onChanged: (v) => setState(() => _archived = v)),
          _deleteButton(context, ref, _e, l10n.finDeleteGoal),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Recurring: bills, subscriptions, income
// ---------------------------------------------------------------------------

Future<void> showRecurringEditor(
  BuildContext context, {
  TrackerRecord? editing,
  String kind = RecurKind.bill,
}) => _sheet(context, (s) => RecurringEditorSheet(editing: editing, scroll: s, kind: kind));

class RecurringEditorSheet extends ConsumerStatefulWidget {
  const RecurringEditorSheet({super.key, this.editing, this.scroll, this.kind = RecurKind.bill});

  final TrackerRecord? editing;
  final ScrollController? scroll;
  final String kind;

  @override
  ConsumerState<RecurringEditorSheet> createState() => _RecurringEditorState();
}

class _AllocRow {
  _AllocRow(String label, int percent, this.goalId)
    : label = TextEditingController(text: label),
      percent = TextEditingController(text: percent == 0 ? '' : '$percent');
  final TextEditingController label;
  final TextEditingController percent;
  String? goalId;
}

class _RecurringEditorState extends ConsumerState<RecurringEditorSheet> {
  late final TrackerRecord? _e = widget.editing;
  late String _kind = _e == null ? widget.kind : recurKind(_e);
  late final _name = TextEditingController(text: _e?.title ?? '');
  late final _amount = TextEditingController(text: _centsText(_e?.amount));
  late final _cancelNote = TextEditingController(text: _e?.str(FinField.cancelNote) ?? '');
  late final _note = TextEditingController(text: _e?.body ?? '');
  late String? _category = _e?.str(FinField.category);
  late String? _account = _e?.str(FinField.account);
  late String _interval = _e?.str(FinField.interval) ?? RecurInterval.monthly;
  late DateTime _next = _e?.occurredAt ?? DateTime.now();
  late bool _auto = _e?.flag(FinField.autoAdd) ?? false;
  late bool _variable = _e?.flag(FinField.variable) ?? false;
  late bool _shared = _e?.flag(FinField.shared) ?? false;
  late String _status = _e == null ? RecurStatus.active : recurStatus(_e);
  late DateTime? _trial = _e == null ? null : trialEnd(_e);
  late int _remind = _e?.integer(FinField.remindDays) ?? 2;
  late String _source = _e?.str(FinField.source) ?? 'employment';
  late String? _member = _e?.memberId;
  late final List<_AllocRow> _alloc = [
    if (_e != null)
      for (final a in incomeAllocations(_e)) _AllocRow(a.label, a.percent, a.goalId),
  ];

  int get _allocTotal => _alloc.fold(0, (s, a) => s + (int.tryParse(a.percent.text) ?? 0));

  bool get _valid =>
      _name.text.trim().isNotEmpty && (MoneyField.read(_amount) ?? 0) > 0 && _allocTotal <= 100;

  @override
  void dispose() {
    for (final c in [_name, _amount, _cancelNote, _note]) {
      c.dispose();
    }
    for (final a in _alloc) {
      a.label.dispose();
      a.percent.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final income = _kind == RecurKind.income;
    final fields = <String, Object?>{
      FinField.rkind: _kind,
      FinField.type: income ? TxnType.income : TxnType.expense,
      FinField.category: _category ??
          (income ? 'salary' : (_kind == RecurKind.subscription ? 'subscriptions' : 'utilities')),
      FinField.account: _account,
      FinField.interval: _interval,
      FinField.autoAdd: _auto ? true : null,
      FinField.variable: _variable && _kind == RecurKind.bill ? true : null,
      FinField.shared: _shared ? true : null,
      FinField.status: _status == RecurStatus.active ? null : _status,
      FinField.trialEnd: _kind == RecurKind.subscription && _trial != null ? dueKey(_trial!) : null,
      FinField.remindDays: _remind,
      FinField.cancelNote: _cancelNote.text.trim().isEmpty ? null : _cancelNote.text.trim(),
      FinField.source: income ? _source : null,
      FinField.allocation: income && _alloc.isNotEmpty
          ? [
              for (final a in _alloc)
                if (a.label.text.trim().isNotEmpty && (int.tryParse(a.percent.text) ?? 0) > 0)
                  IncomeAllocation(a.label.text.trim(), int.parse(a.percent.text), goalId: a.goalId).toJson(),
            ]
          : null,
    };
    final n = ref.read(trackerNotifierProvider.notifier);
    final e = _e;
    if (e == null) {
      await n.create(
        kind: TrackerKind.financeRecurring,
        title: _name.text,
        body: _note.text,
        amount: MoneyField.read(_amount),
        occurredAt: _next,
        memberId: _member,
        fields: fields,
        isPrivate: true,
      );
    } else {
      await n.save(
        e
            .copyWith(
              title: _name.text.trim(),
              body: _note.text,
              amount: MoneyField.read(_amount),
              occurredAt: _next,
              memberId: _member,
            )
            .withFields(fields),
      );
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final income = _kind == RecurKind.income;
    final accounts = [for (final a in ref.watch(financeAccountsProvider)) if (!isArchived(a) || a.id == _account) a];
    final goals = [for (final g in ref.watch(financeGoalsProvider)) if (!isArchived(g)) g];
    final used = {
      for (final t in ref.watch(financeTxnsProvider))
        if ((txnType(t) == TxnType.income) == income) ?t.str(FinField.category),
    }.toList()..sort();
    final base = ref.watch(financeCurrencyProvider).value ?? 'USD';
    return ListenableBuilder(
      listenable: Listenable.merge([_name, _amount, for (final a in _alloc) a.percent]),
      builder: (context, _) => TrackerEditorScaffold(
        title: _e == null ? l10n.finNewRecurring : l10n.finEditRecurring,
        canSave: _valid,
        onSave: _save,
        scrollController: widget.scroll,
        children: [
          PrismSegmentedControl<String>(
            segments: [
              PrismSegment(value: RecurKind.bill, label: tr(context, 'Bill', 'Factura')),
              PrismSegment(value: RecurKind.subscription, label: tr(context, 'Subscription', 'Suscripción')),
              PrismSegment(value: RecurKind.income, label: l10n.finIncome),
            ],
            selected: _kind,
            onChanged: (k) => setState(() {
              _kind = k;
              _category = null;
            }),
          ),
          const SizedBox(height: 12),
          PrismTextField(controller: _name, labelText: l10n.finRecurringName),
          const SizedBox(height: 12),
          MoneyField(
            controller: _amount,
            label: _variable ? tr(context, 'Typical amount (estimate)', 'Importe habitual (estimado)') : l10n.finAmount,
          ),
          if (_kind == RecurKind.bill)
            PrismSwitchRow(
              title: tr(context, 'Amount varies', 'El importe varía'),
              subtitle: tr(context, 'You enter the real amount each time you pay.', 'Introduces el importe real al pagar.'),
              value: _variable,
              onChanged: (v) => setState(() => _variable = v),
            ),
          if (income) ...[
            TrackerLabel(tr(context, 'Source', 'Origen')),
            _chips<String>(incomeSources, _source, (s) => incomeSourceLabel(context, s), (s) => setState(() => _source = s)),
          ],
          TrackerLabel(l10n.finRepeats),
          _chips<String>(RecurInterval.all, _interval, (i) => financeIntervalLabel(l10n, i), (i) => setState(() => _interval = i)),
          TrackerLabel(income ? tr(context, 'Next expected date', 'Próxima fecha prevista') : l10n.finNextDue),
          _dateButton(context, _next, '', (d) => setState(() => _next = d ?? _next), clearable: false),
          if (_kind == RecurKind.subscription) ...[
            TrackerLabel(tr(context, 'Free trial ends', 'Fin de la prueba gratuita')),
            _dateButton(context, _trial, tr(context, 'No trial', 'Sin prueba'), (d) => setState(() => _trial = d)),
          ],
          TrackerLabel(l10n.finCategory),
          _categoryPicker(context, ref, income: income, used: used, selected: _category, onSelected: (c) => setState(() => _category = c)),
          TrackerLabel(l10n.finAccount),
          _recordPicker(context, accounts, _account, (a) => setState(() => _account = a), noneLabel: l10n.finNoAccount),
          if (!income) ...[
            TrackerLabel(tr(context, 'Remind me', 'Recordarme')),
            _chips<int>(const [-1, 0, 1, 2, 3, 7], _remind, (d) => switch (d) {
                  -1 => tr(context, 'Never', 'Nunca'),
                  0 => tr(context, 'On the day', 'El mismo día'),
                  1 => tr(context, '1 day before', '1 día antes'),
                  _ => tr(context, '$d days before', '$d días antes'),
                }, (d) => setState(() => _remind = d)),
          ],
          PrismSwitchRow(title: l10n.finAutoAdd, subtitle: l10n.finAutoAddHelp, value: _auto, onChanged: (v) => setState(() => _auto = v)),
          if (_kind != RecurKind.income || _e != null) ...[
            TrackerLabel(tr(context, 'Status', 'Estado')),
            _chips<String>(const [RecurStatus.active, RecurStatus.paused, RecurStatus.cancelled], _status,
                (s) => recurStatusLabel(context, s), (s) => setState(() => _status = s)),
            if (_status == RecurStatus.cancelled) ...[
              const SizedBox(height: 8),
              PrismTextField(controller: _cancelNote, labelText: tr(context, 'Cancellation notes', 'Notas de cancelación'), maxLines: 2),
            ],
          ],
          if (income) ...[
            TrackerLabel(
              tr(context, 'Plan this paycheck', 'Planificar este ingreso'),
              trailing: PrismIconButton(
                icon: AppIcons.add,
                size: 36,
                tooltip: tr(context, 'Add allocation', 'Añadir reparto'),
                onPressed: () => setState(() => _alloc.add(_AllocRow('', 0, null))),
              ),
            ),
            for (final a in _alloc)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: PrismSurface(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(flex: 3, child: PrismTextField(controller: a.label, labelText: tr(context, 'For', 'Para'))),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 2,
                            child: PrismTextField(
                              controller: a.percent,
                              labelText: '%',
                              keyboardType: TextInputType.number,
                            ),
                          ),
                          PrismIconButton(
                            icon: AppIcons.delete,
                            tooltip: tr(context, 'Remove', 'Quitar'),
                            onPressed: () => setState(() => _alloc.remove(a)),
                          ),
                        ],
                      ),
                      if (goals.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        _recordPicker(context, goals, a.goalId, (g) => setState(() => a.goalId = g),
                            noneLabel: tr(context, 'No goal', 'Sin meta')),
                      ],
                    ],
                  ),
                ),
              ),
            if (_alloc.isNotEmpty)
              Text(
                _allocTotal > 100
                    ? tr(context, 'Allocations add up to more than 100%.', 'El reparto supera el 100%.')
                    : tr(
                        context,
                        '$_allocTotal% planned · ${formatMoneyCents(((MoneyField.read(_amount) ?? 0) * (100 - _allocTotal) / 100).round(), base)} left unplanned',
                        '$_allocTotal% planificado · ${formatMoneyCents(((MoneyField.read(_amount) ?? 0) * (100 - _allocTotal) / 100).round(), base)} sin planificar',
                      ),
              ),
          ],
          PrismSwitchRow(title: tr(context, 'Shared', 'Compartido'), value: _shared, onChanged: (v) => setState(() => _shared = v)),
          TrackerMemberPicker(
            label: tr(context, 'Responsible alter (optional)', 'Alter responsable (opcional)'),
            value: _member,
            onChanged: (v) => setState(() => _member = v),
          ),
          const SizedBox(height: 12),
          PrismTextField(controller: _note, labelText: l10n.finNote, maxLines: 3),
          _deleteButton(context, ref, _e, l10n.finDeleteRecurring,
              message: tr(context, 'Past payments stay in your transactions.', 'Los pagos anteriores siguen en tus movimientos.')),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Wishlist item
// ---------------------------------------------------------------------------

Future<void> showWishEditor(BuildContext context, {TrackerRecord? editing}) =>
    _sheet(context, (s) => WishEditorSheet(editing: editing, scroll: s));

class WishEditorSheet extends ConsumerStatefulWidget {
  const WishEditorSheet({super.key, this.editing, this.scroll});

  final TrackerRecord? editing;
  final ScrollController? scroll;

  @override
  ConsumerState<WishEditorSheet> createState() => _WishEditorState();
}

class _WishEditorState extends ConsumerState<WishEditorSheet> {
  late final TrackerRecord? _e = widget.editing;
  late final _name = TextEditingController(text: _e?.title ?? '');
  late final _price = TextEditingController(text: _centsText(_e?.amount));
  late final _store = TextEditingController(text: _e?.str(FinField.store) ?? '');
  late final _link = TextEditingController(text: _e?.str(FinField.link) ?? '');
  late final _note = TextEditingController(text: _e?.body ?? '');
  late String? _image = _e?.str(FinField.image);
  late String _priority = _e?.str(FinField.priority) ?? 'medium';
  late String? _category = _e?.str(FinField.category);
  late String _status = _e?.str(FinField.status) ?? WishStatus.wanted;
  late String? _goal = _e?.str(FinField.goal);
  late DateTime? _target = _e?.occurredAt;
  late String? _member = _e?.memberId;
  late bool _shared = _e?.flag(FinField.shared) ?? false;

  bool get _valid => _name.text.trim().isNotEmpty && (_price.text.trim().isEmpty || MoneyField.read(_price) != null);

  @override
  void dispose() {
    for (final c in [_name, _price, _store, _link, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final price = MoneyField.read(_price);
    final history = _e == null ? <(DateTime, int)>[] : wishPrices(_e).toList();
    if (price != null && (history.isEmpty || history.last.$2 != price)) {
      history.add((DateTime.now(), price));
    }
    final fields = <String, Object?>{
      FinField.image: _image,
      FinField.store: _store.text.trim().isEmpty ? null : _store.text.trim(),
      FinField.link: _link.text.trim().isEmpty ? null : _link.text.trim(),
      FinField.priority: _priority,
      FinField.category: _category,
      FinField.status: _status,
      FinField.goal: _goal,
      FinField.shared: _shared ? true : null,
      FinField.prices: [for (final h in history) {'d': h.$1.toIso8601String(), 'c': h.$2}],
    };
    final n = ref.read(trackerNotifierProvider.notifier);
    final e = _e;
    if (e == null) {
      await n.create(
        kind: TrackerKind.financeWish,
        title: _name.text,
        body: _note.text,
        amount: price,
        occurredAt: _target,
        memberId: _shared ? null : _member,
        fields: fields,
        sortOrder: ref.read(financeWishesProvider).length,
        isPrivate: true,
      );
    } else {
      await n.save(
        e
            .copyWith(title: _name.text.trim(), body: _note.text, amount: price, memberId: _shared ? null : _member)
            .withFields(fields)
            .copyWith(occurredAt: _target),
      );
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final goals = [for (final g in ref.watch(financeGoalsProvider)) if (!isArchived(g)) g];
    final used = {for (final w in ref.watch(financeWishesProvider)) ?w.str(FinField.category)}.toList();
    return ListenableBuilder(
      listenable: Listenable.merge([_name, _price]),
      builder: (context, _) => TrackerEditorScaffold(
        title: _e == null ? tr(context, 'New wishlist item', 'Nuevo deseo') : tr(context, 'Edit wishlist item', 'Editar deseo'),
        canSave: _valid,
        onSave: _save,
        scrollController: widget.scroll,
        children: [
          PrismTextField(controller: _name, labelText: tr(context, 'Item', 'Artículo'), autofocus: _e == null),
          const SizedBox(height: 12),
          MoneyField(
            controller: _price,
            label: tr(context, 'Price', 'Precio'),
            helper: tr(context, 'Changing the price adds an entry to its price history.', 'Cambiar el precio lo añade al historial.'),
          ),
          const SizedBox(height: 12),
          PrismTextField(controller: _store, labelText: tr(context, 'Store', 'Tienda')),
          const SizedBox(height: 12),
          PrismTextField(controller: _link, labelText: tr(context, 'Link', 'Enlace'), keyboardType: TextInputType.url),
          _ImageRow(value: _image, label: tr(context, 'Picture', 'Imagen'), spec: PrismCropSpec.square, onChanged: (v) => setState(() => _image = v)),
          TrackerLabel(tr(context, 'Priority', 'Prioridad')),
          _chips<String>(const ['high', 'medium', 'low'], _priority, (p) => switch (p) {
                'high' => tr(context, 'High', 'Alta'),
                'low' => tr(context, 'Low', 'Baja'),
                _ => tr(context, 'Medium', 'Media'),
              }, (p) => setState(() => _priority = p)),
          TrackerLabel(tr(context, 'Status', 'Estado')),
          _chips<String>(WishStatus.all, _status, (s) => wishStatusLabel(context, s), (s) => setState(() => _status = s)),
          TrackerLabel(l10n.finCategory),
          _categoryPicker(context, ref, income: false, used: used, selected: _category, onSelected: (c) => setState(() => _category = c)),
          if (goals.isNotEmpty) ...[
            TrackerLabel(tr(context, 'Saving towards', 'Ahorrando para')),
            _recordPicker(context, goals, _goal, (g) => setState(() => _goal = g), noneLabel: tr(context, 'No goal', 'Sin meta')),
          ],
          TrackerLabel(tr(context, 'Target date', 'Fecha objetivo')),
          _dateButton(context, _target, l10n.finNoDeadline, (d) => setState(() => _target = d)),
          PrismSwitchRow(title: tr(context, 'Shared wish', 'Deseo compartido'), value: _shared, onChanged: (v) => setState(() => _shared = v)),
          if (!_shared)
            TrackerMemberPicker(label: tr(context, 'Whose wish', 'De quién es'), value: _member, onChanged: (v) => setState(() => _member = v)),
          const SizedBox(height: 12),
          PrismTextField(controller: _note, labelText: l10n.finNote, maxLines: 3),
          _deleteButton(context, ref, _e, tr(context, 'Delete this item?', '¿Eliminar este deseo?')),
        ],
      ),
    );
  }
}
