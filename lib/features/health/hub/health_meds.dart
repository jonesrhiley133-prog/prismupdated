import 'package:flutter/material.dart';
import 'package:prism_plurality/features/headmates/headmate_data.dart' show Allow;
import 'package:prism_plurality/features/headmates/headmate_rules.dart' show permissionWarning;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import 'package:prism_plurality/features/finance/hub/finance_charts.dart' show FinRing;
import 'package:prism_plurality/features/health/health_model.dart' show healthViewerProvider;
import 'package:prism_plurality/features/health/health_widgets.dart';
import 'package:prism_plurality/features/health/hub/health_hub_data.dart';
import 'package:prism_plurality/features/health/hub/health_med_timeline.dart';
import 'package:prism_plurality/features/health/hub/health_overview.dart' show medFormIcon;
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';

String medStatusLabel(String s, bool es) => switch (s) {
  MedStatus.taken => es ? 'Tomada' : 'Taken',
  MedStatus.late => es ? 'Tomada tarde' : 'Taken late',
  MedStatus.missed => es ? 'Olvidada' : 'Missed',
  MedStatus.skipped => es ? 'Omitida' : 'Skipped',
  MedStatus.unsure => es ? 'No estoy seguro' : 'Not sure',
  MedStatus.notApplicable => es ? 'No aplica' : 'Doesn’t apply',
  MedStatus.corrected => es ? 'Corregida' : 'Corrected',
  _ => s,
};

IconData medStatusIcon(String s) => switch (s) {
  MedStatus.taken => PhosphorIcons.checkCircle(),
  MedStatus.late => PhosphorIcons.clockCountdown(),
  MedStatus.missed => PhosphorIcons.xCircle(),
  MedStatus.skipped => PhosphorIcons.skipForward(),
  MedStatus.unsure => PhosphorIcons.question(),
  MedStatus.notApplicable => PhosphorIcons.minusCircle(),
  _ => PhosphorIcons.pencilSimple(),
};

String medFormLabel(String f, bool es) => switch (f) {
  MedForm.tablet => es ? 'Comprimido' : 'Tablet',
  MedForm.capsule => es ? 'Cápsula' : 'Capsule',
  MedForm.liquid => es ? 'Líquido' : 'Liquid',
  MedForm.injection => es ? 'Inyección' : 'Injection',
  MedForm.inhaler => es ? 'Inhalador' : 'Inhaler',
  MedForm.topical => es ? 'Tópico' : 'Topical',
  MedForm.drops => es ? 'Gotas' : 'Drops',
  MedForm.patch => es ? 'Parche' : 'Patch',
  MedForm.spray => es ? 'Spray' : 'Spray',
  _ => es ? 'Otro' : 'Other',
};

String medSlotLabel(String s, bool es) => switch (s) {
  MedSlot.morning => es ? 'Mañana' : 'Morning',
  MedSlot.afternoon => es ? 'Tarde' : 'Afternoon',
  MedSlot.evening => es ? 'Noche' : 'Evening',
  MedSlot.night => es ? 'Antes de dormir' : 'Night',
  MedSlot.asNeeded => es ? 'Según necesidad' : 'As needed',
  _ => es ? 'Personalizado' : 'Custom',
};

/// Records a dose. If another taken dose of the same medication is already
/// recorded close to this one (another headmate may have logged it), asks
/// first so the body doesn't get a second dose by mistake.
Future<void> confirmDose(BuildContext context, WidgetRef ref, Medication med, String status, {DateTime? scheduled, DateTime? at, String? corrects}) async {
  final es = healthEs(context);
  final when = at ?? DateTime.now();
  if (MedStatus.counts(status) && corrects == null && at == null) {
    final perm = permissionWarning(ref, 'meds');
    if (perm != null) {
      final no = perm.rule == Allow.no;
      final who = perm.member.isEmpty ? (es ? 'Quien está al frente' : 'Whoever is fronting') : perm.member;
      final ok = await PrismDialog.confirm(
        context: context,
        title: no ? (es ? 'Acordado: no' : 'Agreed: not this one') : (es ? 'Consultar primero' : 'Check in first'),
        message: (no
                ? (es ? '$who acordó no encargarse de la medicación.' : '$who agreed not to handle medication.')
                : (es ? '$who acordó consultar al sistema antes de tomar medicación.' : '$who agreed to check with the system before taking medication.')) +
            (perm.note == null || perm.note!.isEmpty ? '' : '\n\n${perm.note}') +
            (es ? '\n\n¿Registrar de todos modos?' : '\n\nRecord it anyway?'),
        confirmLabel: es ? 'Registrar' : 'Record',
        cancelLabel: es ? 'Cancelar' : 'Cancel',
        icon: PhosphorIcons.shieldCheck(),
      );
      if (!ok || !context.mounted) return;
    }
  }
  if (MedStatus.counts(status) && corrects == null) {
    final dup = possibleDuplicate(ref.read(medEventsProvider), med.id, when, scheduled: scheduled);
    if (dup != null) {
      final who = dup.author == null ? null : ref.read(memberNameMapProvider)[dup.author];
      final time = DateFormat.jm(context.dateLocale).format(dup.at);
      final ok = await PrismDialog.confirm(
        context: context,
        title: es ? '¿Ya se registró?' : 'Already recorded?',
        message: es
            ? '${med.name} ya se registró como tomada a las $time${who == null ? '' : ' por $who'}. Comprueba antes de tomar otra dosis. ¿Registrar otra de todos modos?'
            : '${med.name} was already recorded as taken at $time${who == null ? '' : ' by $who'}. Check before taking another dose. Record another anyway?',
        confirmLabel: es ? 'Registrar otra' : 'Record another',
        cancelLabel: es ? 'Cancelar' : 'Cancel',
        icon: PhosphorIcons.warning(),
      );
      if (!ok) return;
    }
  }
  await ref.read(healthHubActionsProvider).logDose(med: med, status: status, scheduled: scheduled, at: when, corrects: corrects);
  if (context.mounted) PrismToast.success(context, message: '${med.name}: ${medStatusLabel(status, es)}');
}

