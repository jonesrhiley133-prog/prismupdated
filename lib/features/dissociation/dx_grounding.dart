import 'package:collection/collection.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:prism_plurality/domain/models/contact.dart';
import 'package:prism_plurality/features/contacts/providers/contact_providers.dart';
import 'package:prism_plurality/features/dissociation/dx_data.dart';
import 'package:prism_plurality/features/dissociation/dx_widgets.dart';
import 'package:prism_plurality/features/media_hub/media_data.dart';
import 'package:prism_plurality/features/media_hub/views/media_picker.dart';
import 'package:prism_plurality/features/media_hub/views/media_player.dart';
import 'package:prism_plurality/features/media_hub/views/media_widgets.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Icon for a grounding activity: the built-in's own, the card's choice, or
/// a neutral leaf.
IconData dxActivityIcon(DxActivity a) {
  final b = dxGroundingBuiltIns.firstWhereOrNull((g) => g.key == a.key);
  if (b != null) return b.icon;
  final code = a.iconCode;
  if (code != null) {
    final match = _cardIcons.firstWhereOrNull((i) => i.codePoint == code);
    if (match != null) return match;
  }
  return Icons.spa_outlined;
}

const _cardIcons = <IconData>[
  Icons.spa_outlined,
  Icons.favorite_border,
  Icons.music_note_outlined,
  Icons.photo_outlined,
  Icons.pets_outlined,
  Icons.local_florist_outlined,
  Icons.water_drop_outlined,
  Icons.coffee_outlined,
  Icons.headphones_outlined,
  Icons.wb_sunny_outlined,
  Icons.nightlight_outlined,
  Icons.forum_outlined,
];

/// The Grounding tab. Works on its own; nothing here needs a log entry.
class DxGroundingPage extends ConsumerStatefulWidget {
  const DxGroundingPage({super.key});
  @override
  ConsumerState<DxGroundingPage> createState() => _DxGroundingPageState();
}

class _DxGroundingPageState extends ConsumerState<DxGroundingPage> {
  String _group = 'all';
  bool _arrange = false;

