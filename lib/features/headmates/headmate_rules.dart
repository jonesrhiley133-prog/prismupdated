import 'package:intl/intl.dart';

import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/headmates/headmate_data.dart';
import 'package:prism_plurality/features/headmates/headmate_tools.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';

// ───────────────────────────── Agreements ─────────────────────────────

String agreementStatusLabel(BuildContext c, String s) => switch (s) {
  AgreementStatus.trial => tr(c, 'Trying it out', 'A prueba'),
  AgreementStatus.paused => tr(c, 'Paused', 'En pausa'),
  AgreementStatus.retired => tr(c, 'Retired', 'Retirado'),
  _ => tr(c, 'Active', 'Activo'),
};

/// Starting points for a new agreement.
List<String> _ideas(BuildContext c) => [
  tr(c, 'Check in with the system before spending over \$50', 'Consultar al sistema antes de gastar más de 50 €'),
  tr(c, 'Only adult headmates drive', 'Solo conducen headmates adultos'),
  tr(c, 'Leave a note in Prism when switching out', 'Dejar una nota en Prism al salir del frente'),
  tr(c, 'Lights out by 11pm on work nights', 'Apagar la luz a las 23:00 en días de trabajo'),
  tr(c, 'Younger headmates front at home or with a safe person', 'Los headmates pequeños salen en casa o con alguien de confianza'),
  tr(c, 'Nobody makes big decisions alone', 'Nadie toma decisiones grandes en solitario'),
];

