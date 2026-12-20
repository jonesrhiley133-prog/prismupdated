import 'package:url_launcher/url_launcher.dart';

import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Tracker kind for grounding and support plans (one per headmate, or one
/// for the whole system when [TrackerRecord.memberId] is null).
const safetyPlanKind = 'safety.plan';

/// A grounding and support plan.
class SafetyPlan {
  const SafetyPlan(this.record);
  final TrackerRecord record;

  String get id => record.id;
  String? get memberId => record.memberId;
  List<String> get steps => record.strings('steps');
  List<String> get signs => record.strings('signs');
  List<String> get helps => record.strings('helps');
  List<String> get reasons => record.strings('reasons');
  String? get note => record.body?.trim().isEmpty == true ? null : record.body;

  /// (name, phone) pairs.
  List<(String, String)> get contacts => [
    for (final c in (record.fields['contacts'] as List? ?? const []))
      if (c is Map && '${c['phone'] ?? ''}'.trim().isNotEmpty)
        ('${c['name'] ?? ''}'.trim(), '${c['phone']}'.trim()),
  ];

  /// Shown from the lock screen without unlocking.
  bool get onLockScreen => record.fields['lock'] == true;

  bool get isEmpty =>
      steps.isEmpty && signs.isEmpty && helps.isEmpty && reasons.isEmpty && contacts.isEmpty && note == null;
}

final safetyPlansProvider = Provider<List<SafetyPlan>>(
  (ref) => [
    for (final r in ref.watch(trackerKindProvider(safetyPlanKind)).value ?? const <TrackerRecord>[]) SafetyPlan(r),
  ],
);

/// Opens the grounding and support plans. From the lock screen only plans
/// marked for it are shown and nothing can be edited.
Future<void> openSafetyPlans(BuildContext context, {bool lockScreen = false, String? memberId}) =>
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => SafetyPlanScreen(lockScreen: lockScreen, memberId: memberId),
      ),
    );

/// The built-in steps shown when there's no plan yet.
List<String> _defaultSteps(BuildContext context) => [
  tr(context, 'Name 5 things you can see.', 'Nombra 5 cosas que puedes ver.'),
  tr(context, 'Name 4 things you can touch, and touch them.', 'Nombra 4 cosas que puedes tocar, y tócalas.'),
  tr(context, 'Name 3 things you can hear.', 'Nombra 3 cosas que puedes oír.'),
  tr(context, 'Name 2 things you can smell.', 'Nombra 2 cosas que puedes oler.'),
  tr(context, 'Name 1 thing you can taste.', 'Nombra 1 cosa que puedes saborear.'),
  tr(context, 'Breathe in for 4, hold for 4, out for 6. Repeat a few times.', 'Inhala en 4, mantén 4, exhala en 6. Repite unas veces.'),
  tr(context, 'Say today\'s date and where you are out loud.', 'Di en voz alta la fecha de hoy y dónde estás.'),
];

class SafetyPlanScreen extends ConsumerStatefulWidget {
  const SafetyPlanScreen({super.key, this.lockScreen = false, this.memberId});
  final bool lockScreen;
  final String? memberId;

  @override
  ConsumerState<SafetyPlanScreen> createState() => _SafetyPlanScreenState();
}

