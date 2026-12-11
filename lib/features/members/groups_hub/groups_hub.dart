import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/domain/models/member_group.dart';
import 'package:prism_plurality/features/members/groups_hub/group_card.dart';
import 'package:prism_plurality/features/members/groups_hub/group_meta.dart';
import 'package:prism_plurality/features/members/groups_hub/group_sheets.dart';
import 'package:prism_plurality/features/members/groups_hub/group_templates.dart';
import 'package:prism_plurality/features/members/groups_hub/group_templates_view.dart';
import 'package:prism_plurality/features/members/providers/member_groups_providers.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/members/utils/group_tree_utils.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/member_avatar.dart';

enum GroupsHubTab { groups, members, tags, templates }

/// The Groups organisation hub: groups tree, members, tags and templates.
class GroupsHub extends ConsumerStatefulWidget {
  const GroupsHub({
    super.key,
    required this.onOpen,
    required this.onOpenMember,
    required this.onCreate,
    required this.onCreateSub,
    required this.onEditDetails,
    required this.onDelete,
  });

  final ValueChanged<String> onOpen;
  final ValueChanged<String> onOpenMember;
  final VoidCallback onCreate;
  final ValueChanged<String> onCreateSub;
  final ValueChanged<MemberGroup> onEditDetails;
  final ValueChanged<MemberGroup> onDelete;

  @override
  ConsumerState<GroupsHub> createState() => GroupsHubState();
}

class GroupsHubState extends ConsumerState<GroupsHub> {
  GroupsHubTab _tab = GroupsHubTab.groups;
  String _q = '';
  String? _tag;
  String? _gridParent;
  String? _dragging;

  // Group selection (Groups tab) and member selection (Members tab).
  bool _selectGroups = false;
  final Set<String> _selGroups = {};
  bool _selectMembers = false;
  final Set<String> _selMembers = {};
  bool _ungroupedOnly = false;
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Keep auto-sync rules current whenever the hub opens.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(groupsHubActionsProvider).syncAutoRules().ignore();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  GroupsHubActions get _hub => ref.read(groupsHubActionsProvider);
  GroupHubPrefsNotifier get _prefs => ref.read(groupHubPrefsProvider.notifier);

  // ── Menu entry points (called from the top bar's menu) ──

  GroupsHubTab get tab => _tab;
  void setTab(GroupsHubTab t) => setState(() => _tab = t);

  void startSelectGroups() => setState(() {
    _tab = GroupsHubTab.groups;
    _selectGroups = true;
    _selGroups.clear();
  });

  void startBulkMembers() => setState(() {
    _tab = GroupsHubTab.members;
    _selectMembers = true;
    _selMembers.clear();
  });

  void collapseAll() =>
      _prefs.collapseAll(ref.read(groupTreeProvider).keys.whereType<String>());
  void expandAll() => _prefs.expandAll();
  void toggleArchived() => _prefs.set(
    ref
        .read(groupHubPrefsProvider)
        .copyWith(showArchived: !ref.read(groupHubPrefsProvider).showArchived),
  );

