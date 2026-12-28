import 'package:prism_plurality/shared/widgets/prism_reveal.dart';
import 'package:prism_plurality/shared/widgets/member_dropdown.dart';
import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:intl/intl.dart';

import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/domain/models/work.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/mood/center/mood_center_widgets.dart' show MoodHeadmateAvatar;
import 'package:prism_plurality/features/work/center/work_calc.dart';
import 'package:prism_plurality/features/work/center/work_data.dart';
import 'package:prism_plurality/features/work/center/work_widgets.dart';
import 'package:prism_plurality/features/work/providers/work_providers.dart';
import 'package:prism_plurality/features/work/utils/money.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/utils/prism_image_picker.dart' show PrismCropSpec;

// ── Common editor chrome ─────────────────────────────────────────────────────

/// A full-screen editor with a title, a Save button and a scrolling body.
class WorkEditorScaffold extends StatelessWidget {
  const WorkEditorScaffold({
    super.key,
    required this.title,
    required this.scroll,
    required this.children,
    this.onSave,
    this.saveLabel,
  });
  final String title;
  final ScrollController scroll;
  final List<Widget> children;
  final VoidCallback? onSave;
  final String? saveLabel;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      PrismSheetTopBar(
        title: title,
        trailing: onSave == null
            ? null
            : PrismButton(
                label: saveLabel ?? tr(context, 'Save', 'Guardar'),
                tone: PrismButtonTone.filled,
                density: PrismControlDensity.compact,
                onPressed: onSave!,
              ),
      ),
      Expanded(
        child: ListView(
          controller: scroll,
          padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + MediaQuery.viewInsetsOf(context).bottom),
          children: children,
        ),
      ),
    ],
  );
}

/// A labelled group inside an editor.
class WorkFormSection extends StatelessWidget {
  const WorkFormSection({super.key, required this.title, required this.children, this.subtitle});
  final String title;
  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: WorkPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            if (subtitle != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  subtitle!,
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ),
            const SizedBox(height: 10),
            for (final (i, c) in children.indexed) ...[if (i > 0) const SizedBox(height: 10), c],
          ],
        ),
      ),
    );
  }
}

/// A tappable field showing a date or time.
class WorkPickerField extends StatelessWidget {
  const WorkPickerField({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
    this.icon,
  });
  final String label;
  final String value;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return WorkInset(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 10)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: theme.textTheme.labelSmall),
                Text(value, style: theme.textTheme.titleSmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Headmate multi-select.
class WorkMemberPicker extends ConsumerWidget {
  const WorkMemberPicker({super.key, required this.selected, required this.onChanged});
  final List<String> selected;
  final ValueChanged<List<String>> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final members = (ref.watch(allMembersProvider).value ?? const <Member>[]).where((m) => m.isActive).toList();
    return MemberDropdown.multi(
      selected: selected.toSet(),
      onChanged: (next) => onChanged([
        for (final id in selected) if (next.contains(id)) id,
        for (final id in next) if (!selected.contains(id)) id,
      ]),
      members: members,
      emptyText: tr(context, 'No headmates yet.', 'Aún no hay headmates.'),
    );
  }
}

String workDateLabel(DateTime d) => DateFormat('EEE, MMM d, y').format(d);

// ── Job picker and clock ─────────────────────────────────────────────────────

/// Chooses which job the pages focus on, or a job to clock in to.
Future<JobProfile?> pickWorkJob(BuildContext context, WidgetRef ref, {bool forClockIn = false}) async {
  final jobs = ref.read(jobProfilesProvider).where((j) => !j.job.isArchived).toList();
  final current = ref.read(workJobFilterProvider);
  final picked = await PrismSheet.show<Object>(
    context: context,
    title: forClockIn ? tr(context, 'Clock in to…', 'Entrar en…') : tr(context, 'Show', 'Mostrar'),
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!forClockIn)
          PrismListRow(
            leading: const Icon(Icons.layers_outlined),
            title: Text(tr(ctx, 'All jobs', 'Todos los trabajos')),
            subtitle: Text(tr(ctx, 'Combined totals', 'Totales combinados')),
            selected: current == null,
            onTap: () => Navigator.of(ctx).pop('all'),
          ),
        for (final j in jobs)
          PrismListRow(
            leading: WorkJobLogo(profile: j, size: 36),
            title: Text(j.name),
            subtitle: Text(
              [
                if (j.title.isNotEmpty) j.title,
                '${workMoney(j.job.hourlyRateCents, j.job.currencyCode)}/h',
              ].join(' · '),
            ),
            selected: !forClockIn && current == j.id,
            onTap: () => Navigator.of(ctx).pop(j),
          ),
        PrismListRow(
          leading: const Icon(Icons.add),
          title: Text(tr(ctx, 'Add job', 'Añadir trabajo')),
          onTap: () {
            Navigator.of(ctx).pop();
            showWorkJobEditor(context);
          },
        ),
        if (!forClockIn)
          PrismListRow(
            leading: const Icon(Icons.badge_outlined),
            title: Text(tr(ctx, 'Manage jobs', 'Gestionar trabajos')),
            showChevron: true,
            onTap: () {
              Navigator.of(ctx).pop();
              showWorkJobs(context);
            },
          ),
      ],
    ),
  );
  if (picked == null) return null;
  if (picked == 'all') {
    ref.read(workJobFilterProvider.notifier).set(null);
    return null;
  }
  final p = picked as JobProfile;
  if (!forClockIn) ref.read(workJobFilterProvider.notifier).set(p.id);
  return p;
}

/// Clocks in, linking a nearby scheduled shift and the current fronter.
Future<void> workClockIn(BuildContext context, WidgetRef ref, Job job) async {
  final settings = ref.read(workSettingsProvider);
  final fronter = settings.autoFronter ? ref.read(currentFronterProvider).value?.id : null;
  final now = DateTime.now();
  final planned = plannedBetween(
    ref.read(scheduledShiftsProvider),
    ref.read(shiftMetaProvider),
    now.subtract(const Duration(hours: 3)),
    now.add(const Duration(hours: 3)),
  ).where((p) => p.jobId == job.id).sortedBy<num>((p) => p.start.difference(now).inSeconds.abs());
  final s = await ref
      .read(workActionsProvider)
      .clockIn(job, memberId: fronter, scheduleKey: planned.firstOrNull?.id);
  if (!context.mounted) return;
  PrismToast.show(
    context,
    message: s == null
        ? tr(context, 'Already clocked in.', 'Ya has entrado.')
        : tr(context, 'Clocked in to ${job.name}', 'Entrada en ${job.name}'),
  );
}

Future<void> workClockOut(BuildContext context, WidgetRef ref, WorkSession s) async {
  final now = DateTime.now();
  final cents = s.estimatedEarningsCentsAt(now);
  await ref.read(workActionsProvider).clockOut(s, at: now);
  if (!context.mounted) return;
  PrismToast.show(
    context,
    message: tr(
      context,
      'Clocked out · ${fmtDuration(s.workedAt(now).inSeconds)} · ${workMoney(cents, s.currencyCode)}',
      'Salida · ${fmtDuration(s.workedAt(now).inSeconds)} · ${workMoney(cents, s.currencyCode)}',
    ),
  );
}

// ── Job editor ───────────────────────────────────────────────────────────────

/// Opens the jobs list (a secondary page) as a sheet.
Future<void> showWorkJobs(BuildContext context) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => Column(
    children: [
      PrismSheetTopBar(title: tr(ctx, 'Jobs', 'Trabajos')),
      Expanded(child: WorkJobsList(scroll: scroll)),
    ],
  ),
);

/// Current and previous jobs, each opening its editor.
class WorkJobsList extends ConsumerWidget {
  const WorkJobsList({super.key, this.scroll, this.shrinkWrap = false});
  final ScrollController? scroll;
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final jobs = ref.watch(jobProfilesProvider);
    final inputs = ref.watch(workInputsProvider);
    final now = DateTime.now();
    final current = jobs.where((j) => j.status != 'former').toList();
    final former = jobs.where((j) => j.status == 'former').toList();
    Widget tile(JobProfile p) {
      final all = inputs.summary(DateTime(2000), addDays(now, 1), now, jobId: p.id).worked;
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: WorkPanel(
          onTap: () => showWorkJobEditor(context, editing: p),
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              WorkJobLogo(profile: p, size: 52),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            p.name,
                            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                        const SizedBox(width: 6),
                        WorkStatusChip(
                          label: statusLabel(context, p.status),
                          color: p.status == 'active' ? workActiveGreen : theme.colorScheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                    Text(
                      [
                        if (p.title.isNotEmpty) p.title,
                        '${workMoney(p.job.hourlyRateCents, p.job.currencyCode)}/h',
                        payScheduleLabel(context, p.paySchedule.type),
                      ].join(' · '),
                      style: theme.textTheme.bodySmall,
                    ),
                    Text(
                      tr(
                        context,
                        '${all.shifts} shifts · ${fmtDuration(all.seconds)} · ${workMoney(all.cents, p.job.currencyCode)} all time',
                        '${all.shifts} turnos · ${fmtDuration(all.seconds)} · ${workMoney(all.cents, p.job.currencyCode)} en total',
                      ),
                      style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      );
    }

    return ListView(
      controller: scroll,
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: shrinkWrap ? EdgeInsets.zero : const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: PrismButton(
            label: tr(context, 'Add job', 'Añadir trabajo'),
            icon: Icons.add,
            density: PrismControlDensity.compact,
            onPressed: () => showWorkJobEditor(context),
          ),
        ),
        const SizedBox(height: 12),
        ...current.map(tile),
        if (former.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
            child: Text(
              tr(context, 'Previous jobs', 'Trabajos anteriores'),
              style: theme.textTheme.titleSmall,
            ),
          ),
          ...former.map(tile),
        ],
      ],
    );
  }
}