class _SafetyPlanScreenState extends ConsumerState<SafetyPlanScreen> {
  String? _selected; // plan id
  final _done = <String>{};

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final members = {for (final m in ref.watch(allMembersProvider).value ?? const <Member>[]) m.id: m};
    final plans = [
      for (final p in ref.watch(safetyPlansProvider))
        if (!widget.lockScreen || p.onLockScreen) p,
    ]..sort((a, b) => (a.memberId == null ? 0 : 1).compareTo(b.memberId == null ? 0 : 1));
    String nameOf(SafetyPlan p) => p.memberId == null
        ? tr(context, 'System', 'Sistema')
        : (members[p.memberId]?.name ?? tr(context, 'Headmate', 'Headmate'));
    SafetyPlan? plan;
    if (_selected != null) plan = plans.where((p) => p.id == _selected).firstOrNull;
    plan ??= widget.memberId == null ? null : plans.where((p) => p.memberId == widget.memberId).firstOrNull;
    plan ??= plans.firstOrNull;

    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: tr(context, 'Grounding & support', 'Anclaje y apoyo'),
        subtitle: widget.lockScreen ? tr(context, 'Shown without unlocking', 'Visible sin desbloquear') : null,
        showBackButton: true,
        actions: [
          if (!widget.lockScreen && plan != null)
            PrismTopBarAction(
              icon: Icons.edit_outlined,
              tooltip: tr(context, 'Edit plan', 'Editar plan'),
              onPressed: () => showSafetyPlanEditor(context, existing: plan),
            ),
          if (!widget.lockScreen)
            PrismTopBarAction(
              icon: Icons.add,
              tooltip: tr(context, 'New plan', 'Nuevo plan'),
              onPressed: () => showSafetyPlanEditor(context, memberId: widget.memberId),
            ),
        ],
      ),
      topBarMaxWidth: PrismTokens.contentMaxWidth,
      bodyPadding: EdgeInsets.zero,
      body: ClampedBody(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            if (plans.length > 1) ...[
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final p in plans)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: PrismChip(
                          label: nameOf(p),
                          selected: p.id == plan?.id,
                          onTap: () => setState(() {
                            _selected = p.id;
                            _done.clear();
                          }),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            SectionSwitcher(
              id: plan?.id,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: plan == null ? _empty(context) : _plan(context, plan, nameOf(plan)),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              tr(
                context,
                'If you might be in danger, call your local emergency number.',
                'Si puedes estar en peligro, llama al número de emergencias local.',
              ),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _empty(BuildContext context) {
    final theme = Theme.of(context);
    return [
      PrismSurface(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(tr(context, 'Right now', 'Ahora mismo'), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            ..._steps(context, _defaultSteps(context), 'default'),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Text(
        widget.lockScreen
            ? tr(
                context,
                'To see your own plan here, open Grounding & support in Prism and turn on "Show on the lock screen".',
                'Para ver tu propio plan aquí, abre Anclaje y apoyo en Prism y activa "Mostrar en la pantalla de bloqueo".',
              )
            : tr(
                context,
                'Make a plan for the system or for each headmate: steps that help, warning signs, reasons to keep going and people to call.',
                'Crea un plan para el sistema o para cada headmate: pasos que ayudan, señales de aviso, razones para seguir y personas a quien llamar.',
              ),
        textAlign: TextAlign.center,
        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
      ),
      if (!widget.lockScreen) ...[
        const SizedBox(height: 12),
        Center(
          child: PrismButton(
            label: tr(context, 'Make a plan', 'Crear un plan'),
            icon: Icons.add,
            tone: PrismButtonTone.filled,
            onPressed: () => showSafetyPlanEditor(context, memberId: widget.memberId),
          ),
        ),
      ],
    ];
  }

  List<Widget> _steps(BuildContext context, List<String> steps, String plan) {
    final theme = Theme.of(context);
    return [
      for (final (i, s) in steps.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: PrismSurface(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            onTap: () => setState(() {
              final k = '$plan/$i';
              _done.contains(k) ? _done.remove(k) : _done.add(k);
            }),
            semanticLabel: '${i + 1}. $s',
            child: Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _done.contains('$plan/$i') ? theme.colorScheme.primary : theme.colorScheme.primary.withValues(alpha: 0.14),
                  ),
                  child: _done.contains('$plan/$i')
                      ? Icon(Icons.check, size: 18, color: theme.colorScheme.onPrimary)
                      : Text('${i + 1}', style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.primary)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    s,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: _done.contains('$plan/$i') ? theme.colorScheme.onSurfaceVariant : null,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
    ];
  }

  List<Widget> _plan(BuildContext context, SafetyPlan p, String name) {
    final theme = Theme.of(context);
    Widget section(String title, IconData icon, List<Widget> children) => Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
    Widget bullets(List<String> items) => PrismSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final s in items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Text('•  $s', style: theme.textTheme.bodyMedium),
            ),
        ],
      ),
    );
    return [
      Text(
        tr(context, '$name\'s plan', 'Plan de $name'),
        style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
      ),
      if (p.note != null) ...[
        const SizedBox(height: 6),
        Text(p.note!, style: theme.textTheme.bodyMedium),
      ],
      const SizedBox(height: 14),
      section(tr(context, 'Steps to ground', 'Pasos para anclarte'), Icons.spa_outlined, [
        ..._steps(context, p.steps.isEmpty ? _defaultSteps(context) : p.steps, p.id),
      ]),
      if (p.contacts.isNotEmpty)
        section(tr(context, 'People to reach', 'Personas a contactar'), Icons.call_outlined, [
          for (final (n, phone) in p.contacts)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: PrismSurface(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(n.isEmpty ? phone : n, style: theme.textTheme.titleSmall),
                          if (n.isNotEmpty) Text(phone, style: theme.textTheme.bodySmall),
                        ],
                      ),
                    ),
                    PrismButton(
                      label: tr(context, 'Call', 'Llamar'),
                      icon: Icons.call,
                      tone: PrismButtonTone.filled,
                      density: PrismControlDensity.compact,
                      onPressed: () => launchUrl(Uri(scheme: 'tel', path: phone.replaceAll(RegExp(r'[^0-9+*#]'), ''))),
                    ),
                    const SizedBox(width: 6),
                    PrismIconButton(
                      icon: Icons.sms_outlined,
                      tooltip: tr(context, 'Text', 'Mensaje'),
                      size: 36,
                      onPressed: () => launchUrl(Uri(scheme: 'sms', path: phone.replaceAll(RegExp(r'[^0-9+*#]'), ''))),
                    ),
                  ],
                ),
              ),
            ),
        ]),
      if (p.helps.isNotEmpty) section(tr(context, 'What helps', 'Lo que ayuda'), Icons.favorite_outline, [bullets(p.helps)]),
      if (p.reasons.isNotEmpty) section(tr(context, 'Reasons to keep going', 'Razones para seguir'), Icons.wb_sunny_outlined, [bullets(p.reasons)]),
      if (p.signs.isNotEmpty) section(tr(context, 'Warning signs', 'Señales de aviso'), Icons.visibility_outlined, [bullets(p.signs)]),
    ];
  }
}

