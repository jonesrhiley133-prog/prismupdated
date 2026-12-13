import 'package:prism_plurality/shared/widgets/tab_scroll_reset.dart';
import 'package:prism_plurality/shared/widgets/prism_reveal.dart';
import 'dart:async';
import 'dart:convert';

import 'package:go_router/go_router.dart';

import 'package:prism_plurality/core/router/app_routes.dart';
import 'package:prism_plurality/features/polls/hub/poll_card.dart';
import 'package:prism_plurality/features/polls/hub/poll_data.dart';
import 'package:prism_plurality/features/polls/hub/poll_model.dart';
import 'package:prism_plurality/features/polls/hub/poll_pages.dart';
import 'package:prism_plurality/features/polls/hub/poll_studio.dart';
import 'package:prism_plurality/features/polls/hub/poll_widgets.dart';
import 'package:prism_plurality/features/settings/views/feature_data_screen.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// The Polls hub: tabs, search, filters, layouts and the create banner.
class PollsListScreen extends ConsumerStatefulWidget {
  const PollsListScreen({super.key});

  @override
  ConsumerState<PollsListScreen> createState() => _PollsListScreenState();
}

class _PollsListScreenState extends ConsumerState<PollsListScreen> {
  PollTab? _tab;
  bool _searching = false;
  PollFilter _filter = PollFilter();
  PollSort? _sort;
  PollLayout? _layout;
  int _limit = 30;
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _setFilter(PollFilter f) => setState(() {
    _filter = f;
    _limit = 30;
  });