  Future<void> pickLayout() async {
    final cur = ref.read(groupHubPrefsProvider).layout;
    final options = <(String, String, String, IconData)>[
      (
        'compact',
        tr(context, 'Compact', 'Compacto'),
        tr(context, 'Dense rows', 'Filas densas'),
        PhosphorIcons.rows(),
      ),
      (
        'comfortable',
        tr(context, 'Comfortable', 'Cómodo'),
        tr(context, 'Rows with details', 'Filas con detalles'),
        PhosphorIcons.list(),
      ),
      (
        'banner',
        tr(context, 'Banner', 'Banner'),
        tr(context, 'Cards with banners', 'Tarjetas con banner'),
        PhosphorIcons.cards(),
      ),
      (
        'grid',
        tr(context, 'Grid', 'Cuadrícula'),
        tr(context, 'One level at a time', 'Un nivel a la vez'),
        PhosphorIcons.squaresFour(),
      ),
      (
        'folder',
        tr(context, 'Folder', 'Carpetas'),
        tr(context, 'A file-explorer tree', 'Un árbol de carpetas'),
        PhosphorIcons.treeStructure(),
      ),
    ];
    await PrismSheet.show(
      context: context,
      title: tr(context, 'Layout', 'Diseño'),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (k, name, sub, icon) in options)
              PrismListRow(
                dense: true,
                leading: Icon(icon),
                title: Text(name),
                subtitle: Text(sub),
                selected: k == cur,
                trailing: k == cur
                    ? Icon(PhosphorIcons.check(PhosphorIconsStyle.bold))
                    : null,
                onTap: () {
                  _prefs.set(
                    ref.read(groupHubPrefsProvider).copyWith(layout: k),
                  );
                  Navigator.of(ctx).pop();
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> mergeFlow({String? source}) async {
    final src =
        source ??
        await pickGroup(
          context,
          ref,
          title: tr(context, 'Merge which group?', '¿Qué grupo fusionar?'),
        );
    if (src == null || !mounted) return;
    final tree = ref.read(groupTreeProvider);
    final dst = await pickGroup(
      context,
      ref,
      title: tr(context, 'Merge into…', 'Fusionar en…'),
      exclude: {src, ...GroupTreeUtils.getDescendantGroupIds(src, tree)},
    );
    if (dst == null || !mounted) return;
    final groups = _byId;
    final ok = await PrismDialog.confirm(
      context: context,
      title: tr(context, 'Merge groups?', '¿Fusionar grupos?'),
      message: tr(
        context,
        'Members, subgroups, tags and notes of “${groups[src]?.name}” move '
            'into “${groups[dst]?.name}”, then “${groups[src]?.name}” is removed.',
        'Miembros, subgrupos, tags y notas de “${groups[src]?.name}” pasan a '
            '“${groups[dst]?.name}” y luego se elimina “${groups[src]?.name}”.',
      ),
      confirmLabel: tr(context, 'Merge', 'Fusionar'),
    );
    if (!ok) return;
    await _hub.mergeGroups(src, dst);
    if (mounted) {
      PrismToast.show(context, message: tr(context, 'Merged', 'Fusionados'));
    }
  }

  Future<void> showUngrouped() async {
    await PrismSheet.show(
      context: context,
      title: tr(context, 'Members without a group', 'Miembros sin grupo'),
      maxHeightFactor: 0.85,
      builder: (ctx) => _UngroupedSheet(onOpenMember: widget.onOpenMember),
    );
  }

  // ── Data helpers ──

  Map<String, MemberGroup> get _byId => {
    for (final g in ref.read(allGroupsProvider).value ?? const <MemberGroup>[])
      g.id: g,
  };

  int _subCount(Map<String?, List<MemberGroup>> tree, String id) =>
      tree[id]?.length ?? 0;

  bool _matches(
    MemberGroup g,
    GroupMeta meta,
    Set<String> members,
    Map<String, Member> memberById,
    String q,
  ) {
    if (g.name.toLowerCase().contains(q)) return true;
    if ((g.description ?? '').toLowerCase().contains(q)) return true;
    if ([
      ...meta.tags,
      ...meta.labels,
    ].any((t) => t.toLowerCase().contains(q))) {
      return true;
    }
    for (final m in members) {
      final member = memberById[m];
      if (member != null &&
          groupMemberName(ref, member).toLowerCase().contains(q)) {
        return true;
      }
    }
    return false;
  }

  // ── Group actions ──

  Future<void> _groupMenu(MemberGroup g) async {
    final meta = ref.read(groupMetaProvider(g.id));
    final tree = ref.read(groupTreeProvider);
    Future<void> run(BuildContext ctx, Future<void> Function() f) async {
      Navigator.of(ctx).pop();
      await f();
    }

    final rows = <(IconData, String, Future<void> Function(), bool)>[
      (
        PhosphorIcons.arrowSquareOut(),
        tr(context, 'Open', 'Abrir'),
        () async => widget.onOpen(g.id),
        false,
      ),
      (
        PhosphorIcons.pencilSimple(),
        tr(context, 'Edit details', 'Editar detalles'),
        () async => widget.onEditDetails(g),
        false,
      ),
      (
        PhosphorIcons.palette(),
        tr(context, 'Appearance', 'Apariencia'),
        () => showGroupAppearance(context, g.id),
        false,
      ),
      (
        PhosphorIcons.userPlus(),
        tr(context, 'Add or remove members', 'Añadir o quitar miembros'),
        () => _editMembers(g),
        false,
      ),
      (
        PhosphorIcons.folderPlus(),
        tr(context, 'Add subgroup', 'Añadir subgrupo'),
        () async => widget.onCreateSub(g.id),
        false,
      ),
      (
        PhosphorIcons.magicWand(),
        tr(context, 'Smart rule', 'Regla inteligente'),
        () => showGroupRuleEditor(context, g.id),
        false,
      ),
      (
        meta.pinned ? PhosphorIcons.pushPinSlash() : PhosphorIcons.pushPin(),
        meta.pinned
            ? tr(context, 'Unpin', 'Desfijar')
            : tr(context, 'Pin to top', 'Fijar arriba'),
        () => _hub.togglePinned(g.id),
        false,
      ),
      (
        PhosphorIcons.arrowsOutCardinal(),
        tr(context, 'Move to…', 'Mover a…'),
        () async {
          final to = await pickGroup(
            context,
            ref,
            title: tr(context, 'Move “${g.name}” to…', 'Mover “${g.name}” a…'),
            allowTop: g.parentGroupId != null,
            exclude: {
              g.id,
              ...GroupTreeUtils.getDescendantGroupIds(g.id, tree),
            },
          );
          if (to == null) return;
          await _hub.moveGroup(g.id, to.isEmpty ? null : to);
        },
        false,
      ),
      (
        PhosphorIcons.copy(),
        tr(context, 'Duplicate', 'Duplicar'),
        () async {
          await _hub.duplicateGroup(g.id);
          if (mounted) {
            PrismToast.show(
              context,
              message: tr(context, 'Duplicated', 'Duplicado'),
            );
          }
        },
        false,
      ),
      (
        PhosphorIcons.arrowsMerge(),
        tr(context, 'Merge into…', 'Fusionar en…'),
        () => mergeFlow(source: g.id),
        false,
      ),
      (
        PhosphorIcons.bookmarkSimple(),
        tr(context, 'Save as template', 'Guardar como plantilla'),
        () async {
          await ref.read(templateActionsProvider).saveGroupAsTemplate(g.id);
          if (mounted) {
            PrismToast.show(
              context,
              message: tr(
                context,
                'Saved to My templates',
                'Guardada en Mis plantillas',
              ),
            );
          }
        },
        false,
      ),
      (
        PhosphorIcons.archive(),
        meta.archived
            ? tr(context, 'Unarchive', 'Desarchivar')
            : tr(context, 'Archive', 'Archivar'),
        () => _hub.setArchived(g.id, !meta.archived),
        false,
      ),
      (
        PhosphorIcons.trash(),
        tr(context, 'Delete', 'Eliminar'),
        () async => widget.onDelete(g),
        true,
      ),
    ];
    await PrismSheet.show(
      context: context,
      title: g.name,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (icon, label, f, destructive) in rows)
              PrismListRow(
                dense: true,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 11,
                ),
                leading: Icon(icon, size: 20),
                title: Text(label),
                destructive: destructive,
                onTap: () => run(ctx, f),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _editMembers(MemberGroup g) async {
    final have = ref.read(groupDirectMembersProvider)[g.id] ?? const <String>{};
    final picked = await pickMembers(
      context,
      title: g.name,
      initial: have,
      confirmLabel: tr(context, 'Save', 'Guardar'),
    );
    if (picked == null) return;
    await _hub.addMembers(g.id, picked.difference(have));
    await _hub.removeMembers(g.id, have.difference(picked));
  }

  // ── Build ──

  @override
  Widget build(BuildContext context) {
    final bottom = NavBarInset.of(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: PrismSegmentedControl<GroupsHubTab>(
            segments: [
              PrismSegment(
                value: GroupsHubTab.groups,
                label: tr(context, 'Groups', 'Grupos'),
              ),
              PrismSegment(
                value: GroupsHubTab.members,
                label: tr(context, 'Members', 'Miembros'),
              ),
              PrismSegment(
                value: GroupsHubTab.tags,
                label: tr(context, 'Tags', 'Tags'),
              ),
              PrismSegment(
                value: GroupsHubTab.templates,
                label: tr(context, 'Templates', 'Plantillas'),
              ),
            ],
            selected: _tab,
            onChanged: (t) => setState(() => _tab = t),
          ),
        ),
        Expanded(
          child: SectionSwitcher(
 id: _tab,
 child: switch (_tab) {
            GroupsHubTab.groups => _groupsTab(bottom),
            GroupsHubTab.members => _membersTab(bottom),
            GroupsHubTab.tags => _tagsTab(bottom),
            GroupsHubTab.templates => GroupTemplatesView(
              bottom: bottom,
              onInstalled: (id) {
                setState(() => _tab = GroupsHubTab.groups);
                PrismToast.show(
                  context,
                  message: tr(context, 'Template added', 'Plantilla añadida'),
                );
              },
            ),
          },
),
        ),
      ],
    );
  }

  Widget _searchBar({required String hint}) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
    child: PrismTextField(
      controller: _search,
      hintText: hint,
      isDense: true,
      prefixIcon: Icon(PhosphorIcons.magnifyingGlass(), size: 18),
      suffix: _q.isEmpty
          ? null
          : PrismIconButton(
              icon: PhosphorIcons.x(),
              size: 28,
              iconSize: 14,
              tooltip: tr(context, 'Clear search', 'Borrar búsqueda'),
              onPressed: () {
                _search.clear();
                setState(() => _q = '');
              },
            ),
      onChanged: (v) => setState(() => _q = v),
    ),
  );

  Widget _sectionLabel(String text, {Widget? trailing}) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }

