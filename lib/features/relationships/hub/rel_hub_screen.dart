import 'package:prism_plurality/shared/widgets/tab_scroll_reset.dart';
import 'package:go_router/go_router.dart';

import 'package:prism_plurality/features/settings/views/feature_data_screen.dart';
import 'package:prism_plurality/core/router/app_routes.dart';
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/relationships/hub/rel_editor.dart';
import 'package:prism_plurality/features/relationships/hub/rel_hub_parts.dart';
import 'package:prism_plurality/features/relationships/hub/rel_insights.dart';
import 'package:prism_plurality/features/relationships/hub/rel_layout.dart';
import 'package:prism_plurality/features/relationships/hub/rel_map.dart';
import 'package:prism_plurality/features/relationships/hub/rel_model.dart';
import 'package:prism_plurality/features/relationships/hub/rel_profile.dart';
import 'package:prism_plurality/features/relationships/hub/rel_randomize_sheet.dart';
import 'package:prism_plurality/features/relationships/hub/rel_settings_sheet.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_expandable_section.dart';

export 'package:prism_plurality/features/relationships/hub/rel_hub_parts.dart'
    show RelCard, RelCompactRow, RelVisualTile, RelOverviewPanel;

enum RelHubTab { network, directory, family, timeline, insights }

enum _Sort { recent, alpha, oldest, interactions }

class RelationshipsHubScreen extends ConsumerStatefulWidget {
  const RelationshipsHubScreen({super.key, this.initialTab});
  final RelHubTab? initialTab;
  @override
  ConsumerState<RelationshipsHubScreen> createState() =>
      _RelationshipsHubScreenState();
}