  List<PollView> _forTab(PollTab tab, List<PollView> all, String? me, DateTime now) {
    final saveKey = me ?? '_';
    bool notArchived(PollView p) => !p.meta.archived;
    return switch (tab) {
      PollTab.all => all.where(notArchived).toList(),
      PollTab.active => all.where((p) => notArchived(p) && p.isOpen(now)).toList(),
      PollTab.awaiting => all.where((p) => notArchived(p) && p.isOpen(now) && pollVoterFor(ref, p, me) && !memberHasVoted(p, me)).toList(),
      PollTab.mine => all.where((p) => notArchived(p) && me != null && p.meta.creator == me).toList(),
      PollTab.participated => all.where((p) => memberHasVoted(p, me)).toList(),
      PollTab.scheduled => all.where((p) => notArchived(p) && p.status(now) == PollStatus.scheduled).toList(),
      PollTab.completed => all.where((p) => notArchived(p) && p.isFinished(now)).toList(),
      PollTab.saved => all.where((p) => p.meta.savedBy.contains(saveKey)).toList(),
      PollTab.archived => all.where((p) => p.meta.archived).toList(),
      PollTab.drafts || PollTab.templates => const [],
    };
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(pollSettingsProvider);
    final all = ref.watch(pollViewsProvider);
    final loading = ref.watch(pollsLoadingProvider);
    final me = ref.watch(pollIdentityProvider);
    final now = pollNow(ref);
    final tabs = s.tabs.isEmpty ? [PollTab.all] : s.tabs;
    final tab = _tab != null && tabs.contains(_tab) ? _tab! : tabs.first;
    final sort = _sort ?? s.sort;
    final layout = _layout ?? s.layout;
    final hidden = s.hiddenCategories;
    final comments = _filter.query.isEmpty ? const <TrackerRecord>[] : ref.watch(pollCommentsProvider);

    var polls = _forTab(tab, all, me, now).where((p) => p.meta.category == null || !hidden.contains(p.meta.category) || _filter.categories.contains(p.meta.category)).toList();
    polls = applyFilter(polls, _filter, now: now, key: (p) => me == null ? '' : voterKey(p, me), me: me, comments: comments);
    // "Not voted" should also catch optional-anonymous votes.
    if (_filter.participation != null && me != null) {
      polls = [for (final p in polls) if ((_filter.participation == 'voted') == memberHasVoted(p, me)) p];
    }
    polls = sortPolls(polls, sort, now: now, customOrder: s.customOrder);
    final awaiting = _forTab(PollTab.awaiting, all, me, now).length;
    final large = s.headerLayout == 'large';
    final theme = Theme.of(context);

    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: tr(context, 'Polls', 'Encuestas'),
        subtitle: s.subtitle ?? tr(context, 'Decide together', 'Decidir en equipo'),
        titleStyle: large ? theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800) : null,
        centerTitle: !large,
        actions: [
          PrismTopBarAction(
            icon: _searching ? PhosphorIcons.x() : PhosphorIcons.magnifyingGlass(),
            tooltip: _searching ? tr(context, 'Close search', 'Cerrar búsqueda') : tr(context, 'Search polls', 'Buscar encuestas'),
            onPressed: () => setState(() {
              _searching = !_searching;
              if (!_searching) {
                _search.clear();
                _filter = _filter.copyWith('q', null);
              }
            }),
          ),
          PrismTopBarAction(
            icon: awaiting > 0 ? PhosphorIcons.bellRinging() : PhosphorIcons.bell(),
            tooltip: awaiting > 0 ? tr(context, 'Activity, $awaiting waiting for your vote', 'Actividad, $awaiting esperan tu voto') : tr(context, 'Activity', 'Actividad'),
            onPressed: () => showPollActivity(context, ref),
          ),
          PrismTopBarAction(icon: AppIcons.add, tooltip: tr(context, 'New poll', 'Nueva encuesta'), onPressed: () => createPollFlow(context)),
          PrismTopBarAction(icon: PhosphorIcons.dotsThreeVertical(), tooltip: tr(context, 'More', 'Más'), onPressed: _overflow),
          const FeatureDataAction(featureId: 'polls'),
        ],
      ),
      topBarMaxWidth: PrismTokens.contentMaxWidth,
      bodyPadding: EdgeInsets.zero,
      body: TabScrollReset(
        id: _tab,
        child: ClampedBody(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  PrismReveal(open: _searching, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [_searchBar(s), const SizedBox(height: 10)])),
                  _TabStrip(
                    tabs: tabs,
                    selected: tab,
                    awaiting: awaiting,
                    onChanged: (t) => setState(() {
                      _tab = t;
                      _limit = 30;
                    }),
                    onCustomize: () => showPollTabEditor(context, ref),
                  ),
                  const SizedBox(height: 12),
                  if (s.showCreate && tab != PollTab.templates && tab != PollTab.drafts) ...[_CreateBanner(settings: s), const SizedBox(height: 12)],
                  if (tab != PollTab.templates && tab != PollTab.drafts) _toolbar(s, sort, layout, polls.length),
                ]),
              ),
            ),
            // Fades in when the tab changes, like other pages.
            SliverSectionSwitcher(
              id: tab,
              sliver: SliverMainAxisGroup(
                slivers: [
                  if (tab == PollTab.templates)
                    SliverToBoxAdapter(child: PollTemplateList(shrinkWrap: true, onPick: (spec) => createPollFlow(context, spec: spec)))
                  else if (tab == PollTab.drafts)
                    const SliverToBoxAdapter(child: _DraftList())
                  else if (loading && all.isEmpty)
                    const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(40), child: PrismLoadingState()))
                  else if (polls.isEmpty)
                    SliverToBoxAdapter(child: _empty(tab))
                  else
                    ..._content(polls, layout, s),
                ],
              ),
            ),
            SliverToBoxAdapter(child: SizedBox(height: NavBarInset.of(context) + 32)),
          ],
        ),
      ),
      ),
    );
  }

  Widget _searchBar(PollSettings s) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      PrismTextField(
        controller: _search,
        autofocus: true,
        hintText: tr(context, 'Search questions, options, tags, comments…', 'Busca preguntas, opciones, etiquetas, comentarios…'),
        prefixIcon: Icon(PhosphorIcons.magnifyingGlass()),
        onChanged: (v) => _setFilter(_filter.copyWith('q', v)),
      ),
      if (s.savedFilters.isNotEmpty) ...[
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final f in s.savedFilters)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: GestureDetector(
                  onLongPress: () => _deleteSavedFilter(s, f),
                  child: PrismChip(
                    label: '${f['name'] ?? tr(context, 'Filter', 'Filtro')}',
                    avatar: Icon(PhosphorIcons.funnelSimple(), size: 14),
                    selected: jsonEncode(_filter.m..remove('name')) == jsonEncode(Map.of(f)..remove('name')),
                    onTap: () {
                      _search.text = '${f['q'] ?? ''}';
                      _setFilter(PollFilter(Map.of(f)..remove('name')));
                    },
                  ),
                ),
              ),
          ]),
        ),
      ],
    ]);
  }

  Future<void> _deleteSavedFilter(PollSettings s, Map<String, dynamic> f) async {
    if (!await PrismDialog.confirm(context: context, title: tr(context, 'Delete saved filter “${f['name']}”?', '¿Eliminar el filtro “${f['name']}”?'), confirmLabel: tr(context, 'Delete', 'Eliminar'), destructive: true)) return;
    await ref.read(pollActionsProvider).saveSettings({
      'filters': [for (final x in s.savedFilters) if (x['name'] != f['name']) x],
    });
  }

  Widget _toolbar(PollSettings s, PollSort sort, PollLayout layout, int count) {
    final theme = Theme.of(context);
    final active = _filter.activeCount;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(children: [
        Expanded(
          child: Text(
            tr(context, '$count polls', '$count encuestas'),
            style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ),
        PrismButton(
          label: active == 0 ? tr(context, 'Filter', 'Filtrar') : tr(context, 'Filters ($active)', 'Filtros ($active)'),
          icon: PhosphorIcons.funnelSimple(),
          density: PrismControlDensity.compact,
          tone: active == 0 ? PrismButtonTone.subtle : PrismButtonTone.filled,
          onPressed: () async {
            final f = await showPollFilterSheet(context, ref, _filter);
            if (f != null) _setFilter(f);
          },
        ),
        const SizedBox(width: 6),
        PrismPopupMenu<PollSort>(
          tooltip: tr(context, 'Sort', 'Ordenar'),
          icon: PhosphorIcons.sortAscending(),
          items: [
            for (final x in PollSort.values)
              PrismMenuItem(value: x, label: tr(context, pollSortLabel(x).$1, pollSortLabel(x).$2), icon: x == sort ? PhosphorIcons.check() : PhosphorIcons.sortAscending()),
          ],
          onSelected: (x) {
            setState(() => _sort = x);
            ref.read(pollActionsProvider).saveSettings({'sort': x.name});
          },
        ),
        PrismPopupMenu<PollLayout>(
          tooltip: tr(context, 'Layout', 'Diseño'),
          icon: _layoutIcon(layout),
          items: [
            for (final x in PollLayout.values)
              PrismMenuItem(value: x, label: tr(context, pollLayoutLabel(x).$1, pollLayoutLabel(x).$2), icon: x == layout ? PhosphorIcons.check() : _layoutIcon(x)),
          ],
          onSelected: (x) {
            setState(() => _layout = x);
            ref.read(pollActionsProvider).saveSettings({'layout': x.name});
          },
        ),
      ]),
    );
  }

  IconData _layoutIcon(PollLayout l) => switch (l) {
    PollLayout.expanded => PhosphorIcons.cards(),
    PollLayout.standard => PhosphorIcons.rows(),
    PollLayout.compact => PhosphorIcons.list(),
    PollLayout.cover => PhosphorIcons.squaresFour(),
    PollLayout.grouped => PhosphorIcons.folders(),
    PollLayout.timeline => PhosphorIcons.clockCounterClockwise(),
    PollLayout.calendar => PhosphorIcons.calendarBlank(),
    PollLayout.minimal => PhosphorIcons.textAlignLeft(),
  };

  List<Widget> _content(List<PollView> polls, PollLayout layout, PollSettings s) {
    final shown = polls.take(_limit).toList();
    final more = polls.length > shown.length;
    Widget card(PollView p) => Padding(
      padding: EdgeInsets.only(bottom: s.spacing),
      child: PollCard(key: ValueKey(p.id), pollId: p.id, layout: layout == PollLayout.grouped || layout == PollLayout.timeline ? PollLayout.standard : layout),
    );
    final loadMore = more
        ? Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 8),
            child: Center(
              child: PrismButton(
                label: tr(context, 'Show more (${polls.length - shown.length})', 'Ver más (${polls.length - shown.length})'),
                icon: PhosphorIcons.caretDown(),
                onPressed: () => setState(() => _limit += 30),
              ),
            ),
          )
        : const SizedBox.shrink();
    const pad = EdgeInsets.symmetric(horizontal: 16);

    switch (layout) {
      case PollLayout.calendar:
        return [SliverPadding(padding: pad, sliver: SliverToBoxAdapter(child: PollCalendarView(polls: polls)))];
      case PollLayout.cover:
        return [
          SliverPadding(
            padding: pad,
            sliver: SliverGrid(
              gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 340, mainAxisSpacing: s.spacing, crossAxisSpacing: s.spacing, mainAxisExtent: 300),
              delegate: SliverChildBuilderDelegate((c, i) => PollCard(key: ValueKey(shown[i].id), pollId: shown[i].id, layout: PollLayout.cover), childCount: shown.length),
            ),
          ),
          SliverToBoxAdapter(child: loadMore),
        ];
      case PollLayout.grouped:
        final cats = ref.watch(pollCategoryListProvider);
        final groups = <String?, List<PollView>>{};
        for (final p in shown) {
          (groups[p.meta.category] ??= []).add(p);
        }
        final order = [for (final c in cats) if (groups.containsKey(c.id)) c.id, if (groups.containsKey(null)) null];
        for (final k in groups.keys) {
          if (!order.contains(k)) order.add(k);
        }
        return [
          SliverPadding(
            padding: pad,
            sliver: SliverList.list(children: [
              for (final k in order) ...[
                () {
                  final c = categoryById(cats, k);
                  return PollSectionTitle(
                    c == null ? tr(context, 'No category', 'Sin categoría') : categoryName(context, c),
                    icon: c?.icon ?? PhosphorIcons.tag(),
                    trailing: Text('${groups[k]!.length}'),
                  );
                }(),
                for (final p in groups[k]!) card(p),
              ],
              loadMore,
            ]),
          ),
        ];
      case PollLayout.timeline:
        final byMonth = <DateTime, List<PollView>>{};
        for (final p in shown) {
          final d = p.poll.createdAt;
          (byMonth[DateTime(d.year, d.month)] ??= []).add(p);
        }
        final months = byMonth.keys.toList()..sort((a, b) => b.compareTo(a));
        return [
          SliverPadding(
            padding: pad,
            sliver: SliverList.list(children: [
              for (final m in months) ...[
                PollSectionTitle(MaterialLocalizations.of(context).formatMonthYear(m), icon: PhosphorIcons.calendarBlank()),
                for (final p in byMonth[m]!)
                  IntrinsicHeight(
                    child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      SizedBox(
                        width: 44,
                        child: Column(children: [
                          Text(fmtShortDay(context, p.poll.createdAt), textAlign: TextAlign.center, style: Theme.of(context).textTheme.labelSmall),
                          const SizedBox(height: 4),
                          Expanded(child: Container(width: 2, color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.6))),
                        ]),
                      ),
                      Expanded(child: card(p)),
                    ]),
                  ),
              ],
              loadMore,
            ]),
          ),
        ];
      default:
        return [
          SliverPadding(
            padding: pad,
            sliver: SliverList.builder(itemCount: shown.length, itemBuilder: (c, i) => card(shown[i])),
          ),
          SliverToBoxAdapter(child: loadMore),
        ];
    }
  }

  Widget _empty(PollTab tab) {
    final filtered = !_filter.isEmpty;
    final (en, es) = filtered
        ? ('No polls match these filters.', 'Ninguna encuesta coincide con los filtros.')
        : switch (tab) {
            PollTab.awaiting => ('You’re all caught up — nothing is waiting for your vote.', 'Todo al día: nada espera tu voto.'),
            PollTab.mine => ('Polls you create show up here.', 'Aquí aparecen las encuestas que creas.'),
            PollTab.participated => ('Polls you vote in show up here.', 'Aquí aparecen las encuestas en las que votas.'),
            PollTab.scheduled => ('No scheduled polls.', 'No hay encuestas programadas.'),
            PollTab.completed => ('No finished polls yet.', 'Aún no hay encuestas terminadas.'),
            PollTab.saved => ('Save polls to find them here.', 'Guarda encuestas para encontrarlas aquí.'),
            PollTab.archived => ('Nothing archived.', 'No hay nada archivado.'),
            _ => ('No polls yet. Ask your system something!', 'Aún no hay encuestas. ¡Pregunta algo a tu sistema!'),
          };
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
      child: Column(children: [
        Icon(filtered ? PhosphorIcons.funnelX() : PhosphorIcons.chartBar(), size: 44, color: Theme.of(context).colorScheme.onSurfaceVariant),
        const SizedBox(height: 12),
        Text(tr(context, en, es), textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyLarge),
        const SizedBox(height: 16),
        if (filtered)
          PrismButton(label: tr(context, 'Clear filters', 'Quitar filtros'), icon: PhosphorIcons.x(), onPressed: () {
            _search.clear();
            _setFilter(PollFilter());
          })
        else if (tab != PollTab.participated && tab != PollTab.archived)
          PrismButton(label: tr(context, 'New poll', 'Nueva encuesta'), icon: PhosphorIcons.plus(), tone: PrismButtonTone.filled, onPressed: () => createPollFlow(context)),
      ]),
    );
  }

  void _overflow() {
    void push(Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    showPollActionSheet(context, title: tr(context, 'Polls', 'Encuestas'), actions: [
      PollAction(PhosphorIcons.folders(), tr(context, 'Collections', 'Colecciones'), () => push(const PollCollectionsPage())),
      PollAction(PhosphorIcons.tag(), tr(context, 'Categories', 'Categorías'), () => push(const PollCategoriesPage())),
      PollAction(PhosphorIcons.bookmarks(), tr(context, 'Templates', 'Plantillas'), () => setState(() => _tab = PollTab.templates)),
      PollAction(PhosphorIcons.calendarBlank(), tr(context, 'Poll calendar', 'Calendario de encuestas'), () => push(const PollCalendarPage())),
      PollAction(PhosphorIcons.chartLineUp(), tr(context, 'Analytics', 'Estadísticas'), () => context.push(AppRoutePaths.pollStats)),
      PollAction(PhosphorIcons.gavel(), tr(context, 'Decisions', 'Decisiones'), () => push(const PollDecisionsPage())),
      PollAction(PhosphorIcons.archive(), tr(context, 'Archived polls', 'Archivadas'), () => setState(() => _tab = PollTab.archived)),
      PollAction(PhosphorIcons.trash(), tr(context, 'Trash', 'Papelera'), () => push(const PollTrashPage())),
      PollAction(PhosphorIcons.export(), tr(context, 'Export', 'Exportar'), () => showPollExport(context, ref)),
      PollAction(PhosphorIcons.gear(), tr(context, 'Polls settings', 'Ajustes de encuestas'), () => context.push(AppRoutePaths.settingsFeaturesPolls)),
    ]);
  }
}

