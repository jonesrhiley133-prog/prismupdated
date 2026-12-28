import 'dart:async';

import 'package:collection/collection.dart';
import 'package:intl/intl.dart';

import 'package:prism_plurality/features/work/center/work_calc.dart';
import 'package:prism_plurality/features/work/center/work_data.dart';
import 'package:prism_plurality/features/work/center/work_pages.dart';
import 'package:prism_plurality/features/work/center/work_sheets.dart';
import 'package:prism_plurality/features/work/center/work_tax.dart';
import 'package:prism_plurality/features/work/center/work_widgets.dart';
import 'package:prism_plurality/features/work/providers/work_providers.dart';
import 'package:prism_plurality/features/work/utils/money.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Where a paycheck estimate came from.
enum GrossSource { usual, salary, shifts, lastPaycheck, none }

/// The gross pay expected for [pp]: the usual amount if set, a salary share,
/// logged + scheduled shifts, or else the last paycheck recorded.
(int, GrossSource) expectedGross({
  required JobProfile job,
  required PayPeriod pp,
  required WorkInputs inputs,
  required List<Paycheck> paychecks,
  required DateTime now,
}) {
  final ps = job.paySchedule;
  if (ps.amountCents > 0) return (ps.amountCents, GrossSource.usual);
  if (job.compType == 'salary' && job.salaryCents > 0) {
    return ((job.salaryCents / paychecksPerYear(ps.type, customDays: ps.customDays)).round(), GrossSource.salary);
  }
  final projected = inputs.summary(pp.start, pp.end, now, jobId: job.id).projected.cents;
  if (projected > 0) return (projected, GrossSource.shifts);
  final last = paychecks.where((c) => c.jobId == job.id && (c.grossCents ?? 0) > 0).firstOrNull;
  if (last != null) return (last.grossCents!, GrossSource.lastPaycheck);
  return (0, GrossSource.none);
}

String filingLabel(BuildContext context, FilingStatus s) => switch (s) {
  FilingStatus.single => tr(context, 'Single', 'Soltero/a'),
  FilingStatus.married => tr(context, 'Married, filing jointly', 'Casado/a, declaración conjunta'),
  FilingStatus.head => tr(context, 'Head of household', 'Cabeza de familia'),
};

Future<void> _savePay(WidgetRef ref, JobProfile job, Map<String, Object?> changes) {
  final pay = Map<String, Object?>.from(job.f['pay'] is Map ? job.f['pay'] as Map : const {});
  pay.addAll(changes);
  return ref.read(workActionsProvider).saveJobProfile(job.id, {'pay': pay});
}

/// Records [day] as the last payday, so the next ones follow from it.
Future<void> setLastPayday(WidgetRef ref, JobProfile job, DateTime day) {
  final t = job.paySchedule.type;
  return _savePay(ref, job, {
    'lastPaid': dayKey(day),
    // Paydays from a date only work for fixed-length periods; default to
    // every 2 weeks.
    if (t != 'weekly' && t != 'custom') 'type': 'biweekly',
  });
}

/// The big payday card at the top of Earnings.
class WorkPaydaysCard extends ConsumerWidget {
  const WorkPaydaysCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final now = DateTime.now();
    final today = dayOf(now);
    final jobs = ref.watch(jobProfilesProvider).where((j) => !j.job.isArchived).toList();
    final filter = ref.watch(workJobFilterProvider);
    final job = jobs.firstWhereOrNull((j) => j.id == filter) ?? jobs.firstOrNull;
    final settings = ref.watch(workSettingsProvider);
    final tax = settings.taxProfile;

