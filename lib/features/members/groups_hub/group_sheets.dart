import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/domain/models/member_group.dart';
import 'package:prism_plurality/features/members/groups_hub/group_card.dart';
import 'package:prism_plurality/features/members/groups_hub/group_meta.dart';
import 'package:prism_plurality/features/members/providers/member_groups_providers.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/members/studio/profile_config.dart';
import 'package:prism_plurality/shared/fonts/font_browser.dart';
import 'package:prism_plurality/shared/fonts/prism_fonts.dart';
import 'package:prism_plurality/shared/utils/prism_image_picker.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/member_avatar.dart';
import 'package:prism_plurality/shared/widgets/prism_emoji_picker.dart';

// ───────────────────────── Small prompts ─────────────────────────

Future<String?> groupPromptText(
  BuildContext context,
  String title, {
  String? initial,
  String? hint,
  int maxLines = 1,
}) async {
  final c = TextEditingController(text: initial);
  String? out;
  await PrismSheet.show(
    context: context,
    title: title,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PrismTextField(
            controller: c,
            autofocus: true,
            hintText: hint,
            maxLines: maxLines,
            minLines: 1,
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: PrismButton(
              label: tr(ctx, 'Save', 'Guardar'),
              tone: PrismButtonTone.filled,
              onPressed: () {
                out = c.text.trim();
                Navigator.of(ctx).pop();
              },
            ),
          ),
        ],
      ),
    ),
  );
  return out;
}

String _pathOf(MemberGroup g, Map<String, MemberGroup> byId) {
  final parts = <String>[g.name];
  final seen = {g.id};
  var p = g.parentGroupId;
  while (p != null && byId[p] != null && seen.add(p)) {
    parts.insert(0, byId[p]!.name);
    p = byId[p]!.parentGroupId;
  }
  return parts.join(' / ');
}

/// Picks a group. [allowTop] adds a "Top level" choice (returns '').
Future<String?> pickGroup(
  BuildContext context,
  WidgetRef ref, {
  required String title,
  Set<String> exclude = const {},
  bool allowTop = false,
}) async {
  final groups = ref.read(flatGroupListProvider);
  final byId = {for (final e in groups) e.group.id: e.group};
  String? out;
  await PrismSheet.show(
    context: context,
    title: title,
    maxHeightFactor: 0.8,
    builder: (ctx) => _SearchList(
      items: [
        if (allowTop)
          (
            '',
            tr(ctx, 'Top level (no parent)', 'Nivel superior (sin padre)'),
            null,
            0,
          ),
        for (final e in groups)
          if (!exclude.contains(e.group.id))
            (e.group.id, _pathOf(e.group, byId), e.group, e.depth),
      ],
      onPick: (id) {
        out = id;
        Navigator.of(ctx).pop();
      },
    ),
  );
  return out;
}

class _SearchList extends StatefulWidget {
  const _SearchList({required this.items, required this.onPick});
  final List<(String, String, MemberGroup?, int)> items;
  final ValueChanged<String> onPick;
  @override
  State<_SearchList> createState() => _SearchListState();
}