  // ───── Groups tab ─────

  Widget _groupsTab(double bottom) {
    final theme = Theme.of(context);
    final prefs = ref.watch(groupHubPrefsProvider);
    final tree = ref.watch(groupTreeProvider);
    final metas = ref.watch(groupMetaMapProvider);
    final direct = ref.watch(groupDirectMembersProvider);
    final ungrouped = ref.watch(ungroupedMembersProvider);
    final memberById = {
      for (final m
          in ref.watch(userVisibleAllMemberListProvider).value ??
              const <Member>[])
        m.id: m,
    };
    final all = ref.watch(allGroupsProvider).value ?? const <MemberGroup>[];
    GroupMeta meta(String id) => metas[id] ?? GroupMeta(id);
    final layout = prefs.layout;
    final q = _q.trim().toLowerCase();

    if (all.isEmpty) {
      return ListView(
        padding: EdgeInsets.fromLTRB(16, 24, 16, bottom + 24),
        children: [
          EmptyState(
            icon: Icon(PhosphorIcons.folderSimplePlus()),
            title: tr(context, 'No groups yet', 'Aún no hay grupos'),
            subtitle: tr(
              context,
              'Create a group or start from one of ${builtinGroupTemplates.length} templates.',
              'Crea un grupo o empieza con una de ${builtinGroupTemplates.length} plantillas.',
            ),
            actionLabel: tr(context, 'New group', 'Nuevo grupo'),
            onAction: widget.onCreate,
          ),
          const SizedBox(height: 12),
          Center(
            child: PrismButton(
              label: tr(context, 'Browse templates', 'Ver plantillas'),
              icon: PhosphorIcons.squaresFour(),
              onPressed: () => setState(() => _tab = GroupsHubTab.templates),
            ),
          ),
        ],
      );
    }

    final children = <Widget>[];

    void addCard(GroupCardInfo info, {bool draggable = true}) {
      final g = info.group;
      Widget card(bool hl) => GroupCard(
        info: info,
        layout: layout == 'grid' ? 'comfortable' : layout,
        highlight: hl,
        selecting: _selectGroups,
        selected: _selGroups.contains(g.id),
        onTap: () {
          if (_selectGroups) {
            setState(
              () => _selGroups.contains(g.id)
                  ? _selGroups.remove(g.id)
                  : _selGroups.add(g.id),
            );
          } else {
            widget.onOpen(g.id);
          }
        },
        onToggle: () => _prefs.toggle(g.id),
        onMenu: () => _groupMenu(g),
      );
      final indent = q.isEmpty ? info.depth * 18.0 : 0.0;
      Widget row = draggable && !_selectGroups && q.isEmpty
          ? _draggableCard(info, card)
          : card(false);
      if (layout == 'folder' && info.depth > 0 && q.isEmpty) {
        row = Container(
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(
                color: theme.colorScheme.outlineVariant,
                width: 1.5,
              ),
            ),
          ),
          padding: const EdgeInsets.only(left: 8),
          child: row,
        );
      }
      if (draggable && _dragging != null && q.isEmpty) {
        children.add(
          Padding(
            padding: EdgeInsets.only(left: indent),
            child: _gapTarget(g),
          ),
        );
      }
      children.add(
        Padding(
          padding: EdgeInsets.only(
            left: indent,
            bottom: layout == 'compact' || layout == 'folder' ? 4 : 8,
          ),
          child: row,
        ),
      );
    }

    // Search across names, descriptions, members and tags.
    if (q.isNotEmpty || _tag != null) {
      final hits = [
        for (final g in all)
          if ((q.isEmpty ||
                  _matches(
                    g,
                    meta(g.id),
                    direct[g.id] ?? const {},
                    memberById,
                    q,
                  )) &&
              (_tag == null ||
                  [...meta(g.id).tags, ...meta(g.id).labels].contains(_tag)))
            g,
      ];
      children.add(
        _sectionLabel(
          tr(context, '${hits.length} found', '${hits.length} encontrados'),
        ),
      );
      for (final g in hits) {
        addCard(
          GroupCardInfo(group: g, subCount: _subCount(tree, g.id)),
          draggable: false,
        );
      }
    } else {
      if (ungrouped.isNotEmpty) {
        children.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: PrismSurface(
              onTap: showUngrouped,
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              semanticLabel: tr(
                context,
                '${ungrouped.length} members are not in any group',
                '${ungrouped.length} miembros no están en ningún grupo',
              ),
              child: Row(
                children: [
                  Icon(
                    PhosphorIcons.userCircleDashed(),
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      tr(
                        context,
                        ungrouped.length == 1
                            ? '1 member isn’t in any group'
                            : '${ungrouped.length} members aren’t in any group',
                        ungrouped.length == 1
                            ? '1 miembro no está en ningún grupo'
                            : '${ungrouped.length} miembros no están en ningún grupo',
                      ),
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                  GroupAvatarStack(
                    memberIds: ungrouped.map((m) => m.id),
                    size: 22,
                    max: 3,
                  ),
                  const SizedBox(width: 4),
                  Icon(PhosphorIcons.caretRight(), size: 14),
                ],
              ),
            ),
          ),
        );
      }

      // Pinned.
      final pinned = [
        for (final g in all)
          if (meta(g.id).pinned && !meta(g.id).archived) g,
      ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      if (pinned.isNotEmpty) {
        children.add(_sectionLabel(tr(context, 'Pinned', 'Fijados')));
        for (final g in pinned) {
          addCard(
            GroupCardInfo(group: g, subCount: _subCount(tree, g.id)),
            draggable: false,
          );
        }
      }

      if (layout == 'grid') {
        children.addAll(_gridLevel(tree, meta, bottom));
      } else {
        children.add(
          _sectionLabel(
            tr(context, 'All groups', 'Todos los grupos'),
            trailing: Text(
              '${all.where((g) => !meta(g.id).archived).length}',
              style: theme.textTheme.labelMedium,
            ),
          ),
        );
        void walk(String? parent, int depth) {
          for (final g in tree[parent] ?? const <MemberGroup>[]) {
            if (meta(g.id).archived) continue;
            final collapsed = prefs.collapsed.contains(g.id);
            addCard(
              GroupCardInfo(
                group: g,
                depth: depth,
                subCount: _subCount(tree, g.id),
                collapsed: collapsed,
              ),
            );
            if (!collapsed) walk(g.id, depth + 1);
          }
        }

        walk(null, 0);
        if (_dragging != null) children.add(_topLevelTarget());
      }

      // Archived.
      final archived = [
        for (final g in all)
          if (meta(g.id).archived) g,
      ];
      if (archived.isNotEmpty) {
        children.add(
          _sectionLabel(
            tr(
              context,
              'Archived (${archived.length})',
              'Archivados (${archived.length})',
            ),
            trailing: PrismButton(
              label: prefs.showArchived
                  ? tr(context, 'Hide', 'Ocultar')
                  : tr(context, 'Show', 'Mostrar'),
              density: PrismControlDensity.compact,
              onPressed: toggleArchived,
            ),
          ),
        );
        if (prefs.showArchived) {
          for (final g in archived) {
            addCard(
              GroupCardInfo(group: g, subCount: _subCount(tree, g.id)),
              draggable: false,
            );
          }
        }
      }
    }

    return Column(
      children: [
        _searchBar(
          hint: tr(
            context,
            'Search groups, members, tags',
            'Buscar grupos, miembros, tags',
          ),
        ),
        if (_tag != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: PrismChip(
                label: '#$_tag',
                selected: true,
                avatar: Icon(PhosphorIcons.x(), size: 12),
                onTap: () => setState(() => _tag = null),
              ),
            ),
          ),
        if (_selectGroups) _groupSelectBar(),
        Expanded(
          child: ListView(
            padding: EdgeInsets.fromLTRB(16, 0, 16, bottom + 24),
            children: children,
          ),
        ),
      ],
    );
  }

  List<Widget> _gridLevel(
    Map<String?, List<MemberGroup>> tree,
    GroupMeta Function(String) meta,
    double bottom,
  ) {
    final theme = Theme.of(context);
    final byId = _byId;
    if (_gridParent != null && byId[_gridParent] == null) _gridParent = null;
    final crumbs = <MemberGroup>[];
    var p = _gridParent;
    final seen = <String>{};
    while (p != null && byId[p] != null && seen.add(p)) {
      crumbs.insert(0, byId[p]!);
      p = byId[p]!.parentGroupId;
    }
    final level = [
      for (final g in tree[_gridParent] ?? const <MemberGroup>[])
        if (!meta(g.id).archived) g,
    ];
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(0, 10, 0, 8),
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 4,
          children: [
            PrismChip(
              label: tr(context, 'All groups', 'Todos los grupos'),
              selected: _gridParent == null,
              avatar: Icon(PhosphorIcons.house(), size: 13),
              onTap: () => setState(() => _gridParent = null),
            ),
            for (final c in crumbs) ...[
              Icon(
                PhosphorIcons.caretRight(),
                size: 12,
                color: theme.colorScheme.outline,
              ),
              PrismChip(
                label: c.name,
                selected: c.id == _gridParent,
                onTap: () => setState(() => _gridParent = c.id),
              ),
            ],
          ],
        ),
      ),
      LayoutBuilder(
        builder: (context, c) {
          final cols = c.maxWidth >= 720
              ? 4
              : c.maxWidth >= 480
              ? 3
              : 2;
          const gap = 10.0;
          final w = (c.maxWidth - gap * (cols - 1)) / cols;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final g in level)
                SizedBox(
                  width: w,
                  child: GroupCard(
                    info: GroupCardInfo(
                      group: g,
                      subCount: _subCount(tree, g.id),
                    ),
                    layout: 'grid',
                    selecting: _selectGroups,
                    selected: _selGroups.contains(g.id),
                    onTap: () => _selectGroups
                        ? setState(
                            () => _selGroups.contains(g.id)
                                ? _selGroups.remove(g.id)
                                : _selGroups.add(g.id),
                          )
                        : widget.onOpen(g.id),
                    onMenu: () => _groupMenu(g),
                    onDrill: () => setState(() => _gridParent = g.id),
                  ),
                ),
            ],
          );
        },
      ),
    ];
  }

  Widget _draggableCard(GroupCardInfo info, Widget Function(bool) card) {
    final id = info.group.id;
    return LongPressDraggable<String>(
      data: id,
      hapticFeedbackOnStart: true,
      onDragStarted: () => setState(() => _dragging = id),
      onDragEnd: (_) => setState(() => _dragging = null),
      onDraggableCanceled: (_, _) => setState(() => _dragging = null),
      feedback: Material(
        type: MaterialType.transparency,
        child: SizedBox(
          width: 300,
          child: Opacity(
            opacity: 0.92,
            child: GroupCard(
              info: GroupCardInfo(group: info.group, subCount: info.subCount),
              layout: 'compact',
              onTap: () {},
            ),
          ),
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.35, child: card(false)),
      child: DragTarget<String>(
        onWillAcceptWithDetails: (d) =>
            d.data != id && _hub.canMove(d.data, id),
        onAcceptWithDetails: (d) async {
          final ok = await _hub.moveGroup(d.data, id);
          if (ok && mounted) {
            if (ref.read(groupHubPrefsProvider).collapsed.contains(id)) {
              _prefs.toggle(id);
            }
            PrismToast.show(
              context,
              message: tr(
                context,
                'Moved into ${info.group.name}',
                'Movido a ${info.group.name}',
              ),
            );
          }
        },
        builder: (context, cand, _) => card(cand.isNotEmpty),
      ),
    );
  }

  /// Drop zone before [before]: places the dragged group as its sibling.
  Widget _gapTarget(MemberGroup before) {
    final theme = Theme.of(context);
    return DragTarget<String>(
      onWillAcceptWithDetails: (d) =>
          d.data != before.id && _hub.canMove(d.data, before.parentGroupId),
      onAcceptWithDetails: (d) {
        final siblings = [
          for (final s
              in ref.read(groupTreeProvider)[before.parentGroupId] ??
                  const <MemberGroup>[])
            if (s.id != d.data) s,
        ];
        _hub.moveGroup(
          d.data,
          before.parentGroupId,
          index: siblings.indexWhere((s) => s.id == before.id),
        );
      },
      builder: (context, cand, _) => AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        height: cand.isEmpty ? 10 : 30,
        margin: const EdgeInsets.only(bottom: 4),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: cand.isEmpty
              ? Colors.transparent
              : theme.colorScheme.primary.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(8),
          border: cand.isEmpty
              ? null
              : Border.all(
                  color: theme.colorScheme.primary.withValues(alpha: 0.5),
                ),
        ),
        child: cand.isEmpty
            ? null
            : Text(
                tr(
                  context,
                  'Place before ${before.name}',
                  'Colocar antes de ${before.name}',
                ),
                style: theme.textTheme.labelSmall,
              ),
      ),
    );
  }

  Widget _topLevelTarget() {
    final theme = Theme.of(context);
    return DragTarget<String>(
      onAcceptWithDetails: (d) => _hub.moveGroup(d.data, null),
      builder: (context, cand, _) => Container(
        height: 52,
        margin: const EdgeInsets.only(top: 6),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(PrismTokens.radiusMedium),
          color: cand.isEmpty
              ? null
              : theme.colorScheme.primary.withValues(alpha: 0.10),
          border: Border.all(
            color: cand.isEmpty
                ? theme.colorScheme.outlineVariant
                : theme.colorScheme.primary,
          ),
        ),
        child: Text(
          tr(
            context,
            'Drop here to move to the top level',
            'Suelta aquí para mover al nivel superior',
          ),
          style: theme.textTheme.labelMedium,
        ),
      ),
    );
  }

  Widget _groupSelectBar() {
    final n = _selGroups.length;
    void done() => setState(() {
      _selectGroups = false;
      _selGroups.clear();
    });
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      child: PrismSurface(
        padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
        child: Row(
          children: [
            Expanded(child: Text(tr(context, '$n selected', '$n elegidos'))),
            PrismIconButton(
              icon: PhosphorIcons.pushPin(),
              tooltip: tr(context, 'Pin or unpin', 'Fijar o desfijar'),
              enabled: n > 0,
              onPressed: () async {
                for (final id in _selGroups) {
                  await _hub.togglePinned(id);
                }
                done();
              },
            ),
            PrismIconButton(
              icon: PhosphorIcons.arrowsOutCardinal(),
              tooltip: tr(context, 'Move to…', 'Mover a…'),
              enabled: n > 0,
              onPressed: () async {
                final tree = ref.read(groupTreeProvider);
                final to = await pickGroup(
                  context,
                  ref,
                  title: tr(
                    context,
                    'Move $n groups to…',
                    'Mover $n grupos a…',
                  ),
                  allowTop: true,
                  exclude: {
                    for (final id in _selGroups) ...{
                      id,
                      ...GroupTreeUtils.getDescendantGroupIds(id, tree),
                    },
                  },
                );
                if (to == null) return;
                for (final id in _selGroups) {
                  await _hub.moveGroup(id, to.isEmpty ? null : to);
                }
                done();
              },
            ),
            PrismIconButton(
              icon: PhosphorIcons.archive(),
              tooltip: tr(context, 'Archive', 'Archivar'),
              enabled: n > 0,
              onPressed: () async {
                for (final id in _selGroups) {
                  await _hub.setArchived(id, true);
                }
                done();
              },
            ),
            PrismIconButton(
              icon: PhosphorIcons.arrowsMerge(),
              tooltip: tr(context, 'Merge selected', 'Fusionar elegidos'),
              enabled: n > 1,
              onPressed: () async {
                final target = await pickGroup(
                  context,
                  ref,
                  title: tr(context, 'Merge into…', 'Fusionar en…'),
                  exclude: {
                    for (final g in ref.read(flatGroupListProvider))
                      if (!_selGroups.contains(g.group.id)) g.group.id,
                  },
                );
                if (target == null) return;
                final tree = ref.read(groupTreeProvider);
                for (final id in [..._selGroups]) {
                  if (id == target) continue;
                  // Skip ancestors of the target; they can't merge into it.
                  if (GroupTreeUtils.getDescendantGroupIds(
                    id,
                    tree,
                  ).contains(target)) {
                    continue;
                  }
                  await _hub.mergeGroups(id, target);
                }
                done();
              },
            ),
            PrismButton(
              label: tr(context, 'Done', 'Listo'),
              density: PrismControlDensity.compact,
              onPressed: done,
            ),
          ],
        ),
      ),
    );
  }

  // ───── Members tab ─────

  Widget _membersTab(double bottom) {
    final theme = Theme.of(context);
    final members =
        ref.watch(userVisibleAllMemberListProvider).value ?? const <Member>[];
    final byMember = ref.watch(memberGroupIdsProvider);
    final groups = {
      for (final g
          in ref.watch(allGroupsProvider).value ?? const <MemberGroup>[])
        g.id: g,
    };
    final q = _q.trim().toLowerCase();
    final shown = [
      for (final m in members)
        if ((!_ungroupedOnly || (byMember[m.id]?.isEmpty ?? true)) &&
            (q.isEmpty ||
                groupMemberName(ref, m).toLowerCase().contains(q) ||
                (byMember[m.id] ?? const {}).any(
                  (g) => groups[g]?.name.toLowerCase().contains(q) ?? false,
                )))
          m,
    ];
    final n = _selMembers.length;

    Future<void> act(Future<void> Function() f) async {
      await f();
      if (!mounted) return;
      setState(() {
        _selectMembers = false;
        _selMembers.clear();
      });
    }

    return Column(
      children: [
        _searchBar(
          hint: tr(
            context,
            'Search members or groups',
            'Buscar miembros o grupos',
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
          child: Row(
            children: [
              PrismChip(
                label: tr(context, 'Not in a group', 'Sin grupo'),
                selected: _ungroupedOnly,
                onTap: () => setState(() => _ungroupedOnly = !_ungroupedOnly),
              ),
              const Spacer(),
              PrismButton(
                label: _selectMembers
                    ? tr(context, 'Cancel', 'Cancelar')
                    : tr(context, 'Select', 'Elegir'),
                icon: _selectMembers ? null : PhosphorIcons.checkSquare(),
                density: PrismControlDensity.compact,
                onPressed: () => setState(() {
                  _selectMembers = !_selectMembers;
                  _selMembers.clear();
                }),
              ),
            ],
          ),
        ),
        if (_selectMembers)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            child: PrismSurface(
              padding: const EdgeInsets.all(8),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(tr(context, '$n selected', '$n elegidos')),
                  PrismButton(
                    label: tr(context, 'All', 'Todos'),
                    density: PrismControlDensity.compact,
                    onPressed: () => setState(
                      () => _selMembers.addAll(shown.map((m) => m.id)),
                    ),
                  ),
                  PrismButton(
                    label: tr(context, 'Add to group', 'Añadir a grupo'),
                    icon: PhosphorIcons.plus(),
                    density: PrismControlDensity.compact,
                    enabled: n > 0,
                    onPressed: () => act(() async {
                      final g = await pickGroup(
                        context,
                        ref,
                        title: tr(context, 'Add $n to…', 'Añadir $n a…'),
                      );
                      if (g != null) await _hub.addMembers(g, _selMembers);
                    }),
                  ),
                  PrismButton(
                    label: tr(context, 'Move', 'Mover'),
                    icon: PhosphorIcons.arrowsLeftRight(),
                    density: PrismControlDensity.compact,
                    enabled: n > 0,
                    onPressed: () => act(() async {
                      final from = await pickGroup(
                        context,
                        ref,
                        title: tr(context, 'Move from…', 'Mover desde…'),
                        exclude: {
                          for (final g in groups.keys)
                            if (!_selMembers.any(
                              (m) => byMember[m]?.contains(g) ?? false,
                            ))
                              g,
                        },
                      );
                      if (from == null || !mounted) return;
                      final to = await pickGroup(
                        context,
                        ref,
                        title: tr(context, 'Move to…', 'Mover a…'),
                        exclude: {from},
                      );
                      if (to != null) {
                        await _hub.moveMembers(from, to, _selMembers);
                      }
                    }),
                  ),
                  PrismButton(
                    label: tr(context, 'Remove from group', 'Quitar de grupo'),
                    icon: PhosphorIcons.minus(),
                    density: PrismControlDensity.compact,
                    enabled: n > 0,
                    onPressed: () => act(() async {
                      final g = await pickGroup(
                        context,
                        ref,
                        title: tr(context, 'Remove $n from…', 'Quitar $n de…'),
                        exclude: {
                          for (final g in groups.keys)
                            if (!_selMembers.any(
                              (m) => byMember[m]?.contains(g) ?? false,
                            ))
                              g,
                        },
                      );
                      if (g != null) await _hub.removeMembers(g, _selMembers);
                    }),
                  ),
                ],
              ),
            ),
          ),
        Expanded(
          child: shown.isEmpty
              ? Center(
                  child: Text(
                    tr(context, 'No members here', 'No hay miembros'),
                    style: theme.textTheme.bodyMedium,
                  ),
                )
              : ListView.builder(
                  padding: EdgeInsets.fromLTRB(16, 0, 16, bottom + 24),
                  itemCount: shown.length,
                  itemBuilder: (context, i) {
                    final m = shown[i];
                    final gs = [
                      for (final id in byMember[m.id] ?? const <String>{})
                        ?groups[id],
                    ]..sort((a, b) => a.name.compareTo(b.name));
                    final sel = _selMembers.contains(m.id);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: PrismSurface(
                        padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                        borderColor: sel ? theme.colorScheme.primary : null,
                        semanticLabel: groupMemberName(ref, m),
                        onTap: () {
                          if (_selectMembers) {
                            setState(
                              () => sel
                                  ? _selMembers.remove(m.id)
                                  : _selMembers.add(m.id),
                            );
                          } else {
                            widget.onOpenMember(m.id);
                          }
                        },
                        child: Row(
                          children: [
                            if (_selectMembers)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: Icon(
                                  sel
                                      ? PhosphorIcons.checkSquare(
                                          PhosphorIconsStyle.fill,
                                        )
                                      : PhosphorIcons.square(),
                                  color: sel
                                      ? theme.colorScheme.primary
                                      : theme.colorScheme.outline,
                                ),
                              ),
                            MemberAvatar(
                              avatarImageData: m.avatarImageData,
                              memberName: groupMemberName(ref, m),
                              emoji: m.emoji,
                              customColorEnabled: m.customColorEnabled,
                              customColorHex: m.customColorHex,
                              size: 36,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    groupMemberName(ref, m),
                                    style: theme.textTheme.titleSmall,
                                  ),
                                  const SizedBox(height: 3),
                                  if (gs.isEmpty)
                                    Text(
                                      tr(context, 'No groups', 'Sin grupos'),
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: theme
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                    )
                                  else
                                    Wrap(
                                      spacing: 4,
                                      runSpacing: 4,
                                      children: [
                                        for (final g in gs.take(6))
                                          _GroupPill(group: g),
                                        if (gs.length > 6)
                                          Text(
                                            '+${gs.length - 6}',
                                            style: theme.textTheme.labelSmall,
                                          ),
                                      ],
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  // ───── Tags tab ─────

  Widget _tagsTab(double bottom) {
    final theme = Theme.of(context);
    final counts = ref.watch(groupTagCountsProvider);
    final tags = counts.keys.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    if (tags.isEmpty) {
      return ListView(
        padding: EdgeInsets.fromLTRB(16, 24, 16, bottom + 24),
        children: [
          EmptyState(
            icon: Icon(PhosphorIcons.tag()),
            title: tr(context, 'No tags yet', 'Aún no hay tags'),
            subtitle: tr(
              context,
              'Add tags and labels to groups from Appearance in a group’s menu.',
              'Añade tags y etiquetas desde Apariencia en el menú de un grupo.',
            ),
          ),
        ],
      );
    }
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 8, 16, bottom + 24),
      children: [
        for (final t in tags)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: PrismSurface(
              padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
              semanticLabel: '$t, ${counts[t]} groups',
              onTap: () => setState(() {
                _tag = t;
                _tab = GroupsHubTab.groups;
              }),
              child: Row(
                children: [
                  Icon(
                    PhosphorIcons.hash(),
                    size: 18,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(t, style: theme.textTheme.titleSmall)),
                  Text(
                    tr(context, '${counts[t]} groups', '${counts[t]} grupos'),
                    style: theme.textTheme.bodySmall,
                  ),
                  PrismIconButton(
                    icon: PhosphorIcons.pencilSimple(),
                    size: 36,
                    iconSize: 16,
                    tooltip: tr(context, 'Rename tag', 'Renombrar tag'),
                    onPressed: () async {
                      final n = await groupPromptText(
                        context,
                        tr(context, 'Rename tag', 'Renombrar tag'),
                        initial: t,
                      );
                      if (n != null && n.isNotEmpty && n != t) {
                        await _hub.renameTag(t, n);
                      }
                    },
                  ),
                  PrismIconButton(
                    icon: PhosphorIcons.trash(),
                    size: 36,
                    iconSize: 16,
                    tooltip: tr(
                      context,
                      'Remove tag from all groups',
                      'Quitar tag de todos',
                    ),
                    onPressed: () async {
                      final ok = await PrismDialog.confirm(
                        context: context,
                        title: tr(context, 'Remove “$t”?', '¿Quitar “$t”?'),
                        message: tr(
                          context,
                          'It will be removed from ${counts[t]} groups. The groups stay.',
                          'Se quitará de ${counts[t]} grupos. Los grupos se quedan.',
                        ),
                        confirmLabel: tr(context, 'Remove', 'Quitar'),
                        destructive: true,
                      );
                      if (ok) await _hub.renameTag(t, null);
                    },
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _GroupPill extends ConsumerWidget {
  const _GroupPill({required this.group});
  final MemberGroup group;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final accent =
        ref.watch(groupLookProvider(group.id)).accent ??
        theme.colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        [if ((group.emoji ?? '').isNotEmpty) group.emoji, group.name].join(' '),
        style: theme.textTheme.labelSmall,
      ),
    );
  }
}

class _UngroupedSheet extends ConsumerWidget {
  const _UngroupedSheet({required this.onOpenMember});
  final ValueChanged<String> onOpenMember;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final members = ref.watch(ungroupedMembersProvider);
    final hub = ref.read(groupsHubActionsProvider);
    if (members.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          tr(context, 'Everyone is in a group.', 'Todos están en un grupo.'),
          textAlign: TextAlign.center,
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final m in members)
                  PrismListRow(
                    dense: true,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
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
                    onTap: () {
                      Navigator.of(context).pop();
                      onOpenMember(m.id);
                    },
                    trailing: PrismButton(
                      label: tr(context, 'Add to…', 'Añadir a…'),
                      density: PrismControlDensity.compact,
                      onPressed: () async {
                        final name = m.effectiveName(
                          preferDisplayName: ref.read(
                            memberNamePreferDisplayProvider,
                          ),
                        );
                        final g = await pickGroup(
                          context,
                          ref,
                          title: tr(
                            context,
                            'Add $name to…',
                            'Añadir $name a…',
                          ),
                        );
                        if (g != null) await hub.addMembers(g, [m.id]);
                      },
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          PrismButton(
            label: tr(
              context,
              'Add all ${members.length} to a group',
              'Añadir los ${members.length} a un grupo',
            ),
            tone: PrismButtonTone.filled,
            expanded: true,
            onPressed: () async {
              final g = await pickGroup(
                context,
                ref,
                title: tr(context, 'Add everyone to…', 'Añadir a todos a…'),
              );
              if (g != null) await hub.addMembers(g, members.map((m) => m.id));
            },
          ),
          const SizedBox(height: 6),
          Text(
            tr(
              context,
              'Only members you’ve hidden from lists are left out.',
              'Solo quedan fuera los miembros ocultos de las listas.',
            ),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