/// Whether [me] may vote in [p] (outside build-time watch semantics).
bool pollVoterFor(WidgetRef ref, PollView p, String? me) => canVote(p, ref.read(audienceContextProvider), me);

/// Horizontally scrolling tabs; long-press to customise.
class _TabStrip extends StatelessWidget {
  const _TabStrip({required this.tabs, required this.selected, required this.awaiting, required this.onChanged, required this.onCustomize});
  final List<PollTab> tabs;
  final PollTab selected;
  final int awaiting;
  final ValueChanged<PollTab> onChanged;
  final VoidCallback onCustomize;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final t in tabs)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: GestureDetector(
                onLongPress: onCustomize,
                child: PrismChip(
                  label: tr(context, pollTabLabel(t).$1, pollTabLabel(t).$2) + (t == PollTab.awaiting && awaiting > 0 ? ' · $awaiting' : ''),
                  selected: t == selected,
                  onTap: () => onChanged(t),
                ),
              ),
            ),
          PrismIconButton(icon: PhosphorIcons.slidersHorizontal(), size: 36, tooltip: tr(context, 'Customise tabs', 'Personalizar pestañas'), onPressed: onCustomize),
        ],
      ),
    );
  }
}

/// "Create a poll" banner with format shortcuts.
class _CreateBanner extends ConsumerWidget {
  const _CreateBanner({required this.settings});
  final PollSettings settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final shortcuts = [for (final id in settings.shortcuts) if (PollFormats.list.any((f) => f.id == id)) PollFormats.of(id)];
    return PrismSurface(
      padding: const EdgeInsets.all(14),
      tone: PrismSurfaceTone.accent,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(PhosphorIcons.chartBar(), color: theme.colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr(context, 'Ask your system', 'Pregunta a tu sistema'), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              Text(tr(context, 'Start from scratch, a shortcut or a template.', 'Empieza de cero, con un atajo o una plantilla.'), style: theme.textTheme.bodySmall),
            ]),
          ),
          PrismButton(label: tr(context, 'New poll', 'Nueva encuesta'), icon: PhosphorIcons.plus(), tone: PrismButtonTone.filled, onPressed: () => createPollFlow(context)),
        ]),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final f in shortcuts)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: PrismChip(label: tr(context, f.en, f.es), avatar: Icon(pollFormatIcon(f.id), size: 16), selected: false, onTap: () => createPollFlow(context, format: f.id)),
              ),
            PrismChip(
              label: tr(context, 'Templates', 'Plantillas'),
              avatar: Icon(PhosphorIcons.bookmarks(), size: 16),
              selected: false,
              onTap: () async {
                final spec = await showTemplatePicker(context, ref);
                if (spec != null && context.mounted) await createPollFlow(context, spec: spec);
              },
            ),
            const SizedBox(width: 4),
            PrismIconButton(icon: PhosphorIcons.pencilSimple(), size: 34, tooltip: tr(context, 'Edit shortcuts', 'Editar atajos'), onPressed: () => showShortcutEditor(context, ref)),
          ]),
        ),
      ]),
    );
  }
}