/// Status choices for one scheduled dose: what happened, and when.
Future<void> showDoseSheet(BuildContext context, DoseSlot slot) => PrismSheet.show<void>(
  context: context,
  title: slot.med.name,
  subtitle: '${[?slot.med.strength, ?slot.med.amount].join(' · ')}${slot.med.strength == null && slot.med.amount == null ? '' : ' · '}${DateFormat.jm(context.dateLocale).format(slot.scheduled)}',
  builder: (ctx) => _DoseChoices(med: slot.med, scheduled: slot.scheduled, existing: slot.event),
);

class _DoseChoices extends ConsumerWidget {
  const _DoseChoices({required this.med, this.scheduled, this.existing});
  final Medication med;
  final DateTime? scheduled;
  final MedEvent? existing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final es = healthEs(context);
    final theme = Theme.of(context);
    final names = ref.watch(memberNameMapProvider);
    Future<void> pick(String status, {DateTime? at}) async {
      Navigator.of(context).pop();
      await confirmDose(context, ref, med, status, scheduled: scheduled, at: at, corrects: existing?.id);
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (existing != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: HubInset(
                child: Row(
                  children: [
                    Icon(medStatusIcon(existing!.status)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '${medStatusLabel(existing!.status, es)} · ${DateFormat.jm(context.dateLocale).format(existing!.at)}${existing!.author == null || names[existing!.author] == null ? '' : ' · ${names[existing!.author]}'}',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (existing != null)
            Text(es ? 'Corregir el registro (el anterior se conserva en el historial):' : 'Correct the record (the earlier one stays in the history):', style: theme.textTheme.bodySmall),
          if (med.instructions != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(med.instructions!, style: theme.textTheme.bodySmall)),
          PrismListRow(leading: Icon(PhosphorIcons.checkCircle()), title: Text(es ? 'Tomada ahora' : 'Taken now'), onTap: () => pick(MedStatus.taken)),
          PrismListRow(
            leading: Icon(PhosphorIcons.clock()),
            title: Text(es ? 'Tomada a otra hora' : 'Taken at a different time'),
            onTap: () async {
              final t = await showPrismTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(scheduled ?? DateTime.now()));
              if (t == null) return;
              final d = scheduled ?? DateTime.now();
              final at = DateTime(d.year, d.month, d.day, t.hour, t.minute);
              final late = scheduled != null && at.difference(scheduled!).inMinutes > 60;
              await pick(late ? MedStatus.late : MedStatus.taken, at: at);
            },
          ),
          for (final s in [MedStatus.missed, MedStatus.skipped, MedStatus.unsure, MedStatus.notApplicable])
            PrismListRow(leading: Icon(medStatusIcon(s)), title: Text(medStatusLabel(s, es)), onTap: () => pick(s)),
        ],
      ),
    );
  }
}

/// "Log Med": choose a medication, then record the dose.
Future<void> showLogDoseSheet(BuildContext context) {
  final es = healthEs(context);
  return PrismSheet.show<void>(
    context: context,
    title: es ? 'Registrar una dosis' : 'Log a dose',
    builder: (ctx) => Consumer(
      builder: (ctx, ref, _) {
        final meds = [for (final m in ref.watch(medicationsProvider)) if (!m.archived) m];
        final now = DateTime.now();
        final due = {for (final s in doseSchedule(meds, ref.watch(medEventsProvider), now)) if (s.event == null) s.med.id: s};
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (meds.isEmpty) Text(es ? 'Aún no hay medicamentos.' : 'No medications yet.'),
              for (final m in meds)
                PrismListRow(
                  leading: HubIconBadge(medFormIcon(m.form), size: 36),
                  title: Text(m.name),
                  subtitle: Text([?m.strength, if (due[m.id] != null) '${es ? 'Pendiente' : 'Due'} ${DateFormat.jm(ctx.dateLocale).format(due[m.id]!.scheduled)}', if (m.asNeeded) es ? 'Según necesidad' : 'As needed'].join(' · ')),
                  showChevron: true,
                  onTap: () {
                    Navigator.of(ctx).pop();
                    final s = due[m.id];
                    if (s != null) {
                      showDoseSheet(context, s);
                    } else {
                      PrismSheet.show<void>(context: context, title: m.name, builder: (_) => _DoseChoices(med: m));
                    }
                  },
                ),
              const SizedBox(height: 8),
              PrismButton(
                label: es ? 'Añadir medicamento' : 'Add medication',
                icon: PhosphorIcons.plus(),
                onPressed: () {
                  Navigator.of(ctx).pop();
                  showMedEditor(context);
                },
              ),
            ],
          ),
        );
      },
    ),
  );
}