    Widget header() => Row(
      children: [
        Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: c.primary, borderRadius: BorderRadius.circular(12)),
          child: Icon(Icons.payments_outlined, color: c.onPrimary),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            tr(context, 'Paydays', 'Días de cobro'),
            style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        if (job != null && jobs.length > 1)
          PrismChip(
            avatar: WorkJobLogo(profile: job, size: 20, radius: 5),
            label: job.name,
            selected: false,
            onTap: () => pickWorkJob(context, ref),
          ),
      ],
    );

    if (job == null) {
      return WorkPanel(
        accent: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header(),
            const SizedBox(height: 10),
            Text(
              tr(
                context,
                'Add a job to plan your paydays and see what you’ll take home.',
                'Añade un trabajo para planear tus cobros y ver lo que te llevarás.',
              ),
            ),
            const SizedBox(height: 10),
            PrismButton(
              label: tr(context, 'Add a job', 'Añadir trabajo'),
              icon: Icons.add,
              tone: PrismButtonTone.filled,
              onPressed: () => showWorkJobEditor(context),
            ),
          ],
        ),
      );
    }

    final ps = job.paySchedule;
    final cur = job.job.currencyCode;
    final fixedLength = ps.periodDays != null;
    Future<void> pickLastPaid() async {
      final d = await showPrismDatePicker(
        context: context,
        initialDate: ps.lastPaid ?? today,
        lastDate: addDays(today, 31),
      );
      if (d != null) await setLastPayday(ref, job, d);
    }

    if (ps.lastPaid == null && fixedLength) {
      return WorkPanel(
        accent: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header(),
            const SizedBox(height: 12),
            Text(
              tr(context, 'When did you last get paid?', '¿Cuándo cobraste por última vez?'),
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              tr(
                context,
                'Pick the date and Prism plans every payday after it — every 2 weeks unless you change it — with what you’ll take home after taxes.',
                'Elige la fecha y Prism planea cada cobro siguiente (cada 2 semanas salvo que lo cambies) con lo que te llevarás tras impuestos.',
              ),
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            PrismButton(
              label: tr(context, 'Set my last payday', 'Indicar mi último cobro'),
              icon: Icons.event_available,
              tone: PrismButtonTone.filled,
              expanded: true,
              onPressed: pickLastPaid,
            ),
          ],
        ),
      );
    }

    final inputs = ref.watch(workInputsProvider);
    final paychecks = ref.watch(paychecksProvider);
    final perYear = paychecksPerYear(ps.type, customDays: ps.customDays);
    final upcoming = upcomingPayPeriods(ps, today, 6);
    final next = upcoming.first;
    final (gross, source) = expectedGross(job: job, pp: next, inputs: inputs, paychecks: paychecks, now: now);
    final est = tax.state == null ? null : estimatePaycheckTax(gross, perYear, tax);
    final daysTo = next.payday.difference(today).inDays;
    final recorded = {
      for (final p in paychecks.where((p) => p.jobId == job.id)) p.periodStart,
    };
    // The most recent payday not recorded yet, for "I got paid".
    final due = upcomingPayPeriods(ps, addDays(today, -60), 12)
        .lastWhereOrNull((p) => !p.payday.isAfter(today) && !recorded.contains(p.start));

    String when(int d) => switch (d) {
      0 => tr(context, 'today', 'hoy'),
      1 => tr(context, 'tomorrow', 'mañana'),
      _ => tr(context, 'in $d days', 'en $d días'),
    };

    final sourceNote = switch (source) {
      GrossSource.usual => tr(context, 'your usual paycheck', 'tu nómina habitual'),
      GrossSource.salary => tr(context, 'your salary', 'tu salario'),
      GrossSource.shifts => tr(context, 'shifts logged and scheduled', 'turnos registrados y programados'),
      GrossSource.lastPaycheck => tr(context, 'your last paycheck', 'tu última nómina'),
      GrossSource.none => tr(context, 'no shifts yet', 'sin turnos aún'),
    };

    return WorkPanel(
      accent: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header(),
          const SizedBox(height: 14),
          Text(tr(context, 'Next payday', 'Próximo cobro'), style: theme.textTheme.labelLarge),
          Text(
            DateFormat.MMMMEEEEd().format(next.payday),
            style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          Text(
            '${when(daysTo)} · ${tr(context, 'for', 'por')} ${workRangeLabel(next.start, next.end)}',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: WorkStatTile(
                  stacked: true,
                  icon: Icons.account_balance_wallet_outlined,
                  label: tr(context, 'Take-home (est.)', 'Neto (est.)'),
                  value: est == null ? '—' : workMoney(est.netCents, cur),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: WorkStatTile(
                  stacked: true,
                  icon: Icons.attach_money,
                  label: tr(context, 'Gross', 'Bruto'),
                  value: workMoney(gross, cur),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: WorkStatTile(
                  stacked: true,
                  icon: Icons.account_balance_outlined,
                  label: tr(context, 'Taxes (est.)', 'Impuestos (est.)'),
                  value: est == null ? '—' : workMoney(est.taxCents, cur),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            tr(context, 'Gross from $sourceNote.', 'Bruto según $sourceNote.'),
            style: theme.textTheme.labelSmall,
          ),
          if (est != null) ...[
            const SizedBox(height: 8),
            PaycheckTaxLines(est: est, currency: cur, state: tax.stateTax!),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final t in const ['weekly', 'biweekly'])
                PrismChip(
                  label: payScheduleLabel(context, t),
                  selected: ps.type == t,
                  onTap: () => _savePay(ref, job, {'type': t}),
                ),
              if (ps.type != 'weekly' && ps.type != 'biweekly')
                PrismChip(label: payScheduleLabel(context, ps.type), selected: true, onTap: () => showWorkJobEditor(context, editing: job)),
              if (fixedLength)
                PrismChip(
                  avatar: const Icon(Icons.event_available, size: 16),
                  label: ps.lastPaid == null
                      ? tr(context, 'Set last payday', 'Último cobro')
                      : tr(
                          context,
                          'Last paid ${DateFormat.MMMd().format(ps.lastPaid!)}',
                          'Último cobro ${DateFormat.MMMd().format(ps.lastPaid!)}',
                        ),
                  selected: false,
                  onTap: pickLastPaid,
                ),
              PrismChip(
                avatar: const Icon(Icons.place_outlined, size: 16),
                label: tax.stateTax == null
                    ? tr(context, 'Choose your state for taxes', 'Elige tu estado para impuestos')
                    : '${tax.stateTax!.name} · ${filingLabel(context, tax.filing)}',
                selected: tax.stateTax == null,
                onTap: () => showWorkTaxSheet(context),
              ),
              PrismChip(
                avatar: const Icon(Icons.edit_outlined, size: 16),
                label: ps.amountCents > 0
                    ? tr(context, 'Usual: ${workMoney(ps.amountCents, cur)}', 'Habitual: ${workMoney(ps.amountCents, cur)}')
                    : tr(context, 'Set a usual amount', 'Importe habitual'),
                selected: false,
                onTap: () => _editUsual(context, ref, job),
              ),
            ],
          ),
          const SizedBox(height: 14),
          WorkSectionHeader(icon: Icons.event_repeat, title: tr(context, 'Scheduled paychecks', 'Nóminas programadas')),
          const SizedBox(height: 4),
          for (final pp in upcoming)
            Builder(
              builder: (context) {
                final (g, _) = expectedGross(job: job, pp: pp, inputs: inputs, paychecks: paychecks, now: now);
                final e = tax.state == null ? null : estimatePaycheckTax(g, perYear, tax);
                final done = recorded.contains(pp.start);
                return InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => showPaycheckEditor(
                    context,
                    job: job,
                    period: pp,
                    estimateCents: g,
                    hoursSec: inputs.summary(pp.start, pp.end, now, jobId: job.id).projected.seconds,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 2),
                    child: Row(
                      children: [
                        Icon(done ? Icons.check_circle : Icons.circle_outlined, size: 18, color: done ? c.primary : c.outline),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                DateFormat.MMMEd().format(pp.payday),
                                style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                              ),
                              Text(workRangeLabel(pp.start, pp.end), style: theme.textTheme.bodySmall),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              workMoney(e?.netCents ?? g, cur),
                              style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                            ),
                            Text(
                              e == null ? tr(context, 'gross', 'bruto') : tr(context, 'take-home', 'neto'),
                              style: theme.textTheme.labelSmall,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          if (due != null) ...[
            const SizedBox(height: 8),
            PrismButton(
              label: tr(
                context,
                'I got paid ${DateFormat.MMMd().format(due.payday)}',
                'Cobré el ${DateFormat.MMMd().format(due.payday)}',
              ),
              icon: Icons.check,
              tone: PrismButtonTone.filled,
              onPressed: () {
                final (g, _) = expectedGross(job: job, pp: due, inputs: inputs, paychecks: paychecks, now: now);
                showPaycheckEditor(
                  context,
                  job: job,
                  period: due,
                  estimateCents: g,
                  hoursSec: inputs.summary(due.start, due.end, now, jobId: job.id).projected.seconds,
                );
              },
            ),
          ],
          const SizedBox(height: 8),
          Text(
            tr(
              context,
              'Estimates use $taxTablesYear federal and state tax rates and assume every paycheck is this size. Your pay stub is the final word.',
              'Las estimaciones usan las tasas federales y estatales de $taxTablesYear y suponen nóminas iguales. Tu nómina real manda.',
            ),
            style: theme.textTheme.labelSmall,
          ),
        ],
      ),
    );
  }
}

Future<void> _editUsual(BuildContext context, WidgetRef ref, JobProfile job) async {
  final ctl = TextEditingController(
    text: job.paySchedule.amountCents == 0 ? '' : (job.paySchedule.amountCents / 100).toStringAsFixed(2),
  );
  final ok = await PrismDialog.show<bool>(
    context: context,
    title: tr(context, 'Usual paycheck (gross)', 'Nómina habitual (bruto)'),
    message: tr(
      context,
      'Leave empty to estimate from your shifts instead.',
      'Déjalo vacío para estimarla según tus turnos.',
    ),
    builder: (_) => PrismTextField(
      controller: ctl,
      autofocus: true,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      prefixText: '${job.job.currencyCode} ',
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
  if (ok == true) await _savePay(ref, job, {'amount': parseMoneyToCents(ctl.text) ?? 0});
  ctl.dispose();
}

/// Federal, Social Security, Medicare, state… one line each.
class PaycheckTaxLines extends StatelessWidget {
  const PaycheckTaxLines({super.key, required this.est, required this.currency, required this.state});
  final PaycheckTax est;
  final String currency;
  final StateTax state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lines = <(String, int)>[
      (tr(context, 'Federal income tax', 'Impuesto federal'), est.federal),
      (tr(context, 'Social Security', 'Seguro Social'), est.socialSecurity),
      ('Medicare', est.medicare),
      if (state.taxesWages) (tr(context, '${state.name} income tax', 'Impuesto de ${state.name}'), est.state),
      for (final l in est.statePayroll) (l.label, l.cents),
      if (est.local > 0) (tr(context, 'Local tax', 'Impuesto local'), est.local),
      if (est.extra > 0) (tr(context, 'Extra withholding', 'Retención extra'), est.extra),
      if (est.pretax > 0) (tr(context, 'Before-tax deductions', 'Deducciones antes de impuestos'), est.pretax),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (label, cents) in lines)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 1),
            child: Row(
              children: [
                Expanded(child: Text(label, style: theme.textTheme.bodySmall)),
                Text('−${workMoney(cents, currency)}', style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        if (!state.taxesWages)
          Text(
            tr(context, '${state.name} has no state income tax on wages.', '${state.name} no cobra impuesto estatal sobre salarios.'),
            style: theme.textTheme.labelSmall,
          ),
        if (state.note != null) Text(state.note!, style: theme.textTheme.labelSmall),
        Text(
          tr(
            context,
            'About ${(est.rate * 100).toStringAsFixed(1)}% of gross goes to taxes.',
            'Cerca del ${(est.rate * 100).toStringAsFixed(1)}% del bruto va a impuestos.',
          ),
          style: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

Future<void> showWorkTaxSheet(BuildContext context) => PrismSheet.show<void>(
  context: context,
  title: tr(context, 'Taxes', 'Impuestos'),
  builder: (_) => const SingleChildScrollView(padding: EdgeInsets.fromLTRB(16, 0, 16, 16), child: WorkTaxForm()),
);

/// State, filing status and the rest; saved as you go.
class WorkTaxForm extends ConsumerStatefulWidget {
  const WorkTaxForm({super.key});

  @override
  ConsumerState<WorkTaxForm> createState() => _WorkTaxFormState();
}

class _WorkTaxFormState extends ConsumerState<WorkTaxForm> {
  late final TaxProfile _p = ref.read(workSettingsProvider).taxProfile;
  late final _pretax = TextEditingController(text: _p.pretaxCents == 0 ? '' : (_p.pretaxCents / 100).toStringAsFixed(2));
  late final _extra = TextEditingController(text: _p.extraCents == 0 ? '' : (_p.extraCents / 100).toStringAsFixed(2));
  late final _local = TextEditingController(text: _p.localPct == 0 ? '' : '${_p.localPct}');
  Timer? _debounce;

  void _set(Map<String, Object?> c) => ref.read(workActionsProvider).saveSettings(c);

  void _typed() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 600), _flush);
  }

  void _flush() => _set({
    'pretax': parseMoneyToCents(_pretax.text) ?? 0,
    'extraWh': parseMoneyToCents(_extra.text) ?? 0,
    'localPct': double.tryParse(_local.text.replaceAll(',', '.').replaceAll('%', '').trim()) ?? 0,
  });

  @override
  void dispose() {
    if (_debounce?.isActive ?? false) {
      _debounce!.cancel();
      _flush();
    }
    for (final c in [_pretax, _extra, _local]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = ref.watch(workSettingsProvider).taxProfile;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PrismSelect<String?>(
          value: p.state,
          labelText: tr(context, 'State you work in', 'Estado donde trabajas'),
          items: [
            PrismSelectItem(value: null, label: tr(context, 'Don’t estimate taxes', 'No estimar impuestos')),
            for (final s in usStates) PrismSelectItem(value: s.code, label: s.name),
          ],
          onChanged: (v) => _set({'taxState': v}),
        ),
        const SizedBox(height: 10),
        Text(tr(context, 'Filing status', 'Estado civil fiscal'), style: theme.textTheme.labelLarge),
        const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final f in FilingStatus.values)
              PrismChip(label: filingLabel(context, f), selected: p.filing == f, onTap: () => _set({'filing': f.name})),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: Text(tr(context, 'Children under 17 / dependents', 'Hijos menores de 17 / dependientes'))),
            PrismIconButton(
              icon: Icons.remove,
              tooltip: tr(context, 'Fewer', 'Menos'),
              onPressed: () => _set({'deps': (p.dependents - 1).clamp(0, 20)}),
            ),
            Text('${p.dependents}', style: theme.textTheme.titleMedium),
            PrismIconButton(
              icon: Icons.add,
              tooltip: tr(context, 'More', 'Más'),
              onPressed: () => _set({'deps': (p.dependents + 1).clamp(0, 20)}),
            ),
          ],
        ),
        const SizedBox(height: 6),
        PrismTextField(
          controller: _pretax,
          labelText: tr(context, 'Before-tax deductions per paycheck', 'Deducciones antes de impuestos por nómina'),
          helperText: tr(context, '401(k), health insurance…', '401(k), seguro médico…'),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => _typed(),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: PrismTextField(
                controller: _local,
                labelText: tr(context, 'City/county tax %', 'Impuesto local %'),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => _typed(),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: PrismTextField(
                controller: _extra,
                labelText: tr(context, 'Extra withheld', 'Retención extra'),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => _typed(),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (p.stateTax?.note case final n?) Text(n, style: theme.textTheme.bodySmall),
        Text(
          tr(
            context,
            'Uses $taxTablesYear federal brackets, Social Security and Medicare, your state’s income tax and any state disability or paid-leave premium. Only US states for now. Nothing leaves your device.',
            'Usa los tramos federales de $taxTablesYear, Seguro Social y Medicare, el impuesto de tu estado y cualquier prima estatal de incapacidad o permiso pagado. Solo estados de EE. UU. por ahora. Nada sale de tu dispositivo.',
          ),
          style: theme.textTheme.labelSmall,
        ),
      ],
    );
  }
}