/// Saved drafts with resume and delete.
class _DraftList extends ConsumerWidget {
  const _DraftList();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final drafts = [...ref.watch(pollDraftsProvider)]..sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
    final theme = Theme.of(context);
    if (drafts.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(32),
        child: Text(tr(context, 'No drafts. New polls save here automatically while you write them.', 'No hay borradores. Las encuestas nuevas se guardan aquí mientras las escribes.'), textAlign: TextAlign.center),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(children: [
        for (final d in drafts)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: PrismSurface(
              padding: const EdgeInsets.all(12),
              onTap: () => createPollFlow(context, draftId: d.id),
              child: Row(children: [
                Icon(PhosphorIcons.notePencil()),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(d.title.isEmpty ? tr(context, 'Untitled poll', 'Encuesta sin título') : d.title, style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
                    Text(tr(context, 'Edited ${fmtDayTime(context, d.modifiedAt)}', 'Editado ${fmtDayTime(context, d.modifiedAt)}'), style: theme.textTheme.bodySmall),
                  ]),
                ),
                PrismIconButton(
                  icon: PhosphorIcons.trash(),
                  tooltip: tr(context, 'Delete draft', 'Eliminar borrador'),
                  onPressed: () async {
                    if (await PrismDialog.confirm(context: context, title: tr(context, 'Delete this draft?', '¿Eliminar el borrador?'), confirmLabel: tr(context, 'Delete', 'Eliminar'), destructive: true)) {
                      await ref.read(pollActionsProvider).deleteRecord(d.id);
                    }
                  },
                ),
              ]),
            ),
          ),
      ]),
    );
  }
}

