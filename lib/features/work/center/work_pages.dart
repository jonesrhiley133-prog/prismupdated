import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:intl/intl.dart';

import 'package:prism_plurality/domain/models/calendar_event.dart';
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/calendar/providers/calendar_providers.dart';
import 'package:prism_plurality/features/finance/providers/finance_providers.dart';
import 'package:prism_plurality/features/finance/utils/finance.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/school/hub/school_model.dart';
import 'package:prism_plurality/features/voice/voice_engine.dart';
import 'package:prism_plurality/features/work/center/work_calc.dart';
import 'package:prism_plurality/features/work/center/work_data.dart';
import 'package:prism_plurality/features/work/center/work_export.dart';
import 'package:prism_plurality/features/work/center/work_paydays.dart';
import 'package:prism_plurality/features/work/center/work_sheets.dart';
import 'package:prism_plurality/features/work/center/work_tax.dart';
import 'package:prism_plurality/features/work/center/work_widgets.dart';
import 'package:prism_plurality/features/work/providers/work_providers.dart';
import 'package:prism_plurality/features/work/utils/money.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

// ═════════════════════════════ Paychecks ═════════════════════════════

String paycheckStatusLabel(BuildContext context, String s) => switch (s) {
  'upcoming' => tr(context, 'Upcoming', 'Próxima'),
  'estimated' => tr(context, 'Estimated', 'Estimada'),
  'awaiting' => tr(context, 'Awaiting', 'Pendiente'),
  'received' => tr(context, 'Received', 'Recibida'),
  'partial' => tr(context, 'Partly received', 'Recibida en parte'),
  'review' => tr(context, 'Needs a look', 'Revisar'),
  _ => s,
};

class WorkPaychecksPage extends ConsumerWidget {
  const WorkPaychecksPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final jobs = ref.watch(jobProfilesProvider).where((j) => !j.job.isArchived).toList();
    final jobId = ref.watch(workJobFilterProvider);
    final inputs = ref.watch(workInputsProvider);
    final checks = ref.watch(paychecksProvider).where((c) => jobId == null || c.jobId == jobId).toList()
      ..sort((a, b) => b.periodStart.compareTo(a.periodStart));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const WorkPaydaysCard(),
        const SizedBox(height: 12),
        for (final j in jobs.where((j) => jobId == null || j.id == jobId)) ...[
          Builder(
            builder: (context) {
              final pp = payPeriodFor(j.paySchedule, now);
              final sum = inputs.summary(pp.start, pp.end, now, jobId: j.id);
              final recorded = checks.any((c) => c.jobId == j.id && c.periodStart == pp.start);
              return WorkPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        WorkJobLogo(profile: j, size: 40, radius: 10),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                j.name,
                                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                              ),
                              Text(
                                '${payScheduleLabel(context, j.paySchedule.type)} · ${tr(context, 'current period', 'periodo actual')} ${workRangeLabel(pp.start, pp.end)}',
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: WorkStatTile(
                            stacked: true,
                            icon: Icons.check,
                            label: tr(context, 'Worked so far', 'Trabajado'),
                            value: workMoney(sum.worked.cents, j.job.currencyCode),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: WorkStatTile(
                            stacked: true,
                            icon: Icons.auto_graph,
                            label: tr(context, 'With schedule', 'Con horario'),
                            value: workMoney(sum.projected.cents, j.job.currencyCode),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: WorkStatTile(
                            stacked: true,
                            icon: Icons.event,
                            label: tr(context, 'Est. payday', 'Cobro est.'),
                            value: DateFormat.MMMd().format(pp.payday),
                          ),
                        ),
                      ],
                    ),
                    if (j.paySchedule.anchor == null &&
                        (j.paySchedule.type == 'weekly' ||
                            j.paySchedule.type == 'biweekly' ||
                            j.paySchedule.type == 'custom'))
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          tr(
                            context,
                            'Set when a pay period starts in the job settings for exact dates.',
                            'Indica el inicio de un periodo en el trabajo para fechas exactas.',
                          ),
                          style: theme.textTheme.labelSmall,
                        ),
                      ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            tr(
                              context,
                              'Estimated gross; predicted pay never changes your Finance balance.',
                              'Bruto estimado; lo previsto no cambia tu saldo en Finanzas.',
                            ),
                            style: theme.textTheme.labelSmall,
                          ),
                        ),
                        if (!recorded)
                          PrismButton(
                            label: tr(context, 'Record', 'Registrar'),
                            density: PrismControlDensity.compact,
                            onPressed: () => showPaycheckEditor(
                              context,
                              job: j,
                              period: pp,
                              estimateCents: sum.projected.cents,
                              hoursSec: sum.projected.seconds,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 12),
        ],
        Row(
          children: [
            Expanded(
              child: WorkSectionHeader(
                icon: Icons.receipt_long_outlined,
                title: tr(context, 'Paychecks', 'Nóminas'),
              ),
            ),
            WorkCircleButton(
              icon: Icons.add,
              tooltip: tr(context, 'Add paycheck', 'Añadir nómina'),
              onPressed: () => showPaycheckEditor(context),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (checks.isEmpty)
          WorkPanel(
            child: Text(
              tr(context, 'No paychecks recorded yet.', 'Aún no hay nóminas.'),
              textAlign: TextAlign.center,
            ),
          ),
        for (final c in checks) _PaycheckTile(check: c),
      ],
    );
  }
}