  @override
  Widget build(BuildContext context) {
    final es = dxEs(context);
    final theme = Theme.of(context);
    final s = ref.watch(dxSettingsProvider);
    final all = ref.watch(dxActivitiesProvider((es: es, all: true)));
    final visible = [
      for (final a in all)
        if ((_arrange || !s.groundingHidden.contains(a.key)) &&
            (_group == 'all' || (_group == 'fav' ? s.groundingFavorites.contains(a.key) : a.group == _group)))
          a,
    ];
    final a = ref.read(dxActionsProvider);
    final history = ref.watch(dxFeedbackProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DxPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.spa_outlined, color: theme.colorScheme.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      tr(context, 'Come back to the present, gently', 'Vuelve al presente, con calma'),
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                tr(
                  context,
                  'Pick anything that feels okay right now. There’s no right order, and you can stop at any time.',
                  'Elige lo que te parezca bien ahora. No hay un orden correcto y puedes parar cuando quieras.',
                ),
                style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 12),
              DxAction(
                icon: Icons.play_arrow_rounded,
                label: tr(context, 'Start with “Notice five things”', 'Empezar con «Nota cinco cosas»'),
                primary: true,
                onTap: () => showDxActivity(context, 'orient'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: Row(
            children: [
              for (final g in [
                ('all', tr(context, 'All', 'Todo')),
                ('fav', tr(context, 'Favourites', 'Favoritos')),
                for (final e in dxGroundingGroups.entries) (e.key, es ? e.value.$2 : e.value.$1),
              ]) ...[
                PrismChip(label: g.$2, selected: _group == g.$1, onTap: () => setState(() => _group = g.$1)),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(
                _arrange
                    ? tr(context, 'Drag, hide or favourite', 'Arrastra, oculta o marca')
                    : tr(context, 'Activities', 'Actividades'),
                style: theme.textTheme.titleSmall,
              ),
            ),
            PrismButton(
              label: _arrange ? tr(context, 'Done', 'Listo') : tr(context, 'Arrange', 'Ordenar'),
              icon: _arrange ? Icons.check : Icons.reorder,
              density: PrismControlDensity.compact,
              onPressed: () => setState(() => _arrange = !_arrange),
            ),
            const SizedBox(width: 8),
            PrismButton(
              label: tr(context, 'New card', 'Nueva tarjeta'),
              icon: Icons.add,
              density: PrismControlDensity.compact,
              onPressed: () => showDxCardEditor(context),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (visible.isEmpty)
          DxPanel(child: DxEmpty(title: tr(context, 'Nothing here yet', 'Aún no hay nada')))
        else if (_arrange)
          ReorderableListView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            onReorder: (from, to) {
              final keys = all.map((x) => x.key).toList();
              final moving = visible[from].key;
              final target = to >= visible.length ? null : visible[to > from ? to - 1 : to].key;
              keys.remove(moving);
              final at = target == null ? keys.length : keys.indexOf(target) + (to > from ? 1 : 0);
              keys.insert(at.clamp(0, keys.length), moving);
              a.saveSettings({'gOrder': keys});
            },
            children: [
              for (final (i, x) in visible.indexed)
                Padding(
                  key: ValueKey(x.key),
                  padding: const EdgeInsets.only(bottom: 8),
                  child: DxInset(
                    padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
                    child: Row(
                      children: [
                        ReorderableDragStartListener(
                          index: i,
                          child: const Padding(
                            padding: EdgeInsets.all(10),
                            child: Icon(Icons.drag_indicator),
                          ),
                        ),
                        Icon(dxActivityIcon(x), size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            x.title,
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: s.groundingHidden.contains(x.key)
                                  ? theme.colorScheme.onSurfaceVariant
                                  : null,
                            ),
                          ),
                        ),
                        PrismIconButton(
                          icon: s.groundingFavorites.contains(x.key)
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          tooltip: tr(context, 'Favourite', 'Favorito'),
                          onPressed: () {
                            final f = {...s.groundingFavorites};
                            if (!f.remove(x.key)) f.add(x.key);
                            a.saveSettings({'gFav': f.toList()});
                          },
                        ),
                        PrismIconButton(
                          icon: s.groundingHidden.contains(x.key)
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          tooltip: s.groundingHidden.contains(x.key)
                              ? tr(context, 'Show', 'Mostrar')
                              : tr(context, 'Hide', 'Ocultar'),
                          onPressed: () {
                            final h = {...s.groundingHidden};
                            if (!h.remove(x.key)) h.add(x.key);
                            a.saveSettings({'gHide': h.toList()});
                          },
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          )
        else
          for (final x in visible) ...[
            DxInset(
              onTap: () => showDxActivity(context, x.key),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      color: (x.color == null ? theme.colorScheme.primary : Color(x.color!)).withValues(
                        alpha: 0.16,
                      ),
                    ),
                    child: Icon(
                      dxActivityIcon(x),
                      color: x.color == null ? theme.colorScheme.primary : Color(x.color!),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          x.title,
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        if (x.description.isNotEmpty)
                          Text(
                            x.description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (s.groundingFavorites.contains(x.key)) const Icon(Icons.star_rounded, size: 18),
                  const SizedBox(width: 4),
                  Icon(Icons.play_circle_outline, color: theme.colorScheme.primary),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
        if (s.showGroundingHistory && history.isNotEmpty) ...[
          const SizedBox(height: 6),
          DxBlock(
            id: 'g.history',
            title: tr(context, 'What you noted afterwards', 'Lo que anotaste después'),
            icon: Icons.history,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final h in history.take(8))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(all.firstWhereOrNull((x) => x.key == h.activity)?.title ?? h.activity),
                        ),
                        Text(
                          dxFeedback[h.feedback]?.let3((f) => es ? f.$2 : f.$1) ?? '',
                          style: theme.textTheme.labelMedium,
                        ),
                      ],
                    ),
                  ),
                DxHint(
                  tr(context, 'Only for you. Nothing here is scored.', 'Solo para ti. Nada aquí se puntúa.'),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 8),
        DxHint(
          tr(
            context,
            'Grounding can help in the moment. If dissociation is getting in the way of daily life, a therapist or doctor you trust can help too.',
            'El anclaje puede ayudar en el momento. Si la disociación dificulta tu día a día, un terapeuta o médico de confianza también puede ayudar.',
          ),
          icon: Icons.favorite_border,
        ),
      ],
    );
  }
}

extension _Let3<T> on T {
  R let3<R>(R Function(T) f) => f(this);
}

// ── Activity player ──────────────────────────────────────────────────────────

Future<void> showDxActivity(BuildContext context, String key, {String? entryId}) =>
    PrismSheet.showFullScreen<void>(
      context: context,
      builder: (ctx, scroll) => _Player(activityKey: key, entryId: entryId, scroll: scroll),
    );

class _Player extends ConsumerStatefulWidget {
  const _Player({required this.activityKey, this.entryId, required this.scroll});
  final String activityKey;
  final String? entryId;
  final ScrollController scroll;
  @override
  ConsumerState<_Player> createState() => _PlayerState();
}

class _PlayerState extends ConsumerState<_Player> {
  int _step = 0;
  bool _finished = false;
  String? _feedback;

  Future<void> _contact(String? id) async {
    if (id == null) return;
    final c = (ref.read(contactsProvider).value ?? const <Contact>[]).firstWhereOrNull((x) => x.id == id);
    final phone = c?.phones.firstOrNull;
    if (phone == null) {
      PrismToast.show(
        context,
        message: tr(context, 'No phone number saved for this contact.', 'Este contacto no tiene teléfono.'),
      );
      return;
    }
    // Only opens the messaging app; never sends anything by itself.
    await launchUrl(Uri(scheme: 'sms', path: phone));
  }

  Future<void> _done() async {
    final s = ref.read(dxSettingsProvider);
    if (_feedback != null) {
      await ref
          .read(dxActionsProvider)
          .recordFeedback(widget.activityKey, _feedback!, entryId: widget.entryId);
    }
    if (!mounted) return;
    if (!s.askFeedback || _finished) {
      Navigator.of(context).pop();
    } else {
      setState(() => _finished = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final es = dxEs(context);
    final theme = Theme.of(context);
    final s = ref.watch(dxSettingsProvider);
    final a = ref
        .watch(dxActivitiesProvider((es: es, all: true)))
        .firstWhereOrNull((x) => x.key == widget.activityKey);
    if (a == null) {
      return Column(
        children: [
          PrismSheetTopBar(title: s.groundingWord(es)),
          Padding(
            padding: const EdgeInsets.all(24),
            child: DxHint(tr(context, 'This card was removed.', 'Esta tarjeta se eliminó.')),
          ),
        ],
      );
    }
    final steps = a.steps;
    final card = a.card;
    final image = card?.image == null ? null : ref.watch(mediaEntryProvider(card!.image!));
    final audio = card?.audio == null ? null : ref.watch(mediaEntryProvider(card!.audio!));
    final large = s.lowStim && s.lowStimLargeButtons;

    return Column(
      children: [
        PrismSheetTopBar(
          title: a.title,
          trailing: card == null
              ? null
              : PrismIconButton(
                  icon: Icons.edit_outlined,
                  tooltip: tr(context, 'Edit card', 'Editar tarjeta'),
                  onPressed: () => showDxCardEditor(context, editing: card),
                ),
        ),
        Expanded(
          child: ListView(
            controller: widget.scroll,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              if (_finished) ...[
                DxPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        tr(context, 'How was that? (optional)', '¿Qué tal? (opcional)'),
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final f in dxFeedback.entries)
                            PrismChip(
                              label: es ? f.value.$2 : f.value.$1,
                              selected: _feedback == f.key,
                              onTap: () => setState(() => _feedback = _feedback == f.key ? null : f.key),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: PrismButton(
                              label: tr(context, 'Skip', 'Omitir'),
                              expanded: true,
                              onPressed: () => Navigator.of(context).pop(),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: PrismButton(
                              label: tr(context, 'Done', 'Listo'),
                              tone: PrismButtonTone.filled,
                              expanded: true,
                              enabled: _feedback != null,
                              onPressed: _done,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ] else ...[
                if (a.description.isNotEmpty) ...[
                  Text(a.description, style: theme.textTheme.bodyLarge),
                  const SizedBox(height: 14),
                ],
                if (image != null) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: AspectRatio(
                      aspectRatio: 4 / 3,
                      child: MediaThumb(entry: image, size: 600, showType: false),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                if (audio != null) ...[
                  DxPanel(child: MediaPlayerView(entry: audio, editable: false)),
                  const SizedBox(height: 14),
                ],
                if (steps.isNotEmpty)
                  DxPanel(
                    accent: card?.color == null,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (s.showNumbers)
                          Text(
                            tr(
                              context,
                              'Step ${_step + 1} of ${steps.length}',
                              'Paso ${_step + 1} de ${steps.length}',
                            ),
                            style: theme.textTheme.labelMedium,
                          ),
                        const SizedBox(height: 10),
                        ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 96),
                          child: Text(
                            steps[_step.clamp(0, steps.length - 1)],
                            style: (large ? theme.textTheme.headlineSmall : theme.textTheme.titleLarge)
                                ?.copyWith(height: 1.35),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: PrismButton(
                                label: tr(context, 'Back', 'Atrás'),
                                icon: Icons.chevron_left,
                                expanded: true,
                                enabled: _step > 0,
                                onPressed: () => setState(() => _step--),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: PrismButton(
                                label: _step < steps.length - 1
                                    ? tr(context, 'Next', 'Siguiente')
                                    : tr(context, 'Finish', 'Terminar'),
                                icon: _step < steps.length - 1 ? Icons.chevron_right : Icons.check,
                                tone: PrismButtonTone.filled,
                                expanded: true,
                                onPressed: () => _step < steps.length - 1 ? setState(() => _step++) : _done(),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  )
                else
                  PrismButton(
                    label: tr(context, 'Finish', 'Terminar'),
                    icon: Icons.check,
                    tone: PrismButtonTone.filled,
                    expanded: true,
                    onPressed: _done,
                  ),
                if (a.key == 'contact_person' || card?.contactId != null) ...[
                  const SizedBox(height: 14),
                  _ContactPicker(preferred: card?.contactId, onContact: _contact),
                ],
                const SizedBox(height: 14),
                DxHint(
                  tr(context, 'You can stop whenever you like.', 'Puedes parar cuando quieras.'),
                  icon: Icons.info_outline,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Trusted contacts to reach out to. Tapping opens your messaging app; Prism
/// never contacts anyone by itself.
class _ContactPicker extends ConsumerWidget {
  const _ContactPicker({required this.preferred, required this.onContact});
  final String? preferred;
  final Future<void> Function(String?) onContact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(dxSettingsProvider);
    final all = ref.watch(contactsProvider).value ?? const <Contact>[];
    final ids = {?preferred, ...s.trustedContacts};
    final list = [for (final id in ids) ?all.firstWhereOrNull((c) => c.id == id)];
    return DxPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            tr(context, 'People you trust', 'Personas de confianza'),
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          if (list.isEmpty)
            DxHint(
              tr(
                context,
                'Choose trusted contacts in Grounding settings.',
                'Elige contactos de confianza en los ajustes de anclaje.',
              ),
            )
          else
            for (final c in list)
              PrismListRow(
                leading: const Icon(Icons.chat_bubble_outline),
                title: Text(c.displayName),
                padding: const EdgeInsets.symmetric(vertical: 8),
                onTap: () => onContact(c.id),
              ),
        ],
      ),
    );
  }
}

// ── Card editor ──────────────────────────────────────────────────────────────

Future<void> showDxCardEditor(BuildContext context, {DxCard? editing}) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _CardEditor(editing: editing, scroll: scroll),
);

class _CardEditor extends ConsumerStatefulWidget {
  const _CardEditor({this.editing, required this.scroll});
  final DxCard? editing;
  final ScrollController scroll;
  @override
  ConsumerState<_CardEditor> createState() => _CardEditorState();
}

class _CardEditorState extends ConsumerState<_CardEditor> {
  late final _e = widget.editing;
  late final _title = TextEditingController(text: _e?.title ?? '');
  late final _text = TextEditingController(text: _e?.text ?? '');
  late final List<TextEditingController> _steps = [
    for (final s in _e?.steps ?? const <String>[]) TextEditingController(text: s),
  ];
  late String _group = _e?.group ?? 'soothing';
  late int? _color = _e?.color;
  late int? _icon = _e?.iconCode;
  late String? _image = _e?.image;
  late String? _audio = _e?.audio;
  late String? _contact = _e?.contactId;

  @override
  void dispose() {
    _title.dispose();
    _text.dispose();
    for (final c in _steps) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) {
      PrismToast.show(context, message: tr(context, 'Give it a title.', 'Ponle un título.'));
      return;
    }
    await ref
        .read(dxActionsProvider)
        .saveCard(
          existing: _e,
          title: _title.text.trim(),
          text: _text.text.trim().isEmpty ? null : _text.text.trim(),
          steps: [
            for (final c in _steps)
              if (c.text.trim().isNotEmpty) c.text.trim(),
          ],
          group: _group,
          color: _color,
          icon: _icon,
          image: _image,
          audio: _audio,
          contact: _contact,
        );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final es = dxEs(context);
    final theme = Theme.of(context);
    final contacts = ref.watch(contactsProvider).value ?? const <Contact>[];
    final palette = [
      theme.colorScheme.primary.toARGB32(),
      theme.colorScheme.secondary.toARGB32(),
      theme.colorScheme.tertiary.toARGB32(),
      0xFF7FB7A4,
      0xFF8FA8D8,
      0xFFD9A15F,
      0xFFC97B8C,
      0xFFA78BCF,
    ];
    return Column(
      children: [
        PrismSheetTopBar(
          title: _e == null
              ? tr(context, 'New grounding card', 'Nueva tarjeta de anclaje')
              : tr(context, 'Edit card', 'Editar tarjeta'),
          trailing: PrismButton(
            label: tr(context, 'Save', 'Guardar'),
            tone: PrismButtonTone.filled,
            density: PrismControlDensity.compact,
            onPressed: _save,
          ),
        ),
        Expanded(
          child: ListView(
            controller: widget.scroll,
            padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + MediaQuery.viewInsetsOf(context).bottom),
            children: [
              DxPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PrismTextField(
                      controller: _title,
                      labelText: tr(context, 'Title', 'Título'),
                      autofocus: _e == null,
                    ),
                    const SizedBox(height: 10),
                    PrismTextField(
                      controller: _text,
                      labelText: tr(context, 'Text or reminder', 'Texto o recordatorio'),
                      hintText: tr(
                        context,
                        'e.g. You are safe. It is 2026. You are at home.',
                        'p. ej. Estás a salvo. Estás en casa.',
                      ),
                      maxLines: 5,
                      minLines: 2,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              DxPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      tr(context, 'Instructions (optional)', 'Instrucciones (opcional)'),
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 8),
                    for (final (i, c) in _steps.indexed) ...[
                      Row(
                        children: [
                          Expanded(
                            child: PrismTextField(
                              controller: c,
                              labelText: tr(context, 'Step ${i + 1}', 'Paso ${i + 1}'),
                            ),
                          ),
                          PrismIconButton(
                            icon: Icons.close,
                            tooltip: tr(context, 'Remove', 'Quitar'),
                            onPressed: () => setState(() => _steps.removeAt(i).dispose()),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                    ],
                    Align(
                      alignment: Alignment.centerLeft,
                      child: PrismButton(
                        label: tr(context, 'Add step', 'Añadir paso'),
                        icon: Icons.add,
                        density: PrismControlDensity.compact,
                        onPressed: () => setState(() => _steps.add(TextEditingController())),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              DxPanel(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: [
                    PrismListRow(
                      leading: const Icon(Icons.photo_outlined),
                      title: Text(tr(context, 'Image', 'Imagen')),
                      subtitle: Text(
                        _image == null
                            ? tr(context, 'From your media library', 'De tu biblioteca')
                            : tr(context, 'Chosen', 'Elegida'),
                      ),
                      trailing: _image == null
                          ? null
                          : PrismIconButton(
                              icon: Icons.close,
                              tooltip: tr(context, 'Remove', 'Quitar'),
                              onPressed: () => setState(() => _image = null),
                            ),
                      onTap: () async {
                        final p = await showMediaPicker(context, ref, groups: {MediaGroup.images});
                        if (p != null && p.isNotEmpty) setState(() => _image = p.first);
                      },
                    ),
                    PrismListRow(
                      leading: const Icon(Icons.music_note_outlined),
                      title: Text(tr(context, 'Sound or music', 'Sonido o música')),
                      subtitle: Text(
                        _audio == null
                            ? tr(context, 'From your media library', 'De tu biblioteca')
                            : tr(context, 'Chosen', 'Elegido'),
                      ),
                      trailing: _audio == null
                          ? null
                          : PrismIconButton(
                              icon: Icons.close,
                              tooltip: tr(context, 'Remove', 'Quitar'),
                              onPressed: () => setState(() => _audio = null),
                            ),
                      onTap: () async {
                        final p = await showMediaPicker(context, ref, groups: {MediaGroup.audio});
                        if (p != null && p.isNotEmpty) setState(() => _audio = p.first);
                      },
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                      child: PrismSelect<String>(
                        value: _contact,
                        labelText: tr(
                          context,
                          'Trusted contact (optional)',
                          'Contacto de confianza (opcional)',
                        ),
                        items: [
                          PrismSelectItem(value: '', label: tr(context, 'None', 'Ninguno')),
                          for (final c in contacts) PrismSelectItem(value: c.id, label: c.displayName),
                        ],
                        onChanged: (v) => setState(() => _contact = (v ?? '').isEmpty ? null : v),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              DxPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(tr(context, 'Group', 'Grupo'), style: theme.textTheme.titleSmall),
                    const SizedBox(height: 8),
                    DxChoiceWrap<String>(
                      options: dxGroundingGroups.keys.toList(),
                      label: (k) => es ? dxGroundingGroups[k]!.$2 : dxGroundingGroups[k]!.$1,
                      selected: (k) => k == _group,
                      onTap: (k) => setState(() => _group = k),
                    ),
                    const SizedBox(height: 14),
                    Text(tr(context, 'Colour', 'Color'), style: theme.textTheme.titleSmall),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final v in palette)
                          InkWell(
                            onTap: () => setState(() => _color = _color == v ? null : v),
                            customBorder: const CircleBorder(),
                            child: Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: Color(v),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: _color == v ? theme.colorScheme.onSurface : Colors.transparent,
                                  width: 2.5,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(tr(context, 'Icon', 'Icono'), style: theme.textTheme.titleSmall),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 4,
                      children: [
                        for (final ic in _cardIcons)
                          PrismIconButton(
                            icon: ic,
                            tooltip: '',
                            color: _icon == ic.codePoint ? theme.colorScheme.primary : null,
                            onPressed: () =>
                                setState(() => _icon = _icon == ic.codePoint ? null : ic.codePoint),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              if (_e != null) ...[
                const SizedBox(height: 14),
                PrismButton(
                  label: tr(context, 'Delete card', 'Eliminar tarjeta'),
                  icon: Icons.delete_outline,
                  tone: PrismButtonTone.destructive,
                  onPressed: () async {
                    final ok = await PrismDialog.confirm(
                      context: context,
                      title: tr(context, 'Delete this card?', '¿Eliminar esta tarjeta?'),
                      confirmLabel: tr(context, 'Delete', 'Eliminar'),
                      destructive: true,
                    );
                    if (!ok) return;
                    await ref.read(dxActionsProvider).delete(_e.record.id);
                    if (context.mounted) Navigator.of(context).pop();
                  },
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
