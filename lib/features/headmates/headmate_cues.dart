import 'package:intl/intl.dart';

import 'package:prism_plurality/features/headmates/headmate_data.dart';
import 'package:prism_plurality/features/headmates/headmate_tools.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';

String cueSenseLabel(BuildContext c, String s) => switch (s) {
  CueSense.sound => tr(c, 'Sound', 'Sonido'),
  CueSense.sight => tr(c, 'Sight', 'Vista'),
  CueSense.smell => tr(c, 'Smell or taste', 'Olor o sabor'),
  CueSense.touch => tr(c, 'Touch', 'Tacto'),
  CueSense.place => tr(c, 'Place', 'Lugar'),
  CueSense.person => tr(c, 'Person', 'Persona'),
  CueSense.date => tr(c, 'Date or season', 'Fecha o época'),
  CueSense.words => tr(c, 'Words or topics', 'Palabras o temas'),
  CueSense.feeling => tr(c, 'Body feeling', 'Sensación corporal'),
  _ => tr(c, 'Other', 'Otro'),
};

IconData cueIcon(Cue c) => c.glimmer ? PhosphorIcons.sparkle() : PhosphorIcons.lightning();

class CuesView extends ConsumerStatefulWidget {
  const CuesView({super.key, this.memberId});
  final String? memberId;
  @override
  ConsumerState<CuesView> createState() => _CuesViewState();
}

class _CuesViewState extends ConsumerState<CuesView> {
  String? _type; // null = both
  late String? _member = widget.memberId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final all = ref.watch(cuesProvider);
    final shown = [
      for (final c in all)
        if ((_type == null || (c.glimmer ? CueType.glimmer : CueType.trigger) == _type) && (_member == null || c.members.contains(_member))) c,
    ];
    final triggers = all.where((c) => !c.glimmer).length, glimmers = all.length - triggers;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr(
            context,
            'Triggers are what sets the system off; glimmers are small things that bring calm or joy. Noting both, and who they affect, makes them easier to plan around.',
            'Los detonantes alteran al sistema; los destellos son pequeñas cosas que traen calma o alegría. Anotar ambos, y a quién afectan, ayuda a planificar.',
          ),
          style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: PrismButton(
                label: tr(context, 'Trigger', 'Detonante'),
                icon: PhosphorIcons.lightning(),
                expanded: true,
                onPressed: () => showCueEditor(context, glimmer: false, memberId: _member),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: PrismButton(
                label: tr(context, 'Glimmer', 'Destello'),
                icon: PhosphorIcons.sparkle(),
                tone: PrismButtonTone.filled,
                expanded: true,
                onPressed: () => showCueEditor(context, glimmer: true, memberId: _member),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            PrismChip(label: tr(context, 'All (${all.length})', 'Todo (${all.length})'), selected: _type == null, onTap: () => setState(() => _type = null)),
            PrismChip(label: tr(context, 'Triggers ($triggers)', 'Detonantes ($triggers)'), selected: _type == CueType.trigger, onTap: () => setState(() => _type = CueType.trigger)),
            PrismChip(label: tr(context, 'Glimmers ($glimmers)', 'Destellos ($glimmers)'), selected: _type == CueType.glimmer, onTap: () => setState(() => _type = CueType.glimmer)),
          ],
        ),
        const SizedBox(height: 8),
        HmMemberChips(selected: {?_member}, multi: false, onChanged: (s) => setState(() => _member = s.firstOrNull)),
        const SizedBox(height: 12),
        SectionSwitcher(
          id: '$_type|$_member',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (shown.isEmpty) HubCard(child: Text(tr(context, 'Nothing here yet.', 'Aún no hay nada.'), style: theme.textTheme.bodyMedium)),
              for (final c in shown) Padding(padding: const EdgeInsets.only(bottom: 8), child: CueTile(cue: c)),
            ],
          ),
        ),
      ],
    );
  }
}