/// Reorder and hide tabs (buttons, not only drag-and-drop).
Future<void> showPollTabEditor(BuildContext context, WidgetRef ref) {
  return PrismSheet.show(
    context: context,
    title: tr(context, 'Tabs', 'Pestañas'),
    builder: (ctx) => Consumer(builder: (ctx, ref, _) {
      final s = ref.watch(pollSettingsProvider);
      final order = s.allTabsOrdered;
      final hidden = s.hiddenTabs;
      final a = ref.read(pollActionsProvider);
      void save(List<PollTab> o, Set<String> h) => unawaited(a.saveSettings({'tabs': [for (final t in o) t.name], 'hiddenTabs': h.toList()}));
      return Flexible(
        child: ReorderableListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
          onReorderItem: (from, to) => save(_moved(order, from, to), hidden),
          children: [
            for (final (i, t) in order.indexed)
              PrismListRow(
                key: ValueKey(t),
                leading: Icon(PhosphorIcons.dotsSixVertical()),
                title: Text(tr(ctx, pollTabLabel(t).$1, pollTabLabel(t).$2), style: hidden.contains(t.name) ? TextStyle(color: Theme.of(ctx).colorScheme.onSurfaceVariant) : null),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  PrismIconButton(icon: PhosphorIcons.arrowUp(), size: 32, tooltip: tr(ctx, 'Move up', 'Subir'), enabled: i > 0, onPressed: () => save([...order]..insert(i - 1, order[i])..removeAt(i + 1), hidden)),
                  PrismIconButton(icon: PhosphorIcons.arrowDown(), size: 32, tooltip: tr(ctx, 'Move down', 'Bajar'), enabled: i < order.length - 1, onPressed: () => save([...order]..insert(i + 2, order[i])..removeAt(i), hidden)),
                  PrismIconButton(
                    icon: hidden.contains(t.name) ? PhosphorIcons.eyeSlash() : PhosphorIcons.eye(),
                    size: 32,
                    tooltip: hidden.contains(t.name) ? tr(ctx, 'Show tab', 'Mostrar') : tr(ctx, 'Hide tab', 'Ocultar'),
                    enabled: hidden.contains(t.name) || order.length - hidden.length > 1,
                    onPressed: () => save(order, {...hidden}..toggle(t.name)),
                  ),
                ]),
              ),
          ],
        ),
      );
    }),
  );
}