class _RelationshipsHubScreenState
    extends ConsumerState<RelationshipsHubScreen> {
  final _mapKey = GlobalKey<RelationshipMapState>();
  RelMapView? _view;
  String? _focus;
  final _hidden = <String>{};
  bool _listView = false;
  late RelHubTab _tab = widget.initialTab ?? RelHubTab.network;
  String? _filter; // category or special filter from the overview
  String? _status;
  String _query = '';
  _Sort _sort = _Sort.recent;
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _openRel(Rel r) => context.push(relRoute(r.id));
  void _openAlter(String id) => context.push(AppRoutePaths.member(id));

  String _tabLabel(RelHubTab t) => switch (t) {
    RelHubTab.network => tr(context, 'Network', 'Red'),
    RelHubTab.directory => tr(context, 'Directory', 'Directorio'),
    RelHubTab.family => tr(context, 'Family Tree', 'Árbol familiar'),
    RelHubTab.timeline => tr(context, 'Timeline', 'Cronología'),
    RelHubTab.insights => tr(context, 'Insights', 'Perspectivas'),
  };

  IconData _tabIcon(RelHubTab t) => switch (t) {
    RelHubTab.network => PhosphorIcons.graph(),
    RelHubTab.directory => PhosphorIcons.addressBook(),
    RelHubTab.family => PhosphorIcons.treeStructure(),
    RelHubTab.timeline => PhosphorIcons.clockCounterClockwise(),
    RelHubTab.insights => PhosphorIcons.lightbulb(),
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settings = ref.watch(relSettingsProvider);
    final rels = ref.watch(relsProvider);
    final undo = ref.watch(relUndoProvider);

    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: tr(context, 'Relationships', 'Relaciones'),
        actions: [
          FeatureDataAction(featureId: 'relationships'),
          PrismTopBarAction(
            icon: AppIcons.navSettings,
            tooltip: tr(
              context,
              'Relationship settings',
              'Ajustes de relaciones',
            ),
            onPressed: () => showRelSettings(context),
          ),
        ],
      ),
      bodyPadding: EdgeInsets.zero,
      body: TabScrollReset(
        id: '$_tab/$_view',
        child: ListView(
        padding: EdgeInsets.fromLTRB(16, 4, 16, NavBarInset.of(context) + 32),
        children: [
          ClampedBody(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        tr(
                          context,
                          'Explore, understand, and organize the connections within your system.',
                          'Explora, comprende y organiza las conexiones dentro de tu sistema.',
                        ),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    PrismButton(
                      label: tr(context, 'Add relationship', 'Añadir relación'),
                      icon: AppIcons.add,
                      tone: PrismButtonTone.filled,
                      onPressed: () => showRelEditor(context),
                    ),
                    PrismButton(
                      label: tr(
                        context,
                        'Randomize relationship',
                        'Relación aleatoria',
                      ),
                      icon: PhosphorIcons.shuffle(),
                      onPressed: () => showRandomizer(context),
                    ),
                  ],
                ),
                if (undo != null &&
                    DateTime.now().difference(undo.at).inMinutes < 2) ...[
                  const SizedBox(height: 12),
                  _UndoBar(undo: undo),
                ],
                const SizedBox(height: 12),
                RelOverviewPanel(
                  filter: _filter,
                  status: _status,
                  onFilter: (f) => setState(() {
                    _filter = f;
                    _tab = RelHubTab.directory;
                  }),
                  onStatus: (st) => setState(() {
                    _status = st;
                    _tab = RelHubTab.directory;
                  }),
                ),
                const SizedBox(height: 12),
                _HubTabs(
                  tabs: [
                    for (final t in RelHubTab.values)
                      (t, _tabLabel(t), _tabIcon(t)),
                  ],
                  selected: _tab,
                  onChanged: (t) => setState(() => _tab = t),
                ),
                const SizedBox(height: 12),
                SectionSwitcher(
 id: _tab,
 child: switch (_tab) {
                  RelHubTab.network => _network(context, settings),
                  RelHubTab.directory => _directory(context, rels, settings),
                  RelHubTab.family => const _FamilyTree(),
                  RelHubTab.timeline => const RelActivityTimeline(),
                  RelHubTab.insights => const _Insights(),
                },
),
              ],
            ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _network(BuildContext context, RelSettings settings) {
    final theme = Theme.of(context);
    final view =
        _view ??
        RelMapView.values.firstWhere(
          (v) => v.name == settings.defaultLayout,
          orElse: () => RelMapView.network,
        );
    final arrangeable =
        view != RelMapView.family && view != RelMapView.individual;
    final a = ref.read(relActionsProvider);
    final size = MediaQuery.sizeOf(context);
    final mapHeight = (size.height * (size.width < 600 ? 0.58 : 0.62)).clamp(
      380.0,
      680.0,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final v in RelMapView.values)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: PrismChip(
                    label: relViewLabel(context, v),
                    selected: view == v,
                    onTap: () async {
                      if (v == RelMapView.individual && _focus == null) {
                        final id = await pickAlter(
                          context,
                          ref,
                          title: tr(
                            context,
                            'Whose connections?',
                            '¿Las conexiones de quién?',
                          ),
                        );
                        if (id == null) return;
                        setState(() => _focus = id);
                      }
                      setState(() => _view = v);
                    },
                  ),
                ),
              if (view == RelMapView.individual)
                PrismButton(
                  label: tr(context, 'Change alter', 'Cambiar alter'),
                  density: PrismControlDensity.compact,
                  onPressed: () async {
                    final id = await pickAlter(context, ref);
                    if (id != null) setState(() => _focus = id);
                  },
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: PrismTextField(
                controller: _search,
                hintText: tr(
                  context,
                  'Find an alter on the map',
                  'Busca un alter en el mapa',
                ),
                prefixIcon: Icon(AppIcons.search),
                textInputAction: TextInputAction.search,
                onSubmitted: (q) => _findOnMap(q),
              ),
            ),
            PrismTopBarAction(
              icon: PhosphorIcons.tag(),
              tooltip: settings.showLabels
                  ? tr(context, 'Hide line labels', 'Ocultar etiquetas')
                  : tr(context, 'Show line labels', 'Mostrar etiquetas'),
              onPressed: () => a.saveSettings({'labels': !settings.showLabels}),
            ),
            PrismTopBarAction(
              icon: _listView
                  ? PhosphorIcons.graph()
                  : PhosphorIcons.listBullets(),
              tooltip: _listView
                  ? tr(context, 'Show map', 'Ver mapa')
                  : tr(context, 'Show as list', 'Ver como lista'),
              onPressed: () => setState(() => _listView = !_listView),
            ),
          ],
        ),
        if (arrangeable && !_listView) ...[
          const SizedBox(height: 8),
          PrismSegmentedControl<String>(
            segments: [
              for (final v in relArrangements)
                PrismSegment(value: v, label: relArrangementLabel(context, v)),
            ],
            selected: settings.arrangement,
            onChanged: (v) => a.saveSettings({'arrangement': v}),
          ),
        ],
        const SizedBox(height: 10),
        if (_listView)
          PrismSurface(
            padding: EdgeInsets.zero,
            child: RelationshipListView(
              view: view,
              focus: _focus,
              hiddenCategories: _hidden,
              onOpenRel: _openRel,
            ),
          )
        else
          RelationshipMap(
            key: _mapKey,
            view: view,
            focus: _focus,
            hiddenCategories: _hidden,
            arrangement: settings.arrangement,
            showLabels: settings.showLabels,
            height: mapHeight,
            onOpenAlter: _openAlter,
            onOpenRel: _openRel,
            onFocus: (id) => setState(() {
              _focus = id;
              _view = RelMapView.individual;
            }),
          ),
        const SizedBox(height: 8),
        RelMapLegend(
          settings: settings,
          hidden: _hidden,
          onToggle: (c) => setState(
            () => _hidden.contains(c) ? _hidden.remove(c) : _hidden.add(c),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          tr(
            context,
            'Tap an alter to highlight their connections (tap again for their profile); tap a line for the relationship. Pinch or scroll to zoom, drag to pan.',
            'Toca un alter para resaltar sus conexiones (otra vez para su perfil); toca una línea para ver la relación. Pellizca o desplaza para hacer zoom, arrastra para mover.',
          ),
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  void _findOnMap(String q) {
    final prefer = ref.read(memberNamePreferDisplayProvider);
    final m = ref
        .read(relAltersProvider)
        .where(
          (m) => m
              .effectiveName(preferDisplayName: prefer)
              .toLowerCase()
              .contains(q.trim().toLowerCase()),
        )
        .firstOrNull;
    if (m == null || q.trim().isEmpty) {
      PrismToast.show(
        context,
        message: tr(context, 'No alter found', 'No se encontró el alter'),
      );
      return;
    }
    if (_listView) setState(() => _listView = false);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _mapKey.currentState?.focusOn(m.id),
    );
  }

  Widget _directory(
    BuildContext context,
    List<Rel> rels,
    RelSettings settings,
  ) {
    final alters = ref.watch(relAlterIndexProvider);
    final prefer = ref.watch(memberNamePreferDisplayProvider);
    final counts = ref.watch(relInteractionCountsProvider);
    final layout = settings.directoryLayout;
    String nm(String? id) =>
        alters[id]?.effectiveName(preferDisplayName: prefer) ?? '';
    final q = _query.trim().toLowerCase();
    var list = [
      for (final r in rels)
        if ((_filter == null ||
                (_filter == RelOverviewPanel.complicated && isComplicated(r)) ||
                (_filter == RelOverviewPanel.exploring && isExploring(r)) ||
                relCategoriesOf(r, settings).contains(_filter)) &&
            (_status == null || r.status == _status) &&
            (!settings.hidePrivate || !r.private) &&
            (q.isEmpty ||
                nm(r.a).toLowerCase().contains(q) ||
                nm(r.b).toLowerCase().contains(q) ||
                (r.otherName ?? '').toLowerCase().contains(q) ||
                r.title.toLowerCase().contains(q) ||
                r.labels.any(
                  (l) =>
                      labelText(context, l, settings).toLowerCase().contains(q),
                )))
          r,
    ];
    String key(Rel r) => r.title.isNotEmpty
        ? r.title.toLowerCase()
        : '${nm(r.a)} ${nm(r.b).isEmpty ? r.otherName ?? '' : nm(r.b)}'
              .toLowerCase();
    list = switch (_sort) {
      _Sort.recent => list..sort((a, b) => b.updated.compareTo(a.updated)),
      _Sort.alpha => list..sort((a, b) => key(a).compareTo(key(b))),
      _Sort.oldest =>
        list..sort((a, b) => a.documented.compareTo(b.documented)),
      _Sort.interactions =>
        list..sort((a, b) => (counts[b.id] ?? 0).compareTo(counts[a.id] ?? 0)),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PrismTextField(
          hintText: tr(
            context,
            'Search by alter, label or title',
            'Busca por alter, etiqueta o título',
          ),
          prefixIcon: Icon(AppIcons.search),
          onChanged: (v) => setState(() => _query = v),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            PrismChip(
              label: tr(context, 'All', 'Todas'),
              selected: _filter == null,
              onTap: () => setState(() => _filter = null),
            ),
            for (final c in settings.categories)
              PrismChip(
                label: relCategoryLabel(context, c, settings),
                selected: _filter == c,
                selectedColor: Color(settings.categoryColor(c)),
                onTap: () => setState(() => _filter = _filter == c ? null : c),
              ),
            if (_filter == RelOverviewPanel.complicated)
              PrismChip(
                label: tr(context, 'Complicated', 'Complicadas'),
                selected: true,
                onTap: () => setState(() => _filter = null),
              ),
            if (_filter == RelOverviewPanel.exploring)
              PrismChip(
                label: tr(context, 'Being explored', 'Explorándose'),
                selected: true,
                onTap: () => setState(() => _filter = null),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: PrismSelect<String?>(
                value: _status,
                items: [
                  PrismSelectItem(
                    value: null,
                    label: tr(context, 'Any status', 'Cualquier estado'),
                  ),
                  for (final s in relStatuses)
                    PrismSelectItem(value: s, label: relStatusText(context, s)),
                ],
                onChanged: (v) => setState(() => _status = v),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: PrismSelect<_Sort>(
                value: _sort,
                items: [
                  PrismSelectItem(
                    value: _Sort.recent,
                    label: tr(
                      context,
                      'Recently updated',
                      'Actualizadas recientemente',
                    ),
                  ),
                  PrismSelectItem(
                    value: _Sort.alpha,
                    label: tr(context, 'Alphabetical', 'Alfabético'),
                  ),
                  PrismSelectItem(
                    value: _Sort.oldest,
                    label: tr(context, 'Oldest first', 'Más antiguas'),
                  ),
                  PrismSelectItem(
                    value: _Sort.interactions,
                    label: tr(context, 'Most documented', 'Más documentadas'),
                  ),
                ],
                onChanged: (v) => setState(() => _sort = v ?? _Sort.recent),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        PrismSegmentedControl<String>(
          segments: [
            for (final v in relDirectoryLayouts)
              PrismSegment(
                value: v,
                label: relDirectoryLayoutLabel(context, v),
              ),
          ],
          selected: layout,
          onChanged: (v) =>
              ref.read(relActionsProvider).saveSettings({'dirLayout': v}),
        ),
        const SizedBox(height: 10),
        if (rels.isEmpty)
          EmptyState(
            icon: Icon(PhosphorIcons.graph()),
            title: tr(context, 'No relationships yet', 'Aún no hay relaciones'),
            subtitle: tr(
              context,
              'Document how your alters connect — friendships, family, romance and more. Labels can be combined, and nothing is ever assumed for you.',
              'Documenta cómo se conectan tus alters: amistades, familia, romance y más. Las etiquetas se pueden combinar y nunca se asume nada por ti.',
            ),
            actionLabel: tr(
              context,
              'Add your first relationship',
              'Añade tu primera relación',
            ),
            onAction: () => showRelEditor(context),
          )
        else if (list.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              tr(
                context,
                'Nothing matches these filters.',
                'Nada coincide con estos filtros.',
              ),
              textAlign: TextAlign.center,
            ),
          )
        else if (layout == 'compact')
          PrismSurface(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                for (final (i, r) in list.indexed) ...[
                  if (i > 0) const Divider(height: 1),
                  RelCompactRow(rel: r, onTap: () => _openRel(r)),
                ],
              ],
            ),
          )
        else
          LayoutBuilder(
            builder: (context, box) {
              final visual = layout == 'visual';
              final cols = visual
                  ? (box.maxWidth >= 900 ? 4 : (box.maxWidth >= 560 ? 3 : 2))
                  : (box.maxWidth >= 900 ? 2 : 1);
              final w = (box.maxWidth - (cols - 1) * 8) / cols;
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final r in list)
                    SizedBox(
                      width: w,
                      child: visual
                          ? RelVisualTile(rel: r, onTap: () => _openRel(r))
                          : RelCard(
                              rel: r,
                              interactions: counts[r.id] ?? 0,
                              expandable: true,
                              onTap: () => _openRel(r),
                            ),
                    ),
                ],
              );
            },
          ),
      ],
    );
  }
}