/// Record a refill: new supply on hand and the next refill date.
Future<void> showRefillSheet(BuildContext context, Medication med) {
  final es = healthEs(context);
  final add = TextEditingController();
  return PrismSheet.show<void>(
    context: context,
    title: es ? 'Reposición: ${med.name}' : 'Refill: ${med.name}',
    builder: (ctx) => Consumer(
      builder: (ctx, ref, _) => Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(ctx).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(med.supply == null ? (es ? 'Sin cantidad registrada.' : 'No supply recorded.') : (es ? 'Quedan ${_n(med.supply!)} ${med.supplyUnit ?? ''}' : '${_n(med.supply!)} ${med.supplyUnit ?? ''} left')),
            HealthFormLabel(es ? 'Cantidad recibida' : 'Amount received'),
            PrismTextField(controller: add, keyboardType: const TextInputType.numberWithOptions(decimal: true), hintText: med.supplyUnit),
            const SizedBox(height: 14),
            PrismButton(
              label: es ? 'Guardar' : 'Save',
              tone: PrismButtonTone.filled,
              expanded: true,
              onPressed: () async {
                final n = double.tryParse(add.text.replaceAll(',', '.'));
                if (n == null) return;
                await ref.read(healthHubActionsProvider).patch(med.record, {'supply': (med.supply ?? 0) + n, 'refill': null});
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
            ),
          ],
        ),
      ),
    ),
  );
}