List<T> _moved<T>(List<T> l, int from, int to) {
  final out = [...l];
  out.insert(to, out.removeAt(from));
  return out;
}

extension on Set<String> {
  void toggle(String v) => contains(v) ? remove(v) : add(v);
}

/// Choose which poll types appear as create shortcuts.
Future<void> showShortcutEditor(BuildContext context, WidgetRef ref) {
  return PrismSheet.show(
    context: context,
    title: tr(context, 'Create shortcuts', 'Atajos de creación'),
    builder: (ctx) => Consumer(builder: (ctx, ref, _) {
      final s = ref.watch(pollSettingsProvider);
      final picked = s.shortcuts;
      return Flexible(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(tr(ctx, 'Tap to add or remove. They show in the order you pick them.', 'Toca para añadir o quitar. Aparecen en el orden elegido.'), style: Theme.of(ctx).textTheme.bodySmall),
            const SizedBox(height: 10),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final f in PollFormats.list)
                PrismChip(
                  label: picked.contains(f.id) ? '${picked.indexOf(f.id) + 1}. ${tr(ctx, f.en, f.es)}' : tr(ctx, f.en, f.es),
                  avatar: Icon(pollFormatIcon(f.id), size: 16),
                  selected: picked.contains(f.id),
                  onTap: () => ref.read(pollActionsProvider).saveSettings({'shortcuts': picked.contains(f.id) ? ([...picked]..remove(f.id)) : [...picked, f.id]}),
                ),
            ]),
            const SizedBox(height: 12),
            PrismSwitchRow(
              title: tr(ctx, 'Show the create banner', 'Mostrar el banner de creación'),
              value: s.showCreate,
              onChanged: (v) => ref.read(pollActionsProvider).saveSettings({'showCreate': v}),
            ),
          ]),
        ),
      );
    }),
  );
}