class _PaycheckTile extends ConsumerWidget {
  const _PaycheckTile({required this.check});
  final Paycheck check;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final c = check;
    final job = ref.watch(jobProfileByIdProvider)[c.jobId];
    final cur = job?.job.currencyCode ?? ref.watch(workSettingsProvider).currency;
    final logged = ref
        .watch(workInputsProvider)
        .summary(c.periodStart, addDays(c.periodEnd, 1), DateTime.now(), jobId: c.jobId)
        .worked;
    final diff = c.grossCents == null ? null : c.grossCents! - logged.cents;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: WorkPanel(
        onTap: () => showPaycheckEditor(context, editing: c),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                WorkJobLogo(profile: job, size: 36, radius: 9),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        workRangeLabel(c.periodStart, addDays(c.periodEnd, 1)),
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        [
                          job?.name ?? '—',
                          if (c.actual != null)
                            tr(
                              context,
                              'paid ${DateFormat.MMMd().format(c.actual!)}',
                              'cobrada ${DateFormat.MMMd().format(c.actual!)}',
                            ),
                          if (c.actual == null && c.expected != null)
                            tr(
                              context,
                              'expected ${DateFormat.MMMd().format(c.expected!)}',
                              'prevista ${DateFormat.MMMd().format(c.expected!)}',
                            ),
                        ].join(' · '),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      workMoney(c.netCents ?? c.grossCents ?? 0, cur),
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    WorkStatusChip(
                      label: paycheckStatusLabel(context, c.status),
                      color: c.status == 'received' ? workActiveGreen : theme.colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ],
            ),
            if (diff != null && logged.seconds > 0) ...[
              const SizedBox(height: 8),
              WorkInset(
                padding: const EdgeInsets.all(10),
                child: Text(
                  diff.abs() < 100
                      ? tr(
                          context,
                          'Matches your logged estimate (${workMoney(logged.cents, cur)}).',
                          'Coincide con tu estimación (${workMoney(logged.cents, cur)}).',
                        )
                      : tr(
                          context,
                          'Logged estimate ${workMoney(logged.cents, cur)} · payslip gross ${workMoney(c.grossCents!, cur)} (${diff > 0 ? '+' : '−'}${workMoney(diff.abs(), cur)}). Rounding, timing, unlogged shifts or pay rules can explain gaps; your employer can clarify anything unclear.',
                          'Estimación ${workMoney(logged.cents, cur)} · bruto ${workMoney(c.grossCents!, cur)}. Redondeos, fechas o turnos sin registrar pueden explicar diferencias.',
                        ),
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ],
            if (c.financeTxId != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  children: [
                    Icon(Icons.account_balance_wallet_outlined, size: 14, color: theme.colorScheme.primary),
                    const SizedBox(width: 4),
                    Text(
                      tr(context, 'Recorded in Finance', 'Registrada en Finanzas'),
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

Future<void> showPaycheckEditor(
  BuildContext context, {
  Paycheck? editing,
  JobProfile? job,
  PayPeriod? period,
  int? estimateCents,
  int? hoursSec,
}) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _PaycheckEditor(
    editing: editing,
    job: job,
    period: period,
    estimate: estimateCents,
    hours: hoursSec,
    scroll: scroll,
  ),
);

class _PaycheckEditor extends ConsumerStatefulWidget {
  const _PaycheckEditor({
    this.editing,
    this.job,
    this.period,
    this.estimate,
    this.hours,
    required this.scroll,
  });
  final Paycheck? editing;
  final JobProfile? job;
  final PayPeriod? period;
  final int? estimate;
  final int? hours;
  final ScrollController scroll;

  @override
  ConsumerState<_PaycheckEditor> createState() => _PaycheckEditorState();
}

class _PaycheckEditorState extends ConsumerState<_PaycheckEditor> {
  Paycheck? get e => widget.editing;
  late String? _job =
      e?.jobId ??
      widget.job?.id ??
      ref.read(workJobFilterProvider) ??
      ref.read(jobProfilesProvider).firstOrNull?.id;
  late DateTime _ps = e?.periodStart ?? widget.period?.start ?? addDays(dayOf(DateTime.now()), -13);
  late DateTime _pe = e?.periodEnd ?? widget.period?.lastDay ?? dayOf(DateTime.now());
  late DateTime? _expected = e?.expected ?? widget.period?.payday;
  late DateTime? _actual = e?.actual;
  late String _status = e?.status ?? (widget.estimate != null ? 'estimated' : 'received');
  late final _gross = _money(e?.grossCents ?? widget.estimate);
  late final PaycheckTax? _est = e == null && (widget.estimate ?? 0) > 0 ? _estimate(widget.estimate!) : null;
  late final _net = _money(e?.netCents ?? _est?.netCents);
  late final _tax = _money(e?.taxCents ?? _est?.taxCents);
  late final _ded = _money(e?.deductionCents ?? _est?.pretax);
  late final _tips = _money(e?.tipsCents);
  late final _note = TextEditingController(text: e?.note ?? '');
  late String? _stub = e?.stub;

  /// Taxes on [gross] for this job's schedule and the user's state.
  PaycheckTax? _estimate(int gross) {
    final tax = ref.read(workSettingsProvider).taxProfile;
    if (tax.state == null) return null;
    final ps = ref.read(jobProfileByIdProvider)[_job]?.paySchedule ?? const PaySchedule();
    return estimatePaycheckTax(gross, paychecksPerYear(ps.type, customDays: ps.customDays), tax);
  }

  static TextEditingController _money(int? c) =>
      TextEditingController(text: c == null || c == 0 ? '' : (c / 100).toStringAsFixed(2));

  @override
  void dispose() {
    for (final c in [_gross, _net, _tax, _ded, _tips, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save({bool toFinance = false}) async {
    if (_job == null) return;
    final net = parseMoneyToCents(_net.text);
    final fields = <String, Object?>{
      'job': _job,
      'ps': dayKey(_ps),
      'pe': dayKey(_pe),
      'expected': _expected == null ? null : dayKey(_expected!),
      'actual': _actual == null ? null : dayKey(_actual!),
      'gross': parseMoneyToCents(_gross.text),
      'net': net,
      'tax': parseMoneyToCents(_tax.text) ?? 0,
      'ded': parseMoneyToCents(_ded.text) ?? 0,
      'tips': parseMoneyToCents(_tips.text) ?? 0,
      'hours': e?.hoursSeconds ?? widget.hours ?? 0,
      'status': _status,
      'stub': _stub,
    };
    final a = ref.read(workActionsProvider);
    final body = _note.text.trim().isEmpty ? null : _note.text.trim();
    var rec = e == null
        ? await a.create(WorkKind.paycheck, body: body, fields: fields)
        : (e!.record.copyWith(body: body).withFields(fields));
    if (e != null) await a.save(rec);
    // A paid date moves the payday plan forward.
    final job = ref.read(jobProfileByIdProvider)[_job];
    final paid = _actual;
    if (job != null &&
        paid != null &&
        job.paySchedule.periodDays != null &&
        !paid.isAfter(DateTime.now()) &&
        (job.paySchedule.lastPaid == null || paid.isAfter(job.paySchedule.lastPaid!))) {
      await setLastPayday(ref, job, paid);
    }
    if (toFinance) {
      final amount = net ?? parseMoneyToCents(_gross.text);
      final key = 'paycheck:${rec.id}';
      final txns = ref.read(financeTxnsProvider);
      final existing = txns.firstWhereOrNull((t) => t.str(FinField.workJobId) == key);
      if (amount != null && existing == null) {
        final job = ref.read(jobProfileByIdProvider)[_job];
        final tx = await ref
            .read(trackerNotifierProvider.notifier)
            .create(
              kind: TrackerKind.financeTxn,
              title: job?.name ?? 'Paycheck',
              amount: amount,
              occurredAt: _actual ?? DateTime.now(),
              isPrivate: true,
              fields: {
                FinField.type: TxnType.income,
                FinField.category: 'salary',
                FinField.workJobId: key,
                FinField.currency: job?.job.currencyCode,
              },
            );
        rec = rec.withFields({'fin': tx.id});
        await a.save(rec);
      }
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final jobs = ref.watch(jobProfilesProvider);
    final cur = ref.watch(jobProfileByIdProvider)[_job]?.job.currencyCode ?? 'USD';
    final logged = ref
        .watch(workInputsProvider)
        .summary(_ps, addDays(_pe, 1), DateTime.now(), jobId: _job)
        .worked;
    final monthKey = DateFormat('yyyy-MM').format(_ps);
    final monthlyDup = ref
        .watch(financeTxnsProvider)
        .any((t) => t.str(FinField.workJobId) == '$_job:$monthKey');
    Widget date(String label, DateTime? v, ValueChanged<DateTime?> set) => WorkPickerField(
      label: label,
      value: v == null ? '—' : DateFormat.yMMMd().format(v),
      onTap: () async {
        final d = await showPrismDatePicker(context: context, initialDate: v ?? DateTime.now());
        if (d != null) setState(() => set(d));
      },
    );
    return WorkEditorScaffold(
      title: e == null ? tr(context, 'Paycheck', 'Nómina') : tr(context, 'Edit paycheck', 'Editar nómina'),
      scroll: widget.scroll,
      onSave: _save,
      children: [
        WorkFormSection(
          title: tr(context, 'Period', 'Periodo'),
          children: [
            PrismSelect<String>(
              value: _job,
              labelText: tr(context, 'Job', 'Trabajo'),
              items: [for (final j in jobs) PrismSelectItem(value: j.id, label: j.name)],
              onChanged: (v) => setState(() => _job = v),
            ),
            Row(
              children: [
                Expanded(child: date(tr(context, 'From', 'Desde'), _ps, (d) => _ps = d!)),
                const SizedBox(width: 8),
                Expanded(child: date(tr(context, 'To', 'Hasta'), _pe, (d) => _pe = d!)),
              ],
            ),
            Row(
              children: [
                Expanded(child: date(tr(context, 'Expected', 'Prevista'), _expected, (d) => _expected = d)),
                const SizedBox(width: 8),
                Expanded(child: date(tr(context, 'Paid on', 'Cobrada'), _actual, (d) => _actual = d)),
              ],
            ),
            PrismSelect<String>(
              value: _status,
              labelText: tr(context, 'Status', 'Estado'),
              items: [
                for (final s in paycheckStatuses)
                  PrismSelectItem(value: s, label: paycheckStatusLabel(context, s)),
              ],
              onChanged: (v) => setState(() => _status = v ?? _status),
            ),
            Text(
              tr(
                context,
                'Logged in this period: ${fmtDuration(logged.seconds)} · ${workMoney(logged.cents, cur)} estimated gross.',
                'Registrado: ${fmtDuration(logged.seconds)} · ${workMoney(logged.cents, cur)} bruto estimado.',
              ),
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
        WorkFormSection(
          title: tr(context, 'Amounts', 'Importes'),
          children: [
            Row(
              children: [
                Expanded(
                  child: PrismTextField(
                    controller: _gross,
                    labelText: tr(context, 'Gross', 'Bruto'),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: PrismTextField(
                    controller: _net,
                    labelText: tr(context, 'Net (take-home)', 'Neto'),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: PrismTextField(
                    controller: _tax,
                    labelText: tr(context, 'Tax', 'Impuestos'),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: PrismTextField(
                    controller: _ded,
                    labelText: tr(context, 'Deductions', 'Deducciones'),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: PrismTextField(
                    controller: _tips,
                    labelText: tr(context, 'Tips', 'Propinas'),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                ),
              ],
            ),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                PrismChip(
                  avatar: const Icon(Icons.calculate_outlined, size: 16),
                  label: ref.watch(workSettingsProvider).taxProfile.stateTax == null
                      ? tr(context, 'Estimate taxes (choose your state)', 'Estimar impuestos (elige tu estado)')
                      : tr(
                          context,
                          'Estimate ${ref.watch(workSettingsProvider).taxProfile.stateTax!.name} taxes',
                          'Estimar impuestos de ${ref.watch(workSettingsProvider).taxProfile.stateTax!.name}',
                        ),
                  selected: false,
                  onTap: () async {
                    if (ref.read(workSettingsProvider).taxProfile.state == null) {
                      await showWorkTaxSheet(context);
                    }
                    final g = parseMoneyToCents(_gross.text);
                    final est = g == null ? null : _estimate(g);
                    if (est == null) return;
                    setState(() {
                      _tax.text = (est.taxCents / 100).toStringAsFixed(2);
                      _net.text = (est.netCents / 100).toStringAsFixed(2);
                      if (est.pretax > 0) _ded.text = (est.pretax / 100).toStringAsFixed(2);
                    });
                  },
                ),
                PrismChip(
                  avatar: Icon(_stub == null ? Icons.attach_file : Icons.check, size: 16),
                  label: _stub == null
                      ? tr(context, 'Attach pay stub photo', 'Adjuntar foto de la nómina')
                      : tr(context, 'Stub attached (tap to remove)', 'Adjunta (toca para quitar)'),
                  selected: _stub != null,
                  onTap: () async {
                    if (_stub != null) return setState(() => _stub = null);
                    final id = await PrismMedia.pickImage(ref);
                    if (id != null) setState(() => _stub = id);
                  },
                ),
              ],
            ),
            PrismTextField(
              controller: _note,
              minLines: 2,
              maxLines: 4,
              hintText: tr(context, 'Notes', 'Notas'),
            ),
          ],
        ),
        if (e?.financeTxId == null)
          WorkFormSection(
            title: tr(context, 'Finance', 'Finanzas'),
            subtitle: tr(
              context,
              'Adds the net amount as one income transaction. It won’t be added twice.',
              'Añade el neto como un ingreso. No se duplicará.',
            ),
            children: [
              if (monthlyDup)
                Text(
                  tr(
                    context,
                    'This month’s earnings for this job were already recorded from the Finance page, so adding this too would count it twice.',
                    'Las ganancias de este mes ya se registraron desde Finanzas; añadirla las contaría dos veces.',
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error),
                ),
              PrismButton(
                label: tr(context, 'Save and add to Finance', 'Guardar y añadir a Finanzas'),
                icon: Icons.account_balance_wallet_outlined,
                enabled: !(monthlyDup),
                onPressed: () => _save(toFinance: true),
              ),
            ],
          ),
        if (e != null)
          PrismButton(
            label: tr(context, 'Delete paycheck', 'Borrar nómina'),
            icon: Icons.delete_outline,
            tone: PrismButtonTone.destructive,
            onPressed: () async {
              final ok = await PrismDialog.confirm(
                context: context,
                title: tr(context, 'Delete paycheck?', '¿Borrar nómina?'),
                message: tr(
                  context,
                  'A Finance transaction made from it stays in Finance.',
                  'La transacción en Finanzas se conserva.',
                ),
                confirmLabel: tr(context, 'Delete', 'Borrar'),
                destructive: true,
              );
              if (!ok) return;
              await ref.read(workActionsProvider).delete(e!.record);
              if (context.mounted) Navigator.of(context).pop();
            },
          ),
      ],
    );
  }
}

// ═════════════════════════════ Timesheets ═════════════════════════════

class WorkTimesheetsPage extends ConsumerStatefulWidget {
  const WorkTimesheetsPage({super.key});

  @override
  ConsumerState<WorkTimesheetsPage> createState() => _WorkTimesheetsPageState();
}

class _WorkTimesheetsPageState extends ConsumerState<WorkTimesheetsPage> {
  int _offset = 0; // pay periods back
  bool _weekly = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final jobId = ref.watch(workJobFilterProvider);
    final jobs = ref.watch(jobProfileByIdProvider);
    final job = jobs[jobId] ?? ref.watch(jobProfilesProvider).firstOrNull;
    final first = ref.watch(workSettingsProvider).firstWeekday;
    late DateTime from;
    late DateTime to;
    if (_weekly || job == null) {
      from = addDays(weekStart(now, first), 7 * _offset);
      to = addDays(from, 7);
    } else {
      var pp = payPeriodFor(job.paySchedule, now);
      for (var i = 0; i < -_offset; i++) {
        pp = payPeriodFor(job.paySchedule, addDays(pp.start, -1));
      }
      from = pp.start;
      to = pp.end;
    }
    final rows = workExportRows(
      sessions: ref.watch(workSessionsProvider).value ?? const [],
      jobs: jobs,
      metas: ref.watch(shiftMetaProvider),
      from: from,
      to: to,
      now: now,
      jobId: job?.id,
    );
    final warnings = timesheetWarnings(context, rows, now);
    final total = rows.fold<int>(0, (n, r) => n + r.paidSeconds);
    final cents = rows.fold<int>(0, (n, r) => n + r.earningsCents + r.tipsCents + r.bonusCents);
    final cur = job?.job.currencyCode ?? 'USD';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            PrismChip(
              label: tr(context, 'Pay period', 'Periodo de pago'),
              selected: !_weekly,
              onTap: () => setState(() {
                _weekly = false;
                _offset = 0;
              }),
            ),
            const SizedBox(width: 6),
            PrismChip(
              label: tr(context, 'Week', 'Semana'),
              selected: _weekly,
              onTap: () => setState(() {
                _weekly = true;
                _offset = 0;
              }),
            ),
            const Spacer(),
            if (job != null)
              InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => pickWorkJob(context, ref),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Row(
                    children: [
                      WorkJobLogo(profile: job, size: 28, radius: 7),
                      const SizedBox(width: 6),
                      Text(job.name),
                      const Icon(Icons.arrow_drop_down),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        WorkPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  PrismIconButton(
                    icon: Icons.chevron_left,
                    tooltip: tr(context, 'Previous', 'Anterior'),
                    onPressed: () => setState(() => _offset--),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          workRangeLabel(from, to),
                          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          '${fmtDuration(total)} · ${workMoney(cents, cur)} ${tr(context, 'est. gross', 'bruto est.')}',
                          style: theme.textTheme.labelMedium,
                        ),
                      ],
                    ),
                  ),
                  PrismIconButton(
                    icon: Icons.chevron_right,
                    tooltip: tr(context, 'Next', 'Siguiente'),
                    enabled: !(_offset >= 0),
                    onPressed: () => setState(() => _offset++),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              for (final w in warnings)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: [
                      Icon(Icons.warning_amber_rounded, size: 16, color: theme.colorScheme.error),
                      const SizedBox(width: 6),
                      Expanded(child: Text(w, style: theme.textTheme.bodySmall)),
                    ],
                  ),
                ),
              if (rows.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    tr(context, 'No shifts in this period.', 'Sin turnos en este periodo.'),
                    textAlign: TextAlign.center,
                  ),
                ),
              for (final r in rows)
                InkWell(
                  onTap: () => openWorkShift(context, r.session),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 78,
                          child: Text(
                            DateFormat('EEE MMM d').format(r.session.startedAt),
                            style: theme.textTheme.labelMedium,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            '${DateFormat.jm().format(r.session.startedAt)} – ${r.session.endedAt == null ? '…' : DateFormat.jm().format(r.session.endedAt!)}${r.unpaidBreakSeconds > 0 ? ' · −${r.unpaidBreakSeconds ~/ 60}m' : ''}',
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                        Text(fmtDuration(r.paidSeconds), style: theme.textTheme.labelLarge),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: PrismButton(
                label: 'CSV',
                icon: Icons.table_chart_outlined,
                enabled: rows.isNotEmpty,
                onPressed: () => _export(rows, from, to, job, pdf: false),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: PrismButton(
                label: 'PDF',
                icon: Icons.picture_as_pdf_outlined,
                tone: PrismButtonTone.filled,
                enabled: rows.isNotEmpty,
                onPressed: () => _export(rows, from, to, job, pdf: true),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _export(
    List<WorkExportRow> rows,
    DateTime from,
    DateTime to,
    JobProfile? job, {
    required bool pdf,
  }) async {
    final headmates = await PrismDialog.confirm(
      context: context,
      title: tr(context, 'Include headmates?', '¿Incluir headmates?'),
      message: tr(
        context,
        'Timesheets leave headmate names out unless you include them.',
        'Las hojas omiten nombres de headmates salvo que los incluyas.',
      ),
      confirmLabel: tr(context, 'Include', 'Incluir'),
      cancelLabel: tr(context, 'Leave out', 'Omitir'),
    );
    if (!mounted) return;
    var list = rows;
    if (headmates) {
      final members = ref.read(allMembersProvider).value ?? const <Member>[];
      final prefer = ref.read(memberNamePreferDisplayProvider);
      list = workExportRows(
        sessions: ref.read(workSessionsProvider).value ?? const [],
        jobs: ref.read(jobProfileByIdProvider),
        metas: ref.read(shiftMetaProvider),
        from: from,
        to: to,
        now: DateTime.now(),
        jobId: job?.id,
        memberName: (id) =>
            members.firstWhereOrNull((m) => m.id == id)?.effectiveName(preferDisplayName: prefer) ?? '',
      );
    }
    final name = 'timesheet-${dayKey(from)}';
    if (pdf) {
      final bytes = await timesheetPdf(
        title: '${tr(context, 'Timesheet', 'Hoja de horas')} · ${job?.name ?? ''}',
        subtitle: workRangeLabel(from, to),
        rows: list,
        includeHeadmates: headmates,
      );
      if (mounted) await shareWorkFile(context, '$name.pdf', bytes: bytes);
    } else {
      await shareWorkFile(context, '$name.csv', text: workRowsCsv(list, includeHeadmates: headmates));
    }
  }
}

// ═════════════════════════════ Availability ═════════════════════════════

String _mins(int m) => DateFormat.jm().format(DateTime(2000, 1, 1).add(Duration(minutes: m)));

class WorkAvailabilityPage extends ConsumerWidget {
  const WorkAvailabilityPage({super.key});

  Future<(int, int)?> _range(BuildContext context, {int s = 9 * 60, int e = 17 * 60}) async {
    final a = await showPrismTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: s ~/ 60, minute: s % 60),
    );
    if (a == null || !context.mounted) return null;
    final b = await showPrismTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: e ~/ 60, minute: e % 60),
    );
    if (b == null) return null;
    final x = a.hour * 60 + a.minute;
    var y = b.hour * 60 + b.minute;
    if (y <= x) y = 1440;
    return (x, y);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final av = ref.watch(availabilityProvider);
    final a = ref.read(workActionsProvider);
    final monday = weekStart(DateTime(2024, 1, 3), DateTime.monday);
    Map<String, Object?> slotsJson(Map<int, List<(int, int)>> s) => {
      'slots': {
        for (final e in s.entries)
          '${e.key}': [
            for (final r in e.value) [r.$1, r.$2],
          ],
      },
    };
    final now = DateTime.now();
    final inputs = ref.watch(workInputsProvider);
    final upcoming = plannedBetween(
      inputs.schedule,
      inputs.metas,
      dayOf(now),
      addDays(dayOf(now), 28),
    ).where((p) => p.start.isAfter(now)).toList();
    final school = ref.watch(schoolDataProvider);
    final schoolSettings = ref.watch(schoolSettingsProvider);
    final events = ref.watch(calendarEventsProvider).value ?? const <CalendarEvent>[];
    final clashes = <(PlannedShift, String)>[];
    for (final p in upcoming) {
      if (!av.isAvailable(p.start, p.end)) {
        clashes.add((p, tr(context, 'outside availability', 'fuera de disponibilidad')));
      }
      for (final x in agendaFor(school, schoolSettings, dayOf(p.start))) {
        if (x.end != null &&
            (x.kind == AgendaKind.classMeeting || x.kind == AgendaKind.activity) &&
            x.start.isBefore(p.end) &&
            x.end!.isAfter(p.start)) {
          clashes.add((p, tr(context, 'School: ${x.title}', 'Escuela: ${x.title}')));
        }
      }
      for (final ev in events) {
        if (ev.isAllDay || ev.recurrence != CalendarRecurrence.none) continue;
        if (ev.startAt.isBefore(p.end) && ev.endAt.isAfter(p.start)) {
          clashes.add((p, tr(context, 'Calendar: ${ev.title}', 'Calendario: ${ev.title}')));
        }
      }
    }
    final weekly = av.slots.values.expand((x) => x).fold<int>(0, (n, r) => n + (r.$2 - r.$1));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WorkPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              WorkSectionHeader(
                icon: Icons.event_available_outlined,
                title: tr(context, 'When I can work', 'Cuándo puedo trabajar'),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  av.slots.isEmpty
                      ? tr(
                          context,
                          'No times set means any time is fine.',
                          'Sin horas indicadas, cualquier hora vale.',
                        )
                      : tr(
                          context,
                          '${fmtDuration(weekly * 60)} available each week.',
                          '${fmtDuration(weekly * 60)} disponibles por semana.',
                        ),
                  style: theme.textTheme.bodySmall,
                ),
              ),
              for (var wd = 1; wd <= 7; wd++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 44,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            DateFormat.E().format(addDays(monday, wd - 1)),
                            style: theme.textTheme.labelLarge,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final (i, r) in (av.slots[wd] ?? const <(int, int)>[]).indexed)
                              PrismChip(
                                label: '${_mins(r.$1)}–${_mins(r.$2)} ✕',
                                selected: true,
                                onTap: () => a.saveAvailability(
                                  slotsJson({
                                    ...av.slots,
                                    wd: [...av.slots[wd]!]..removeAt(i),
                                  }),
                                ),
                              ),
                            PrismChip(
                              avatar: const Icon(Icons.add, size: 16),
                              label: tr(context, 'Add', 'Añadir'),
                              selected: false,
                              onTap: () async {
                                final r = await _range(context);
                                if (r != null) {
                                  await a.saveAvailability(
                                    slotsJson({
                                      ...av.slots,
                                      wd: [...?av.slots[wd], r],
                                    }),
                                  );
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(child: Text(tr(context, 'Preferred hours a week', 'Horas preferidas por semana'))),
                  WorkStepper(
                    value: av.preferredWeeklyHours.toStringAsFixed(0),
                    onMinus: () => a.saveAvailability({'pref': math.max(0, av.preferredWeeklyHours - 1)}),
                    onPlus: () => a.saveAvailability({'pref': av.preferredWeeklyHours + 1}),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        WorkPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              WorkSectionHeader(
                icon: Icons.push_pin_outlined,
                title: tr(context, 'Regular commitments', 'Compromisos fijos'),
                trailing: WorkCircleButton(
                  icon: Icons.add,
                  size: 36,
                  tooltip: tr(context, 'Add commitment', 'Añadir compromiso'),
                  onPressed: () async {
                    final label = TextEditingController();
                    var wd = DateTime.now().weekday;
                    final ok = await PrismDialog.show<bool>(
                      context: context,
                      title: tr(context, 'Commitment', 'Compromiso'),
                      builder: (_) => StatefulBuilder(
                        builder: (ctx, set) => Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            PrismTextField(
                              controller: label,
                              autofocus: true,
                              labelText: tr(context, 'What is it?', '¿Qué es?'),
                            ),
                            const SizedBox(height: 8),
                            PrismSelect<int>(
                              value: wd,
                              labelText: tr(context, 'Day', 'Día'),
                              items: [
                                for (var d = 1; d <= 7; d++)
                                  PrismSelectItem(
                                    value: d,
                                    label: DateFormat.EEEE().format(addDays(monday, d - 1)),
                                  ),
                              ],
                              onChanged: (v) => set(() => wd = v ?? wd),
                            ),
                          ],
                        ),
                      ),
                      actions: [
                        PrismButton(
                          label: tr(context, 'Cancel', 'Cancelar'),
                          onPressed: () => Navigator.of(context, rootNavigator: true).pop(false),
                        ),
                        PrismButton(
                          label: tr(context, 'Next', 'Siguiente'),
                          tone: PrismButtonTone.filled,
                          onPressed: () => Navigator.of(context, rootNavigator: true).pop(true),
                        ),
                      ],
                    );
                    if (ok == true && label.text.trim().isNotEmpty && context.mounted) {
                      final r = await _range(context, s: 15 * 60, e: 16 * 60);
                      if (r != null) {
                        await a.saveAvailability({
                          'commit': [
                            for (final c in av.commitments)
                              {'d': c.$1, 's': c.$2, 'e': c.$3, 'label': c.$4, 'type': c.$5},
                            {'d': wd, 's': r.$1, 'e': r.$2, 'label': label.text.trim(), 'type': 'personal'},
                          ],
                        });
                      }
                    }
                    label.dispose();
                  },
                ),
              ),
              if (av.commitments.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    tr(
                      context,
                      'Appointments, therapy, practice — anything that repeats weekly.',
                      'Citas, terapia, entrenos: lo que se repite cada semana.',
                    ),
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              for (final (i, c) in av.commitments.indexed)
                PrismListRow(
                  title: Text(c.$4),
                  subtitle: Text(
                    '${DateFormat.EEEE().format(addDays(monday, c.$1 - 1))} · ${_mins(c.$2)}–${_mins(c.$3)}',
                  ),
                  trailing: PrismIconButton(
                    icon: Icons.close,
                    tooltip: tr(context, 'Remove', 'Quitar'),
                    onPressed: () => a.saveAvailability({
                      'commit': [
                        for (final (j, x) in av.commitments.indexed)
                          if (j != i) {'d': x.$1, 's': x.$2, 'e': x.$3, 'label': x.$4, 'type': x.$5},
                      ],
                    }),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        WorkPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              WorkSectionHeader(
                icon: Icons.block,
                title: tr(context, 'Unavailable days', 'Días no disponibles'),
                trailing: WorkCircleButton(
                  icon: Icons.add,
                  size: 36,
                  tooltip: tr(context, 'Add day', 'Añadir día'),
                  onPressed: () async {
                    final d = await showPrismDatePicker(context: context, initialDate: DateTime.now());
                    if (d == null) return;
                    await a.saveAvailability({
                      'off': [
                        for (final u in av.unavailable) {'d': dayKey(u.$1), 'note': u.$2},
                        {'d': dayKey(d), 'note': ''},
                      ],
                    });
                  },
                ),
              ),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final (i, u) in av.unavailable.where((u) => !u.$1.isBefore(dayOf(now))).indexed)
                    PrismChip(
                      label: '${DateFormat.MMMd().format(u.$1)} ✕',
                      selected: true,
                      onTap: () => a.saveAvailability({
                        'off': [
                          for (final (j, x)
                              in av.unavailable.where((u) => !u.$1.isBefore(dayOf(now))).indexed)
                            if (j != i) {'d': dayKey(x.$1), 'note': x.$2},
                        ],
                      }),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        WorkPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              WorkSectionHeader(
                icon: Icons.warning_amber_rounded,
                title: tr(context, 'Conflicts in the next 4 weeks', 'Conflictos en 4 semanas'),
              ),
              const SizedBox(height: 6),
              if (clashes.isEmpty)
                Text(
                  tr(
                    context,
                    'No clashes with School Life, Calendar or your availability.',
                    'Sin choques con Escuela, Calendario o tu disponibilidad.',
                  ),
                  style: theme.textTheme.bodySmall,
                ),
              for (final (p, why) in clashes)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '${DateFormat('EEE MMM d, h:mm a').format(p.start)} · $why',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

// ═════════════════════════════ Time off ═════════════════════════════

String timeOffCategoryLabel(BuildContext context, String c) => switch (c) {
  'vacation' => tr(context, 'Vacation', 'Vacaciones'),
  'sick' => tr(context, 'Sick', 'Enfermedad'),
  'personal' => tr(context, 'Personal', 'Personal'),
  'school' => tr(context, 'School', 'Escuela'),
  'holiday' => tr(context, 'Holiday', 'Festivo'),
  'unpaid' => tr(context, 'Unpaid', 'Sin sueldo'),
  'pto' => 'PTO',
  _ => tr(context, 'Other', 'Otro'),
};

String timeOffStatusLabel(BuildContext context, String s) => switch (s) {
  'planned' => tr(context, 'Planned', 'Planeada'),
  'requested' => tr(context, 'Requested', 'Solicitada'),
  'approved' => tr(context, 'Approved', 'Aprobada'),
  'denied' => tr(context, 'Denied', 'Denegada'),
  _ => tr(context, 'Taken', 'Disfrutada'),
};

/// PTO balance for a job: (hours earned, hours used, hours left).
(double, double, double) ptoBalance(JobProfile job, WorkInputs inputs, List<TimeOff> offs, DateTime now) {
  final pto = job.f['pto'] is Map ? (job.f['pto'] as Map) : const {};
  final start = (pto['start'] as num?)?.toDouble() ?? 0;
  final per = (pto['per'] as num?)?.toDouble() ?? 0; // hours earned per hour worked
  final worked = per == 0
      ? 0.0
      : inputs
            .summary(job.startDate ?? DateTime(2000), addDays(dayOf(now), 1), now, jobId: job.id)
            .worked
            .hours;
  final earned = start + worked * per;
  final used = offs
      .where((t) => t.jobId == job.id && t.paid && (t.status == 'approved' || t.status == 'taken'))
      .fold<double>(0, (n, t) => n + t.hoursPerDay * t.days);
  return (earned, used, earned - used);
}

class WorkTimeOffPage extends ConsumerWidget {
  const WorkTimeOffPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final offs = ref.watch(timeOffProvider)..sort((a, b) => b.start.compareTo(a.start));
    final jobs = ref.watch(jobProfilesProvider).where((j) => !j.job.isArchived).toList();
    final inputs = ref.watch(workInputsProvider);
    final upcoming = offs.where((t) => !t.end.isBefore(dayOf(now))).toList().reversed.toList();
    final past = offs.where((t) => t.end.isBefore(dayOf(now))).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final j in jobs)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Builder(
              builder: (context) {
                final (earned, used, left) = ptoBalance(j, inputs, offs, now);
                final pto = j.f['pto'] is Map ? j.f['pto'] as Map : const {};
                return WorkPanel(
                  onTap: () => _ptoSettings(context, ref, j, pto),
                  child: Row(
                    children: [
                      WorkJobLogo(profile: j, size: 40, radius: 10),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tr(context, '${j.name} · PTO', '${j.name} · PTO'),
                              style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                            ),
                            Text(
                              pto.isEmpty
                                  ? tr(
                                      context,
                                      'Tap to set up a PTO balance.',
                                      'Toca para configurar el saldo.',
                                    )
                                  : tr(
                                      context,
                                      '${earned.toStringAsFixed(1)} h earned · ${used.toStringAsFixed(1)} h used',
                                      '${earned.toStringAsFixed(1)} h ganadas · ${used.toStringAsFixed(1)} h usadas',
                                    ),
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      if (pto.isNotEmpty)
                        Text(
                          '${left.toStringAsFixed(1)} h',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        Row(
          children: [
            Expanded(
              child: WorkSectionHeader(
                icon: Icons.beach_access_outlined,
                title: tr(context, 'Time off', 'Ausencias'),
              ),
            ),
            WorkCircleButton(
              icon: Icons.add,
              tooltip: tr(context, 'Add time off', 'Añadir ausencia'),
              onPressed: () => showTimeOffEditor(context),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (offs.isEmpty)
          WorkPanel(
            child: Text(
              tr(context, 'No time off yet.', 'Aún no hay ausencias.'),
              textAlign: TextAlign.center,
            ),
          ),
        for (final t in [...upcoming, ...past]) _TimeOffTile(t: t, past: t.end.isBefore(dayOf(now))),
      ],
    );
  }

  Future<void> _ptoSettings(BuildContext context, WidgetRef ref, JobProfile j, Map pto) async {
    final start = TextEditingController(text: '${(pto['start'] as num?) ?? ''}');
    final per = TextEditingController(text: '${(pto['per'] as num?) ?? ''}');
    final ok = await PrismDialog.show<bool>(
      context: context,
      title: tr(context, 'PTO for ${j.name}', 'PTO de ${j.name}'),
      builder: (_) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PrismTextField(
            controller: start,
            labelText: tr(context, 'Starting balance (hours)', 'Saldo inicial (horas)'),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
          ),
          const SizedBox(height: 8),
          PrismTextField(
            controller: per,
            labelText: tr(context, 'Hours earned per hour worked', 'Horas ganadas por hora trabajada'),
            hintText: '0.0385',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
          ),
        ],
      ),
      actions: [
        PrismButton(
          label: tr(context, 'Cancel', 'Cancelar'),
          onPressed: () => Navigator.of(context, rootNavigator: true).pop(false),
        ),
        PrismButton(
          label: tr(context, 'Save', 'Guardar'),
          tone: PrismButtonTone.filled,
          onPressed: () => Navigator.of(context, rootNavigator: true).pop(true),
        ),
      ],
    );
    if (ok == true) {
      await ref.read(workActionsProvider).saveJobProfile(j.id, {
        'pto': {
          'start': double.tryParse(start.text.replaceAll(',', '.')) ?? 0,
          'per': double.tryParse(per.text.replaceAll(',', '.')) ?? 0,
        },
      });
    }
    start.dispose();
    per.dispose();
  }
}

class _TimeOffTile extends ConsumerWidget {
  const _TimeOffTile({required this.t, required this.past});
  final TimeOff t;
  final bool past;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final job = ref.watch(jobProfileByIdProvider)[t.jobId];
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Opacity(
        opacity: past ? 0.7 : 1,
        child: WorkPanel(
          padding: const EdgeInsets.all(12),
          onTap: () => showTimeOffEditor(context, editing: t),
          child: Row(
            children: [
              const Icon(Icons.beach_access_outlined),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.days == 1
                          ? DateFormat.yMMMEd().format(t.start)
                          : '${DateFormat.MMMd().format(t.start)} – ${DateFormat.yMMMd().format(t.end)}',
                      style: theme.textTheme.titleSmall,
                    ),
                    Text(
                      [
                        timeOffCategoryLabel(context, t.category),
                        if (job != null) job.name,
                        tr(context, '${t.days} day(s)', '${t.days} día(s)'),
                        if (t.paid)
                          tr(
                            context,
                            'paid ${t.hoursPerDay.toStringAsFixed(1)} h/day',
                            'pagada ${t.hoursPerDay.toStringAsFixed(1)} h/día',
                          ),
                      ].join(' · '),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              WorkStatusChip(
                label: timeOffStatusLabel(context, t.status),
                color: switch (t.status) {
                  'approved' || 'taken' => workActiveGreen,
                  'denied' => theme.colorScheme.error,
                  _ => theme.colorScheme.onSurfaceVariant,
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showTimeOffEditor(BuildContext context, {TimeOff? editing}) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _TimeOffEditor(editing: editing, scroll: scroll),
);

class _TimeOffEditor extends ConsumerStatefulWidget {
  const _TimeOffEditor({this.editing, required this.scroll});
  final TimeOff? editing;
  final ScrollController scroll;

  @override
  ConsumerState<_TimeOffEditor> createState() => _TimeOffEditorState();
}

class _TimeOffEditorState extends ConsumerState<_TimeOffEditor> {
  TimeOff? get e => widget.editing;
  late DateTime _start = e?.start ?? addDays(dayOf(DateTime.now()), 1);
  late DateTime _end = e?.end ?? _start;
  late String _cat = e?.category ?? 'vacation';
  late String _status = e?.status ?? 'requested';
  late bool _paid = e?.paid ?? false;
  late String? _job =
      e?.jobId ?? ref.read(workJobFilterProvider) ?? ref.read(jobProfilesProvider).firstOrNull?.id;
  late final _hours = TextEditingController(
    text: e == null || e!.hoursPerDay == 0 ? '' : e!.hoursPerDay.toString(),
  );
  late final _note = TextEditingController(text: e?.note ?? '');

  @override
  void dispose() {
    _hours.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final fields = {
      'cat': _cat,
      'status': _status,
      'paid': _paid,
      'hours': double.tryParse(_hours.text.replaceAll(',', '.')) ?? 0,
      'job': _job,
    };
    final a = ref.read(workActionsProvider);
    final body = _note.text.trim().isEmpty ? null : _note.text.trim();
    if (e == null) {
      await a.create(WorkKind.timeOff, at: _start, end: _end, body: body, fields: fields);
    } else {
      await a.save(e!.record.copyWith(occurredAt: _start, endedAt: _end, body: body).withFields(fields));
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final jobs = ref.watch(jobProfilesProvider);
    final inputs = ref.watch(workInputsProvider);
    final affected = plannedBetween(
      inputs.schedule,
      inputs.metas,
      _start,
      addDays(_end, 1),
    ).where((p) => _job == null || p.jobId == _job).toList();
    return WorkEditorScaffold(
      title: e == null
          ? tr(context, 'Time off', 'Ausencia')
          : tr(context, 'Edit time off', 'Editar ausencia'),
      scroll: widget.scroll,
      onSave: _save,
      children: [
        WorkFormSection(
          title: tr(context, 'Dates', 'Fechas'),
          children: [
            Row(
              children: [
                Expanded(
                  child: WorkPickerField(
                    label: tr(context, 'From', 'Desde'),
                    value: DateFormat.yMMMd().format(_start),
                    onTap: () async {
                      final d = await showPrismDatePicker(context: context, initialDate: _start);
                      if (d != null) {
                        setState(() {
                          _start = d;
                          if (_end.isBefore(d)) _end = d;
                        });
                      }
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: WorkPickerField(
                    label: tr(context, 'To', 'Hasta'),
                    value: DateFormat.yMMMd().format(_end),
                    onTap: () async {
                      final d = await showPrismDatePicker(context: context, initialDate: _end);
                      if (d != null && !d.isBefore(_start)) setState(() => _end = d);
                    },
                  ),
                ),
              ],
            ),
            if (affected.isNotEmpty)
              Text(
                tr(
                  context,
                  '${affected.length} scheduled shift(s) fall in these dates.',
                  '${affected.length} turno(s) programados caen en estas fechas.',
                ),
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error),
              ),
          ],
        ),
        WorkFormSection(
          title: tr(context, 'Details', 'Detalles'),
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final c in timeOffCategories)
                  PrismChip(
                    label: timeOffCategoryLabel(context, c),
                    selected: _cat == c,
                    onTap: () => setState(() => _cat = c),
                  ),
              ],
            ),
            PrismSelect<String>(
              value: _status,
              labelText: tr(context, 'Status', 'Estado'),
              items: [
                for (final s in timeOffStatuses)
                  PrismSelectItem(value: s, label: timeOffStatusLabel(context, s)),
              ],
              onChanged: (v) => setState(() => _status = v ?? _status),
            ),
            PrismSelect<String?>(
              value: _job,
              labelText: tr(context, 'Job', 'Trabajo'),
              items: [
                PrismSelectItem(value: null, label: tr(context, 'All jobs', 'Todos')),
                for (final j in jobs) PrismSelectItem(value: j.id, label: j.name),
              ],
              onChanged: (v) => setState(() => _job = v),
            ),
            PrismSwitchRow(
              title: tr(context, 'Paid', 'Pagada'),
              value: _paid,
              onChanged: (v) => setState(() => _paid = v),
            ),
            if (_paid)
              PrismTextField(
                controller: _hours,
                labelText: tr(context, 'Paid hours per day', 'Horas pagadas por día'),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
              ),
            PrismTextField(
              controller: _note,
              minLines: 2,
              maxLines: 4,
              hintText: tr(context, 'Notes', 'Notas'),
            ),
          ],
        ),
        if (e != null)
          PrismButton(
            label: tr(context, 'Delete', 'Borrar'),
            icon: Icons.delete_outline,
            tone: PrismButtonTone.destructive,
            onPressed: () async {
              await ref.read(workActionsProvider).delete(e!.record);
              if (context.mounted) Navigator.of(context).pop();
            },
          ),
      ],
    );
  }
}

// ═════════════════════════════ Workplace notes ═════════════════════════════

String noteFolderLabel(BuildContext context, String f) => switch (f) {
  'general' => tr(context, 'General', 'General'),
  'training' => tr(context, 'Training', 'Formación'),
  'reminders' => tr(context, 'Reminders', 'Recordatorios'),
  'procedures' => tr(context, 'Procedures', 'Procedimientos'),
  'questions' => tr(context, 'Questions', 'Preguntas'),
  'reflections' => tr(context, 'Reflections', 'Reflexiones'),
  'wins' => tr(context, 'Wins', 'Logros'),
  'documents' => tr(context, 'Documents', 'Documentos'),
  _ => tr(context, 'Checklists', 'Listas'),
};

class WorkNotesPage extends ConsumerStatefulWidget {
  const WorkNotesPage({super.key});

  @override
  ConsumerState<WorkNotesPage> createState() => _WorkNotesPageState();
}

class _WorkNotesPageState extends ConsumerState<WorkNotesPage> {
  String? _folder;
  String? _tag;
  final _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final jobId = ref.watch(workJobFilterProvider);
    final all = ref
        .watch(workNotesProvider)
        .where((n) => jobId == null || n.jobId == null || n.jobId == jobId)
        .toList();
    final tags = {for (final n in all) ...n.tags}.toList()..sort();
    final q = _q.text.trim().toLowerCase();
    final shown =
        all
            .where(
              (n) =>
                  (_folder == null || n.folder == _folder) &&
                  (_tag == null || n.tags.contains(_tag)) &&
                  (q.isEmpty || '${n.title} ${n.body}'.toLowerCase().contains(q)),
            )
            .toList()
          ..sort(
            (a, b) => a.pinned != b.pinned
                ? (a.pinned ? -1 : 1)
                : b.record.modifiedAt.compareTo(a.record.modifiedAt),
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: PrismTextField(
                controller: _q,
                hintText: tr(context, 'Search notes', 'Buscar notas'),
                prefixIcon: const Icon(Icons.search),
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 8),
            WorkCircleButton(
              icon: Icons.add,
              tooltip: tr(context, 'New note', 'Nueva nota'),
              onPressed: () => showWorkNoteEditor(context, folder: _folder),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              PrismChip(
                label: tr(context, 'All', 'Todas'),
                selected: _folder == null,
                onTap: () => setState(() => _folder = null),
              ),
              for (final f in workNoteFolders) ...[
                const SizedBox(width: 6),
                PrismChip(
                  label: '${noteFolderLabel(context, f)} ${all.where((n) => n.folder == f).length}',
                  selected: _folder == f,
                  onTap: () => setState(() => _folder = f),
                ),
              ],
            ],
          ),
        ),
        if (tags.isNotEmpty) ...[
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final t in tags)
                PrismChip(
                  label: '#$t',
                  selected: _tag == t,
                  onTap: () => setState(() => _tag = _tag == t ? null : t),
                ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        if (shown.isEmpty)
          WorkPanel(
            child: Text(tr(context, 'No notes here yet.', 'Aún no hay notas.'), textAlign: TextAlign.center),
          ),
        for (final n in shown)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: WorkPanel(
              padding: const EdgeInsets.all(14),
              onTap: () => showWorkNoteEditor(context, editing: n),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      if (n.pinned)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: Icon(Icons.push_pin, size: 16, color: theme.colorScheme.primary),
                        ),
                      Expanded(
                        child: Text(
                          n.title.isEmpty ? tr(context, 'Untitled', 'Sin título') : n.title,
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                      Text(noteFolderLabel(context, n.folder), style: theme.textTheme.labelSmall),
                    ],
                  ),
                  if (n.body.isNotEmpty)
                    Text(
                      n.body,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  if (n.checklist.isNotEmpty)
                    Text(
                      tr(
                        context,
                        '${n.checklist.where((c) => c.$2).length}/${n.checklist.length} done',
                        '${n.checklist.where((c) => c.$2).length}/${n.checklist.length} hechas',
                      ),
                      style: theme.textTheme.labelSmall,
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

Future<void> showWorkNoteEditor(BuildContext context, {WorkNote? editing, String? folder}) =>
    PrismSheet.showFullScreen<void>(
      context: context,
      builder: (ctx, scroll) => _NoteEditor(editing: editing, folder: folder, scroll: scroll),
    );

class _NoteEditor extends ConsumerStatefulWidget {
  const _NoteEditor({this.editing, this.folder, required this.scroll});
  final WorkNote? editing;
  final String? folder;
  final ScrollController scroll;

  @override
  ConsumerState<_NoteEditor> createState() => _NoteEditorState();
}

class _NoteEditorState extends ConsumerState<_NoteEditor> {
  WorkNote? get e => widget.editing;
  late final _title = TextEditingController(text: e?.title ?? '');
  late final _body = TextEditingController(text: e?.body ?? '');
  late final _tags = TextEditingController(text: e?.tags.join(', ') ?? '');
  late String _folder = e?.folder ?? widget.folder ?? 'general';
  late String? _job = e?.jobId ?? ref.read(workJobFilterProvider);
  late bool _pinned = e?.pinned ?? false;
  late final List<(String, bool)> _check = [...?e?.checklist];
  late final List<String> _files = [...?e?.attachments];
  final _newItem = TextEditingController();

  @override
  void dispose() {
    for (final c in [_title, _body, _tags, _newItem]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final tags = _tags.text
        .split(',')
        .map((t) => t.trim().replaceAll('#', ''))
        .where((t) => t.isNotEmpty)
        .toList();
    final fields = {
      'folder': _folder,
      'job': _job,
      'check': [
        for (final (t, d) in _check) {'t': t, 'done': d},
      ],
      'files': _files,
    };
    final a = ref.read(workActionsProvider);
    if (e == null) {
      if (_title.text.trim().isEmpty && _body.text.trim().isEmpty && _check.isEmpty) {
        return Navigator.of(context).pop();
      }
      await a.create(
        WorkKind.note,
        title: _title.text.trim(),
        body: _body.text,
        fields: fields,
        tags: tags,
        pinned: _pinned,
      );
    } else {
      await a.save(
        e!.record
            .copyWith(title: _title.text.trim(), body: _body.text, tags: tags, isPinned: _pinned)
            .withFields(fields),
      );
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final jobs = ref.watch(jobProfilesProvider);
    final links = RegExp(r'https?://\S+').allMatches(_body.text).map((m) => m.group(0)!).toSet().toList();
    return WorkEditorScaffold(
      title: e == null ? tr(context, 'New note', 'Nueva nota') : tr(context, 'Note', 'Nota'),
      scroll: widget.scroll,
      onSave: _save,
      children: [
        WorkFormSection(
          title: tr(context, 'Note', 'Nota'),
          children: [
            PrismTextField(
              controller: _title,
              labelText: tr(context, 'Title', 'Título'),
              textCapitalization: TextCapitalization.sentences,
            ),
            PrismTextField(
              controller: _body,
              minLines: 5,
              maxLines: 20,
              hintText: tr(
                context,
                'Write anything — links work too',
                'Escribe lo que quieras — los enlaces también',
              ),
              onChanged: (_) => setState(() {}),
            ),
            if (links.isNotEmpty)
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final l in links) WorkBadge(icon: Icons.link, label: Uri.tryParse(l)?.host ?? l),
                ],
              ),
            PrismTextField(
              controller: _tags,
              labelText: tr(context, 'Tags (comma separated)', 'Etiquetas (separadas por comas)'),
            ),
            PrismSwitchRow(
              title: tr(context, 'Pin to top', 'Fijar arriba'),
              value: _pinned,
              onChanged: (v) => setState(() => _pinned = v),
            ),
          ],
        ),
        WorkFormSection(
          title: tr(context, 'Checklist', 'Lista'),
          children: [
            for (final (i, (t, d)) in _check.indexed)
              Row(
                children: [
                  Checkbox(value: d, onChanged: (v) => setState(() => _check[i] = (t, v ?? false))),
                  Expanded(
                    child: Text(t, style: d ? const TextStyle(decoration: TextDecoration.lineThrough) : null),
                  ),
                  PrismIconButton(
                    icon: Icons.close,
                    tooltip: tr(context, 'Remove', 'Quitar'),
                    onPressed: () => setState(() => _check.removeAt(i)),
                  ),
                ],
              ),
            PrismTextField(
              controller: _newItem,
              hintText: tr(context, 'Add an item and press enter', 'Añade un elemento y pulsa intro'),
              onSubmitted: (v) {
                if (v.trim().isEmpty) return;
                setState(() => _check.add((v.trim(), false)));
                _newItem.clear();
              },
            ),
          ],
        ),
        WorkFormSection(
          title: tr(context, 'Where it belongs', 'Dónde va'),
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final f in workNoteFolders)
                  PrismChip(
                    label: noteFolderLabel(context, f),
                    selected: _folder == f,
                    onTap: () => setState(() => _folder = f),
                  ),
              ],
            ),
            PrismSelect<String?>(
              value: _job,
              labelText: tr(context, 'Job', 'Trabajo'),
              items: [
                PrismSelectItem(value: null, label: tr(context, 'Any job', 'Cualquiera')),
                for (final j in jobs) PrismSelectItem(value: j.id, label: j.name),
              ],
              onChanged: (v) => setState(() => _job = v),
            ),
            Wrap(
              spacing: 6,
              children: [
                for (final f in _files)
                  PrismChip(
                    avatar: const Icon(Icons.image_outlined, size: 16),
                    label: tr(context, 'Photo ✕', 'Foto ✕'),
                    selected: true,
                    onTap: () => setState(() => _files.remove(f)),
                  ),
                PrismChip(
                  avatar: const Icon(Icons.attach_file, size: 16),
                  label: tr(context, 'Attach', 'Adjuntar'),
                  selected: false,
                  onTap: () async {
                    final id = await PrismMedia.pickImage(ref);
                    if (id != null) setState(() => _files.add(id));
                  },
                ),
              ],
            ),
          ],
        ),
        if (e != null)
          PrismButton(
            label: tr(context, 'Delete note', 'Borrar nota'),
            icon: Icons.delete_outline,
            tone: PrismButtonTone.destructive,
            onPressed: () async {
              await ref.read(workActionsProvider).delete(e!.record);
              if (context.mounted) Navigator.of(context).pop();
            },
          ),
      ],
    );
  }
}

// ═════════════════════════════ Insights ═════════════════════════════

/// Patterns in logged work, described without judgement.
class WorkInsightsPage extends ConsumerWidget {
  const WorkInsightsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final inputs = ref.watch(workInputsProvider);
    final jobId = ref.watch(workJobFilterProvider);
    final metas = ref.watch(shiftMetaProvider);
    final cur = ref.watch(workSettingsProvider).currency;
    final members = ref.watch(allMembersProvider).value ?? const <Member>[];
    final prefer = ref.watch(memberNamePreferDisplayProvider);
    final from = addDays(dayOf(now), -90);
    final sessions = dedupeSessions(inputs.sessions)
        .where((s) => (jobId == null || s.jobId == jobId) && !s.startedAt.isBefore(from) && s.endedAt != null)
        .toList();
    if (sessions.length < 3) {
      return WorkPanel(
        child: Column(
          children: [
            Icon(Icons.insights_outlined, size: 36, color: theme.colorScheme.primary),
            const SizedBox(height: 8),
            VoiceText(
              VoiceContext.insightEmpty,
              feature: 'work',
              fallback: tr(
                context,
                'A few more shifts and patterns will show up here.',
                'Con algunos turnos más aparecerán patrones.',
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }
    final byWeekday = List.filled(8, 0);
    final countWeekday = List.filled(8, 0);
    final starts = <int>[];
    var longest = sessions.first;
    final moods = <int>[];
    final energies = <int>[];
    final byMember = <String, int>{};
    for (final s in sessions) {
      final sec = s.workedAt(now).inSeconds;
      byWeekday[s.startedAt.weekday] += sec;
      countWeekday[s.startedAt.weekday]++;
      starts.add(s.startedAt.hour * 60 + s.startedAt.minute);
      if (sec > longest.workedAt(now).inSeconds) longest = s;
      final m = metas[s.id];
      if (m?.mood != null) moods.add(m!.mood!);
      if (m?.energy != null) energies.add(m!.energy!);
      for (final id in m?.members ?? [if (s.memberId != null) s.memberId!]) {
        byMember[id] = (byMember[id] ?? 0) + 1;
      }
    }
    final busiest = [for (var d = 1; d <= 7; d++) d].reduce((a, b) => byWeekday[a] >= byWeekday[b] ? a : b);
    starts.sort();
    final medianStart = starts[starts.length ~/ 2];
    final weeks = weeklyHistory(
      sessions: sessions,
      now: now,
      n: 12,
      extras: inputs.extras,
      rules: inputs.rules,
      firstWeekday: inputs.firstWeekday,
    );
    final active = weeks.values.where((w) => w.seconds > 0).toList();
    final avgWeek = active.isEmpty ? 0 : active.fold<int>(0, (n, w) => n + w.seconds) ~/ active.length;
    final avgPay = active.isEmpty ? 0 : active.fold<int>(0, (n, w) => n + w.cents) ~/ active.length;
    final pref = ref.watch(availabilityProvider).preferredWeeklyHours;
    final monday = weekStart(DateTime(2024, 1, 3), DateTime.monday);
    String name(String id) =>
        members.firstWhereOrNull((m) => m.id == id)?.effectiveName(preferDisplayName: prefer) ?? '?';
    final cards = <(IconData, String, String)>[
      (
        Icons.calendar_view_week,
        tr(context, 'Usual week', 'Semana habitual'),
        tr(
          context,
          'Weeks with work average ${fmtDuration(avgWeek)} and about ${workMoney(avgPay, cur)}.',
          'Las semanas con trabajo promedian ${fmtDuration(avgWeek)} y ${workMoney(avgPay, cur)}.',
        ),
      ),
      (
        Icons.today,
        tr(context, 'Most hours', 'Más horas'),
        tr(
          context,
          '${DateFormat.EEEE().format(addDays(monday, busiest - 1))}s hold the most time (${countWeekday[busiest]} shifts in 90 days).',
          'Los ${DateFormat.EEEE().format(addDays(monday, busiest - 1))} acumulan más tiempo.',
        ),
      ),
      (
        Icons.schedule,
        tr(context, 'Typical start', 'Inicio habitual'),
        tr(
          context,
          'Shifts usually start around ${_mins(medianStart)}.',
          'Los turnos suelen empezar sobre las ${_mins(medianStart)}.',
        ),
      ),
      (
        Icons.straighten,
        tr(context, 'Longest shift', 'Turno más largo'),
        tr(
          context,
          '${fmtDuration(longest.workedAt(now).inSeconds)} on ${DateFormat.MMMd().format(longest.startedAt)}.',
          '${fmtDuration(longest.workedAt(now).inSeconds)} el ${DateFormat.MMMd().format(longest.startedAt)}.',
        ),
      ),
      if (pref > 0)
        (
          Icons.tune,
          tr(context, 'Preferred hours', 'Horas preferidas'),
          avgWeek / 3600 > pref + 2
              ? tr(
                  context,
                  'Recent weeks run above the ${pref.toStringAsFixed(0)} h you prefer. Worth keeping an eye on rest.',
                  'Las semanas recientes superan las ${pref.toStringAsFixed(0)} h que prefieres. Cuida el descanso.',
                )
              : tr(
                  context,
                  'Recent weeks sit close to the ${pref.toStringAsFixed(0)} h you prefer.',
                  'Las semanas recientes rondan las ${pref.toStringAsFixed(0)} h que prefieres.',
                ),
        ),
      if (moods.length >= 3)
        (
          Icons.mood,
          tr(context, 'How shifts felt', 'Cómo se sintieron'),
          tr(
            context,
            'Average mood after shifts: ${(moods.reduce((a, b) => a + b) / moods.length).toStringAsFixed(1)}/5${energies.length >= 3 ? ', energy ${(energies.reduce((a, b) => a + b) / energies.length).toStringAsFixed(1)}/5' : ''}.',
            'Ánimo medio tras los turnos: ${(moods.reduce((a, b) => a + b) / moods.length).toStringAsFixed(1)}/5.',
          ),
        ),
      if (byMember.isNotEmpty)
        (
          Icons.people_outline,
          tr(context, 'Who’s been there', 'Quién ha estado'),
          (byMember.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
              .take(3)
              .map((e) => '${name(e.key)} (${e.value})')
              .join(', '),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WorkPanel(
          accent: true,
          child: VoiceText(
            avgWeek > 0 ? VoiceContext.encourage : VoiceContext.insightSteady,
            feature: 'work',
            fallback: tr(
              context,
              'Here’s what your last 90 days of work look like. No right or wrong amount.',
              'Así son tus últimos 90 días de trabajo. No hay una cantidad correcta.',
            ),
            style: theme.textTheme.bodyLarge,
          ),
        ),
        const SizedBox(height: 12),
        for (final (icon, title, body) in cards)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: WorkPanel(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, color: theme.colorScheme.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                        Text(body, style: theme.textTheme.bodyMedium),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            tr(
              context,
              'Insights describe patterns; they never rate how much you should work.',
              'Los patrones describen; nunca valoran cuánto deberías trabajar.',
            ),
            style: theme.textTheme.labelSmall,
          ),
        ),
      ],
    );
  }
}