String payScheduleLabel(BuildContext context, String t) => switch (t) {
  'weekly' => tr(context, 'Weekly pay', 'Pago semanal'),
  'biweekly' => tr(context, 'Every 2 weeks', 'Cada 2 semanas'),
  'semimonthly' => tr(context, 'Twice a month', 'Dos veces al mes'),
  'monthly' => tr(context, 'Monthly pay', 'Pago mensual'),
  _ => tr(context, 'Custom pay period', 'Periodo personalizado'),
};

Future<void> showWorkJobEditor(BuildContext context, {JobProfile? editing}) =>
    PrismSheet.showFullScreen<void>(
      context: context,
      builder: (ctx, scroll) => WorkJobEditor(editing: editing, scroll: scroll),
    );

class WorkJobEditor extends ConsumerStatefulWidget {
  const WorkJobEditor({super.key, this.editing, required this.scroll});
  final JobProfile? editing;
  final ScrollController scroll;

  @override
  ConsumerState<WorkJobEditor> createState() => _WorkJobEditorState();
}

const _jobColors = [
  'E4002B',
  'F97316',
  'F5B942',
  '4ADE80',
  '2EC4B6',
  '38BDF8',
  '6366F1',
  'A78BFA',
  'EC4899',
  '94A3B8',
];

class _WorkJobEditorState extends ConsumerState<WorkJobEditor> {
  JobProfile? get e => widget.editing;
  late final _name = TextEditingController(text: e?.name ?? '');
  late final _title = TextEditingController(text: e?.title ?? '');
  late final _dept = TextEditingController(text: e?.department ?? '');
  late final _rate = TextEditingController(
    text: e == null ? '' : (e!.job.hourlyRateCents / 100).toStringAsFixed(2),
  );
  late final _shiftPay = TextEditingController(
    text: e == null || e!.perShiftCents == 0 ? '' : (e!.perShiftCents / 100).toStringAsFixed(2),
  );
  late final _salary = TextEditingController(
    text: e == null || e!.salaryCents == 0 ? '' : (e!.salaryCents / 100).toStringAsFixed(2),
  );
  late final _address = TextEditingController(text: e?.address ?? '');
  late final _phone = TextEditingController(text: e?.phone ?? '');
  late final _email = TextEditingController(text: e?.email ?? '');
  late final _manager = TextEditingController(text: e?.manager ?? '');
  late final _notes = TextEditingController(text: e?.job.notes ?? '');
  late final _weekend = TextEditingController(text: _pct(e?.rules.weekendPct));
  late final _evening = TextEditingController(text: _pct(e?.rules.eveningPct));
  late final _holiday = TextEditingController(text: _pct(e?.rules.holidayPct));
  late final _otWeekly = TextEditingController(text: (e?.rules.overtimeWeeklyHours ?? 40).toStringAsFixed(0));
  late final _otDaily = TextEditingController(
    text: e == null || e!.rules.overtimeDailyHours == 0 ? '' : e!.rules.overtimeDailyHours.toStringAsFixed(0),
  );
  late final _otMult = TextEditingController(text: (e?.rules.overtimeMultiplier ?? 1.5).toString());
  late final _lag = TextEditingController(text: '${e?.paySchedule.lagDays ?? 5}');
  late final _customDays = TextEditingController(text: '${e?.paySchedule.customDays ?? 14}');
  late String _currency = e?.job.currencyCode ?? ref.read(workSettingsProvider).currency;
  late String? _color = e?.job.colorHex;
  late String _status = e?.status ?? 'active';
  late String _type = e?.type ?? 'part';
  late String _comp = e?.compType ?? 'hourly';
  late String _payType = e?.paySchedule.type ?? 'biweekly';
  late DateTime? _payAnchor = e?.paySchedule.anchor;
  bool _anchorEdited = false;
  late int _eveningFrom = e?.rules.eveningFromHour ?? 18;
  late bool _ot = e?.rules.overtime ?? false;
  late bool _tips = e?.tipsEnabled ?? false;
  late String? _logo = e?.logo;
  late String? _banner = e?.banner;
  late DateTime? _start = e?.startDate;
  late DateTime? _end = e?.endDate;
  late int _shiftMin = e?.defaultShiftMin ?? 240;
  late int _breakMin = e?.defaultBreakMin ?? 0;
  late bool _breakPaid = e?.defaultBreakPaid ?? false;
  late List<String> _members = [...?e?.members];
  late final List<(String, int)> _positions = [...?e?.positions];

  static String _pct(double? v) =>
      v == null || v == 0 ? '' : v.toStringAsFixed(v.truncateToDouble() == v ? 0 : 1);