class AgreementsView extends ConsumerWidget {
  const AgreementsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final all = ref.watch(agreementsProvider);
    final names = ref.watch(memberNameMapProvider);
    final df = DateFormat.yMMMd(context.dateLocale);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr(
            context,
            'Rules the system has agreed on together. Note who agreed, keep concerns visible, and set a date to look at them again.',
            'Normas que el sistema ha acordado. Anota quién está de acuerdo, deja visibles las dudas y pon una fecha para revisarlas.',
          ),
          style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        PrismButton(
          label: tr(context, 'New agreement', 'Nuevo acuerdo'),
          icon: PhosphorIcons.plus(),
          tone: PrismButtonTone.filled,
          expanded: true,
          onPressed: () => showAgreementEditor(context),
        ),
        const SizedBox(height: 12),
        if (all.isEmpty) ...[
          HmLabel(tr(context, 'Ideas to start from', 'Ideas para empezar'), top: 4),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final i in _ideas(context)) PrismChip(label: i, selected: false, onTap: () => showAgreementEditor(context, title: i)),
            ],
          ),
        ],
        for (final a in all)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: HubInset(
              onTap: () => showAgreementEditor(context, existing: a),
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(PhosphorIcons.handshake(), size: 20, color: a.status == AgreementStatus.retired ? cs.onSurfaceVariant : cs.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          a.title,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            decoration: a.status == AgreementStatus.retired ? TextDecoration.lineThrough : null,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (a.details != null) ...[
                    const SizedBox(height: 4),
                    Padding(
                      padding: const EdgeInsets.only(left: 30),
                      child: Text(a.details!, maxLines: 3, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.only(left: 30),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (a.reviewDue)
                          HubPill(tr(context, 'Time to review', 'Toca revisarlo'), icon: PhosphorIcons.bell(), color: cs.error)
                        else if (a.status != AgreementStatus.active)
                          HubPill(agreementStatusLabel(context, a.status)),
                        if (a.agreed.isNotEmpty)
                          HubPill(tr(context, '${a.agreed.length} agreed', '${a.agreed.length} de acuerdo'), icon: PhosphorIcons.checks()),
                        if (a.concerns.isNotEmpty)
                          HubPill(
                            tr(context, 'Concerns: ${[for (final c in a.concerns) ?names[c]].join(', ')}', 'Dudas: ${[for (final c in a.concerns) ?names[c]].join(', ')}'),
                            icon: PhosphorIcons.question(),
                            color: cs.tertiary,
                          ),
                        if (a.reviewOn != null && !a.reviewDue) HubPill(tr(context, 'Review ${df.format(a.reviewOn!)}', 'Revisar ${df.format(a.reviewOn!)}'), icon: PhosphorIcons.calendarBlank()),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

Future<void> showAgreementEditorFor(BuildContext context, Agreement a) => showAgreementEditor(context, existing: a);

Future<void> showAgreementEditor(BuildContext context, {Agreement? existing, String? title}) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _AgreementEditor(scroll: scroll, existing: existing, title: title),
);

class _AgreementEditor extends ConsumerStatefulWidget {
  const _AgreementEditor({required this.scroll, this.existing, this.title});
  final ScrollController scroll;
  final Agreement? existing;
  final String? title;
  @override
  ConsumerState<_AgreementEditor> createState() => _AgreementEditorState();
}

class _AgreementEditorState extends ConsumerState<_AgreementEditor> {
  Agreement? get _e => widget.existing;
  late final _title = TextEditingController(text: _e?.title ?? widget.title ?? '');
  late final _details = TextEditingController(text: _e?.details ?? '');
  late String _status = _e?.status ?? AgreementStatus.active;
  late Set<String> _agreed = {...?_e?.agreed};
  late Set<String> _concerns = {...?_e?.concerns};
  late DateTime? _review = _e?.reviewOn;
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _details.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || _title.text.trim().isEmpty) return;
    setState(() => _saving = true);
    final e = _e;
    final history = [...?e?.history];
    if (e != null && (e.title != _title.text.trim() || (e.details ?? '') != _details.text.trim())) {
      history.add({'at': DateTime.now().toUtc().toIso8601String(), 'title': e.title, 'details': e.details, 'by': ref.read(currentFronterProvider).value?.id});
    }
    final fields = {
      'status': _status,
      'agreed': [..._agreed],
      'concerns': [..._concerns],
      'review': _review == null ? null : DateFormat('yyyy-MM-dd').format(_review!),
      'history': history,
    };
    final n = ref.read(trackerNotifierProvider.notifier);
    if (e == null) {
      await n.create(kind: HmKind.agreement, title: _title.text.trim(), body: _details.text.trim(), fields: fields, isPrivate: true);
    } else {
      await n.save(e.record.copyWith(title: _title.text.trim(), body: _details.text.trim()).withFields(fields));
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final e = _e;
    if (e == null) return;
    final ok = await PrismDialog.confirm(
      context: context,
      title: tr(context, 'Delete this agreement?', '¿Borrar este acuerdo?'),
      message: tr(context, 'To keep it on record instead, mark it as retired.', 'Para conservarlo, márcalo como retirado.'),
      confirmLabel: tr(context, 'Delete', 'Borrar'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    await ref.read(trackerNotifierProvider.notifier).delete(e.id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final df = DateFormat.yMMMd(context.dateLocale);
    final names = ref.watch(memberNameMapProvider);
    final now = DateTime.now();
    return SafeArea(
      child: Column(
        children: [
          HmSheetBar(
            title: _e == null ? tr(context, 'New agreement', 'Nuevo acuerdo') : tr(context, 'Agreement', 'Acuerdo'),
            canSave: _title.text.trim().isNotEmpty && !_saving,
            onSave: _save,
          ),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: ListView(
                  controller: widget.scroll,
                  padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.viewInsetsOf(context).bottom + 32),
                  children: [
                    HmLabel(tr(context, 'The agreement', 'El acuerdo'), top: 4),
                    PrismTextField(
                      controller: _title,
                      hintText: tr(context, 'e.g. Only adult headmates drive', 'p. ej. Solo conducen headmates adultos'),
                      textCapitalization: TextCapitalization.sentences,
                      maxLines: 3,
                      minLines: 1,
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 8),
                    PrismTextField(
                      controller: _details,
                      hintText: tr(context, 'Details, exceptions, why it matters', 'Detalles, excepciones, por qué importa'),
                      textCapitalization: TextCapitalization.sentences,
                      minLines: 2,
                      maxLines: 8,
                    ),
                    HmLabel(tr(context, 'Status', 'Estado')),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final s in AgreementStatus.values)
                          PrismChip(label: agreementStatusLabel(context, s), selected: _status == s, onTap: () => setState(() => _status = s)),
                      ],
                    ),
                    HmLabel(tr(context, 'Who agreed', 'Quién está de acuerdo')),
                    HmMemberChips(
                      selected: _agreed,
                      onChanged: (s) => setState(() {
                        _agreed = s;
                        _concerns.removeAll(s);
                      }),
                    ),
                    HmLabel(tr(context, 'Who has concerns', 'Quién tiene dudas')),
                    HmMemberChips(
                      selected: _concerns,
                      onChanged: (s) => setState(() {
                        _concerns = s;
                        _agreed.removeAll(s);
                      }),
                    ),
                    HmLabel(tr(context, 'Look at it again', 'Revisarlo')),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final (d, en, es) in const [(14, 'In 2 weeks', 'En 2 semanas'), (30, 'In a month', 'En un mes'), (90, 'In 3 months', 'En 3 meses')])
                          PrismChip(
                            label: tr(context, en, es),
                            selected: false,
                            onTap: () => setState(() => _review = DateTime(now.year, now.month, now.day + d)),
                          ),
                        PrismChip(
                          label: _review == null ? tr(context, 'Pick a date', 'Elegir fecha') : df.format(_review!),
                          selected: _review != null,
                          onTap: () async {
                            final d = await showPrismDatePicker(context: context, initialDate: _review ?? now, firstDate: DateTime(now.year - 1), lastDate: DateTime(now.year + 5));
                            if (d != null) setState(() => _review = d);
                          },
                        ),
                        if (_review != null) PrismChip(label: tr(context, 'No review', 'Sin revisión'), selected: false, onTap: () => setState(() => _review = null)),
                      ],
                    ),
                    if ((_e?.history ?? const []).isNotEmpty) ...[
                      HmLabel(tr(context, 'Earlier wording', 'Versiones anteriores')),
                      for (final h in _e!.history.reversed)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: HubInset(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${h['title'] ?? ''}', style: theme.textTheme.bodyMedium),
                                if ('${h['details'] ?? ''}'.trim().isNotEmpty)
                                  Text('${h['details']}', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                                Text(
                                  [
                                    if (DateTime.tryParse('${h['at']}') != null) df.format(DateTime.parse('${h['at']}').toLocal()),
                                    if (h['by'] != null && names[h['by']] != null) names[h['by']]!,
                                  ].join(' · '),
                                  style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                    if (_e != null) ...[
                      const SizedBox(height: 16),
                      PrismButton(label: tr(context, 'Delete', 'Borrar'), icon: Icons.delete_outline, tone: PrismButtonTone.outlined, expanded: true, onPressed: _delete),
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

// ───────────────────────────── Body-sharing permissions ─────────────────────────────

String allowLabel(BuildContext c, String a) => switch (a) {
  Allow.yes => tr(c, 'On their own', 'Por su cuenta'),
  Allow.ask => tr(c, 'Check first', 'Consultar antes'),
  _ => tr(c, 'Not while fronting', 'No al frente'),
};

Color allowColor(ColorScheme cs, String a) => switch (a) {
  Allow.yes => cs.primary,
  Allow.ask => cs.tertiary,
  _ => cs.error,
};

/// What the headmate fronting now should check first, for one activity.
/// Null when there's no rule or it's fine.
({String member, String rule, String? note})? permissionWarning(WidgetRef ref, String activity) {
  final id = ref.read(currentFronterProvider).value?.id;
  if (id == null) return null;
  final p = ref.read(headmatePermissionsProvider)[id];
  final r = p?.rule(activity);
  if (r == null || r == Allow.yes) return null;
  return (member: ref.read(memberNameMapProvider)[id] ?? '', rule: r, note: p?.notes[activity]);
}

class PermissionsView extends ConsumerStatefulWidget {
  const PermissionsView({super.key, this.memberId});
  final String? memberId;
  @override
  ConsumerState<PermissionsView> createState() => _PermissionsViewState();
}

class _PermissionsViewState extends ConsumerState<PermissionsView> {
  String? _picked;

  Future<void> _set(String member, HeadmatePermissions? p, String activity, String? value) async {
    final rules = {...?p?.rules};
    value == null ? rules.remove(activity) : rules[activity] = value;
    final n = ref.read(trackerNotifierProvider.notifier);
    if (p == null) {
      await n.create(kind: HmKind.permission, memberId: member, fields: {'rules': rules}, isPrivate: true);
    } else {
      await n.save(p.record.withFields({'rules': rules}));
    }
  }

  Future<void> _note(String member, HeadmatePermissions? p, String activity, String label) async {
    final c = TextEditingController(text: p?.notes[activity] ?? '');
    final text = await PrismSheet.show<String>(
      context: context,
      title: label,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(ctx).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PrismTextField(controller: c, hintText: tr(ctx, 'e.g. only with Rook co-fronting', 'p. ej. solo con Rook en co-frente'), autofocus: true, textCapitalization: TextCapitalization.sentences),
            const SizedBox(height: 12),
            PrismButton(label: tr(ctx, 'Save', 'Guardar'), tone: PrismButtonTone.filled, expanded: true, onPressed: () => Navigator.of(ctx).pop(c.text.trim())),
          ],
        ),
      ),
    );
    c.dispose();
    if (text == null) return;
    final notes = {...?p?.notes};
    text.isEmpty ? notes.remove(activity) : notes[activity] = text;
    final n = ref.read(trackerNotifierProvider.notifier);
    if (p == null) {
      await n.create(kind: HmKind.permission, memberId: member, fields: {'notes': notes}, isPrivate: true);
    } else {
      await n.save(p.record.withFields({'notes': notes}));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final members = hmMembers(ref);
    final fronter = ref.watch(currentFronterProvider).value?.id;
    final who = _picked ?? widget.memberId ?? fronter ?? members.firstOrNull?.id;
    final all = ref.watch(headmatePermissionsProvider);
    final names = ref.watch(memberNameMapProvider);
    final p = who == null ? null : all[who];

    // Overview: for each activity, who needs to check first or shouldn't.
    final overview = <(String, String, List<String>, List<String>)>[
      for (final (k, en, es, _) in permissionActivities)
        (
          k,
          tr(context, en, es),
          [for (final e in all.entries) if (e.value.rule(k) == Allow.ask) ?names[e.key]],
          [for (final e in all.entries) if (e.value.rule(k) == Allow.no) ?names[e.key]],
        ),
    ].where((x) => x.$3.isNotEmpty || x.$4.isNotEmpty).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr(
            context,
            'What each headmate is OK doing while fronting. Prism reminds whoever is out when it matters, like before logging a dose.',
            'Lo que cada headmate puede hacer al frente. Prism lo recuerda a quien esté fuera cuando importa, como antes de registrar una dosis.',
          ),
          style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        HmMemberChips(selected: {?who}, multi: false, onChanged: (s) => setState(() => _picked = s.firstOrNull)),
        const SizedBox(height: 12),
        if (who != null)
          SectionSwitcher(
            id: who,
            child: HubCard(
              title: names[who] ?? '',
              icon: PhosphorIcons.shieldCheck(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (k, en, es, icon) in permissionActivities)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: HubInset(
                        padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Icon(permissionIcon(icon), size: 18, color: p?.rule(k) == null ? cs.onSurfaceVariant : allowColor(cs, p!.rule(k)!)),
                                const SizedBox(width: 10),
                                Expanded(child: Text(tr(context, en, es), style: theme.textTheme.titleSmall)),
                                PrismIconButton(
                                  icon: p?.notes[k] == null ? PhosphorIcons.notePencil() : PhosphorIcons.note(),
                                  tooltip: tr(context, 'Add a note', 'Añadir nota'),
                                  size: 32,
                                  onPressed: () => _note(who, p, k, tr(context, en, es)),
                                ),
                              ],
                            ),
                            if (p?.notes[k] != null)
                              Padding(
                                padding: const EdgeInsets.only(left: 28, bottom: 4),
                                child: Text(p!.notes[k]!, style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                              ),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final a in Allow.values)
                                  PrismChip(
                                    label: allowLabel(context, a),
                                    selected: p?.rule(k) == a,
                                    selectedColor: allowColor(cs, a),
                                    onTap: () => _set(who, p, k, p?.rule(k) == a ? null : a),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        if (overview.isNotEmpty) ...[
          const SizedBox(height: 12),
          HubCard(
            title: tr(context, 'Across the system', 'En todo el sistema'),
            icon: PhosphorIcons.usersThree(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (_, label, ask, no) in overview)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label, style: theme.textTheme.titleSmall),
                        if (ask.isNotEmpty) Text(tr(context, 'Check first: ${ask.join(', ')}', 'Consultar antes: ${ask.join(', ')}'), style: theme.textTheme.bodySmall?.copyWith(color: cs.tertiary)),
                        if (no.isNotEmpty) Text(tr(context, 'Not while fronting: ${no.join(', ')}', 'No al frente: ${no.join(', ')}'), style: theme.textTheme.bodySmall?.copyWith(color: cs.error)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