class _SearchListState extends State<_SearchList> {
  String _q = '';
  @override
  Widget build(BuildContext context) {
    final q = _q.toLowerCase();
    final items = [
      for (final i in widget.items)
        if (q.isEmpty || i.$2.toLowerCase().contains(q)) i,
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PrismTextField(
            hintText: tr(context, 'Search groups', 'Buscar grupos'),
            prefixIcon: Icon(PhosphorIcons.magnifyingGlass(), size: 18),
            onChanged: (v) => setState(() => _q = v),
          ),
          const SizedBox(height: 8),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(tr(context, 'No groups found', 'Sin grupos')),
            ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final (id, label, g, depth) in items)
                  PrismListRow(
                    dense: true,
                    padding: EdgeInsets.fromLTRB(
                      8.0 + (q.isEmpty ? depth * 14.0 : 0),
                      8,
                      8,
                      8,
                    ),
                    leading: g == null
                        ? Icon(PhosphorIcons.arrowLineUp(), size: 22)
                        : GroupIcon(group: g, size: 26),
                    title: Text(
                      q.isEmpty && g != null ? g.name : label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () => widget.onPick(id),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Multi-select of members. Returns null when cancelled.
Future<Set<String>?> pickMembers(
  BuildContext context, {
  required String title,
  Set<String> initial = const {},
  Set<String>? only,
  String? confirmLabel,
}) async {
  Set<String>? out;
  await PrismSheet.show(
    context: context,
    title: title,
    maxHeightFactor: 0.85,
    builder: (ctx) => _MemberMulti(
      initial: initial,
      only: only,
      confirmLabel: confirmLabel ?? tr(ctx, 'Done', 'Listo'),
      onDone: (s) {
        out = s;
        Navigator.of(ctx).pop();
      },
    ),
  );
  return out;
}

class _MemberMulti extends ConsumerStatefulWidget {
  const _MemberMulti({
    required this.initial,
    required this.onDone,
    required this.confirmLabel,
    this.only,
  });
  final Set<String> initial;
  final Set<String>? only;
  final String confirmLabel;
  final ValueChanged<Set<String>> onDone;
  @override
  ConsumerState<_MemberMulti> createState() => _MemberMultiState();
}

class _MemberMultiState extends ConsumerState<_MemberMulti> {
  late final Set<String> _sel = {...widget.initial};
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final q = _q.toLowerCase();
    final members = [
      for (final m
          in ref.watch(userVisibleAllMemberListProvider).value ??
              const <Member>[])
        if ((widget.only == null || widget.only!.contains(m.id)) &&
            (q.isEmpty || groupMemberName(ref, m).toLowerCase().contains(q)))
          m,
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PrismTextField(
            hintText: tr(context, 'Search members', 'Buscar miembros'),
            prefixIcon: Icon(PhosphorIcons.magnifyingGlass(), size: 18),
            onChanged: (v) => setState(() => _q = v),
          ),
          const SizedBox(height: 8),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final m in members)
                  PrismListRow(
                    dense: true,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    leading: MemberAvatar(
                      avatarImageData: m.avatarImageData,
                      memberName: groupMemberName(ref, m),
                      emoji: m.emoji,
                      customColorEnabled: m.customColorEnabled,
                      customColorHex: m.customColorHex,
                      size: 32,
                    ),
                    title: Text(groupMemberName(ref, m)),
                    trailing: Icon(
                      _sel.contains(m.id)
                          ? PhosphorIcons.checkSquare(PhosphorIconsStyle.fill)
                          : PhosphorIcons.square(),
                      color: _sel.contains(m.id)
                          ? theme.colorScheme.primary
                          : theme.colorScheme.outline,
                    ),
                    onTap: () => setState(
                      () => _sel.contains(m.id)
                          ? _sel.remove(m.id)
                          : _sel.add(m.id),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Text(
                tr(
                  context,
                  '${_sel.length} selected',
                  '${_sel.length} elegidos',
                ),
                style: theme.textTheme.bodySmall,
              ),
              const Spacer(),
              PrismButton(
                label: widget.confirmLabel,
                tone: PrismButtonTone.filled,
                onPressed: () => widget.onDone(_sel),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── Appearance ─────────────────────────

Future<void> showGroupAppearance(BuildContext context, String groupId) =>
    PrismSheet.showFullScreen(
      context: context,
      builder: (ctx, scroll) =>
          _GroupAppearance(groupId: groupId, scroll: scroll),
    );

class _GroupAppearance extends ConsumerWidget {
  const _GroupAppearance({required this.groupId, required this.scroll});
  final String groupId;
  final ScrollController scroll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final group = ref
        .watch(allGroupsProvider)
        .value
        ?.where((g) => g.id == groupId)
        .firstOrNull;
    if (group == null) return const SizedBox.shrink();
    final meta = ref.watch(groupMetaProvider(groupId));
    final look = ref.watch(groupLookProvider(groupId));
    final hub = ref.read(groupsHubActionsProvider);
    void save(Map<String, Object?> m) => hub.saveMeta(groupId, m);

    Widget label(String t) => Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 8),
      child: Text(
        t,
        style: theme.textTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
    );

    Widget slider(
      String name,
      double value,
      double min,
      double max,
      ValueChanged<double> onEnd,
    ) => Row(
      children: [
        SizedBox(
          width: 96,
          child: Text(name, style: theme.textTheme.bodySmall),
        ),
        Expanded(
          child: _LiveSlider(value: value, min: min, max: max, onEnd: onEnd),
        ),
      ],
    );

    final iconMode = meta.iconMedia != null
        ? 'image'
        : (meta.iconEmoji?.isNotEmpty ?? false)
        ? 'emoji'
        : meta.iconSymbol != null
        ? 'icon'
        : 'group';

    return Column(
      children: [
        PrismSheetTopBar(
          title: tr(context, 'Appearance', 'Apariencia'),
          trailing: PrismTopBarAction(
            icon: AppIcons.close,
            tooltip: tr(context, 'Close', 'Cerrar'),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
        Expanded(
          child: ListView(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              // Live preview.
              GroupCard(
                info: GroupCardInfo(group: group),
                layout: 'banner',
                onTap: () {},
              ),
              if (group.parentGroupId != null)
                PrismSwitchRow(
                  title: tr(
                    context,
                    'Inherit from parent',
                    'Heredar del padre',
                  ),
                  subtitle: tr(
                    context,
                    'Use the parent’s banner, colours and font when not set here.',
                    'Usa el banner, colores y fuente del padre si no hay aquí.',
                  ),
                  value: meta.inherit,
                  onChanged: (v) => save({'inherit': v}),
                ),

              label(tr(context, 'Banner', 'Banner')),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  PrismButton(
                    label: meta.banner == null
                        ? tr(context, 'Add banner', 'Añadir banner')
                        : tr(context, 'Replace', 'Reemplazar'),
                    icon: PhosphorIcons.image(),
                    density: PrismControlDensity.compact,
                    onPressed: () async {
                      final id = await PrismMedia.pickImage(
                        ref,
                        spec: PrismCropSpec.banner,
                      );
                      if (id != null) save({'banner': id});
                    },
                  ),
                  if (meta.banner != null) ...[
                    PrismButton(
                      label: tr(context, 'Crop', 'Recortar'),
                      icon: PhosphorIcons.crop(),
                      density: PrismControlDensity.compact,
                      onPressed: () async {
                        final id = await PrismMedia.recropImage(
                          ref,
                          meta.banner!,
                          spec: PrismCropSpec.banner,
                        );
                        if (id != null) save({'banner': id});
                      },
                    ),
                    PrismButton(
                      label: tr(context, 'Remove', 'Quitar'),
                      icon: PhosphorIcons.trash(),
                      density: PrismControlDensity.compact,
                      tone: PrismButtonTone.destructive,
                      onPressed: () => save({'banner': null}),
                    ),
                  ],
                ],
              ),
              if (meta.banner != null) ...[
                const SizedBox(height: 8),
                slider(
                  tr(context, 'Position', 'Posición'),
                  meta.bannerAlign,
                  -1,
                  1,
                  (v) => save({'bannerAlign': v}),
                ),
                slider(
                  tr(context, 'Opacity', 'Opacidad'),
                  meta.bannerOpacity,
                  0.2,
                  1,
                  (v) => save({'bannerOpacity': v}),
                ),
                slider(
                  tr(context, 'Height', 'Altura'),
                  meta.bannerHeight,
                  40,
                  160,
                  (v) => save({'bannerHeight': v.roundToDouble()}),
                ),
              ],

              label(tr(context, 'Icon', 'Icono')),
              PrismSegmentedControl<String>(
                segments: [
                  PrismSegment(
                    value: 'group',
                    label: tr(context, 'Group', 'Grupo'),
                  ),
                  const PrismSegment(value: 'emoji', label: 'Emoji'),
                  PrismSegment(
                    value: 'icon',
                    label: tr(context, 'Icon', 'Icono'),
                  ),
                  PrismSegment(
                    value: 'image',
                    label: tr(context, 'Image', 'Imagen'),
                  ),
                ],
                selected: iconMode,
                onChanged: (v) async {
                  switch (v) {
                    case 'group':
                      save({
                        'iconEmoji': null,
                        'iconSymbol': null,
                        'iconMedia': null,
                      });
                    case 'emoji':
                      final e = await PrismEmojiPicker.showPicker(context);
                      if (e != null) {
                        save({
                          'iconEmoji': e,
                          'iconSymbol': null,
                          'iconMedia': null,
                        });
                      }
                    case 'icon':
                      save({
                        'iconSymbol': meta.iconSymbol ?? 'star',
                        'iconEmoji': null,
                        'iconMedia': null,
                      });
                    case 'image':
                      final id = await PrismMedia.pickImage(
                        ref,
                        spec: PrismCropSpec.avatar,
                      );
                      if (id != null) {
                        save({
                          'iconMedia': id,
                          'iconEmoji': null,
                          'iconSymbol': null,
                        });
                      }
                  }
                },
              ),
              if (iconMode == 'emoji')
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: PrismButton(
                      label: tr(context, 'Change emoji', 'Cambiar emoji'),
                      density: PrismControlDensity.compact,
                      onPressed: () async {
                        final e = await PrismEmojiPicker.showPicker(context);
                        if (e != null) save({'iconEmoji': e});
                      },
                    ),
                  ),
                ),
              if (iconMode == 'icon')
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: IconChoiceGrid(
                    value: meta.iconSymbol,
                    color: look.accent,
                    onChanged: (k) => save({'iconSymbol': k}),
                  ),
                ),

              label(tr(context, 'Accent colour', 'Color de acento')),
              ColorChoiceRow(
                value: meta.accent,
                onChanged: (c) => save({'accent': c}),
              ),
              if (meta.accent != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: PrismButton(
                    label: tr(
                      context,
                      'Use group colour',
                      'Usar color del grupo',
                    ),
                    density: PrismControlDensity.compact,
                    onPressed: () => save({'accent': null}),
                  ),
                ),
              label(tr(context, 'Text colour', 'Color del texto')),
              ColorChoiceRow(
                value: meta.textColor,
                onChanged: (c) => save({'textColor': c}),
              ),
              if (meta.textColor != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: PrismButton(
                    label: tr(
                      context,
                      'Default text colour',
                      'Color por defecto',
                    ),
                    density: PrismControlDensity.compact,
                    onPressed: () => save({'textColor': null}),
                  ),
                ),
              label(tr(context, 'Font', 'Fuente')),
              PrismListRow(
                dense: true,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                leading: Icon(PhosphorIcons.textAa()),
                title: Text(
                  meta.font ?? tr(context, 'Default', 'Por defecto'),
                  style: PrismFonts.style(meta.font, theme.textTheme.bodyLarge),
                ),
                trailing: Icon(PhosphorIcons.caretRight(), size: 16),
                onTap: () async {
                  final pick = await showPrismFontBrowser(
                    context,
                    current: meta.font,
                  );
                  if (pick != null) save({'font': pick.key});
                },
              ),

              label(tr(context, 'Card details', 'Detalles de la tarjeta')),
              PrismSwitchRow(
                title: tr(context, 'Member pictures', 'Fotos de miembros'),
                value: meta.showAvatars,
                onChanged: (v) => save({'showAvatars': v}),
              ),
              PrismSwitchRow(
                title: tr(context, 'Member count', 'Número de miembros'),
                value: meta.showMemberCount,
                onChanged: (v) => save({'showMemberCount': v}),
              ),
              PrismSwitchRow(
                title: tr(context, 'Subgroup count', 'Número de subgrupos'),
                value: meta.showSubCount,
                onChanged: (v) => save({'showSubCount': v}),
              ),

              label(tr(context, 'Labels', 'Etiquetas')),
              GroupStringsEditor(
                values: meta.labels,
                addLabel: tr(context, 'Add label', 'Añadir etiqueta'),
                onChanged: (l) => save({'labels': l}),
              ),
              label(tr(context, 'Tags', 'Tags')),
              GroupStringsEditor(
                values: meta.tags,
                addLabel: tr(context, 'Add tag', 'Añadir tag'),
                suggestions: ref.watch(groupTagCountsProvider).keys.toList(),
                onChanged: (l) => save({'tags': l}),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Slider that only saves when the drag ends.
class _LiveSlider extends StatefulWidget {
  const _LiveSlider({
    required this.value,
    required this.min,
    required this.max,
    required this.onEnd,
  });
  final double value, min, max;
  final ValueChanged<double> onEnd;
  @override
  State<_LiveSlider> createState() => _LiveSliderState();
}

class _LiveSliderState extends State<_LiveSlider> {
  double? _v;
  @override
  Widget build(BuildContext context) => Slider(
    value: (_v ?? widget.value).clamp(widget.min, widget.max),
    min: widget.min,
    max: widget.max,
    onChanged: (v) => setState(() => _v = v),
    onChangeEnd: (v) {
      widget.onEnd(v);
      setState(() => _v = null);
    },
  );
}

/// Chips with remove buttons and an "add" chip.
class GroupStringsEditor extends StatelessWidget {
  const GroupStringsEditor({
    super.key,
    required this.values,
    required this.onChanged,
    required this.addLabel,
    this.suggestions = const [],
  });
  final List<String> values;
  final ValueChanged<List<String>> onChanged;
  final String addLabel;
  final List<String> suggestions;

  @override
  Widget build(BuildContext context) {
    final extra = [
      for (final s in suggestions)
        if (!values.contains(s)) s,
    ];
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final v in values)
          PrismChip(
            label: v,
            selected: true,
            avatar: Icon(PhosphorIcons.x(), size: 12),
            onTap: () => onChanged([...values]..remove(v)),
          ),
        for (final s in extra.take(6))
          PrismChip(
            label: s,
            selected: false,
            variant: PrismChipVariant.inline,
            avatar: Icon(PhosphorIcons.plus(), size: 12),
            onTap: () => onChanged([...values, s]),
          ),
        PrismChip(
          label: addLabel,
          selected: false,
          avatar: Icon(PhosphorIcons.plus(), size: 12),
          onTap: () async {
            final t = await groupPromptText(context, addLabel);
            if (t != null && t.isNotEmpty && !values.contains(t)) {
              onChanged([...values, t]);
            }
          },
        ),
      ],
    );
  }
}

// ───────────────────────── Smart rule ─────────────────────────

Future<void> showGroupRuleEditor(BuildContext context, String groupId) =>
    PrismSheet.showFullScreen(
      context: context,
      builder: (ctx, scroll) => _RuleEditor(groupId: groupId, scroll: scroll),
    );

class _RuleEditor extends ConsumerStatefulWidget {
  const _RuleEditor({required this.groupId, required this.scroll});
  final String groupId;
  final ScrollController scroll;
  @override
  ConsumerState<_RuleEditor> createState() => _RuleEditorState();
}

class _RuleEditorState extends ConsumerState<_RuleEditor> {
  late GroupRule? _initial = ref.read(groupMetaProvider(widget.groupId)).rule;
  late String _field = _initial?.field ?? 'roles';
  late final _value = TextEditingController(text: _initial?.value);
  late bool _exact = _initial?.exact ?? false;
  bool _busy = false;

  GroupRule get _draft =>
      GroupRule(field: _field, value: _value.text, exact: _exact);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final meta = ref.watch(groupMetaProvider(widget.groupId));
    final hub = ref.read(groupsHubActionsProvider);
    final members =
        ref.watch(userVisibleAllMemberListProvider).value ?? const <Member>[];
    final inGroup =
        ref.watch(groupDirectMembersProvider)[widget.groupId] ?? const {};
    final draft = _draft;
    final matches = [
      for (final m in members)
        if (draft.matches(m, ref.watch(memberProfileProvider(m.id)))) m,
    ];
    final newcomers = [
      for (final m in matches)
        if (!inGroup.contains(m.id)) m,
    ];
    // Values people actually typed, to make choosing easier.
    final known = <String>{
      for (final m in members)
        ...GroupRule.valuesOf(
          m,
          ref.watch(memberProfileProvider(m.id)),
          _field,
        ),
    }.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

    return Column(
      children: [
        PrismSheetTopBar(
          title: tr(context, 'Smart rule', 'Regla inteligente'),
          trailing: PrismTopBarAction(
            icon: AppIcons.close,
            tooltip: tr(context, 'Close', 'Cerrar'),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
        Expanded(
          child: ListView(
            controller: widget.scroll,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              Text(
                tr(
                  context,
                  'Optional. Suggests members using only what is written on '
                      'their profiles. Nothing is guessed, nobody is added until '
                      'you apply it, and it can be undone.',
                  'Opcional. Sugiere miembros usando solo lo escrito en sus '
                      'perfiles. No se adivina nada, nadie se añade hasta que lo '
                      'apliques, y se puede deshacer.',
                ),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 14),
              PrismSelect<String>(
                labelText: tr(context, 'Profile field', 'Campo del perfil'),
                value: _field,
                items: [
                  for (final f in groupRuleFields)
                    PrismSelectItem(
                      value: f,
                      label: groupRuleFieldLabel(context, f),
                    ),
                ],
                onChanged: (v) => setState(() => _field = v ?? _field),
              ),
              const SizedBox(height: 10),
              PrismTextField(
                controller: _value,
                labelText: tr(context, 'Contains', 'Contiene'),
                onChanged: (_) => setState(() {}),
              ),
              if (known.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final k in known.take(16))
                      PrismChip(
                        label: k,
                        selected: _value.text == k,
                        onTap: () => setState(() => _value.text = k),
                      ),
                  ],
                ),
              ],
              PrismSwitchRow(
                title: tr(context, 'Exact match', 'Coincidencia exacta'),
                value: _exact,
                onChanged: (v) => setState(() => _exact = v),
              ),
              PrismSwitchRow(
                title: tr(context, 'Keep in sync', 'Mantener sincronizado'),
                subtitle: tr(
                  context,
                  'Add new matches automatically. Members you remove by hand stay out.',
                  'Añade coincidencias nuevas automáticamente. Quien quites a mano no vuelve.',
                ),
                value: meta.ruleAuto,
                onChanged: (v) => hub.saveMeta(widget.groupId, {'ruleAuto': v}),
              ),
              const SizedBox(height: 12),
              Text(
                _value.text.trim().isEmpty
                    ? tr(
                        context,
                        'Type a value to preview.',
                        'Escribe un valor para ver.',
                      )
                    : tr(
                        context,
                        '${matches.length} match · ${newcomers.length} not in the group yet',
                        '${matches.length} coinciden · ${newcomers.length} aún no están',
                      ),
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final m in matches.take(40))
                    PrismChip(
                      label: groupMemberName(ref, m),
                      selected: !inGroup.contains(m.id),
                      onTap: null,
                    ),
                ],
              ),
              const SizedBox(height: 18),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  PrismButton(
                    label: tr(context, 'Save rule', 'Guardar regla'),
                    tone: PrismButtonTone.outlined,
                    enabled: _value.text.trim().isNotEmpty,
                    onPressed: () async {
                      await hub.saveMeta(widget.groupId, {
                        'rule': draft.toJson(),
                      });
                      setState(() => _initial = draft);
                      if (context.mounted) {
                        PrismToast.show(
                          context,
                          message: tr(context, 'Rule saved', 'Regla guardada'),
                        );
                      }
                    },
                  ),
                  PrismButton(
                    label: tr(
                      context,
                      'Save & add ${newcomers.length}',
                      'Guardar y añadir ${newcomers.length}',
                    ),
                    tone: PrismButtonTone.filled,
                    isLoading: _busy,
                    enabled:
                        _value.text.trim().isNotEmpty && newcomers.isNotEmpty,
                    onPressed: () async {
                      setState(() => _busy = true);
                      await hub.saveMeta(widget.groupId, {
                        'rule': draft.toJson(),
                      });
                      final n = await hub.applyRule(widget.groupId);
                      if (!mounted) return;
                      setState(() => _busy = false);
                      PrismToast.show(
                        this.context,
                        message: tr(this.context, 'Added $n', 'Añadidos $n'),
                      );
                    },
                  ),
                  if (meta.ruleAdded.isNotEmpty)
                    PrismButton(
                      label: tr(
                        context,
                        'Undo (${meta.ruleAdded.length})',
                        'Deshacer (${meta.ruleAdded.length})',
                      ),
                      icon: PhosphorIcons.arrowCounterClockwise(),
                      onPressed: () async {
                        final n = await hub.undoRule(widget.groupId);
                        if (context.mounted) {
                          PrismToast.show(
                            context,
                            message: tr(context, 'Removed $n', 'Quitados $n'),
                          );
                        }
                      },
                    ),
                  if (meta.rule != null)
                    PrismButton(
                      label: tr(context, 'Delete rule', 'Borrar regla'),
                      tone: PrismButtonTone.destructive,
                      onPressed: () async {
                        await hub.saveMeta(widget.groupId, {
                          'rule': null,
                          'ruleAuto': null,
                          'ruleExcluded': null,
                        });
                        if (context.mounted) Navigator.of(context).pop();
                      },
                    ),
                ],
              ),
              if (meta.ruleAdded.isNotEmpty || meta.rule != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    tr(
                      context,
                      'Deleting the rule keeps current members. Use Undo to remove the ones it added.',
                      'Borrar la regla mantiene a los miembros. Usa Deshacer para quitar los que añadió.',
                    ),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