class CueTile extends ConsumerWidget {
  const CueTile({super.key, required this.cue});
  final Cue cue;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final c = cue;
    final names = ref.watch(memberNameMapProvider);
    final color = c.glimmer ? cs.tertiary : cs.error;
    final last = c.seen.firstOrNull;
    return HubInset(
      onTap: () => showCueEditor(context, existing: c),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              HubIconBadge(cueIcon(c), color: color, size: 38),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c.title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    Text(
                      [
                        cueSenseLabel(context, c.sense),
                        if (c.members.isNotEmpty) [for (final m in c.members) ?names[m]].join(', '),
                      ].join(' · '),
                      style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 1; i <= 3; i++)
                    Container(
                      width: 6,
                      height: 6,
                      margin: const EdgeInsets.only(left: 3),
                      decoration: BoxDecoration(shape: BoxShape.circle, color: i <= c.strength ? color : cs.outlineVariant),
                    ),
                ],
              ),
            ],
          ),
          if (c.helps != null) ...[
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(left: 48),
              child: Text(
                c.glimmer ? tr(context, 'More of it: ${c.helps}', 'Más de esto: ${c.helps}') : tr(context, 'What helps: ${c.helps}', 'Qué ayuda: ${c.helps}'),
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(left: 48),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    c.seen.isEmpty
                        ? tr(context, 'Not noticed yet', 'Aún sin anotar')
                        : tr(
                            context,
                            'Noticed ${c.seen.length}× · last ${DateFormat.MMMd(context.dateLocale).format(last!)}',
                            'Anotado ${c.seen.length}× · último ${DateFormat.MMMd(context.dateLocale).format(last)}',
                          ),
                    style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ),
                PrismButton(
                  label: tr(context, 'Noticed it', 'Lo noté'),
                  icon: PhosphorIcons.plus(),
                  density: PrismControlDensity.compact,
                  tone: PrismButtonTone.subtle,
                  onPressed: () async {
                    await ref.read(trackerNotifierProvider.notifier).save(
                      c.record.withFields({'seen': [...c.record.strings('seen'), DateTime.now().toUtc().toIso8601String()]}),
                    );
                    if (context.mounted) PrismToast.success(context, message: tr(context, 'Noted', 'Anotado'));
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> showCueEditor(BuildContext context, {Cue? existing, bool glimmer = false, String? memberId}) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _CueEditor(scroll: scroll, existing: existing, glimmer: glimmer, memberId: memberId),
);

class _CueEditor extends ConsumerStatefulWidget {
  const _CueEditor({required this.scroll, this.existing, required this.glimmer, this.memberId});
  final ScrollController scroll;
  final Cue? existing;
  final bool glimmer;
  final String? memberId;
  @override
  ConsumerState<_CueEditor> createState() => _CueEditorState();
}

class _CueEditorState extends ConsumerState<_CueEditor> {
  Cue? get _e => widget.existing;
  late bool _glimmer = _e?.glimmer ?? widget.glimmer;
  late final _title = TextEditingController(text: _e?.title ?? '');
  late final _helps = TextEditingController(text: _e?.helps ?? '');
  late final _note = TextEditingController(text: _e?.note ?? '');
  late String _sense = _e?.sense ?? CueSense.other;
  late int _strength = _e?.strength ?? 2;
  late Set<String> _members = {...?_e?.members, if (_e == null && widget.memberId != null) widget.memberId!};
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_title, _helps, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || _title.text.trim().isEmpty) return;
    setState(() => _saving = true);
    final fields = {
      'type': _glimmer ? CueType.glimmer : CueType.trigger,
      'sense': _sense,
      'strength': _strength,
      'members': [..._members],
      'helps': _helps.text.trim().isEmpty ? null : _helps.text.trim(),
    };
    final n = ref.read(trackerNotifierProvider.notifier);
    final e = _e;
    if (e == null) {
      await n.create(kind: HmKind.cue, title: _title.text.trim(), body: _note.text.trim(), fields: {...fields, 'seen': [DateTime.now().toUtc().toIso8601String()]}, isPrivate: true);
    } else {
      await n.save(e.record.copyWith(title: _title.text.trim(), body: _note.text.trim()).withFields(fields));
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SafeArea(
      child: Column(
        children: [
          HmSheetBar(
            title: _glimmer ? tr(context, 'Glimmer', 'Destello') : tr(context, 'Trigger', 'Detonante'),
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
                    Wrap(
                      spacing: 6,
                      children: [
                        PrismChip(label: tr(context, 'Trigger', 'Detonante'), selected: !_glimmer, selectedColor: cs.error, onTap: () => setState(() => _glimmer = false)),
                        PrismChip(label: tr(context, 'Glimmer', 'Destello'), selected: _glimmer, selectedColor: cs.tertiary, onTap: () => setState(() => _glimmer = true)),
                      ],
                    ),
                    HmLabel(tr(context, 'What is it', 'Qué es')),
                    PrismTextField(
                      controller: _title,
                      hintText: _glimmer ? tr(context, 'e.g. Rain on the window', 'p. ej. Lluvia en la ventana') : tr(context, 'e.g. Raised voices', 'p. ej. Voces alzadas'),
                      textCapitalization: TextCapitalization.sentences,
                      onChanged: (_) => setState(() {}),
                    ),
                    HmLabel(tr(context, 'Kind', 'Tipo')),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final s in CueSense.values) PrismChip(label: cueSenseLabel(context, s), selected: _sense == s, onTap: () => setState(() => _sense = s)),
                      ],
                    ),
                    HmLabel(tr(context, 'How strong', 'Intensidad')),
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final (v, en, es) in const [(1, 'Mild', 'Leve'), (2, 'Medium', 'Media'), (3, 'Strong', 'Fuerte')])
                          PrismChip(label: tr(context, en, es), selected: _strength == v, onTap: () => setState(() => _strength = v)),
                      ],
                    ),
                    HmLabel(_glimmer ? tr(context, 'Who it helps', 'A quién ayuda') : tr(context, 'Who it affects', 'A quién afecta')),
                    HmMemberChips(selected: _members, onChanged: (s) => setState(() => _members = s)),
                    HmLabel(_glimmer ? tr(context, 'How to bring in more of it', 'Cómo tener más') : tr(context, 'What helps', 'Qué ayuda')),
                    PrismTextField(controller: _helps, hintText: _glimmer ? tr(context, 'e.g. Rain sounds playlist', 'p. ej. Lista de sonidos de lluvia') : tr(context, 'e.g. Headphones, step outside', 'p. ej. Auriculares, salir fuera'), minLines: 1, maxLines: 4, textCapitalization: TextCapitalization.sentences),
                    HmLabel(tr(context, 'Notes', 'Notas')),
                    PrismTextField(controller: _note, minLines: 2, maxLines: 6, textCapitalization: TextCapitalization.sentences),
                    if (_e != null) ...[
                      const SizedBox(height: 16),
                      PrismButton(
                        label: tr(context, 'Delete', 'Borrar'),
                        icon: Icons.delete_outline,
                        tone: PrismButtonTone.outlined,
                        expanded: true,
                        onPressed: () async {
                          await ref.read(trackerNotifierProvider.notifier).delete(_e!.id);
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