/// Five equal tabs, icon over label, always all visible.
class _HubTabs extends StatelessWidget {
  const _HubTabs({
    required this.tabs,
    required this.selected,
    required this.onChanged,
  });
  final List<(RelHubTab, String, IconData)> tabs;
  final RelHubTab selected;
  final ValueChanged<RelHubTab> onChanged;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: lookFillOf(context, theme.colorScheme.surfaceContainerHigh),
        borderRadius: prismCorners(context, PrismTokens.radiusMedium),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          for (final (t, label, icon) in tabs)
            Expanded(
              child: Semantics(
                button: true,
                selected: t == selected,
                label: label,
                excludeSemantics: true,
                child: InkWell(
                  borderRadius: prismCorners(context, 10),
                  onTap: () => onChanged(t),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: const EdgeInsets.symmetric(
                      vertical: 8,
                      horizontal: 2,
                    ),
                    decoration: BoxDecoration(
                      color: t == selected
                          ? theme.colorScheme.primaryContainer
                          : null,
                      borderRadius: prismCorners(context, 10),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          icon,
                          size: 20,
                          color: t == selected
                              ? theme.colorScheme.onPrimaryContainer
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(height: 3),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            label,
                            maxLines: 1,
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontWeight: t == selected
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              color: t == selected
                                  ? theme.colorScheme.onPrimaryContainer
                                  : theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _UndoBar extends ConsumerWidget {
  const _UndoBar({required this.undo});
  final RelUndo undo;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer,
        borderRadius: prismCorners(context, 12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              tr(context, 'Relationship deleted.', 'Relación eliminada.'),
              style: TextStyle(color: theme.colorScheme.onSecondaryContainer),
            ),
          ),
          PrismButton(
            label: tr(context, 'Undo', 'Deshacer'),
            density: PrismControlDensity.compact,
            onPressed: () async {
              await ref.read(relActionsProvider).restore(undo.records);
              ref.read(relUndoProvider.notifier).set(null);
            },
          ),
          PrismTopBarAction(
            icon: AppIcons.close,
            tooltip: tr(context, 'Dismiss', 'Descartar'),
            onPressed: () => ref.read(relUndoProvider.notifier).set(null),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── Family tree ─────────────────────────

class _FamilyTree extends ConsumerWidget {
  const _FamilyTree();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final settings = ref.watch(relSettingsProvider);
    final alters = ref.watch(relAlterIndexProvider);
    final prefer = ref.watch(memberNamePreferDisplayProvider);
    final fam = [
      for (final r in ref.watch(relsProvider))
        if (r.internal &&
            alters.containsKey(r.a) &&
            alters.containsKey(r.b) &&
            r.labels.any((l) => categoryOf(l, settings) == 'familial'))
          r,
    ];
    final notes =
        ref
            .watch(trackerKindProvider(TrackerKind.relationshipFamilyNote))
            .value ??
        const <TrackerRecord>[];

    // Family groups = connected parts of the family graph.
    final adj = <String, Set<String>>{};
    for (final r in fam) {
      (adj[r.a!] ??= {}).add(r.b!);
      (adj[r.b!] ??= {}).add(r.a!);
    }
    final seen = <String>{};
    final groups = <List<String>>[];
    for (final s in adj.keys) {
      if (!seen.add(s)) continue;
      final g = [s];
      for (var i = 0; i < g.length; i++) {
        for (final u in adj[g[i]]!) {
          if (seen.add(u)) g.add(u);
        }
      }
      groups.add(g);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                tr(
                  context,
                  'Family groups are built from familial labels. Alters can belong to more than one family.',
                  'Los grupos familiares se forman con etiquetas familiares. Un alter puede estar en varias familias.',
                ),
                style: theme.textTheme.bodySmall,
              ),
            ),
            PrismButton(
              label: tr(
                context,
                'Add family connection',
                'Añadir conexión familiar',
              ),
              icon: AppIcons.add,
              tone: PrismButtonTone.filled,
              density: PrismControlDensity.compact,
              onPressed: () => showRelEditor(context, category: 'familial'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (groups.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              tr(
                context,
                'No family connections yet. Add parents, siblings, cousins, guardians or your own family roles.',
                'Aún no hay conexiones familiares. Añade madres/padres, hermanos, primos, tutores o tus propios roles.',
              ),
              textAlign: TextAlign.center,
            ),
          ),
        for (final (gi, g) in groups.indexed) ...[
          _FamilyGroup(
            index: gi,
            members: g,
            rels: [
              for (final r in fam)
                if (g.contains(r.a)) r,
            ],
            notes: [
              for (final n in notes)
                if (n.strings('members').any(g.contains)) n,
            ],
            alters: alters,
            settings: settings,
            prefer: prefer,
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _FamilyGroup extends ConsumerWidget {
  const _FamilyGroup({
    required this.index,
    required this.members,
    required this.rels,
    required this.notes,
    required this.alters,
    required this.settings,
    required this.prefer,
  });
  final int index;
  final List<String> members;
  final List<Rel> rels;
  final List<TrackerRecord> notes;
  final Map<String, Member> alters;
  final RelSettings settings;
  final bool prefer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    String nm(String? id) =>
        alters[id]?.effectiveName(preferDisplayName: prefer) ?? '—';
    // Generations from parent-like labels.
    final edges = <(String, String, int)>[];
    for (final r in rels) {
      final l = r.labels.firstWhere(
        (x) => categoryOf(x, settings) == 'familial',
      );
      final gen =
          const {
            'parent': 1,
            'guardian': 1,
            'grandparent': 2,
            'aunt_uncle': 1,
            'child': -1,
            'ward': -1,
            'grandchild': -2,
            'niece_nephew': -1,
          }[l] ??
          0;
      edges.add(gen >= 0 ? (r.a!, r.b!, gen) : (r.b!, r.a!, -gen));
    }
    final layout = familyLayout(members, edges);
    final rows = <double, List<String>>{};
    for (final m in members) {
      (rows[layout.positions[m]!.dy] ??= []).add(m);
    }
    final ys = rows.keys.toList()..sort();
    for (final y in ys) {
      rows[y]!.sort(
        (a, b) => layout.positions[a]!.dx.compareTo(layout.positions[b]!.dx),
      );
    }
    final title = members.length <= 3
        ? members.map(nm).join(', ')
        : '${members.take(2).map(nm).join(', ')} +${members.length - 2}';
    return PrismExpandableSection(
      initiallyExpanded: index == 0,
      leading: Icon(
        PhosphorIcons.treeStructure(),
        color: theme.colorScheme.primary,
      ),
      title: Text(
        tr(context, 'Family: $title', 'Familia: $title'),
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
      subtitle: Text(
        tr(
          context,
          '${members.length} alters · ${rels.length} connections',
          '${members.length} alters · ${rels.length} conexiones',
        ),
      ),
      children: [
        for (final (i, y) in ys.indexed)
          Column(
            children: [
              if (i > 0)
                Icon(
                  PhosphorIcons.caretDown(),
                  size: 14,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final m in rows[y]!)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        child: GestureDetector(
                          onTap: () => context.push(AppRoutePaths.member(m)),
                          child: SizedBox(
                            width: 76,
                            child: Column(
                              children: [
                                if (alters[m] != null)
                                  relAvatar(ref, alters[m]!, 42),
                                const SizedBox(height: 4),
                                Text(
                                  nm(m),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        const Divider(),
        for (final r in rels)
          PrismListRow(
            dense: true,
            title: Text('${nm(r.a)} → ${nm(r.b)}'),
            subtitle: Text(
              r.labels
                  .where((l) => categoryOf(l, settings) == 'familial')
                  .map(
                    (l) =>
                        '${nm(r.a)} ${tr(context, 'is', 'es')} ${labelText(context, l, settings).toLowerCase()}',
                  )
                  .join(', '),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                PrismTopBarAction(
                  icon: AppIcons.editOutlined,
                  tooltip: tr(context, 'Edit connection', 'Editar conexión'),
                  onPressed: () => showRelEditor(context, editing: r),
                ),
                PrismTopBarAction(
                  icon: AppIcons.deleteOutline,
                  tooltip: tr(context, 'Remove connection', 'Quitar conexión'),
                  onPressed: () => confirmDeleteRel(context, ref, r),
                ),
              ],
            ),
            onTap: () => context.push(relRoute(r.id)),
          ),
        const Divider(),
        Row(
          children: [
            Expanded(
              child: Text(
                tr(context, 'Family notes', 'Notas familiares'),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            PrismButton(
              label: tr(context, 'Add note', 'Añadir nota'),
              icon: AppIcons.add,
              density: PrismControlDensity.compact,
              onPressed: () => _editFamilyNote(context, ref, members, null),
            ),
          ],
        ),
        for (final n in notes)
          PrismListRow(
            dense: true,
            title: Text(
              n.title.isEmpty ? tr(context, 'Note', 'Nota') : n.title,
            ),
            subtitle: (n.body ?? '').isEmpty
                ? null
                : Text(n.body!, maxLines: 2, overflow: TextOverflow.ellipsis),
            showChevron: true,
            onTap: () => _editFamilyNote(context, ref, members, n),
          ),
      ],
    );
  }
}

Future<void> _editFamilyNote(
  BuildContext context,
  WidgetRef ref,
  List<String> members,
  TrackerRecord? n,
) async {
  final title = TextEditingController(text: n?.title);
  final body = TextEditingController(text: n?.body);
  await PrismSheet.show(
    context: context,
    title: tr(context, 'Family note', 'Nota familiar'),
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PrismTextField(
            controller: title,
            labelText: tr(ctx, 'Title', 'Título'),
          ),
          const SizedBox(height: 10),
          PrismTextField(
            controller: body,
            labelText: tr(ctx, 'Note', 'Nota'),
            minLines: 3,
            maxLines: 10,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (n != null)
                PrismButton(
                  label: tr(ctx, 'Delete', 'Eliminar'),
                  tone: PrismButtonTone.destructive,
                  onPressed: () async {
                    await ref
                        .read(trackerNotifierProvider.notifier)
                        .delete(n.id);
                    if (ctx.mounted) Navigator.of(ctx).pop();
                  },
                ),
              const Spacer(),
              PrismButton(
                label: ctx.l10n.save,
                tone: PrismButtonTone.filled,
                onPressed: () async {
                  if (title.text.trim().isEmpty && body.text.trim().isEmpty)
                    return;
                  final t = ref.read(trackerNotifierProvider.notifier);
                  if (n == null) {
                    await t.create(
                      kind: TrackerKind.relationshipFamilyNote,
                      title: title.text.trim(),
                      body: body.text.trim(),
                      occurredAt: DateTime.now(),
                      fields: {'members': members},
                    );
                  } else {
                    await t.save(
                      n
                          .copyWith(
                            title: title.text.trim(),
                            body: body.text.trim(),
                          )
                          .withFields({'members': members}),
                    );
                  }
                  if (ctx.mounted) Navigator.of(ctx).pop();
                },
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

// ───────────────────────── Insights ─────────────────────────

class _Insights extends ConsumerWidget {
  const _Insights();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final settings = ref.watch(relSettingsProvider);
    if (!settings.insightsEnabled) {
      return PrismSurface(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tr(
                context,
                'Insights are turned off.',
                'Las perspectivas están desactivadas.',
              ),
            ),
            const SizedBox(height: 8),
            PrismButton(
              label: tr(context, 'Turn on', 'Activar'),
              onPressed: () =>
                  ref.read(relActionsProvider).saveSettings({'insights': true}),
            ),
          ],
        ),
      );
    }
    final alters = ref.watch(relAlterIndexProvider);
    final prefer = ref.watch(memberNamePreferDisplayProvider);
    final rels = ref.watch(relsProvider);
    final insights = computeInsights(
      rels: rels,
      names: {
        for (final m in alters.values)
          m.id: m.effectiveName(preferDisplayName: prefer),
      },
      events:
          ref.watch(trackerKindProvider(TrackerKind.relationshipEvent)).value ??
          const [],
      checkins:
          ref
              .watch(trackerKindProvider(TrackerKind.relationshipCheckin))
              .value ??
          const [],
      notes:
          ref.watch(trackerKindProvider(TrackerKind.relationshipNote)).value ??
          const [],
      settings: settings,
      now: DateTime.now(),
    );
    final byId = {for (final r in rels) r.id: r};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr(
            context,
            'Patterns found in what you have documented — counts, check-in ratings, timeline events and update dates. They are computed on this device from your records (no AI service is used), never diagnose anyone, and each one lists the relationships it comes from.',
            'Patrones encontrados en lo que has documentado: recuentos, puntuaciones de registros, eventos y fechas. Se calculan en este dispositivo a partir de tus registros (sin servicios de IA), nunca diagnostican a nadie y cada uno indica de qué relaciones procede.',
          ),
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 10),
        if (insights.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              tr(
                context,
                'Add relationships, timeline events or check-ins to see patterns here.',
                'Añade relaciones, eventos o registros para ver patrones aquí.',
              ),
              textAlign: TextAlign.center,
            ),
          ),
        for (final i in insights)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: PrismExpandableSection(
              leading: Icon(switch (i.kind) {
                'improving' => PhosphorIcons.trendUp(),
                'declining' => PhosphorIcons.trendDown(),
                'stale' => PhosphorIcons.clock(),
                'conflicts' => PhosphorIcons.lightning(),
                _ => PhosphorIcons.lightbulb(),
              }, color: theme.colorScheme.primary),
              title: Text(
                tr(context, i.title.$1, i.title.$2),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Text(tr(context, i.body.$1, i.body.$2)),
              children: [
                Text(
                  tr(context, 'Based on:', 'Basado en:'),
                  style: theme.textTheme.labelMedium,
                ),
                for (final id in i.sources.take(8))
                  if (byId[id] case final r?)
                    RelCard(rel: r, onTap: () => context.push(relRoute(r.id))),
              ],
            ),
          ),
      ],
    );
  }
}