/// Creates or edits a plan.
Future<void> showSafetyPlanEditor(BuildContext context, {SafetyPlan? existing, String? memberId}) =>
    PrismSheet.showFullScreen<void>(
      context: context,
      builder: (ctx, scroll) => _PlanEditor(existing: existing, memberId: existing?.memberId ?? memberId, scroll: scroll),
    );

class _PlanEditor extends ConsumerStatefulWidget {
  const _PlanEditor({required this.scroll, this.existing, this.memberId});
  final ScrollController scroll;
  final SafetyPlan? existing;
  final String? memberId;
  @override
  ConsumerState<_PlanEditor> createState() => _PlanEditorState();
}

class _PlanEditorState extends ConsumerState<_PlanEditor> {
  late String? _owner = widget.memberId;
  late final _note = TextEditingController(text: widget.existing?.note ?? '');
  late final _steps = TextEditingController(text: widget.existing?.steps.join('\n') ?? '');
  late final _signs = TextEditingController(text: widget.existing?.signs.join('\n') ?? '');
  late final _helps = TextEditingController(text: widget.existing?.helps.join('\n') ?? '');
  late final _reasons = TextEditingController(text: widget.existing?.reasons.join('\n') ?? '');
  late final List<(TextEditingController, TextEditingController)> _contacts = [
    for (final (n, p) in widget.existing?.contacts ?? const <(String, String)>[])
      (TextEditingController(text: n), TextEditingController(text: p)),
  ];
  late bool _lock = widget.existing?.onLockScreen ?? false;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_note, _steps, _signs, _helps, _reasons]) {
      c.dispose();
    }
    for (final (a, b) in _contacts) {
      a.dispose();
      b.dispose();
    }
    super.dispose();
  }

  List<String> _lines(TextEditingController c) => [
    for (final l in c.text.split('\n'))
      if (l.trim().isNotEmpty) l.trim(),
  ];

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final fields = <String, Object?>{
      'steps': _lines(_steps),
      'signs': _lines(_signs),
      'helps': _lines(_helps),
      'reasons': _lines(_reasons),
      'contacts': [
        for (final (n, p) in _contacts)
          if (p.text.trim().isNotEmpty) {'name': n.text.trim(), 'phone': p.text.trim()},
      ],
      'lock': _lock,
    };
    final n = ref.read(trackerNotifierProvider.notifier);
    final e = widget.existing;
    if (e == null) {
      await n.create(kind: safetyPlanKind, memberId: _owner, body: _note.text.trim(), fields: fields, isPrivate: true);
    } else {
      await n.save(e.record.copyWith(body: _note.text.trim(), memberId: _owner).withFields(fields));
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final e = widget.existing;
    if (e == null) return;
    final ok = await PrismDialog.confirm(
      context: context,
      title: tr(context, 'Delete this plan?', '¿Borrar este plan?'),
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
    final members = ref.watch(allMembersProvider).value ?? const <Member>[];
    final taken = {
      for (final p in ref.watch(safetyPlansProvider))
        if (p.id != widget.existing?.id) p.memberId ?? '',
    };
    Widget field(TextEditingController c, String label, String hint) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: PrismTextField(controller: c, labelText: label, hintText: hint, minLines: 2, maxLines: 8),
    );
    return ListView(
      controller: widget.scroll,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Text(
          widget.existing == null ? tr(context, 'New plan', 'Nuevo plan') : tr(context, 'Edit plan', 'Editar plan'),
          style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        Text(tr(context, 'Whose plan is this?', '¿De quién es este plan?'), style: theme.textTheme.labelLarge),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            if (!taken.contains('') || _owner == null)
              PrismChip(label: tr(context, 'System', 'Sistema'), selected: _owner == null, onTap: () => setState(() => _owner = null)),
            for (final m in members)
              if (!taken.contains(m.id) || _owner == m.id)
                PrismChip(label: m.name, selected: _owner == m.id, onTap: () => setState(() => _owner = m.id)),
          ],
        ),
        const SizedBox(height: 16),
        field(_note, tr(context, 'A note to yourself', 'Una nota para ti'), tr(context, 'You are safe. This will pass.', 'Estás a salvo. Esto pasará.')),
        field(_steps, tr(context, 'Steps to ground, one per line', 'Pasos para anclarte, uno por línea'), tr(context, 'Hold something cold\nName 5 things you can see', 'Sostén algo frío\nNombra 5 cosas que ves')),
        field(_signs, tr(context, 'Warning signs, one per line', 'Señales de aviso, una por línea'), tr(context, 'Losing time\nFeeling far away', 'Perder tiempo\nSentirse lejos')),
        field(_helps, tr(context, 'What helps, one per line', 'Lo que ayuda, uno por línea'), tr(context, 'A weighted blanket\nA favourite song', 'Una manta con peso\nUna canción favorita')),
        field(_reasons, tr(context, 'Reasons to keep going, one per line', 'Razones para seguir, una por línea'), ''),
        Text(tr(context, 'People to reach', 'Personas a contactar'), style: theme.textTheme.labelLarge),
        const SizedBox(height: 6),
        for (final (i, (n, p)) in _contacts.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Expanded(child: PrismTextField(controller: n, labelText: tr(context, 'Name', 'Nombre'))),
                const SizedBox(width: 8),
                Expanded(
                  child: PrismTextField(controller: p, labelText: tr(context, 'Phone', 'Teléfono'), keyboardType: TextInputType.phone),
                ),
                PrismIconButton(
                  icon: Icons.close,
                  tooltip: tr(context, 'Remove', 'Quitar'),
                  size: 36,
                  onPressed: () => setState(() {
                    final (a, b) = _contacts.removeAt(i);
                    a.dispose();
                    b.dispose();
                  }),
                ),
              ],
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: PrismButton(
            label: tr(context, 'Add a person', 'Añadir persona'),
            icon: Icons.person_add_alt,
            tone: PrismButtonTone.outlined,
            density: PrismControlDensity.compact,
            onPressed: () => setState(() => _contacts.add((TextEditingController(), TextEditingController()))),
          ),
        ),
        const SizedBox(height: 12),
        PrismSwitchRow(
          title: tr(context, 'Show on the lock screen', 'Mostrar en la pantalla de bloqueo'),
          subtitle: tr(
            context,
            'Anyone holding your phone could read this plan without your PIN.',
            'Cualquiera con tu teléfono podría leer este plan sin tu PIN.',
          ),
          value: _lock,
          onChanged: (v) => setState(() => _lock = v),
          padding: EdgeInsets.zero,
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            if (widget.existing != null) ...[
              Expanded(
                child: PrismButton(
                  label: tr(context, 'Delete', 'Borrar'),
                  icon: Icons.delete_outline,
                  tone: PrismButtonTone.outlined,
                  expanded: true,
                  onPressed: _delete,
                ),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: PrismButton(
                label: tr(context, 'Save', 'Guardar'),
                icon: Icons.check,
                tone: PrismButtonTone.filled,
                expanded: true,
                enabled: !_saving,
                onPressed: _save,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
