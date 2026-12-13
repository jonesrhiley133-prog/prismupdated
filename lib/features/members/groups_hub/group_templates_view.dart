import 'package:prism_plurality/shared/widgets/prism_reveal.dart';
import 'package:flutter/services.dart';

import 'package:prism_plurality/features/members/groups_hub/group_sheets.dart';
import 'package:prism_plurality/features/members/groups_hub/group_templates.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// The Templates tab: browse, preview, favourite and install.
class GroupTemplatesView extends ConsumerStatefulWidget {
  const GroupTemplatesView({
    super.key,
    required this.onInstalled,
    this.bottom = 0,
  });

  /// Called with the new root group id after installing.
  final ValueChanged<String> onInstalled;
  final double bottom;

  @override
  ConsumerState<GroupTemplatesView> createState() => _GroupTemplatesViewState();
}

class _GroupTemplatesViewState extends ConsumerState<GroupTemplatesView> {
  String _cat = 'all';
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lib = ref.watch(templateLibraryProvider);
    final favs = lib.favourites;
    final q = _q.toLowerCase();
    final all = lib.all;
    final shown = [
      for (final t in all)
        if ((_cat == 'all' ||
                (_cat == 'fav' && favs.contains(t.id)) ||
                (_cat == 'mine' && t.saved) ||
                t.category == _cat) &&
            (q.isEmpty ||
                t.name.toLowerCase().contains(q) ||
                t.description.toLowerCase().contains(q) ||
                t.subgroups.any((s) => s.name.toLowerCase().contains(q))))
          t,
    ];
    final cats = <(String, String, IconData)>[
      (
        'all',
        tr(context, 'All ${all.length}', 'Todas ${all.length}'),
        PhosphorIcons.squaresFour(),
      ),
      ('fav', tr(context, 'Favourites', 'Favoritas'), PhosphorIcons.heart()),
      (
        'mine',
        tr(context, 'My templates', 'Mis plantillas'),
        PhosphorIcons.userCircle(),
      ),
      for (final (k, _, _, _) in groupTemplateCategories)
        (k, templateCategoryLabel(context, k), templateCategoryIcon(k)),
    ];

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 8, 16, widget.bottom + 24),
      children: [
        Row(
          children: [
            Expanded(
              child: PrismTextField(
                hintText: tr(context, 'Search templates', 'Buscar plantillas'),
                prefixIcon: Icon(PhosphorIcons.magnifyingGlass(), size: 18),
                isDense: true,
                onChanged: (v) => setState(() => _q = v),
              ),
            ),
            const SizedBox(width: 6),
            PrismIconButton(
              icon: PhosphorIcons.downloadSimple(),
              tooltip: tr(context, 'Import templates', 'Importar plantillas'),
              onPressed: () => importGroupTemplates(context, ref),
            ),
            PrismIconButton(
              icon: PhosphorIcons.export(),
              tooltip: tr(
                context,
                'Export my templates',
                'Exportar mis plantillas',
              ),
              enabled: lib.saved.isNotEmpty,
              onPressed: () => _copyExport(context, lib.saved),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final (k, label, icon) in cats)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: PrismChip(
                    label: label,
                    selected: _cat == k,
                    avatar: Icon(icon, size: 14),
                    onTap: () => setState(() => _cat = k),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.all(32),
            child: Text(
              _cat == 'mine'
                  ? tr(
                      context,
                      'Save a group as a template from its menu, or import one.',
                      'Guarda un grupo como plantilla desde su menú, o importa una.',
                    )
                  : tr(
                      context,
                      'No templates here yet.',
                      'Aún no hay plantillas.',
                    ),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        LayoutBuilder(
          builder: (context, c) {
            final cols = c.maxWidth >= 720
                ? 3
                : c.maxWidth >= 460
                ? 2
                : 1;
            const gap = 10.0;
            final w = (c.maxWidth - gap * (cols - 1)) / cols;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final t in shown)
                  SizedBox(
                    width: w,
                    child: _TemplateTile(
                      t: t,
                      favourite: favs.contains(t.id),
                      onTap: () => _preview(t),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Future<void> _preview(GroupTemplate t) async {
    final id = await showTemplatePreview(context, t);
    if (id != null) widget.onInstalled(id);
  }
}

Future<void> _copyExport(BuildContext context, List<GroupTemplate> ts) async {
  // Read before the gap so no context is used afterwards.
  final ref = ProviderScope.containerOf(context);
  final json = ref.read(templateActionsProvider).export(ts);
  final msg = tr(
    context,
    'Copied ${ts.length} template(s) to the clipboard',
    'Copiadas ${ts.length} plantilla(s) al portapapeles',
  );
  await Clipboard.setData(ClipboardData(text: json));
  if (context.mounted) PrismToast.show(context, message: msg);
}

/// Paste template JSON to add it to "My templates".
Future<void> importGroupTemplates(BuildContext context, WidgetRef ref) async {
  final clip = (await Clipboard.getData('text/plain'))?.text ?? '';
  if (!context.mounted) return;
  final raw = await groupPromptText(
    context,
    tr(context, 'Import templates', 'Importar plantillas'),
    initial: clip.trimLeft().startsWith('{') || clip.trimLeft().startsWith('[')
        ? clip
        : null,
    hint: tr(context, 'Paste template JSON', 'Pega el JSON de la plantilla'),
    maxLines: 8,
  );
  if (raw == null || raw.isEmpty || !context.mounted) return;
  try {
    final n = await ref.read(templateActionsProvider).import(raw);
    if (context.mounted) {
      PrismToast.show(
        context,
        message: tr(context, 'Imported $n', 'Importadas $n'),
      );
    }
  } catch (_) {
    if (context.mounted) {
      PrismToast.show(
        context,
        message: tr(
          context,
          'That doesn’t look like a Prism group template.',
          'Eso no parece una plantilla de grupos de Prism.',
        ),
      );
    }
  }
}

class _TemplateTile extends StatelessWidget {
  const _TemplateTile({
    required this.t,
    required this.favourite,
    required this.onTap,
  });
  final GroupTemplate t;
  final bool favourite;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = Color(t.accent);
    return PrismSurface(
      onTap: onTap,
      padding: EdgeInsets.zero,
      semanticLabel: '${t.name}, ${t.groupCount} groups',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(PrismTokens.radiusMedium),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(height: 5, color: accent.withValues(alpha: 0.6)),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Text(t.emoji, style: const TextStyle(fontSize: 20)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                t.name,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (favourite)
                              Icon(
                                PhosphorIcons.heart(PhosphorIconsStyle.fill),
                                size: 14,
                                color: accent,
                              ),
                          ],
                        ),
                        Text(
                          t.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          [
                            templateCategoryLabel(context, t.category),
                            tr(
                              context,
                              '${t.subgroups.length} subgroups',
                              '${t.subgroups.length} subgrupos',
                            ),
                            if (t.rule != null) tr(context, 'rule', 'regla'),
                          ].join(' · '),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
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

/// Preview, customise and install a template. Returns the new group id.
Future<String?> showTemplatePreview(
  BuildContext context,
  GroupTemplate t, {
  String? parentId,
}) async {
  String? out;
  await PrismSheet.showFullScreen(
    context: context,
    builder: (ctx, scroll) => _TemplatePreview(
      initial: t,
      parentId: parentId,
      scroll: scroll,
      onInstalled: (id) {
        out = id;
        Navigator.of(ctx).pop();
      },
    ),
  );
  return out;
}

class _TemplatePreview extends ConsumerStatefulWidget {
  const _TemplatePreview({
    required this.initial,
    required this.scroll,
    required this.onInstalled,
    this.parentId,
  });
  final GroupTemplate initial;
  final ScrollController scroll;
  final ValueChanged<String> onInstalled;
  final String? parentId;
  @override
  ConsumerState<_TemplatePreview> createState() => _TemplatePreviewState();
}

class _TemplatePreviewState extends ConsumerState<_TemplatePreview> {
  late GroupTemplate _t = widget.initial;
  bool _customising = false;
  bool _withRule = false;
  bool _busy = false;
  late final _ruleValue = TextEditingController(text: widget.initial.rule?.$2);

  /// Removes or renames a node at [path] (indices from the root).
  List<TemplateNode> _edit(
    List<TemplateNode> nodes,
    List<int> path,
    TemplateNode? Function(TemplateNode) f,
  ) {
    final out = <TemplateNode>[];
    for (var i = 0; i < nodes.length; i++) {
      if (i != path.first) {
        out.add(nodes[i]);
      } else if (path.length == 1) {
        final r = f(nodes[i]);
        if (r != null) out.add(r);
      } else {
        out.add(
          TemplateNode(
            nodes[i].name,
            nodes[i].emoji,
            _edit(nodes[i].children, path.sublist(1), f),
          ),
        );
      }
    }
    return out;
  }

  List<Widget> _tree(List<TemplateNode> nodes, List<int> path, int depth) {
    final theme = Theme.of(context);
    return [
      for (var i = 0; i < nodes.length; i++) ...[
        Padding(
          padding: EdgeInsets.only(left: depth * 18.0),
          child: Row(
            children: [
              Icon(
                PhosphorIcons.arrowElbowDownRight(),
                size: 14,
                color: theme.colorScheme.outline,
              ),
              const SizedBox(width: 6),
              Text(nodes[i].emoji, style: const TextStyle(fontSize: 16)),
              const SizedBox(width: 8),
              Expanded(child: Text(nodes[i].name)),
              if (_customising) ...[
                PrismIconButton(
                  icon: PhosphorIcons.pencilSimple(),
                  size: 32,
                  iconSize: 16,
                  tooltip: tr(context, 'Rename', 'Renombrar'),
                  onPressed: () async {
                    final n = await groupPromptText(
                      context,
                      tr(context, 'Rename', 'Renombrar'),
                      initial: nodes[i].name,
                    );
                    if (n == null || n.isEmpty) return;
                    setState(
                      () => _t = _t.copyWith(
                        subgroups: _edit(_t.subgroups, [
                          ...path,
                          i,
                        ], (x) => TemplateNode(n, x.emoji, x.children)),
                      ),
                    );
                  },
                ),
                PrismIconButton(
                  icon: PhosphorIcons.x(),
                  size: 32,
                  iconSize: 16,
                  tooltip: tr(context, 'Remove', 'Quitar'),
                  onPressed: () => setState(
                    () => _t = _t.copyWith(
                      subgroups: _edit(_t.subgroups, [...path, i], (_) => null),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 6),
        ..._tree(nodes[i].children, [...path, i], depth + 1),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lib = ref.watch(templateLibraryProvider);
    final actions = ref.read(templateActionsProvider);
    final fav = lib.favourites.contains(_t.id);
    final accent = Color(_t.accent);
    return Column(
      children: [
        PrismSheetTopBar(
          title: tr(context, 'Template', 'Plantilla'),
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
              PrismSurface(
                padding: EdgeInsets.zero,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(PrismTokens.radiusMedium),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        height: 44,
                        color: accent.withValues(alpha: 0.35),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Text(
                              _t.emoji,
                              style: const TextStyle(fontSize: 30),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _t.name,
                                    style: theme.textTheme.titleLarge?.copyWith(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    templateCategoryLabel(context, _t.category),
                                    style: theme.textTheme.labelMedium
                                        ?.copyWith(
                                          color: theme
                                              .colorScheme
                                              .onSurfaceVariant,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                            PrismIconButton(
                              icon: fav
                                  ? PhosphorIcons.heart(PhosphorIconsStyle.fill)
                                  : PhosphorIcons.heart(),
                              color: fav ? accent : null,
                              tooltip: fav
                                  ? tr(
                                      context,
                                      'Remove favourite',
                                      'Quitar favorita',
                                    )
                                  : tr(context, 'Favourite', 'Favorita'),
                              onPressed: () => actions.toggleFavourite(_t.id),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(_t.description, style: theme.textTheme.bodyMedium),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      tr(
                        context,
                        'Creates ${_t.groupCount} empty groups',
                        'Crea ${_t.groupCount} grupos vacíos',
                      ),
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                  PrismChip(
                    label: tr(context, 'Customise', 'Personalizar'),
                    selected: _customising,
                    avatar: Icon(PhosphorIcons.slidersHorizontal(), size: 14),
                    onTap: () => setState(() => _customising = !_customising),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              PrismReveal(open: _customising, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                PrismTextField(
                  initialValue: _t.name,
                  labelText: tr(context, 'Group name', 'Nombre del grupo'),
                  onChanged: (v) => _t = _t.copyWith(
                    name: v.trim().isEmpty ? widget.initial.name : v.trim(),
                  ),
                ),
                const SizedBox(height: 8),
                ColorChoiceRow(
                  value: _t.accent,
                  onChanged: (c) => setState(() => _t = _t.copyWith(accent: c)),
                ),
                const SizedBox(height: 10),
              ])),
              Row(
                children: [
                  Text(_t.emoji, style: const TextStyle(fontSize: 18)),
                  const SizedBox(width: 8),
                  Text(
                    _t.name,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ..._tree(_t.subgroups, const [], 1),
              PrismReveal(open: _customising, child: Align(
                  alignment: Alignment.centerLeft,
                  child: PrismButton(
                    label: tr(context, 'Add subgroup', 'Añadir subgrupo'),
                    icon: PhosphorIcons.plus(),
                    density: PrismControlDensity.compact,
                    onPressed: () async {
                      final n = await groupPromptText(
                        context,
                        tr(context, 'Subgroup name', 'Nombre del subgrupo'),
                      );
                      if (n == null || n.isEmpty) return;
                      setState(
                        () => _t = _t.copyWith(
                          subgroups: [..._t.subgroups, TemplateNode(n, '📁')],
                        ),
                      );
                    },
                  ),
                )),
              if (_t.rule != null) ...[
                const SizedBox(height: 14),
                PrismSwitchRow(
                  title: tr(
                    context,
                    'Include the smart rule',
                    'Incluir la regla',
                  ),
                  subtitle: tr(
                    context,
                    'Saved on the group but never applied until you choose to. '
                        'Matches “${_t.rule!.$1}” on profiles.',
                    'Se guarda en el grupo pero no se aplica hasta que lo elijas. '
                        'Compara “${_t.rule!.$1}” en los perfiles.',
                  ),
                  value: _withRule,
                  onChanged: (v) => setState(() => _withRule = v),
                ),
                if (_withRule)
                  PrismTextField(
                    controller: _ruleValue,
                    labelText: tr(
                      context,
                      'Profile text to match',
                      'Texto a buscar',
                    ),
                  ),
              ],
              const SizedBox(height: 20),
              PrismButton(
                label: tr(context, 'Add to my groups', 'Añadir a mis grupos'),
                tone: PrismButtonTone.filled,
                icon: PhosphorIcons.plus(),
                expanded: true,
                isLoading: _busy,
                onPressed: () async {
                  setState(() => _busy = true);
                  final rule = _t.rule;
                  final toInstall = rule == null
                      ? _t
                      : GroupTemplate(
                          id: _t.id,
                          category: _t.category,
                          name: _t.name,
                          emoji: _t.emoji,
                          description: _t.description,
                          accent: _t.accent,
                          subgroups: _t.subgroups,
                          rule: (rule.$1, _ruleValue.text.trim()),
                          tags: _t.tags,
                        );
                  final id = await actions.install(
                    toInstall,
                    parentId: widget.parentId,
                    withRule: _withRule,
                  );
                  if (mounted) widget.onInstalled(id);
                },
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: PrismButton(
                      label: tr(context, 'Duplicate', 'Duplicar'),
                      icon: PhosphorIcons.copy(),
                      density: PrismControlDensity.compact,
                      onPressed: () async {
                        final c = await actions.duplicate(_t);
                        if (!mounted) return;
                        setState(() => _t = c);
                        PrismToast.show(
                          this.context,
                          message: tr(
                            this.context,
                            'Saved to My templates',
                            'Guardada en Mis plantillas',
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: PrismButton(
                      label: tr(context, 'Export', 'Exportar'),
                      icon: PhosphorIcons.export(),
                      density: PrismControlDensity.compact,
                      onPressed: () => _copyExport(context, [_t]),
                    ),
                  ),
                  if (_t.saved) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: PrismButton(
                        label: tr(context, 'Delete', 'Borrar'),
                        icon: PhosphorIcons.trash(),
                        tone: PrismButtonTone.destructive,
                        density: PrismControlDensity.compact,
                        onPressed: () async {
                          await actions.deleteTemplate(_t.id);
                          if (mounted) Navigator.of(this.context).pop();
                        },
                      ),
                    ),
                  ],
                ],
              ),
              if (_t.saved && _customising)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: PrismButton(
                    label: tr(
                      context,
                      'Save changes to template',
                      'Guardar cambios en la plantilla',
                    ),
                    icon: PhosphorIcons.floppyDisk(),
                    density: PrismControlDensity.compact,
                    onPressed: () async {
                      await actions.saveTemplate(_t);
                      if (mounted) {
                        PrismToast.show(
                          this.context,
                          message: tr(this.context, 'Saved', 'Guardado'),
                        );
                      }
                    },
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