String _n(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

// ───────────────────────────── Medications page ─────────────────────────────

/// The Medications section: a daily agenda with a date strip and time-of-
/// day sections, then the medication profiles.
class HealthMedsPage extends ConsumerStatefulWidget {
  const HealthMedsPage({super.key});
  @override
  ConsumerState<HealthMedsPage> createState() => _HealthMedsPageState();
}

class _HealthMedsPageState extends ConsumerState<HealthMedsPage> {
  DateTime _day = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final es = healthEs(context);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final all = ref.watch(medicationsProvider);
    final meds = [for (final m in all) if (!m.archived) m];
    final events = ref.watch(medEventsProvider);
    final now = DateTime.now();
    final slots = doseSchedule(meds, events, _day);
    final names = ref.watch(memberNameMapProvider);
    final bySlot = <String, List<DoseSlot>>{};
    for (final s in slots) {
      bySlot.putIfAbsent(s.slot, () => []).add(s);
    }
    final asNeeded = [for (final m in meds) if (m.asNeeded && m.activeOn(_day)) m];
    final dayEvents = [for (final e in events) if (_same(e.at, _day)) e];
    final summary = doseSummary(meds, events, now);
    final today = DateTime(now.year, now.month, now.day);
    final strip = [for (var i = -3; i <= 3; i++) DateTime(_day.year, _day.month, _day.day + i)];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Date strip.
        HubCard(
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(tooltip: es ? 'Anterior' : 'Previous', icon: Icon(PhosphorIcons.caretLeft()), onPressed: () => setState(() => _day = _day.subtract(const Duration(days: 7)))),
                  Expanded(
                    child: Text(DateFormat.yMMMMd(context.dateLocale).format(_day), textAlign: TextAlign.center, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                  ),
                  IconButton(tooltip: es ? 'Siguiente' : 'Next', icon: Icon(PhosphorIcons.caretRight()), onPressed: () => setState(() => _day = _day.add(const Duration(days: 7)))),
                ],
              ),
              Row(
                children: [
                  for (final d in strip)
                    Expanded(
                      child: Semantics(
                        selected: _same(d, _day),
                        button: true,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => setState(() => _day = d),
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 2),
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: _same(d, _day) ? cs.primary : null,
                              borderRadius: BorderRadius.circular(14),
                              border: _same(d, today) && !_same(d, _day) ? Border.all(color: cs.primary) : null,
                            ),
                            child: Column(
                              children: [
                                Text(DateFormat.E(context.dateLocale).format(d), style: theme.textTheme.labelSmall?.copyWith(color: _same(d, _day) ? cs.onPrimary : cs.onSurfaceVariant)),
                                Text('${d.day}', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800, color: _same(d, _day) ? cs.onPrimary : null)),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (summary.scheduled > 0) ...[
          HubCard(
            child: Row(
              children: [
                SizedBox(
                  width: 56,
                  height: 56,
                  child: Stack(alignment: Alignment.center, children: [
                    FinRing(fraction: summary.taken / summary.scheduled, size: 56, showLabel: false),
                    Text('${(summary.taken * 100 / summary.scheduled).round()}%', style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700)),
                  ]),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    es ? '${summary.taken} de ${summary.scheduled} dosis programadas registradas como tomadas en 7 días.' : '${summary.taken} of ${summary.scheduled} scheduled doses recorded as taken over 7 days.',
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (all.isNotEmpty) ...[
          HubInset(
            onTap: () => showMedTimeline(context),
            child: Row(
              children: [
                HubIconBadge(PhosphorIcons.clockCounterClockwise(), size: 38),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(es ? 'Cronología de medicación' : 'Medication timeline', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                      Text(
                        es ? 'Cambios, seguimiento y antes/después' : 'Changes, check-ins and before/after',
                        style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                Icon(PhosphorIcons.caretRight(), size: 16),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (meds.isEmpty)
          HubCard(
            title: es ? 'Medicamentos' : 'Medications',
            icon: PhosphorIcons.pill(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  es
                      ? 'Añade lo que figura en la etiqueta o lo que indicó tu profesional. Prism nunca sugiere dosis.'
                      : 'Add what’s on the label or what your clinician told you. Prism never suggests doses.',
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 10),
                HubDashedButton(label: es ? 'Añadir medicamento' : 'Add medication', icon: PhosphorIcons.plus(), onTap: () => showMedEditor(context)),
              ],
            ),
          ),
        for (final slot in [MedSlot.morning, MedSlot.afternoon, MedSlot.evening, MedSlot.night, MedSlot.custom])
          if (bySlot[slot] != null) ...[
            _SlotHeader(medSlotLabel(slot, es), bySlot[slot]!.where((s) => s.event != null).length, bySlot[slot]!.length),
            for (final s in bySlot[slot]!)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _DoseRow(slot: s, author: s.event?.author == null ? null : names[s.event!.author]),
              ),
          ],
        if (asNeeded.isNotEmpty) ...[
          _SlotHeader(medSlotLabel(MedSlot.asNeeded, es), null, null),
          for (final m in asNeeded)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: HubInset(
                onTap: () => PrismSheet.show<void>(context: context, title: m.name, builder: (_) => _DoseChoices(med: m)),
                child: Row(
                  children: [
                    HubIconBadge(medFormIcon(m.form), size: 38),
                    const SizedBox(width: 10),
                    Expanded(child: Text([m.name, ?m.strength].join(' · '), style: theme.textTheme.titleSmall)),
                    Text(
                      es ? '${dayEvents.where((e) => e.medId == m.id && MedStatus.counts(e.status)).length} hoy' : '${dayEvents.where((e) => e.medId == m.id && MedStatus.counts(e.status)).length} today',
                      style: theme.textTheme.labelMedium,
                    ),
                    const SizedBox(width: 6),
                    Icon(PhosphorIcons.plusCircle(), color: cs.primary),
                  ],
                ),
              ),
            ),
        ],
        if (dayEvents.isNotEmpty) ...[
          _SlotHeader(es ? 'Historial del día' : 'History for this day', null, null),
          HubCard(
            child: Column(
              children: [
                for (final e in dayEvents)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Icon(medStatusIcon(e.status), size: 18, color: cs.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${e.record.title} · ${medStatusLabel(e.status, es)}${e.corrects != null ? (es ? ' (corrección)' : ' (correction)') : ''}',
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                        Text(
                          '${DateFormat.jm(context.dateLocale).format(e.at)}${e.scheduledFor != null && e.scheduledFor!.difference(e.at).inMinutes.abs() > 5 ? ' (${es ? 'prog.' : 'sched.'} ${DateFormat.jm(context.dateLocale).format(e.scheduledFor!)})' : ''}',
                          style: theme.textTheme.labelSmall,
                        ),
                        if (e.author != null && names[e.author] != null) ...[const SizedBox(width: 6), HubPill(names[e.author]!)],
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 8),
        _SlotHeader(es ? 'Perfiles de medicamentos' : 'Medication profiles', null, null),
        for (final m in all)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: HubInset(
              onTap: () => showMedProfile(context, m),
              child: Row(
                children: [
                  HubIconBadge(medFormIcon(m.form), size: 40),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(m.name, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700, decoration: m.archived ? TextDecoration.lineThrough : null)),
                        Text(
                          [
                            ?m.strength,
                            if (m.asNeeded) es ? 'Según necesidad' : 'As needed' else es ? '${m.times.length}× al día' : '${m.times.length}× daily',
                            if (m.daysLeft() != null) es ? '~${m.daysLeft()} días de reserva' : '~${m.daysLeft()} days supply',
                            if (m.archived) es ? 'Archivado' : 'Archived',
                          ].join(' · '),
                          style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  if (m.refillSoon(now)) HubPill(es ? 'Reponer' : 'Refill', icon: PhosphorIcons.bell()),
                  Icon(PhosphorIcons.caretRight(), size: 16),
                ],
              ),
            ),
          ),
        HubDashedButton(label: es ? 'Añadir medicamento' : 'Add medication', icon: PhosphorIcons.plus(), onTap: () => showMedEditor(context)),
      ],
    );
  }
}

bool _same(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

class _SlotHeader extends StatelessWidget {
  const _SlotHeader(this.title, this.done, this.total);
  final String title;
  final int? done;
  final int? total;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
      child: Row(
        children: [
          Expanded(child: Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800))),
          if (total != null) Text('$done/$total', style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}

class _DoseRow extends ConsumerWidget {
  const _DoseRow({required this.slot, this.author});
  final DoseSlot slot;
  final String? author;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final es = healthEs(context);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final m = slot.med;
    final e = slot.event;
    final overdue = e == null && slot.scheduled.isBefore(DateTime.now());
    return HubInset(
      onTap: () => showDoseSheet(context, slot),
      child: Row(
        children: [
          HubIconBadge(medFormIcon(m.form), size: 40, color: m.color == null ? null : Color(m.color!)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(m.name, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                Text(
                  [
                    DateFormat.jm(context.dateLocale).format(slot.scheduled),
                    ?m.strength,
                    ?m.amount,
                    if (e != null && e.scheduledFor != null && e.at.difference(slot.scheduled).inMinutes.abs() > 5) '${es ? 'a las' : 'at'} ${DateFormat.jm(context.dateLocale).format(e.at)}',
                    ?author,
                  ].join(' · '),
                  style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
          if (e != null)
            HubPill(medStatusLabel(e.status, es), icon: medStatusIcon(e.status))
          else if (overdue)
            HubPill(es ? 'Pendiente' : 'Not logged'),
          Checkbox(
            value: e != null && MedStatus.counts(e.status),
            onChanged: (_) => e == null ? confirmDose(context, ref, m, MedStatus.taken, scheduled: slot.scheduled) : showDoseSheet(context, slot),
          ),
        ],
      ),
    );
  }
}

/// A medication's profile: details, schedule, supply and recent history.
Future<void> showMedProfile(BuildContext context, Medication med) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _MedProfile(id: med.id, scroll: scroll),
);

class _MedProfile extends ConsumerWidget {
  const _MedProfile({required this.id, required this.scroll});
  final String id;
  final ScrollController scroll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final es = healthEs(context);
    final theme = Theme.of(context);
    final m = ref.watch(medicationsProvider).where((x) => x.id == id).firstOrNull;
    if (m == null) return Center(child: Text(es ? 'Este medicamento ya no existe.' : 'This medication no longer exists.'));
    final events = [for (final e in ref.watch(medEventsProvider)) if (e.medId == id) e];
    final names = ref.watch(memberNameMapProvider);
    final rows = <(String, String?)>[
      (es ? 'Nombre genérico' : 'Generic name', m.generic),
      (es ? 'Forma' : 'Form', medFormLabel(m.form, es)),
      (es ? 'Concentración' : 'Strength', m.strength),
      (es ? 'Cantidad por toma' : 'Amount per dose', m.amount),
      (es ? 'Indicaciones' : 'Instructions', m.instructions),
      (es ? 'Horario' : 'Schedule', m.asNeeded ? (es ? 'Según necesidad' : 'As needed') : m.times.map((t) => _fmtMin(context, t.minutes)).join(', ')),
      (es ? 'Recetado por' : 'Prescriber', m.prescriber),
      (es ? 'Farmacia' : 'Pharmacy', m.pharmacy),
      (es ? 'Reserva' : 'Supply', m.supply == null ? null : '${_n(m.supply!)} ${m.supplyUnit ?? ''}'),
      (es ? 'Conservación' : 'Storage', m.storage),
      (es ? 'Inquietudes o efectos' : 'Concerns or side effects', m.concerns),
      (es ? 'Notas' : 'Notes', m.notes),
    ];
    return SafeArea(
      child: ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Row(
            children: [
              HubIconBadge(medFormIcon(m.form), size: 52),
              const SizedBox(width: 12),
              Expanded(child: Text(m.name, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800))),
              IconButton(tooltip: es ? 'Editar' : 'Edit', icon: Icon(PhosphorIcons.pencilSimple()), onPressed: () => showMedEditor(context, existing: m)),
            ],
          ),
          const SizedBox(height: 12),
          HubCard(
            child: Column(
              children: [
                for (final r in rows)
                  if (r.$2 != null && r.$2!.trim().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(width: 130, child: Text(r.$1, style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant))),
                          Expanded(child: Text(r.$2!, style: theme.textTheme.bodyMedium)),
                        ],
                      ),
                    ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              PrismButton(label: es ? 'Registrar dosis' : 'Log dose', icon: PhosphorIcons.plus(), tone: PrismButtonTone.filled, onPressed: () => PrismSheet.show<void>(context: context, title: m.name, builder: (_) => _DoseChoices(med: m))),
              PrismButton(label: es ? 'Reposición' : 'Refill', icon: PhosphorIcons.package(), onPressed: () => showRefillSheet(context, m)),
              PrismButton(
                label: m.archived ? (es ? 'Restaurar' : 'Restore') : (es ? 'Archivar' : 'Archive'),
                icon: PhosphorIcons.archive(),
                onPressed: () => ref.read(healthHubActionsProvider).patch(m.record, {
                  'archived': !m.archived,
                  'history': medHistoryAfterArchive(m, !m.archived, author: ref.read(healthViewerProvider)),
                }),
              ),
            ],
          ),
          const SizedBox(height: 12),
          MedChangesCard(med: m),
          HealthFormLabel(es ? 'Historial de dosis' : 'Dose history'),
          if (events.isEmpty) Text(es ? 'Aún no hay registros.' : 'Nothing recorded yet.', style: theme.textTheme.bodySmall),
          for (final e in events.take(40))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Icon(medStatusIcon(e.status), size: 18),
                  const SizedBox(width: 8),
                  Expanded(child: Text('${medStatusLabel(e.status, es)}${e.author != null && names[e.author] != null ? ' · ${names[e.author]}' : ''}${e.note != null ? ' · ${e.note}' : ''}')),
                  Text(DateFormat.MMMd(context.dateLocale).add_jm().format(e.at), style: theme.textTheme.labelSmall),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

String _fmtMin(BuildContext context, int m) => DateFormat.jm(context.dateLocale).format(DateTime(2000, 1, 1, m ~/ 60, m % 60));

// ───────────────────────────── Editor ─────────────────────────────

Future<void> showMedEditor(BuildContext context, {Medication? existing}) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _MedEditor(scroll: scroll, existing: existing),
);

class _MedEditor extends ConsumerStatefulWidget {
  const _MedEditor({required this.scroll, this.existing});
  final ScrollController scroll;
  final Medication? existing;
  @override
  ConsumerState<_MedEditor> createState() => _MedEditorState();
}

class _MedEditorState extends ConsumerState<_MedEditor> {
  Medication? get _e => widget.existing;
  late final _name = TextEditingController(text: _e?.name ?? '');
  late final _generic = TextEditingController(text: _e?.generic ?? '');
  late final _strength = TextEditingController(text: _e?.strength ?? '');
  late final _amount = TextEditingController(text: _e?.amount ?? '');
  late final _instructions = TextEditingController(text: _e?.instructions ?? '');
  late final _prescriber = TextEditingController(text: _e?.prescriber ?? '');
  late final _pharmacy = TextEditingController(text: _e?.pharmacy ?? '');
  late final _storage = TextEditingController(text: _e?.storage ?? '');
  late final _concerns = TextEditingController(text: _e?.concerns ?? '');
  late final _notes = TextEditingController(text: _e?.notes ?? '');
  late final _supply = TextEditingController(text: _e?.supply == null ? '' : _n(_e!.supply!));
  late final _unit = TextEditingController(text: _e?.supplyUnit ?? '');
  late final _perDose = TextEditingController(text: _e?.perDose == null ? '' : _n(_e!.perDose!));
  late String _form = _e?.form ?? MedForm.tablet;
  late bool _asNeeded = _e?.asNeeded ?? false;
  late bool _remind = _e?.remind ?? true;
  late bool _confirm = _e?.confirmFirst ?? false;
  late int _refillDays = _e?.refillRemindDays ?? 5;
  late List<MedTime> _times = [...?_e?.times];
  late DateTime? _start = _e?.start;
  late DateTime? _end = _e?.end;
  late final _reason = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_name, _generic, _strength, _amount, _instructions, _prescriber, _pharmacy, _storage, _concerns, _notes, _supply, _unit, _perDose, _reason]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _t(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
  double? _d(TextEditingController c) => double.tryParse(c.text.trim().replaceAll(',', '.'));

  Future<void> _save() async {
    if (_saving || _name.text.trim().isEmpty) return;
    setState(() => _saving = true);
    final fields = <String, Object?>{
        'generic': _t(_generic),
        'form': _form,
        'strength': _t(_strength),
        'amount': _t(_amount),
        'instructions': _t(_instructions),
        'prescriber': _t(_prescriber),
        'pharmacy': _t(_pharmacy),
        'storage': _t(_storage),
        'concerns': _t(_concerns),
        'supply': _d(_supply),
        'supplyUnit': _t(_unit),
        'perDose': _d(_perDose),
        'asNeeded': _asNeeded,
        'times': _asNeeded ? <Object?>[] : [for (final t in _times) t.toJson()],
        'remind': _remind,
        'confirm': _confirm,
        'refillDays': _refillDays,
        'start': _start?.toIso8601String(),
        'end': _end?.toIso8601String(),
    };
    fields['history'] = medHistoryAfterSave(_e, fields, reason: _t(_reason), author: ref.read(healthViewerProvider));
    await ref.read(healthHubActionsProvider).saveMedication(
      editing: _e?.record,
      name: _name.text,
      notes: _t(_notes),
      fields: fields,
    );
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _addTime([int? index]) async {
    final cur = index == null ? null : _times[index];
    final t = await showPrismTimePicker(context: context, initialTime: cur == null ? const TimeOfDay(hour: 8, minute: 0) : TimeOfDay(hour: cur.minutes ~/ 60, minute: cur.minutes % 60));
    if (t == null) return;
    final next = MedTime(minutes: t.hour * 60 + t.minute, days: cur?.days ?? const [1, 2, 3, 4, 5, 6, 7]);
    setState(() {
      if (index == null) {
        _times = [..._times, next];
      } else {
        _times = [..._times]..[index] = next;
      }
      _times.sort((a, b) => a.minutes.compareTo(b.minutes));
    });
  }

  @override
  Widget build(BuildContext context) {
    final es = healthEs(context);
    final theme = Theme.of(context);
    final df = DateFormat.yMMMd(context.dateLocale);
    final days = es ? ['L', 'M', 'X', 'J', 'V', 'S', 'D'] : ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    Widget field(String label, TextEditingController c, {String? hint, bool optional = true, int lines = 1, TextInputType? kb}) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HealthFormLabel(label, optional: optional),
        PrismTextField(controller: c, hintText: hint, minLines: 1, maxLines: lines, keyboardType: kb, textCapitalization: TextCapitalization.sentences, onChanged: (_) => setState(() {})),
      ],
    );
    return SafeArea(
      child: Column(
        children: [
          HealthSheetBar(title: _e == null ? (es ? 'Nuevo medicamento' : 'New medication') : (es ? 'Editar medicamento' : 'Edit medication'), canSave: _name.text.trim().isNotEmpty && !_saving, onSave: _save),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: ListView(
                  controller: widget.scroll,
                  padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.viewInsetsOf(context).bottom + 32),
                  children: [
                    HubInset(
                      child: Row(
                        children: [
                          Icon(PhosphorIcons.info(), size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              es
                                  ? 'Escribe lo que pone en la etiqueta o lo que indicó tu profesional. Prism nunca sugiere dosis ni horarios.'
                                  : 'Enter what’s on the label or what your clinician told you. Prism never suggests doses or times.',
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    ),
                    field(es ? 'Nombre' : 'Name', _name, optional: false),
                    field(es ? 'Nombre genérico' : 'Generic name', _generic),
                    HealthFormLabel(es ? 'Forma' : 'Form'),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final f in MedForm.values)
                          PrismChip(label: medFormLabel(f, es), avatar: Icon(medFormIcon(f), size: 14), selected: _form == f, onTap: () => setState(() => _form = f)),
                      ],
                    ),
                    field(es ? 'Concentración (de la etiqueta)' : 'Strength (from the label)', _strength, hint: es ? 'p. ej. 50 mg' : 'e.g. 50 mg'),
                    field(es ? 'Cantidad por toma (de la etiqueta)' : 'Amount per dose (from the label)', _amount, hint: es ? 'p. ej. 1 comprimido' : 'e.g. 1 tablet'),
                    field(es ? 'Indicaciones' : 'Instructions', _instructions, hint: es ? 'p. ej. con comida' : 'e.g. with food', lines: 3),
                    const SizedBox(height: 8),
                    PrismSwitchRow(title: es ? 'Según necesidad' : 'Take as needed', subtitle: es ? 'Sin horario fijo' : 'No set schedule', value: _asNeeded, onChanged: (v) => setState(() => _asNeeded = v)),
                    if (!_asNeeded) ...[
                      HealthFormLabel(es ? 'Horario' : 'Schedule'),
                      for (final (i, t) in _times.indexed)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: HubInset(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    InkWell(onTap: () => _addTime(i), child: Text(_fmtMin(context, t.minutes), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
                                    const SizedBox(width: 8),
                                    HubPill(medSlotLabel(t.slotOrAuto, es)),
                                    const Spacer(),
                                    IconButton(tooltip: es ? 'Quitar' : 'Remove', icon: Icon(PhosphorIcons.x(), size: 18), onPressed: () => setState(() => _times = [..._times]..removeAt(i))),
                                  ],
                                ),
                                Wrap(
                                  spacing: 4,
                                  children: [
                                    for (var d = 1; d <= 7; d++)
                                      PrismChip(
                                        label: days[d - 1],
                                        selected: t.days.contains(d),
                                        onTap: () => setState(() {
                                          final next = {...t.days};
                                          next.contains(d) ? next.remove(d) : next.add(d);
                                          if (next.isEmpty) return;
                                          _times = [..._times]..[i] = MedTime(minutes: t.minutes, days: next.toList()..sort(), slot: t.slot);
                                        }),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      HubDashedButton(label: es ? 'Añadir hora' : 'Add time', icon: PhosphorIcons.clock(), onTap: _addTime),
                    ],
                    HealthFormLabel(es ? 'Fechas' : 'Dates', optional: true),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        PrismButton(
                          label: _start == null ? (es ? 'Inicio' : 'Start date') : '${es ? 'Desde' : 'From'} ${df.format(_start!)}',
                          icon: PhosphorIcons.calendarBlank(),
                          density: PrismControlDensity.compact,
                          onPressed: () async {
                            final d = await showPrismDatePicker(context: context, initialDate: _start ?? DateTime.now());
                            if (d != null) setState(() => _start = d);
                          },
                        ),
                        PrismButton(
                          label: _end == null ? (es ? 'Fin' : 'End date') : '${es ? 'Hasta' : 'Until'} ${df.format(_end!)}',
                          icon: PhosphorIcons.calendarCheck(),
                          density: PrismControlDensity.compact,
                          onPressed: () async {
                            final d = await showPrismDatePicker(context: context, initialDate: _end ?? DateTime.now());
                            if (d != null) setState(() => _end = d);
                          },
                        ),
                        if (_end != null) PrismButton(label: es ? 'Sin fin' : 'No end', density: PrismControlDensity.compact, onPressed: () => setState(() => _end = null)),
                      ],
                    ),
                    HealthFormLabel(es ? 'Reserva y reposición' : 'Supply and refills', optional: true),
                    Row(
                      children: [
                        Expanded(child: PrismTextField(controller: _supply, labelText: es ? 'En casa' : 'On hand', keyboardType: const TextInputType.numberWithOptions(decimal: true))),
                        const SizedBox(width: 8),
                        Expanded(child: PrismTextField(controller: _unit, labelText: es ? 'Unidad' : 'Unit', hintText: es ? 'comprimidos' : 'tablets')),
                        const SizedBox(width: 8),
                        Expanded(child: PrismTextField(controller: _perDose, labelText: es ? 'Por toma' : 'Per dose', keyboardType: const TextInputType.numberWithOptions(decimal: true))),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      es ? 'Solo para contar la reserva: se resta al registrar una toma.' : 'Only used to count supply: subtracted when a dose is recorded as taken.',
                      style: theme.textTheme.bodySmall,
                    ),
                    HealthFormLabel(es ? 'Avisar de reponer con' : 'Refill reminder when'),
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final d in [3, 5, 7, 14])
                          PrismChip(label: es ? '$d días' : '$d days left', selected: _refillDays == d, onTap: () => setState(() => _refillDays = d)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    PrismSwitchRow(title: es ? 'Recordatorios de dosis' : 'Dose reminders', value: _remind, onChanged: (v) => setState(() => _remind = v)),
                    PrismSwitchRow(
                      title: es ? 'Preguntar quién la tomó' : 'Ask who took it',
                      subtitle: es ? 'Ayuda a evitar dosis duplicadas entre headmates' : 'Helps avoid double doses between headmates',
                      value: _confirm,
                      onChanged: (v) => setState(() => _confirm = v),
                    ),
                    field(es ? 'Recetado por' : 'Prescriber', _prescriber),
                    field(es ? 'Farmacia' : 'Pharmacy', _pharmacy),
                    field(es ? 'Conservación' : 'Storage', _storage),
                    field(es ? 'Inquietudes o efectos' : 'Concerns or side effects', _concerns, lines: 3),
                    field(es ? 'Notas' : 'Notes', _notes, lines: 4),
                    if (_e != null) field(es ? '¿Por qué cambió? (para la cronología)' : 'Why did it change? (for the timeline)', _reason, hint: es ? 'p. ej. subida indicada por psiquiatría' : 'e.g. increased by my psychiatrist', lines: 2),
                    if (_e != null) ...[
                      const SizedBox(height: 18),
                      PrismButton(
                        label: es ? 'Eliminar medicamento' : 'Delete medication',
                        icon: PhosphorIcons.trash(),
                        tone: PrismButtonTone.destructive,
                        onPressed: () async {
                          final ok = await PrismDialog.confirm(
                            context: context,
                            title: es ? '¿Eliminar ${_e!.name}?' : 'Delete ${_e!.name}?',
                            message: es ? 'El historial de dosis se conserva. Archivar lo oculta sin borrarlo.' : 'Dose history is kept. Archiving hides it without deleting.',
                            confirmLabel: es ? 'Eliminar' : 'Delete',
                            cancelLabel: es ? 'Cancelar' : 'Cancel',
                            destructive: true,
                          );
                          if (!ok) return;
                          await ref.read(healthHubActionsProvider).deleteRecord(_e!.record);
                          if (context.mounted) Navigator.of(context).pop();
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