  @override
  void dispose() {
    for (final c in [
      _name,
      _title,
      _dept,
      _rate,
      _shiftPay,
      _salary,
      _address,
      _phone,
      _email,
      _manager,
      _notes,
      _weekend,
      _evening,
      _holiday,
      _otWeekly,
      _otDaily,
      _otMult,
      _lag,
      _customDays,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      PrismToast.error(context, message: tr(context, 'Give the job a name.', 'Pon un nombre al trabajo.'));
      return;
    }
    final rate = _rate.text.trim().isEmpty ? 0 : parseMoneyToCents(_rate.text);
    if (rate == null) {
      PrismToast.error(
        context,
        message: tr(context, 'Check the hourly wage.', 'Revisa el salario por hora.'),
      );
      return;
    }
    double num(TextEditingController c) => double.tryParse(c.text.replaceAll(',', '.')) ?? 0;
    await ref
        .read(workActionsProvider)
        .saveJob(
          existing: e?.job,
          name: _name.text,
          rateCents: rate,
          currency: _currency,
          colorHex: _color,
          notes: _notes.text,
          archived: _status == 'former',
          profile: {
            'logo': _logo,
            'banner': _banner,
            'title': _title.text.trim(),
            'status': _status,
            'type': _type,
            'dept': _dept.text.trim(),
            'start': _start == null ? null : dayKey(_start!),
            'end': _end == null ? null : dayKey(_end!),
            'address': _address.text.trim(),
            'phone': _phone.text.trim(),
            'email': _email.text.trim(),
            'manager': _manager.text.trim(),
            'members': _members,
            'shiftMin': _shiftMin,
            'breakMin': _breakMin,
            'breakPaid': _breakPaid,
            'comp': _comp,
            'shiftCents': parseMoneyToCents(_shiftPay.text) ?? 0,
            'salaryCents': parseMoneyToCents(_salary.text) ?? 0,
            'positions': [
              for (final (n, c) in _positions) {'name': n, 'cents': c},
            ],
            'pay': {
              'type': _payType,
              'anchor': _payAnchor == null ? null : dayKey(_payAnchor!),
              'lag': int.tryParse(_lag.text) ?? 5,
              'days': int.tryParse(_customDays.text) ?? 14,
              'lastPaid': _anchorEdited || e?.paySchedule.lastPaid == null ? null : dayKey(e!.paySchedule.lastPaid!),
              'amount': e?.paySchedule.amountCents ?? 0,
            },
            'diff': {
              'weekend': num(_weekend),
              'evening': num(_evening),
              'eveningFrom': _eveningFrom,
              'holiday': num(_holiday),
            },
            'ot': {
              'on': _ot,
              'weekly': num(_otWeekly) == 0 ? 40 : num(_otWeekly),
              'daily': num(_otDaily),
              'mult': num(_otMult) == 0 ? 1.5 : num(_otMult),
            },
            'tips': _tips,
          },
        );
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final ok = await PrismDialog.confirm(
      context: context,
      title: tr(context, 'Archive or delete?', '¿Archivar o borrar?'),
      message: tr(
        context,
        'Deleting removes the job but keeps its shifts and paychecks. Archiving is usually better: it keeps everything and moves the job to Previous jobs.',
        'Borrar quita el trabajo pero conserva turnos y nóminas. Archivar suele ser mejor.',
      ),
      confirmLabel: tr(context, 'Delete job', 'Borrar trabajo'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    await ref.read(workNotifierProvider.notifier).deleteJob(e!.id);
    if (mounted) Navigator.of(context).pop();
  }

  Future<DateTime?> _date(DateTime? initial) =>
      showPrismDatePicker(context: context, initialDate: initial ?? DateTime.now());

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cur = NumberFormat.simpleCurrency(name: _currency).currencySymbol;
    String? d(DateTime? x) => x == null ? null : workDateLabel(x);
    return WorkEditorScaffold(
      title: e == null ? tr(context, 'New job', 'Nuevo trabajo') : tr(context, 'Edit job', 'Editar trabajo'),
      scroll: widget.scroll,
      onSave: _save,
      children: [
        WorkFormSection(
          title: tr(context, 'Employer', 'Empresa'),
          children: [
            Row(
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () async {
                    final id = await PrismMedia.pickImage(ref, spec: PrismCropSpec.square);
                    if (id != null) setState(() => _logo = id);
                  },
                  child: _logo == null
                      ? Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: theme.colorScheme.onSurface.withValues(alpha: 0.25)),
                          ),
                          child: const Icon(Icons.add_photo_alternate_outlined),
                        )
                      : WorkJobLogo(profile: _previewProfile(), size: 72, radius: 16),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tr(context, 'Logo', 'Logo'), style: theme.textTheme.labelLarge),
                      Wrap(
                        spacing: 6,
                        children: [
                          if (_logo != null)
                            PrismChip(
                              label: tr(context, 'Re-crop', 'Recortar'),
                              selected: false,
                              onTap: () async {
                                final id = await PrismMedia.recropImage(
                                  ref,
                                  _logo!,
                                  spec: PrismCropSpec.square,
                                );
                                if (id != null) setState(() => _logo = id);
                              },
                            ),
                          if (_logo != null)
                            PrismChip(
                              label: tr(context, 'Remove', 'Quitar'),
                              selected: false,
                              onTap: () => setState(() => _logo = null),
                            ),
                          PrismChip(
                            label: _banner == null
                                ? tr(context, 'Add banner', 'Añadir portada')
                                : tr(context, 'Remove banner', 'Quitar portada'),
                            selected: false,
                            onTap: () async {
                              if (_banner != null) return setState(() => _banner = null);
                              final id = await PrismMedia.pickImage(ref, spec: PrismCropSpec.banner);
                              if (id != null) setState(() => _banner = id);
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            PrismTextField(
              controller: _name,
              labelText: tr(context, 'Employer name', 'Nombre de la empresa'),
              textCapitalization: TextCapitalization.words,
            ),
            PrismTextField(
              controller: _title,
              labelText: tr(context, 'Job title', 'Puesto'),
              textCapitalization: TextCapitalization.words,
            ),
            PrismTextField(
              controller: _dept,
              labelText: tr(context, 'Department (optional)', 'Departamento (opcional)'),
            ),
            Row(
              children: [
                Expanded(
                  child: PrismSelect<String>(
                    value: _status,
                    labelText: tr(context, 'Status', 'Estado'),
                    items: [
                      for (final s in employmentStatuses)
                        PrismSelectItem(value: s, label: statusLabel(context, s)),
                    ],
                    onChanged: (v) => setState(() => _status = v ?? _status),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: PrismSelect<String>(
                    value: _type,
                    labelText: tr(context, 'Type', 'Tipo'),
                    items: [
                      for (final t in employmentTypes)
                        PrismSelectItem(value: t, label: _typeLabel(context, t)),
                    ],
                    onChanged: (v) => setState(() => _type = v ?? _type),
                  ),
                ),
              ],
            ),
            Text(tr(context, 'Colour', 'Color'), style: theme.textTheme.labelLarge),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final hex in _jobColors)
                  GestureDetector(
                    onTap: () => setState(() => _color = '#$hex'),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(int.parse('FF$hex', radix: 16)),
                        border: Border.all(
                          color: _color?.toUpperCase() == '#$hex'
                              ? theme.colorScheme.onSurface
                              : Colors.transparent,
                          width: 2.5,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: WorkPickerField(
                    label: tr(context, 'Started', 'Inicio'),
                    value: d(_start) ?? '—',
                    icon: Icons.event,
                    onTap: () async {
                      final x = await _date(_start);
                      if (x != null) setState(() => _start = x);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: WorkPickerField(
                    label: tr(context, 'Ended', 'Fin'),
                    value: d(_end) ?? '—',
                    icon: Icons.event_busy,
                    onTap: () async {
                      final x = await _date(_end);
                      if (x != null) setState(() => _end = x);
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
        WorkFormSection(
          title: tr(context, 'Pay', 'Pago'),
          subtitle: tr(
            context,
            'A new wage applies from today. Earlier shifts keep the rate they were worked at.',
            'Un salario nuevo cuenta desde hoy. Los turnos anteriores conservan su tarifa.',
          ),
          children: [
            PrismSegmentedControl<String>(
              segments: [
                PrismSegment(value: 'hourly', label: tr(context, 'Hourly', 'Por hora')),
                PrismSegment(value: 'shift', label: tr(context, 'Per shift', 'Por turno')),
                PrismSegment(value: 'salary', label: tr(context, 'Salary', 'Salario')),
              ],
              selected: _comp,
              onChanged: (v) => setState(() => _comp = v),
            ),
            Row(
              children: [
                Expanded(
                  child: PrismTextField(
                    controller: _rate,
                    labelText: tr(context, 'Hourly wage', 'Salario por hora'),
                    prefixIcon: Padding(padding: const EdgeInsets.all(14), child: Text(cur)),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 110,
                  child: PrismSelect<String>(
                    value: commonCurrencies.contains(_currency) ? _currency : 'USD',
                    labelText: tr(context, 'Currency', 'Moneda'),
                    items: [for (final c in commonCurrencies) PrismSelectItem(value: c, label: c)],
                    onChanged: (v) => setState(() => _currency = v ?? _currency),
                  ),
                ),
              ],
            ),
            if (_comp == 'shift')
              PrismTextField(
                controller: _shiftPay,
                labelText: tr(context, 'Pay per shift', 'Pago por turno'),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
              ),
            if (_comp == 'salary')
              PrismTextField(
                controller: _salary,
                labelText: tr(context, 'Yearly salary (for reference)', 'Salario anual (referencia)'),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
              ),
            if (e != null && e!.rateHistory.length > 1)
              Text(
                '${tr(context, 'Wage history', 'Historial')}: ${e!.rateHistory.map((r) => '${DateFormat('MMM y').format(r.$1)} ${workMoney(r.$2, _currency)}').join(' → ')}',
                style: theme.textTheme.bodySmall,
              ),
            Text(
              tr(context, 'Positions with their own rate', 'Puestos con tarifa propia'),
              style: theme.textTheme.labelLarge,
            ),
            for (final (i, (n, c)) in _positions.indexed)
              Row(
                children: [
                  Expanded(child: Text('$n · ${workMoney(c, _currency)}/h')),
                  PrismIconButton(
                    icon: Icons.close,
                    tooltip: tr(context, 'Remove', 'Quitar'),
                    onPressed: () => setState(() => _positions.removeAt(i)),
                  ),
                ],
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: PrismButton(
                label: tr(context, 'Add position', 'Añadir puesto'),
                icon: Icons.add,
                density: PrismControlDensity.compact,
                onPressed: () async {
                  final rateLabel = tr(context, 'Hourly rate', 'Tarifa por hora');
                  final n = await _ask(tr(context, 'Position name', 'Nombre del puesto'));
                  if (n == null || !mounted) return;
                  final c = parseMoneyToCents(await _ask(rateLabel) ?? '');
                  if (c != null) setState(() => _positions.add((n, c)));
                },
              ),
            ),
            PrismSwitchRow(
              title: tr(context, 'I get tips', 'Recibo propinas'),
              value: _tips,
              onChanged: (v) => setState(() => _tips = v),
            ),
          ],
        ),
        WorkFormSection(
          title: tr(context, 'Pay schedule', 'Calendario de pago'),
          children: [
            PrismSelect<String>(
              value: _payType,
              labelText: tr(context, 'How often you’re paid', 'Frecuencia de pago'),
              items: [
                for (final t in payScheduleTypes)
                  PrismSelectItem(value: t, label: payScheduleLabel(context, t)),
              ],
              onChanged: (v) => setState(() => _payType = v ?? _payType),
            ),
            if (_payType != 'semimonthly' && _payType != 'monthly')
              WorkPickerField(
                label: tr(context, 'A pay period starts on', 'Un periodo empieza el'),
                value: d(_payAnchor) ?? tr(context, 'Choose a date', 'Elige una fecha'),
                icon: Icons.event_repeat,
                onTap: () async {
                  final x = await _date(_payAnchor);
                  if (x != null) {
                    setState(() {
                      _payAnchor = x;
                      _anchorEdited = true;
                    });
                  }
                },
              ),
            Row(
              children: [
                Expanded(
                  child: PrismTextField(
                    controller: _lag,
                    labelText: tr(context, 'Paid days after period ends', 'Días hasta el pago'),
                    keyboardType: TextInputType.number,
                  ),
                ),
                if (_payType == 'custom') ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: PrismTextField(
                      controller: _customDays,
                      labelText: tr(context, 'Days per period', 'Días por periodo'),
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
        WorkFormSection(
          title: tr(context, 'Extra pay rules', 'Pluses'),
          subtitle: tr(
            context,
            'Optional. Leave blank if they don’t apply.',
            'Opcional. Déjalo vacío si no aplica.',
          ),
          children: [
            Row(
              children: [
                Expanded(
                  child: PrismTextField(
                    controller: _weekend,
                    labelText: tr(context, 'Weekend +%', 'Fin de semana +%'),
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: PrismTextField(
                    controller: _holiday,
                    labelText: tr(context, 'Holiday +%', 'Festivo +%'),
                    keyboardType: TextInputType.number,
                  ),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: PrismTextField(
                    controller: _evening,
                    labelText: tr(context, 'Evening +%', 'Noche +%'),
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: PrismSelect<int>(
                    value: _eveningFrom,
                    labelText: tr(context, 'Evening from', 'Noche desde'),
                    items: [
                      for (var h = 14; h <= 23; h++)
                        PrismSelectItem(value: h, label: DateFormat.j().format(DateTime(2000, 1, 1, h))),
                    ],
                    onChanged: (v) => setState(() => _eveningFrom = v ?? 18),
                  ),
                ),
              ],
            ),
            PrismSwitchRow(
              title: tr(context, 'Overtime', 'Horas extra'),
              value: _ot,
              onChanged: (v) => setState(() => _ot = v),
            ),
            if (_ot)
              Row(
                children: [
                  Expanded(
                    child: PrismTextField(
                      controller: _otWeekly,
                      labelText: tr(context, 'After hrs/week', 'Tras h/semana'),
                      keyboardType: TextInputType.number,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: PrismTextField(
                      controller: _otDaily,
                      labelText: tr(context, 'After hrs/day', 'Tras h/día'),
                      keyboardType: TextInputType.number,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: PrismTextField(
                      controller: _otMult,
                      labelText: '×',
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    ),
                  ),
                ],
              ),
          ],
        ),
        WorkFormSection(
          title: tr(context, 'Shift defaults', 'Valores por defecto'),
          children: [
            Row(
              children: [
                Expanded(
                  child: PrismSelect<int>(
                    value: _shiftMin,
                    labelText: tr(context, 'Usual shift', 'Turno habitual'),
                    items: [
                      for (var m = 60; m <= 720; m += 30)
                        PrismSelectItem(value: m, label: fmtDuration(m * 60)),
                    ],
                    onChanged: (v) => setState(() => _shiftMin = v ?? 240),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: PrismSelect<int>(
                    value: _breakMin,
                    labelText: tr(context, 'Usual break', 'Descanso habitual'),
                    items: [
                      for (final m in const [0, 10, 15, 20, 30, 35, 45, 60])
                        PrismSelectItem(value: m, label: m == 0 ? tr(context, 'None', 'Ninguno') : '${m}m'),
                    ],
                    onChanged: (v) => setState(() => _breakMin = v ?? 0),
                  ),
                ),
              ],
            ),
            PrismSwitchRow(
              title: tr(context, 'Breaks are paid', 'Descansos pagados'),
              value: _breakPaid,
              onChanged: (v) => setState(() => _breakPaid = v),
            ),
          ],
        ),
        WorkFormSection(
          title: tr(context, 'Workplace', 'Lugar de trabajo'),
          children: [
            PrismTextField(controller: _address, labelText: tr(context, 'Address', 'Dirección')),
            PrismTextField(controller: _manager, labelText: tr(context, 'Manager', 'Responsable')),
            Row(
              children: [
                Expanded(
                  child: PrismTextField(
                    controller: _phone,
                    labelText: tr(context, 'Phone', 'Teléfono'),
                    keyboardType: TextInputType.phone,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: PrismTextField(
                    controller: _email,
                    labelText: 'Email',
                    keyboardType: TextInputType.emailAddress,
                  ),
                ),
              ],
            ),
          ],
        ),
        WorkFormSection(
          title: tr(context, 'Headmates who work here', 'Headmates que trabajan aquí'),
          children: [WorkMemberPicker(selected: _members, onChanged: (v) => setState(() => _members = v))],
        ),
        WorkFormSection(
          title: tr(context, 'Notes', 'Notas'),
          children: [
            PrismTextField(
              controller: _notes,
              minLines: 2,
              maxLines: 6,
              hintText: tr(context, 'Anything worth remembering', 'Lo que quieras recordar'),
            ),
          ],
        ),
        if (e != null)
          PrismButton(
            label: tr(context, 'Delete job', 'Borrar trabajo'),
            icon: Icons.delete_outline,
            tone: PrismButtonTone.destructive,
            onPressed: _delete,
          ),
      ],
    );
  }

  JobProfile _previewProfile() => JobProfile(
    Job(
      id: 'preview',
      name: _name.text,
      colorHex: _color,
      createdAt: DateTime(2000),
      modifiedAt: DateTime(2000),
    ),
    null,
  ).withLogo(_logo);

  Future<String?> _ask(String label) async {
    final c = TextEditingController();
    final ok = await PrismDialog.show<bool>(
      context: context,
      title: label,
      builder: (ctx) => PrismTextField(controller: c, autofocus: true),
      actions: [
        PrismButton(
          label: tr(context, 'Cancel', 'Cancelar'),
          onPressed: () => Navigator.of(context, rootNavigator: true).pop(false),
        ),
        PrismButton(
          label: 'OK',
          tone: PrismButtonTone.filled,
          onPressed: () => Navigator.of(context, rootNavigator: true).pop(true),
        ),
      ],
    );
    final t = c.text.trim();
    c.dispose();
    return ok == true && t.isNotEmpty ? t : null;
  }
}

String _typeLabel(BuildContext context, String t) => switch (t) {
  'part' => tr(context, 'Part-time', 'Media jornada'),
  'full' => tr(context, 'Full-time', 'Jornada completa'),
  'casual' => tr(context, 'Casual', 'Eventual'),
  'seasonal' => tr(context, 'Seasonal', 'Temporada'),
  'contract' => tr(context, 'Contract', 'Contrato'),
  'intern' => tr(context, 'Internship', 'Prácticas'),
  'volunteer' => tr(context, 'Volunteer', 'Voluntariado'),
  _ => tr(context, 'Other', 'Otro'),
};

extension JobProfilePreview on JobProfile {
  /// A copy that shows [logo] (for editor previews).
  JobProfile withLogo(String? logo) => _LogoProfile(job, record, logo);
}

class _LogoProfile extends JobProfile {
  _LogoProfile(super.job, super.record, this._logo);
  final String? _logo;
  @override
  String? get logo => _logo;
}

// ── Shift editor ─────────────────────────────────────────────────────────────

Future<void> showWorkShiftEditor(
  BuildContext context, {
  WorkSession? editing,
  DateTime? day,
  PlannedShift? fromPlan,
}) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => WorkShiftEditor(editing: editing, day: day, fromPlan: fromPlan, scroll: scroll),
);

class WorkShiftEditor extends ConsumerStatefulWidget {
  const WorkShiftEditor({super.key, this.editing, this.day, this.fromPlan, required this.scroll});
  final WorkSession? editing;
  final DateTime? day;
  final PlannedShift? fromPlan;
  final ScrollController scroll;

  @override
  ConsumerState<WorkShiftEditor> createState() => _WorkShiftEditorState();
}

class _WorkShiftEditorState extends ConsumerState<WorkShiftEditor> {
  late final WorkSession? _e = widget.editing;
  late final ShiftMeta? _m = _e == null ? null : ref.read(shiftMetaProvider)[_e.id];
  late String? _jobId;
  late DateTime _start;
  late DateTime? _end;
  late List<WorkBreak> _breaks;
  late int _untimed;
  late final _rate = TextEditingController();
  late final _tips = TextEditingController(
    text: _m == null || _m.tipsCents == 0 ? '' : (_m.tipsCents / 100).toStringAsFixed(2),
  );
  late final _bonus = TextEditingController(
    text: _m == null || _m.bonusCents == 0 ? '' : (_m.bonusCents / 100).toStringAsFixed(2),
  );
  late final _extra = TextEditingController(
    text: _m == null || _m.extraCents == 0 ? '' : (_m.extraCents / 100).toStringAsFixed(2),
  );
  late final _note = TextEditingController(text: _e?.note ?? '');
  late final _tags = TextEditingController(text: _m?.tags.join(', ') ?? '');
  late String? _position = _m?.position;
  late List<String> _members = [...?_m?.members, if (_m == null && _e?.memberId != null) _e!.memberId!];
  late int? _mood = _m?.mood;
  late int? _energy = _m?.energy;
  late final List<String> _files = [...?_m?.attachments];

  @override
  void initState() {
    super.initState();
    final jobs = ref.read(jobProfilesProvider).where((j) => !j.job.isArchived).toList();
    final filter = ref.read(workJobFilterProvider);
    final plan = widget.fromPlan;
    _jobId = _e?.jobId ?? plan?.jobId ?? filter ?? jobs.firstOrNull?.id;
    final p = ref.read(jobProfileByIdProvider)[_jobId];
    if (_e != null) {
      _start = _e.startedAt;
      _end = _e.endedAt;
      _breaks = [...?_m?.breaks];
      final timed = _breaks.where((b) => !b.paid).fold<int>(0, (n, b) => n + b.seconds);
      _untimed = math.max(0, _e.breakSeconds - timed);
      _rate.text = (_e.hourlyRateCents / 100).toStringAsFixed(2);
    } else if (plan != null) {
      _start = plan.start;
      _end = plan.end;
      _breaks = const [];
      _untimed = plan.unpaidBreakSeconds;
      _rate.text = ((plan.rateCents > 0 ? plan.rateCents : p?.job.hourlyRateCents ?? 0) / 100)
          .toStringAsFixed(2);
    } else {
      final d = widget.day ?? DateTime.now();
      _start = DateTime(d.year, d.month, d.day, 17);
      _end = _start.add(Duration(minutes: p?.defaultShiftMin ?? 240));
      _breaks = const [];
      _untimed = (p?.defaultBreakPaid ?? false) ? 0 : (p?.defaultBreakMin ?? 0) * 60;
      _rate.text = ((p?.job.hourlyRateCents ?? 0) / 100).toStringAsFixed(2);
    }
  }

  @override
  void dispose() {
    for (final c in [_rate, _tips, _bonus, _extra, _note, _tags]) {
      c.dispose();
    }
    super.dispose();
  }

  int get _elapsed => (_end ?? DateTime.now()).difference(_start).inSeconds;
  int get _unpaid => _breaks.where((b) => !b.paid).fold<int>(0, (n, b) => n + b.seconds) + _untimed;
  int get _paid => math.max(0, _elapsed - _unpaid);

  List<String> _warnings(List<WorkSession> all) {
    final w = <String>[];
    if (_end != null && !_end!.isAfter(_start)) {
      w.add(tr(context, 'The end is before the start.', 'El final es antes del inicio.'));
    }
    if (_unpaid > _elapsed) {
      w.add(tr(context, 'Breaks are longer than the shift.', 'Los descansos superan el turno.'));
    }
    for (final b in _breaks) {
      if (b.start.isBefore(_start) || (_end != null && b.end.isAfter(_end!))) {
        w.add(tr(context, 'A break is outside the shift.', 'Un descanso está fuera del turno.'));
        break;
      }
    }
    final end = _end ?? DateTime.now();
    final overlap = all.firstWhereOrNull(
      (s) => s.id != _e?.id && s.startedAt.isBefore(end) && (s.endedAt ?? DateTime.now()).isAfter(_start),
    );
    if (overlap != null) {
      w.add(
        tr(
          context,
          'Overlaps another shift (${DateFormat.jm().format(overlap.startedAt)}). Both will count.',
          'Se solapa con otro turno (${DateFormat.jm().format(overlap.startedAt)}).',
        ),
      );
    }
    if (_paid > 16 * 3600) {
      w.add(
        tr(context, 'That’s a very long shift. Is the end right?', 'Turno muy largo. ¿Es correcto el final?'),
      );
    }
    return w;
  }

  Future<void> _pickDate() async {
    final d = await showPrismDatePicker(context: context, initialDate: _start);
    if (d == null) return;
    final shift = DateTime(d.year, d.month, d.day, _start.hour, _start.minute).difference(_start);
    setState(() {
      _start = _start.add(shift);
      _end = _end?.add(shift);
      _breaks = [for (final b in _breaks) WorkBreak(b.start.add(shift), b.end.add(shift), paid: b.paid)];
    });
  }

  Future<DateTime?> _pickTime(DateTime base, {DateTime? after}) async {
    final t = await showPrismTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(base));
    if (t == null) return null;
    var x = DateTime(_start.year, _start.month, _start.day, t.hour, t.minute);
    if (after != null && !x.isAfter(after)) x = x.add(const Duration(days: 1));
    return x;
  }

  Future<void> _addBreak() async {
    final mid = _start.add(Duration(seconds: _elapsed ~/ 2));
    final s = await _pickTime(mid, after: _start.subtract(const Duration(minutes: 1)));
    if (s == null || !mounted) return;
    final e = await _pickTime(s.add(const Duration(minutes: 30)), after: s);
    if (e == null || !mounted) return;
    final paid = await PrismDialog.confirm(
      context: context,
      title: tr(context, 'Was this break paid?', '¿Era un descanso pagado?'),
      confirmLabel: tr(context, 'Paid', 'Pagado'),
      cancelLabel: tr(context, 'Unpaid', 'Sin pagar'),
    );
    setState(
      () => _breaks = [..._breaks, WorkBreak(s, e, paid: paid)]..sort((a, b) => a.start.compareTo(b.start)),
    );
  }

  Future<void> _save() async {
    final job = ref.read(jobByIdProvider)[_jobId];
    final rate = parseMoneyToCents(_rate.text);
    if (job == null || rate == null) {
      PrismToast.error(context, message: tr(context, 'Pick a job and a wage.', 'Elige trabajo y salario.'));
      return;
    }
    if (_end != null && !_end!.isAfter(_start)) {
      PrismToast.error(
        context,
        message: tr(context, 'The end must be after the start.', 'El final debe ser posterior.'),
      );
      return;
    }
    await ref
        .read(workActionsProvider)
        .saveShift(
          existing: _e,
          job: job,
          start: _start,
          end: _end,
          rateCents: rate,
          breaks: _breaks,
          untimedUnpaidBreakSec: _untimed,
          note: _note.text,
          memberId: _members.firstOrNull,
          meta: {
            'tips': parseMoneyToCents(_tips.text) ?? 0,
            'bonus': parseMoneyToCents(_bonus.text) ?? 0,
            'extra': parseMoneyToCents(_extra.text) ?? 0,
            'position': _position,
            'members': _members,
            'mood': _mood,
            'energy': _energy,
            'files': _files,
            if (widget.fromPlan != null) 'schedule': widget.fromPlan!.id,
          },
        );
    final tags = _tags.text.split(',').map((t) => t.trim()).where((t) => t.isNotEmpty).toList();
    final id = _e?.id;
    if (id != null || tags.isNotEmpty) {
      final m = ref.read(shiftMetaProvider)[id ?? ''];
      if (m != null) await ref.read(workActionsProvider).save(m.record.copyWith(tags: tags));
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final jobs = ref.watch(jobProfilesProvider);
    final p = ref.watch(jobProfileByIdProvider)[_jobId];
    final cur = p?.job.currencyCode ?? 'USD';
    final all = ref.watch(workSessionsProvider).value ?? const <WorkSession>[];
    final warnings = _warnings(all);
    final rate = parseMoneyToCents(_rate.text) ?? 0;
    final base = estimateEarningsCents(_paid, rate);
    final extras =
        (parseMoneyToCents(_tips.text) ?? 0) +
        (parseMoneyToCents(_bonus.text) ?? 0) +
        (parseMoneyToCents(_extra.text) ?? 0);
    String t(DateTime x) => DateFormat.jm().format(x);
    return WorkEditorScaffold(
      title: _e == null
          ? tr(context, 'Add shift', 'Añadir turno')
          : tr(context, 'Edit shift', 'Editar turno'),
      scroll: widget.scroll,
      onSave: _save,
      children: [
        WorkFormSection(
          title: tr(context, 'When', 'Cuándo'),
          children: [
            PrismSelect<String>(
              value: _jobId,
              labelText: tr(context, 'Job', 'Trabajo'),
              items: [for (final j in jobs) PrismSelectItem(value: j.id, label: j.name)],
              onChanged: (v) => setState(() {
                _jobId = v;
                final np = ref.read(jobProfileByIdProvider)[v];
                if (_e == null && np != null) _rate.text = (np.job.hourlyRateCents / 100).toStringAsFixed(2);
              }),
            ),
            WorkPickerField(
              label: tr(context, 'Date', 'Fecha'),
              value: workDateLabel(_start),
              icon: Icons.event,
              onTap: _pickDate,
            ),
            Row(
              children: [
                Expanded(
                  child: WorkPickerField(
                    label: tr(context, 'Start', 'Inicio'),
                    value: t(_start),
                    icon: Icons.login,
                    onTap: () async {
                      final x = await _pickTime(_start);
                      if (x == null) return;
                      setState(() {
                        final len = _end?.difference(_start);
                        _start = x;
                        if (_end != null && !_end!.isAfter(x)) _end = x.add(len ?? const Duration(hours: 4));
                      });
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: WorkPickerField(
                    label: tr(context, 'End', 'Fin'),
                    value: _end == null
                        ? tr(context, 'Still working', 'En curso')
                        : '${t(_end!)}${dayOf(_end!) != dayOf(_start) ? ' (+1)' : ''}',
                    icon: Icons.logout,
                    onTap: () async {
                      final x = await _pickTime(_end ?? _start, after: _start);
                      if (x != null) setState(() => _end = x);
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
        WorkFormSection(
          title: tr(context, 'Breaks', 'Descansos'),
          subtitle: tr(
            context,
            'Unpaid breaks come off paid time; paid breaks don’t.',
            'Los no pagados se restan; los pagados no.',
          ),
          children: [
            for (final (i, b) in _breaks.indexed)
              Row(
                children: [
                  Icon(b.paid ? Icons.paid_outlined : Icons.free_breakfast_outlined, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${t(b.start)} – ${t(b.end)} · ${fmtDuration(b.seconds)} · ${b.paid ? tr(context, 'paid', 'pagado') : tr(context, 'unpaid', 'sin pagar')}',
                    ),
                  ),
                  PrismIconButton(
                    icon: Icons.close,
                    tooltip: tr(context, 'Remove', 'Quitar'),
                    onPressed: () => setState(() => _breaks = [..._breaks]..removeAt(i)),
                  ),
                ],
              ),
            PrismSelect<int>(
              value: const [0, 5, 10, 15, 20, 30, 35, 45, 60, 90].contains(_untimed ~/ 60)
                  ? _untimed ~/ 60
                  : 0,
              labelText: tr(context, 'Unpaid break (no set time)', 'Descanso sin pagar (sin hora)'),
              items: [
                for (final m in const [0, 5, 10, 15, 20, 30, 35, 45, 60, 90])
                  PrismSelectItem(value: m, label: m == 0 ? tr(context, 'None', 'Ninguno') : '${m}m'),
              ],
              onChanged: (v) => setState(() => _untimed = (v ?? 0) * 60),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: PrismButton(
                label: tr(context, 'Add timed break', 'Añadir descanso con hora'),
                icon: Icons.add,
                density: PrismControlDensity.compact,
                onPressed: _addBreak,
              ),
            ),
          ],
        ),
        WorkFormSection(
          title: tr(context, 'Pay', 'Pago'),
          children: [
            if (p != null && p.positions.isNotEmpty)
              PrismSelect<String?>(
                value: _position,
                labelText: tr(context, 'Position', 'Puesto'),
                items: [
                  PrismSelectItem(value: null, label: tr(context, 'Default', 'Por defecto')),
                  for (final (n, _) in p.positions) PrismSelectItem(value: n, label: n),
                ],
                onChanged: (v) => setState(() {
                  _position = v;
                  final c = p.positions.firstWhereOrNull((x) => x.$1 == v)?.$2 ?? p.job.hourlyRateCents;
                  _rate.text = (c / 100).toStringAsFixed(2);
                }),
              ),
            PrismTextField(
              controller: _rate,
              labelText: tr(context, 'Hourly wage for this shift', 'Salario por hora de este turno'),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => setState(() {}),
            ),
            Row(
              children: [
                Expanded(
                  child: PrismTextField(
                    controller: _tips,
                    labelText: tr(context, 'Tips', 'Propinas'),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: PrismTextField(
                    controller: _bonus,
                    labelText: tr(context, 'Bonus', 'Bonus'),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: PrismTextField(
                    controller: _extra,
                    labelText: tr(context, 'Other', 'Otro'),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
            WorkInset(
              child: Text(
                '${fmtDuration(_paid, seconds: true)} × ${workMoney(rate, cur)} = ${workMoney(base, cur)}'
                '${extras > 0 ? ' + ${workMoney(extras, cur)} = ${workMoney(base + extras, cur)}' : ''}',
                style: theme.textTheme.titleSmall,
              ),
            ),
          ],
        ),
        WorkFormSection(
          title: tr(context, 'Who was there', 'Quién estuvo'),
          subtitle: tr(
            context,
            'Optional. The shift counts once, however many headmates were present.',
            'Opcional. El turno cuenta una vez.',
          ),
          children: [WorkMemberPicker(selected: _members, onChanged: (v) => setState(() => _members = v))],
        ),
        WorkFormSection(
          title: tr(context, 'Notes and check-in', 'Notas'),
          children: [
            PrismTextField(
              controller: _note,
              minLines: 2,
              maxLines: 6,
              hintText: tr(context, 'How did it go?', '¿Qué tal fue?'),
            ),
            PrismTextField(
              controller: _tags,
              labelText: tr(context, 'Tags (comma separated)', 'Etiquetas (separadas por comas)'),
            ),
            _Scale(
              label: tr(context, 'Mood', 'Ánimo'),
              value: _mood,
              onChanged: (v) => setState(() => _mood = v),
            ),
            _Scale(
              label: tr(context, 'Energy', 'Energía'),
              value: _energy,
              onChanged: (v) => setState(() => _energy = v),
            ),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final f in _files)
                  PrismChip(
                    avatar: const Icon(Icons.image_outlined, size: 16),
                    label: tr(context, 'Photo', 'Foto'),
                    selected: false,
                    onTap: () => setState(() => _files.remove(f)),
                  ),
                PrismChip(
                  avatar: const Icon(Icons.attach_file, size: 16),
                  label: tr(context, 'Attach photo', 'Adjuntar foto'),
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
        for (final w in warnings)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Icon(Icons.warning_amber_rounded, size: 18, color: theme.colorScheme.error),
                const SizedBox(width: 8),
                Expanded(child: Text(w, style: theme.textTheme.bodySmall)),
              ],
            ),
          ),
      ],
    );
  }
}

class _Scale extends StatelessWidget {
  const _Scale({required this.label, required this.value, required this.onChanged});
  final String label;
  final int? value;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox(width: 70, child: Text(label)),
      for (var i = 1; i <= 5; i++)
        Padding(
          padding: const EdgeInsets.only(right: 4),
          child: PrismChip(label: '$i', selected: value == i, onTap: () => onChanged(value == i ? null : i)),
        ),
    ],
  );
}

// ── Shift detail ─────────────────────────────────────────────────────────────

Future<void> openWorkShift(BuildContext context, WorkSession s) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => WorkShiftDetail(sessionId: s.id, scroll: scroll),
);

class WorkShiftDetail extends ConsumerWidget {
  const WorkShiftDetail({super.key, required this.sessionId, required this.scroll});
  final String sessionId;
  final ScrollController scroll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final s = (ref.watch(workSessionsProvider).value ?? const <WorkSession>[]).firstWhereOrNull(
      (x) => x.id == sessionId,
    );
    if (s == null) {
      return Column(
        children: [
          PrismSheetTopBar(title: tr(context, 'Shift', 'Turno')),
          const Expanded(child: Center(child: Text('—'))),
        ],
      );
    }
    final p = ref.watch(jobProfileByIdProvider)[s.jobId];
    final m = ref.watch(shiftMetaProvider)[s.id];
    final members = ref.watch(allMembersProvider).value ?? const <Member>[];
    final prefer = ref.watch(memberNamePreferDisplayProvider);
    String name(String id) =>
        members.firstWhereOrNull((x) => x.id == id)?.effectiveName(preferDisplayName: prefer) ?? '?';
    final now = DateTime.now();
    final cur = s.currencyCode;
    final rules = p?.rules ?? PayRules.none;
    final sum = summarize(
      sessions: [s],
      from: dayOf(s.startedAt),
      to: addDays(dayOf(s.endedAt ?? now), 1),
      now: now,
      extras: {if (m != null) s.id: m.extras},
      rules: {s.jobId: rules.overtime ? const PayRules() : rules},
    ).worked;
    final paychecks = ref.watch(paychecksProvider);
    final pc = paychecks.firstWhereOrNull(
      (c) =>
          c.jobId == s.jobId &&
          !dayOf(s.startedAt).isBefore(c.periodStart) &&
          !dayOf(s.startedAt).isAfter(c.periodEnd),
    );
    final events = <(DateTime, IconData, String)>[
      (s.startedAt, Icons.login, tr(context, 'Clocked in', 'Entrada')),
      for (final b in m?.breaks ?? const <WorkBreak>[]) ...[
        (
          b.start,
          Icons.free_breakfast_outlined,
          b.paid ? tr(context, 'Paid break', 'Descanso pagado') : tr(context, 'Break', 'Descanso'),
        ),
        (b.end, Icons.play_arrow_outlined, tr(context, 'Back to work', 'Vuelta al trabajo')),
      ],
      for (final (mm, at) in m?.segments ?? const <(String, DateTime)>[])
        (at, Icons.swap_horiz, tr(context, 'Fronting: ${name(mm)}', 'Al frente: ${name(mm)}')),
      if (s.endedAt != null) (s.endedAt!, Icons.logout, tr(context, 'Clocked out', 'Salida')),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    return Column(
      children: [
        PrismSheetTopBar(
          title: tr(context, 'Shift', 'Turno'),
          trailing: PrismIconButton(
            icon: Icons.edit_outlined,
            tooltip: tr(context, 'Edit', 'Editar'),
            onPressed: () => showWorkShiftEditor(context, editing: s),
          ),
        ),
        Expanded(
          child: ListView(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              WorkPanel(
                child: Row(
                  children: [
                    WorkJobLogo(profile: p, size: 56),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p?.name ?? '—',
                            style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
                          ),
                          Text(workDateLabel(s.startedAt)),
                          Text(
                            '${DateFormat.jm().format(s.startedAt)} – ${s.endedAt == null ? tr(context, 'now', 'ahora') : DateFormat.jm().format(s.endedAt!)}'
                            '${m?.position != null ? ' · ${m!.position}' : ''}',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              WorkFormSection(
                title: tr(context, 'Earnings', 'Ganancias'),
                subtitle: tr(
                  context,
                  'An estimate from your logged time, not your payslip.',
                  'Estimación a partir del tiempo registrado.',
                ),
                children: [
                  _Line(tr(context, 'Paid time', 'Tiempo pagado'), fmtDuration(sum.seconds, seconds: true)),
                  _Line(tr(context, 'Unpaid breaks', 'Descansos sin pagar'), fmtDuration(s.breakSeconds)),
                  _Line(tr(context, 'Rate', 'Tarifa'), '${workMoney(s.hourlyRateCents, cur)}/h'),
                  _Line(tr(context, 'Regular', 'Normal'), workMoney(sum.regularCents, cur)),
                  if (sum.diffCents > 0)
                    _Line(tr(context, 'Differentials', 'Pluses'), workMoney(sum.diffCents, cur)),
                  if (sum.tipsCents > 0)
                    _Line(tr(context, 'Tips', 'Propinas'), workMoney(sum.tipsCents, cur)),
                  if (sum.bonusCents > 0)
                    _Line(tr(context, 'Bonus & other', 'Bonus y otros'), workMoney(sum.bonusCents, cur)),
                  const Divider(height: 1),
                  _Line(
                    tr(context, 'Estimated gross', 'Bruto estimado'),
                    workMoney(sum.cents, cur),
                    bold: true,
                  ),
                  if (rules.overtime)
                    Text(
                      tr(
                        context,
                        'Overtime is worked out per week, so it shows on the Earnings tab.',
                        'Las horas extra se calculan por semana (pestaña Ganancias).',
                      ),
                      style: theme.textTheme.labelSmall,
                    ),
                ],
              ),
              WorkFormSection(
                title: tr(context, 'Timeline', 'Cronología'),
                children: [
                  for (final (at, icon, label) in events)
                    Row(
                      children: [
                        Icon(icon, size: 18, color: theme.colorScheme.primary),
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 74,
                          child: Text(DateFormat.jm().format(at), style: theme.textTheme.labelMedium),
                        ),
                        Expanded(child: Text(label)),
                      ],
                    ),
                ],
              ),
              if ((m?.members ?? const []).isNotEmpty)
                WorkFormSection(
                  title: tr(context, 'Headmates present', 'Headmates presentes'),
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final id in m!.members)
                          WorkBadge(leading: MoodHeadmateAvatar(id, size: 20), label: name(id)),
                      ],
                    ),
                  ],
                ),
              if ((s.note ?? '').isNotEmpty || (m?.tags ?? const []).isNotEmpty || m?.mood != null)
                WorkFormSection(
                  title: tr(context, 'Notes', 'Notas'),
                  children: [
                    if ((s.note ?? '').isNotEmpty) Text(s.note!),
                    if ((m?.tags ?? const []).isNotEmpty)
                      Wrap(spacing: 6, children: [for (final t in m!.tags) WorkBadge(label: '#$t')]),
                    if (m?.mood != null || m?.energy != null)
                      Text(
                        [
                          if (m?.mood != null) '${tr(context, 'Mood', 'Ánimo')} ${m!.mood}/5',
                          if (m?.energy != null) '${tr(context, 'Energy', 'Energía')} ${m!.energy}/5',
                        ].join(' · '),
                      ),
                  ],
                ),
              WorkFormSection(
                title: tr(context, 'Linked', 'Vinculado'),
                children: [
                  _Line(
                    tr(context, 'Schedule', 'Horario'),
                    m?.scheduleKey == null
                        ? tr(context, 'Not from the schedule', 'Sin horario')
                        : tr(context, 'From a scheduled shift', 'De un turno programado'),
                  ),
                  _Line(
                    tr(context, 'Paycheck', 'Nómina'),
                    pc == null
                        ? tr(context, 'None recorded yet', 'Aún ninguna')
                        : '${DateFormat('MMM d').format(pc.periodStart)} – ${DateFormat('MMM d').format(pc.periodEnd)}',
                  ),
                ],
              ),
              if ((m?.history ?? const []).isNotEmpty)
                WorkFormSection(
                  title: tr(context, 'Edit history', 'Historial de cambios'),
                  children: [
                    for (final (at, t) in m!.history.reversed.take(12))
                      Text(
                        '${DateFormat('MMM d, h:mm a').format(at)} · $t',
                        style: theme.textTheme.bodySmall,
                      ),
                  ],
                ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  PrismButton(
                    label: tr(context, 'Duplicate to next day', 'Duplicar al día siguiente'),
                    icon: Icons.copy_all_outlined,
                    onPressed: () async {
                      await ref.read(workActionsProvider).duplicateShift(s);
                      if (context.mounted) {
                        PrismToast.show(context, message: tr(context, 'Shift duplicated', 'Turno duplicado'));
                      }
                    },
                  ),
                  PrismButton(
                    label: tr(context, 'Delete', 'Borrar'),
                    icon: Icons.delete_outline,
                    tone: PrismButtonTone.destructive,
                    onPressed: () async {
                      final ok = await PrismDialog.confirm(
                        context: context,
                        title: tr(context, 'Delete this shift?', '¿Borrar este turno?'),
                        message: tr(
                          context,
                          'You can restore it from Work settings › Recently deleted.',
                          'Puedes restaurarlo desde Ajustes › Borrados recientemente.',
                        ),
                        confirmLabel: tr(context, 'Delete', 'Borrar'),
                        destructive: true,
                      );
                      if (!ok) return;
                      await ref.read(workActionsProvider).deleteShift(s);
                      if (context.mounted) Navigator.of(context).pop();
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value, {this.bold = false});
  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final style = bold ? Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700) : null;
    return Row(
      children: [
        Expanded(child: Text(label, style: style)),
        Text(value, style: style),
      ],
    );
  }
}

// ── Day sheet ────────────────────────────────────────────────────────────────

Future<void> showWorkDay(BuildContext context, DateTime day) => PrismSheet.show<void>(
  context: context,
  title: workDateLabel(day),
  builder: (ctx) => _DaySheet(day: dayOf(day)),
);

class _DaySheet extends ConsumerWidget {
  const _DaySheet({required this.day});
  final DateTime day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final inputs = ref.watch(workInputsProvider);
    final jobId = ref.watch(workJobFilterProvider);
    final sum = inputs.summary(day, addDays(day, 1), now, jobId: jobId);
    final sessions = inputs.sessions.where((s) => sum.shiftIds.contains(s.id)).toList();
    final planned = plannedBetween(
      inputs.schedule,
      inputs.metas,
      day,
      addDays(day, 1),
    ).where((p) => jobId == null || p.jobId == jobId).toList();
    final cur = ref.watch(workSettingsProvider).currency;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${fmtDuration(sum.worked.seconds)} · ${workMoney(sum.worked.cents, sessions.firstOrNull?.currencyCode ?? cur)}',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        for (final s in sessions) WorkShiftRow(session: s, now: now),
        for (final p in planned)
          PrismListRow(
            leading: const Icon(Icons.event_outlined),
            title: Text('${DateFormat.jm().format(p.start)} – ${DateFormat.jm().format(p.end)}'),
            subtitle: Text(
              tr(
                context,
                'Scheduled · ${workMoney(p.cents, cur)}',
                'Programado · ${workMoney(p.cents, cur)}',
              ),
            ),
          ),
        if (sessions.isEmpty && planned.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(tr(context, 'Nothing on this day.', 'Nada este día.'), textAlign: TextAlign.center),
          ),
        const SizedBox(height: 8),
        PrismButton(
          label: tr(context, 'Add shift on this day', 'Añadir turno este día'),
          icon: Icons.add,
          onPressed: () {
            Navigator.of(context).pop();
            showWorkShiftEditor(context, day: day);
          },
        ),
      ],
    );
  }
}

// ── Shift history ────────────────────────────────────────────────────────────

/// One shift row: logo, job, times and break, duration and money badges.
class WorkShiftRow extends ConsumerWidget {
  const WorkShiftRow({super.key, required this.session, required this.now, this.divider = false});
  final WorkSession session;
  final DateTime now;
  final bool divider;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final s = session;
    final p = ref.watch(jobProfileByIdProvider)[s.jobId];
    final m = ref.watch(shiftMetaProvider)[s.id];
    final extras = m?.extras ?? ShiftExtras.none;
    final paid = s.workedAt(now).inSeconds;
    final cents =
        estimateEarningsCents(paid, s.hourlyRateCents) +
        extras.tipsCents +
        extras.bonusCents +
        extras.extraCents;
    final breakSec =
        s.breakSeconds + (m?.breaks.where((b) => b.paid).fold<int>(0, (n, b) => n + b.seconds) ?? 0);
    final times =
        '${DateFormat.jm().format(s.startedAt)} – ${s.endedAt == null ? tr(context, 'now', 'ahora') : DateFormat.jm().format(s.endedAt!)}';
    return InkWell(
      onTap: () => openWorkShift(context, s),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
        decoration: divider
            ? BoxDecoration(
                border: Border(top: BorderSide(color: theme.colorScheme.onSurface.withValues(alpha: 0.10))),
              )
            : null,
        child: Row(
          children: [
            WorkJobLogo(profile: p, size: 40, radius: 10),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p?.name ?? '—',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    times,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.85),
                    ),
                  ),
                  if (breakSec > 0)
                    Text(
                      '${tr(context, 'Break', 'Descanso')}: ${fmtDuration(breakSec)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            // Side by side when there's room; stacked on small phones.
            if (MediaQuery.sizeOf(context).width >= 380) ...[
              WorkBadge(icon: Icons.schedule, label: fmtDuration(paid)),
              const SizedBox(width: 6),
              WorkBadge(
                filled: true,
                leading: Icon(Icons.toll_outlined, size: 16, color: theme.colorScheme.primary),
                label: workMoney(cents, s.currencyCode),
              ),
            ] else
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  WorkBadge(icon: Icons.schedule, label: fmtDuration(paid)),
                  const SizedBox(height: 4),
                  WorkBadge(
                    filled: true,
                    leading: Icon(Icons.toll_outlined, size: 16, color: theme.colorScheme.primary),
                    label: workMoney(cents, s.currencyCode),
                  ),
                ],
              ),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
  }
}

enum WorkSort { newest, oldest, earnings, duration }

/// Shifts grouped by date with search, filter and sort.
class WorkShiftHistory extends ConsumerStatefulWidget {
  const WorkShiftHistory({
    super.key,
    required this.now,
    this.limitDays,
    this.onViewAll,
    this.showHeader = true,
  });
  final DateTime now;

  /// Show at most this many dates (null = all, paged).
  final int? limitDays;
  final VoidCallback? onViewAll;
  final bool showHeader;

  @override
  ConsumerState<WorkShiftHistory> createState() => _WorkShiftHistoryState();
}

class _WorkShiftHistoryState extends ConsumerState<WorkShiftHistory> {
  WorkSort _sort = WorkSort.newest;
  bool _search = false;
  final _q = TextEditingController();
  String? _member;
  String? _tag;
  int _pages = 1;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _filters() async {
    final members = ref.read(allMembersProvider).value ?? const <Member>[];
    final prefer = ref.read(memberNamePreferDisplayProvider);
    final tags = {for (final m in ref.read(shiftMetaProvider).values) ...m.tags}.toList()..sort();
    await PrismSheet.show<void>(
      context: context,
      title: tr(context, 'Filter shifts', 'Filtrar turnos'),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PrismSelect<String?>(
              value: ref.read(workJobFilterProvider),
              labelText: tr(ctx, 'Job', 'Trabajo'),
              items: [
                PrismSelectItem(value: null, label: tr(ctx, 'All jobs', 'Todos')),
                for (final j in ref.read(jobProfilesProvider)) PrismSelectItem(value: j.id, label: j.name),
              ],
              onChanged: (v) {
                ref.read(workJobFilterProvider.notifier).set(v);
                set(() {});
              },
            ),
            const SizedBox(height: 10),
            PrismSelect<String?>(
              value: _member,
              labelText: tr(ctx, 'Headmate', 'Headmate'),
              items: [
                PrismSelectItem(value: null, label: tr(ctx, 'Anyone', 'Cualquiera')),
                for (final m in members)
                  PrismSelectItem(
                    value: m.id,
                    label: m.effectiveName(preferDisplayName: prefer),
                  ),
              ],
              onChanged: (v) => setState(() => _member = v),
            ),
            if (tags.isNotEmpty) ...[
              const SizedBox(height: 10),
              PrismSelect<String?>(
                value: _tag,
                labelText: tr(ctx, 'Tag', 'Etiqueta'),
                items: [
                  PrismSelectItem(value: null, label: tr(ctx, 'Any', 'Cualquiera')),
                  for (final t in tags) PrismSelectItem(value: t, label: t),
                ],
                onChanged: (v) => setState(() => _tag = v),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = widget.now;
    final jobId = ref.watch(workJobFilterProvider);
    final jobs = ref.watch(jobProfileByIdProvider);
    final metas = ref.watch(shiftMetaProvider);
    final q = _q.text.trim().toLowerCase();
    var list = dedupeSessions(ref.watch(workSessionsProvider).value ?? const <WorkSession>[]).where((s) {
      if (jobId != null && s.jobId != jobId) return false;
      final m = metas[s.id];
      if (_member != null && !(m?.members.contains(_member) ?? false) && s.memberId != _member) return false;
      if (_tag != null && !(m?.tags.contains(_tag) ?? false)) return false;
      if (q.isNotEmpty) {
        final hay =
            '${jobs[s.jobId]?.name ?? ''} ${s.note ?? ''} ${m?.tags.join(' ') ?? ''} ${m?.position ?? ''}'
                .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();
    list = switch (_sort) {
      WorkSort.newest => list..sort((a, b) => b.startedAt.compareTo(a.startedAt)),
      WorkSort.oldest => list..sort((a, b) => a.startedAt.compareTo(b.startedAt)),
      WorkSort.earnings =>
        list..sort((a, b) => b.estimatedEarningsCentsAt(now).compareTo(a.estimatedEarningsCentsAt(now))),
      WorkSort.duration => list..sort((a, b) => b.workedAt(now).compareTo(a.workedAt(now))),
    };
    final grouped = _sort == WorkSort.newest || _sort == WorkSort.oldest;
    final groups = <DateTime, List<WorkSession>>{};
    for (final s in list) {
      groups.putIfAbsent(grouped ? dayOf(s.startedAt) : DateTime(0), () => []).add(s);
    }
    final limit = widget.limitDays ?? 20 * _pages;
    final keys = groups.keys.take(limit).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.showHeader)
          WorkSectionHeader(
            icon: Icons.history,
            title: tr(context, 'Shift History', 'Historial de turnos'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                WorkCircleButton(
                  icon: _search ? Icons.close : Icons.search,
                  size: 40,
                  tooltip: tr(context, 'Search', 'Buscar'),
                  onPressed: () => setState(() {
                    _search = !_search;
                    if (!_search) _q.clear();
                  }),
                ),
                const SizedBox(width: 8),
                WorkCircleButton(
                  icon: Icons.tune,
                  size: 40,
                  tooltip: tr(context, 'Filter', 'Filtrar'),
                  onPressed: _filters,
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 112,
                  child: PrismSelect<WorkSort>.compact(
                    value: _sort,
                    items: [
                      PrismSelectItem(value: WorkSort.newest, label: tr(context, 'Newest', 'Recientes')),
                      PrismSelectItem(value: WorkSort.oldest, label: tr(context, 'Oldest', 'Antiguos')),
                      PrismSelectItem(value: WorkSort.earnings, label: tr(context, 'Earnings', 'Ganancias')),
                      PrismSelectItem(value: WorkSort.duration, label: tr(context, 'Longest', 'Más largos')),
                    ],
                    onChanged: (v) => setState(() => _sort = v ?? _sort),
                  ),
                ),
              ],
            ),
          ),
        PrismReveal(open: _search, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 10),
          PrismTextField(
            controller: _q,
            autofocus: true,
            hintText: tr(context, 'Search job, notes, tags', 'Buscar trabajo, notas, etiquetas'),
            prefixIcon: const Icon(Icons.search),
            onChanged: (_) => setState(() {}),
          ),
        ])),
        if (_member != null || _tag != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(
              spacing: 6,
              children: [
                if (_member != null)
                  PrismChip(
                    label: tr(context, 'Headmate filter ✕', 'Filtro headmate ✕'),
                    selected: true,
                    onTap: () => setState(() => _member = null),
                  ),
                if (_tag != null)
                  PrismChip(label: '#$_tag ✕', selected: true, onTap: () => setState(() => _tag = null)),
              ],
            ),
          ),
        const SizedBox(height: 12),
        if (keys.isEmpty)
          WorkPanel(
            child: Text(
              q.isEmpty
                  ? tr(context, 'No shifts yet. Clock in or add one.', 'Aún no hay turnos.')
                  : tr(context, 'No matching shifts.', 'Sin resultados.'),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
          ),
        for (final k in keys) ...[
          _DayGroup(day: grouped ? k : null, sessions: groups[k]!, now: now),
          const SizedBox(height: 12),
        ],
        if (widget.onViewAll != null && groups.length > keys.length)
          Center(
            child: PrismButton(
              label: tr(context, 'View all shifts', 'Ver todos los turnos'),
              density: PrismControlDensity.compact,
              onPressed: widget.onViewAll!,
            ),
          )
        else if (widget.limitDays == null && groups.length > keys.length)
          Center(
            child: PrismButton(
              label: tr(context, 'Show more', 'Ver más'),
              density: PrismControlDensity.compact,
              onPressed: () => setState(() => _pages++),
            ),
          ),
      ],
    );
  }
}

class _DayGroup extends ConsumerWidget {
  const _DayGroup({required this.day, required this.sessions, required this.now});
  final DateTime? day;
  final List<WorkSession> sessions;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final metas = ref.watch(shiftMetaProvider);
    var sec = 0;
    var cents = 0;
    for (final s in sessions) {
      final p = s.workedAt(now).inSeconds;
      final x = metas[s.id];
      sec += p;
      cents +=
          estimateEarningsCents(p, s.hourlyRateCents) +
          (x?.tipsCents ?? 0) +
          (x?.bonusCents ?? 0) +
          (x?.extraCents ?? 0);
    }
    final cur = sessions.first.currencyCode;
    return PrismSurface(
      padding: EdgeInsets.zero,
      borderRadius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.10),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    day == null ? tr(context, 'Sorted shifts', 'Turnos ordenados') : workDateLabel(day!),
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  '${tr(context, 'Total', 'Total')}: ${fmtDuration(sec)} • ${workMoney(cents, cur)}',
                  style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          for (final (i, s) in sessions.indexed) WorkShiftRow(session: s, now: now, divider: i > 0),
        ],
      ),
    );
  }
}
