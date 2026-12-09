// The Journal tab: home (banner, quick write, actions, entries), the ten
// layouts, search and filters, calendar, collections, drafts, favorites,
// archive, insights, templates and Recently Deleted.
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:prism_plurality/features/journal/jx/jx_data.dart';
import 'package:prism_plurality/features/journal/jx/jx_dreams.dart';
import 'package:prism_plurality/features/journal/jx/jx_editor.dart';
import 'package:prism_plurality/features/journal/jx/jx_entry.dart';
import 'package:prism_plurality/features/journal/jx/jx_library.dart';
import 'package:prism_plurality/features/journal/jx/jx_share.dart';
import 'package:prism_plurality/features/journal/jx/jx_widgets.dart';
import 'package:prism_plurality/features/mood/widgets/mood_level.dart';
import 'package:prism_plurality/features/scrapbook/scrap_draw.dart';
import 'package:prism_plurality/features/social/services/social_media.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:share_plus/share_plus.dart';

/// Runs a journal quick action. [goTab] switches the main tab.
Future<void> jxRunJournalAction(
  BuildContext context,
  WidgetRef ref,
  String id, {
  void Function(String)? goTab,
}) async {
  switch (id) {
    case 'new':
      await showJxEditor(context);
    case 'quick':
      await showJxEditor(context, type: 'quick', focus: true);
    case 'voice':
      final a = await PrismMedia.recordAudio(context);
      if (a != null && context.mounted) {
        await showJxEditor(context, body: '${jxMediaTag(a)}\n\n', type: 'quick');
      }
    case 'media':
      final ids = await PrismMedia.pickImages(ref);
      if (ids.isNotEmpty && context.mounted) {
        await showJxEditor(context, body: '${ids.map(jxMediaTag).join('\n')}\n\n');
      }
    case 'prompt':
      if (goTab != null) {
        goTab('prompts');
      } else {
        final s = ref.read(jxSettingsProvider);
        final p = jxDailyPrompt(ref.read(jxPromptsProvider), DateTime.now(), s);
        if (p != null) await showJxEditor(context, prompt: p.text);
      }
    case 'templates':
      final t = await jxPickTemplate(context, ref);
      if (t != null && context.mounted) await showJxEditor(context, templateId: t.id);
    case 'draw':
      final png = await ScrapDrawingPad.show(context);
      if (png == null) return;
      final mid = await ref.read(socialMediaStoreProvider).addImage(Uint8List.fromList(png));
      if (mid != null && context.mounted) {
        await showJxEditor(context, body: '${jxMediaTag(mid)}\n\n', type: 'art');
      }
    case 'random':
      final list = ref.read(jxEntriesProvider).where((e) => !e.isPrivate && !e.locked).toList();
      if (list.isEmpty) {
        PrismToast.show(context, message: tr(context, 'No entries yet', 'Aún no hay entradas'));
        return;
      }
      await showJxEntry(context, list[math.Random().nextInt(list.length)].id);
    case 'draft':
      final drafts = ref.read(jxDraftsProvider);
      if (drafts.isEmpty) {
        PrismToast.show(context, message: tr(context, 'No drafts', 'No hay borradores'));
      } else if (drafts.length == 1) {
        await showJxEditor(context, editing: drafts.first.r);
      } else {
        final pick = await PrismSheet.show<JxEntry>(
          context: context,
          title: tr(context, 'Continue a draft', 'Seguir un borrador'),
          builder: (ctx) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final d in drafts.take(20))
                PrismListRow(
                  title: Text(d.displayTitle(jxEs(ctx))),
                  subtitle: Text(jxDateLabel(ctx, d.edited)),
                  onTap: () => Navigator.of(ctx).pop(d),
                ),
            ],
          ),
        );
        if (pick != null && context.mounted) await showJxEditor(context, editing: pick.r);
      }
    case 'letter':
      await showJxEditor(context, templateId: 't.letterto', type: 'letter');
    case 'gratitude':
      await showJxEditor(context, templateId: 't.gratitude', type: 'gratitude');
    case 'braindump':
      await showJxEditor(
        context,
        type: 'braindump',
        focus: true,
        title: tr(context, 'Brain dump', 'Volcado mental'),
      );
  }
}

Future<JxTemplate?> jxPickTemplate(BuildContext context, WidgetRef ref) =>
    PrismSheet.showFullScreen<JxTemplate>(
      context: context,
      builder: (ctx, scroll) => _TemplatePicker(scroll: scroll),
    );

class _TemplatePicker extends ConsumerStatefulWidget {
  const _TemplatePicker({this.scroll});
  final ScrollController? scroll;
  @override
  ConsumerState<_TemplatePicker> createState() => _TemplatePickerState();
}

class _TemplatePickerState extends ConsumerState<_TemplatePicker> {
  String? _cat;
  @override
  Widget build(BuildContext context) {
    final es = jxEs(context);
    final all = ref.watch(jxTemplatesProvider);
    final list = _cat == null ? all : all.where((t) => t.category == _cat).toList();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
          child: Row(
            children: [
              PrismIconButton(
                icon: Icons.close,
                tooltip: tr(context, 'Close', 'Cerrar'),
                onPressed: () => Navigator.of(context).pop(),
              ),
              Expanded(
                child: Text(
                  tr(context, 'Templates', 'Plantillas'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: PrismChip(
                  label: tr(context, 'All', 'Todas'),
                  selected: _cat == null,
                  onTap: () => setState(() => _cat = null),
                ),
              ),
              for (final c in jxTemplateCategories)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: PrismChip(
                    label: '${c.emoji} ${c.label(es)}',
                    selected: _cat == c.id,
                    onTap: () => setState(() => _cat = c.id),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            controller: widget.scroll,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              for (final t in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: PrismSurface(
                    padding: const EdgeInsets.all(12),
                    onTap: () => Navigator.of(context).pop(t),
                    child: Row(
                      children: [
                        Text(t.emoji, style: const TextStyle(fontSize: 26)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(t.name, style: Theme.of(context).textTheme.titleSmall),
                              Text(
                                jxPlain(t.body).replaceAll('\n', ' · '),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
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

// ── Journal home ─────────────────────────────────────────────────────────────

/// Search, filters, layout and selection state shared by the list pages.
class JxListController extends ChangeNotifier {
  JxFilter filter = const JxFilter();
  String query = '';
  Timer? _debounce;
  final selected = <String>{};
  int limit = 40;

  void setQuery(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 280), () {
      query = q;
      limit = 40;
      notifyListeners();
    });
  }

  void setFilter(JxFilter f) {
    filter = f;
    limit = 40;
    notifyListeners();
  }

  void toggle(String id) {
    selected.contains(id) ? selected.remove(id) : selected.add(id);
    notifyListeners();
  }

  void clearSelection() {
    selected.clear();
    notifyListeners();
  }

  void more() {
    limit += 40;
    notifyListeners();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }
}

class JxJournalHome extends ConsumerStatefulWidget {
  const JxJournalHome({super.key, required this.goTab, required this.goPage});
  final void Function(String) goTab;
  final void Function(String) goPage;

  @override
  ConsumerState<JxJournalHome> createState() => _JxJournalHomeState();
}

class _JxJournalHomeState extends ConsumerState<JxJournalHome> {
  @override
  Widget build(BuildContext context) {
    final s = ref.watch(jxSettingsProvider);
    final es = jxEs(context);
    final entries = ref.watch(jxEntriesProvider);
    final now = DateTime.now();
    final otd = s.showOnThisDay && s.resurfacing ? jxOnThisDay(entries, now) : const <JxEntry>[];
    final actions = jxArrangeActions(jxJournalActions, s.actionOrder('journal'), s.hiddenActions('journal'));
    final drafts = ref.watch(jxDraftsProvider).where((d) => d.f['quick'] != true).toList();
    final banner = s.banner('journal');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (banner.visible) ...[
          JxBannerView(
            banner: banner,
            title: banner.title ?? tr(context, 'Journal', 'Diario'),
            subtitle:
                banner.subtitle ??
                tr(context, 'A place for every voice in your system', 'Un lugar para cada voz de tu sistema'),
            onEdit: () => widget.goPage('banner'),
          ),
          const SizedBox(height: 14),
        ],
        if (s.showQuickWrite) ...[const JxQuickWrite(), const SizedBox(height: 14)],
        if (actions.isNotEmpty) ...[
          JxSectionTitle(
            tr(context, 'Quick actions', 'Acciones rápidas'),
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
            trailing: PrismIconButton(
              icon: Icons.tune,
              size: 34,
              iconSize: 18,
              tooltip: tr(context, 'Arrange actions', 'Ordenar acciones'),
              onPressed: () => jxArrangeActionsSheet(context, ref, 'journal', jxJournalActions),
            ),
          ),
          JxActionGrid(
            actions: actions,
            compact: s.compactActions,
            onTap: (id) => jxRunJournalAction(context, ref, id, goTab: widget.goTab),
          ),
        ],
        if (drafts.isNotEmpty) ...[
          JxSectionTitle(
            tr(context, 'Drafts', 'Borradores'),
            trailing: _seeAll(() => widget.goPage('drafts')),
          ),
          for (final d in drafts.take(2))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: JxEntryCard(
                entry: d,
                style: JxCardStyle.compact,
                onTap: () => showJxEditor(context, editing: d.r),
              ),
            ),
        ],
        if (otd.isNotEmpty) ...[
          JxSectionTitle(tr(context, 'On this day', 'Un día como hoy')),
          SizedBox(
            height: 132,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: otd.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (ctx, i) {
                final e = otd[i];
                final years = now.year - e.at.year;
                return SizedBox(
                  width: 240,
                  child: PrismSurface(
                    padding: const EdgeInsets.all(12),
                    onTap: () => showJxEntry(context, e.id),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          es
                              ? 'Hace $years ${years == 1 ? 'año' : 'años'}'
                              : '$years ${years == 1 ? 'year' : 'years'} ago',
                          style: Theme.of(
                            ctx,
                          ).textTheme.labelSmall?.copyWith(color: Theme.of(ctx).colorScheme.primary),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          e.displayTitle(es),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(ctx).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 4),
                        Expanded(
                          child: Text(
                            s.hidePreviews ? '' : e.preview,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(ctx).textTheme.bodySmall,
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
        JxStatsPanel(entries: entries, collapsed: s.statsCollapsed),
        const SizedBox(height: 4),
        JxEntryBrowser(source: entries, goPage: widget.goPage, showLayoutPicker: true),
      ],
    );
  }

  Widget _seeAll(VoidCallback onTap) => PrismButton(
    label: tr(context, 'See all', 'Ver todo'),
    density: PrismControlDensity.compact,
    onPressed: onTap,
  );
}

/// Collapsible descriptive counts.
class JxStatsPanel extends ConsumerWidget {
  const JxStatsPanel({super.key, required this.entries, required this.collapsed});
  final List<JxEntry> entries;
  final bool collapsed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (entries.isEmpty) return const SizedBox.shrink();
    final i = JxInsights.of(entries, DateTime.now());
    final month = entries
        .where((e) => e.at.year == DateTime.now().year && e.at.month == DateTime.now().month)
        .length;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: PrismSurface(
        padding: EdgeInsets.zero,
        child: JxCollapsible(
          title: tr(context, 'Overview', 'Resumen'),
          subtitle: tr(
            context,
            '${i.total} entries · $month this month',
            '${i.total} entradas · $month este mes',
          ),
          initiallyExpanded: !collapsed,
          onChanged: (open) => ref.read(jxActionsProvider).saveSettings({'statsOpen': open ? true : null}),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: JxStatRow(
              tiles: [
                JxStatTile(
                  label: tr(context, 'Entries', 'Entradas'),
                  value: '${i.total}',
                  icon: Icons.menu_book_outlined,
                ),
                JxStatTile(
                  label: tr(context, 'This month', 'Este mes'),
                  value: '$month',
                  icon: Icons.calendar_today_outlined,
                ),
                JxStatTile(
                  label: tr(context, 'Words', 'Palabras'),
                  value: NumberFormat.compact().format(i.words),
                  icon: Icons.notes,
                ),
                JxStatTile(
                  label: tr(context, 'Days written', 'Días con entradas'),
                  value: '${i.days}',
                  icon: Icons.event_available_outlined,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A small expandable section that reports changes (for remembering it).
class JxCollapsible extends StatefulWidget {
  const JxCollapsible({
    super.key,
    required this.title,
    this.subtitle,
    required this.child,
    this.initiallyExpanded = false,
    this.onChanged,
  });
  final String title;
  final String? subtitle;
  final Widget child;
  final bool initiallyExpanded;
  final ValueChanged<bool>? onChanged;

  @override
  State<JxCollapsible> createState() => _JxCollapsibleState();
}

class _JxCollapsibleState extends State<JxCollapsible> {
  late bool _open = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: _open,
          child: InkWell(
            onTap: () {
              setState(() => _open = !_open);
              widget.onChanged?.call(_open);
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(widget.title, style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                        if (widget.subtitle != null) Text(widget.subtitle!, style: t.labelSmall),
                      ],
                    ),
                  ),
                  AnimatedRotation(
                    turns: _open ? 0.5 : 0,
                    duration: const Duration(milliseconds: 160),
                    child: const Icon(Icons.expand_more),
                  ),
                ],
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 180),
          alignment: Alignment.topCenter,
          child: _open ? widget.child : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

// ── Entry browser (search, filters, layouts, selection) ─────────────────────

class JxEntryBrowser extends ConsumerStatefulWidget {
  const JxEntryBrowser({
    super.key,
    required this.source,
    required this.goPage,
    this.showLayoutPicker = true,
    this.emptyTitle,
    this.onTapEntry,
    this.trash = false,
  });
  final List<JxEntry> source;
  final void Function(String) goPage;
  final bool showLayoutPicker;
  final String? emptyTitle;
  final void Function(JxEntry)? onTapEntry;
  final bool trash;

  @override
  ConsumerState<JxEntryBrowser> createState() => _JxEntryBrowserState();
}

class _JxEntryBrowserState extends ConsumerState<JxEntryBrowser> {
  final _c = JxListController();
  final _search = TextEditingController();
  String? _member;

  @override
  void initState() {
    super.initState();
    _c.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _c.dispose();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(jxSettingsProvider);
    final es = jxEs(context);
    final members = ref.watch(jxMembersProvider);
    final names = {for (final m in members.values) m.id: memberLabel(m)};
    final layout = s.layout;
    var filter = _c.filter.copyWith(query: _c.query);
    if (_member != null) filter = filter.copyWith(members: {_member!});
    final filtered = jxSort(
      [
        for (final e in widget.source)
          if (filter.matches(e, names: names)) e,
      ],
      s.sort,
      names: names,
    );
    final authorIds = {for (final e in widget.source) ...e.authors};
    final hasAnon = widget.source.any((e) => e.authors.isEmpty);
    final saved = ref.watch(jxItemsProvider(JxKind.filter));
    final selecting = _c.selected.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        JxSectionTitle(
          tr(context, 'Entries', 'Entradas'),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              PrismPopupMenu<String>(
                icon: Icons.sort,
                tooltip: tr(context, 'Sort', 'Ordenar'),
                items: [
                  for (final x in JxSort.values)
                    PrismMenuItem(
                      value: x.name,
                      label: x.label(es),
                      icon: s.sort == x ? Icons.check : Icons.sort,
                    ),
                ],
                onSelected: (v) => ref.read(jxActionsProvider).saveSettings({'sort': v}),
              ),
              if (widget.showLayoutPicker)
                PrismPopupMenu<String>(
                  icon: layout.icon,
                  tooltip: tr(context, 'Layout', 'Diseño'),
                  items: [
                    for (final l in JxLayout.values)
                      PrismMenuItem(
                        value: l.name,
                        label: l.label(es),
                        icon: layout == l ? Icons.check : l.icon,
                      ),
                  ],
                  onSelected: (v) => ref.read(jxActionsProvider).saveSettings({'layout': v}),
                ),
            ],
          ),
        ),
        Row(
          children: [
            Expanded(
              child: PrismTextField(
                controller: _search,
                hintText: tr(
                  context,
                  'Search words, tags, people, places…',
                  'Buscar palabras, etiquetas, personas, lugares…',
                ),
                prefixIcon: const Icon(Icons.search),
                onChanged: _c.setQuery,
              ),
            ),
            const SizedBox(width: 8),
            Badge(
              isLabelVisible: _c.filter.activeCount > 0,
              label: Text('${_c.filter.activeCount}'),
              child: PrismIconButton(
                icon: Icons.filter_list,
                tooltip: tr(context, 'Filters', 'Filtros'),
                onPressed: _filters,
              ),
            ),
          ],
        ),
        if (saved.isNotEmpty) ...[
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final f in saved)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: GestureDetector(
                      onLongPress: () async {
                        final ok = await PrismDialog.confirm(
                          context: context,
                          title: tr(
                            context,
                            'Delete saved filter “${f.name}”?',
                            '¿Eliminar el filtro “${f.name}”?',
                          ),
                          confirmLabel: tr(context, 'Delete', 'Eliminar'),
                          cancelLabel: tr(context, 'Cancel', 'Cancelar'),
                          destructive: true,
                        );
                        if (ok) await ref.read(jxActionsProvider).purge(f.id);
                      },
                      child: PrismChip(
                        label: '🔖 ${f.name}',
                        selected: jsonEncode(_c.filter.toJson()) == jsonEncode(f.f['filter']),
                        onTap: () => _c.setFilter(
                          JxFilter.fromJson(Map<String, dynamic>.from(f.f['filter'] as Map? ?? const {})),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (s.showPills && authorIds.isNotEmpty) ...[
          const SizedBox(height: 8),
          JxHeadmatePills(
            value: _member,
            ids: authorIds,
            showAnon: hasAnon,
            onChanged: (v) => setState(() => _member = v),
          ),
        ],
        if (selecting) _selectionBar(filtered),
        const SizedBox(height: 4),
        if (filtered.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: EmptyState(
              icon: const Icon(Icons.menu_book_outlined),
              title: widget.source.isEmpty
                  ? (widget.emptyTitle ?? tr(context, 'Nothing here yet', 'Aún no hay nada aquí'))
                  : tr(context, 'No entries match', 'Ninguna entrada coincide'),
              subtitle: widget.source.isEmpty
                  ? tr(
                      context,
                      'Write whenever you like — there’s no pressure.',
                      'Escribe cuando quieras, sin presión.',
                    )
                  : '',
            ),
          )
        else
          JxLayoutView(
            entries: filtered.take(_c.limit).toList(),
            layout: layout,
            selected: _c.selected,
            onTap: (e) {
              if (selecting) return _c.toggle(e.id);
              if (widget.onTapEntry != null) return widget.onTapEntry!(e);
              e.draft ? showJxEditor(context, editing: e.r) : showJxEntry(context, e.id);
            },
            onLongPress: (e) => _c.toggle(e.id),
          ),
        if (filtered.length > _c.limit)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Center(
              child: PrismButton(
                label: tr(
                  context,
                  'Show more (${filtered.length - _c.limit})',
                  'Mostrar más (${filtered.length - _c.limit})',
                ),
                onPressed: _c.more,
              ),
            ),
          ),
      ],
    );
  }

  Widget _selectionBar(List<JxEntry> visible) {
    final a = ref.read(jxActionsProvider);
    final sel = [
      for (final e in widget.source)
        if (_c.selected.contains(e.id)) e,
    ];
    Future<void> each(Future<void> Function(TrackerRecord) op, String msg) async {
      await a.bulk(sel.map((e) => e.r), op);
      _c.clearSelection();
      if (mounted) PrismToast.show(context, message: msg);
    }

    Widget b(IconData i, String tip, VoidCallback f) =>
        PrismIconButton(icon: i, tooltip: tip, size: 38, iconSize: 20, onPressed: f);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: PrismSurface(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        tone: PrismSurfaceTone.strong,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              b(Icons.close, tr(context, 'Cancel', 'Cancelar'), _c.clearSelection),
              Text(tr(context, '${sel.length} selected', '${sel.length} seleccionadas')),
              const SizedBox(width: 8),
              b(Icons.select_all, tr(context, 'Select all shown', 'Seleccionar todas'), () {
                _c.selected.addAll(visible.map((e) => e.id));
                setState(() {});
              }),
              if (widget.trash) ...[
                b(
                  Icons.restore,
                  tr(context, 'Restore', 'Restaurar'),
                  () => each(a.restore, tr(context, 'Restored', 'Restauradas')),
                ),
                b(
                  Icons.delete_forever_outlined,
                  tr(context, 'Delete forever', 'Eliminar para siempre'),
                  () async {
                    final ok = await PrismDialog.confirm(
                      context: context,
                      title: tr(
                        context,
                        'Delete ${sel.length} entries forever?',
                        '¿Eliminar ${sel.length} entradas para siempre?',
                      ),
                      message: tr(context, 'This can’t be undone.', 'No se puede deshacer.'),
                      confirmLabel: tr(context, 'Delete', 'Eliminar'),
                      cancelLabel: tr(context, 'Cancel', 'Cancelar'),
                      destructive: true,
                    );
                    if (ok && mounted) await each((r) => a.purge(r.id), tr(context, 'Deleted', 'Eliminadas'));
                  },
                ),
              ] else ...[
                b(
                  Icons.star_border,
                  tr(context, 'Favorite', 'Favorita'),
                  () => each(
                    (r) => a.favorite(r, true),
                    tr(context, 'Added to favorites', 'Añadidas a favoritas'),
                  ),
                ),
                b(Icons.folder_outlined, tr(context, 'Add to collection', 'Añadir a colección'), () async {
                  final cols = ref.read(jxItemsProvider(JxKind.collection));
                  final pick = await PrismSheet.show<String>(
                    context: context,
                    title: tr(context, 'Add to collection', 'Añadir a colección'),
                    builder: (ctx) => Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final c in cols)
                          PrismListRow(
                            leading: Text(c.emoji ?? '📁'),
                            title: Text(c.name),
                            onTap: () => Navigator.of(ctx).pop(c.id),
                          ),
                        if (cols.isEmpty)
                          Padding(
                            padding: const EdgeInsets.all(16),
                            child: Text(tr(ctx, 'Create a collection first.', 'Crea primero una colección.')),
                          ),
                      ],
                    ),
                  );
                  if (pick == null || !mounted) return;
                  await each((r) async {
                    if (!r.strings('collections').contains(pick)) await a.toggleCollection(r, pick);
                  }, tr(context, 'Added', 'Añadidas'));
                }),
                b(
                  Icons.lock_outline,
                  tr(context, 'Make private', 'Hacer privadas'),
                  () => each((r) => a.setPrivate(r, true), tr(context, 'Now private', 'Ahora privadas')),
                ),
                b(
                  Icons.archive_outlined,
                  tr(context, 'Archive', 'Archivar'),
                  () => each((r) => a.archive(r, true), tr(context, 'Archived', 'Archivadas')),
                ),
                b(Icons.ios_share, tr(context, 'Export', 'Exportar'), () async {
                  await jxShareEntries(context, ref, sel);
                  _c.clearSelection();
                }),
                b(
                  Icons.delete_outline,
                  tr(context, 'Delete', 'Eliminar'),
                  () => each(a.trash, tr(context, 'Moved to Recently Deleted', 'Movidas a Eliminadas')),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _filters() async {
    final result = await PrismSheet.show<JxFilter>(
      context: context,
      title: tr(context, 'Filters', 'Filtros'),
      builder: (ctx) => _FilterSheet(initial: _c.filter),
    );
    if (result != null) _c.setFilter(result);
  }
}

class _FilterSheet extends ConsumerStatefulWidget {
  const _FilterSheet({required this.initial});
  final JxFilter initial;
  @override
  ConsumerState<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends ConsumerState<_FilterSheet> {
  late JxFilter f = widget.initial;

  @override
  Widget build(BuildContext context) {
    final es = jxEs(context);
    final types = ref.watch(jxTypesProvider);
    final cols = ref.watch(jxItemsProvider(JxKind.collection));
    final tags = <String>{for (final e in ref.watch(jxEntriesProvider)) ...e.tags}.toList()..sort();
    final t = Theme.of(context).textTheme;
    Widget label(String s) => Padding(
      padding: const EdgeInsets.fromLTRB(0, 12, 0, 6),
      child: Text(s, style: t.labelLarge),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            PrismChip(
              label: '⭐ ${tr(context, 'Favorites', 'Favoritas')}',
              selected: f.favorites,
              onTap: () => setState(() => f = f.copyWith(favorites: !f.favorites)),
            ),
            PrismChip(
              label: '📌 ${tr(context, 'Pinned', 'Fijadas')}',
              selected: f.pinned,
              onTap: () => setState(() => f = f.copyWith(pinned: !f.pinned)),
            ),
            PrismChip(
              label: '🖼️ ${tr(context, 'Has media', 'Con media')}',
              selected: f.media,
              onTap: () => setState(() => f = f.copyWith(media: !f.media)),
            ),
            PrismChip(
              label: '🔒 ${tr(context, 'Private', 'Privadas')}',
              selected: f.privateOnly,
              onTap: () => setState(() => f = f.copyWith(privateOnly: !f.privateOnly)),
            ),
          ],
        ),
        label(tr(context, 'Dates', 'Fechas')),
        Wrap(
          spacing: 8,
          children: [
            PrismButton(
              label: f.from == null ? tr(context, 'From', 'Desde') : DateFormat.yMMMd().format(f.from!),
              icon: Icons.event,
              onPressed: () async {
                final d = await showPrismDatePicker(context: context, initialDate: f.from ?? DateTime.now());
                if (d != null) setState(() => f = f.copyWith(from: d));
              },
            ),
            PrismButton(
              label: f.to == null ? tr(context, 'To', 'Hasta') : DateFormat.yMMMd().format(f.to!),
              icon: Icons.event,
              onPressed: () async {
                final d = await showPrismDatePicker(context: context, initialDate: f.to ?? DateTime.now());
                if (d != null) setState(() => f = f.copyWith(to: d));
              },
            ),
            if (f.from != null || f.to != null)
              PrismButton(
                label: tr(context, 'Any date', 'Cualquier fecha'),
                onPressed: () => setState(() => f = f.copyWith(clearDates: true)),
              ),
          ],
        ),
        label(tr(context, 'Mood', 'Ánimo')),
        Wrap(
          spacing: 6,
          children: [
            for (var i = 1; i <= 5; i++)
              PrismChip(
                label: MoodLevel.emoji(i),
                selected: f.moods.contains(i),
                onTap: () => setState(
                  () => f = f.copyWith(
                    moods: f.moods.contains(i) ? ({...f.moods}..remove(i)) : {...f.moods, i},
                  ),
                ),
              ),
          ],
        ),
        label(tr(context, 'Entry type', 'Tipo')),
        JxOptionChips(
          options: types,
          selected: f.types,
          onChanged: (v) => setState(() => f = f.copyWith(types: v)),
        ),
        if (cols.isNotEmpty) ...[
          label(tr(context, 'Collections', 'Colecciones')),
          JxOptionChips(
            options: [for (final c in cols) JxOption(c.id, c.name, c.name, c.emoji ?? '📁')],
            selected: f.collections,
            onChanged: (v) => setState(() => f = f.copyWith(collections: v)),
          ),
        ],
        if (tags.isNotEmpty) ...[
          label(tr(context, 'Tags', 'Etiquetas')),
          JxOptionChips(
            options: [for (final tg in tags.take(40)) JxOption(tg, tg, tg, '#')],
            selected: f.tags,
            onChanged: (v) => setState(() => f = f.copyWith(tags: v)),
          ),
        ],
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.end,
          children: [
            PrismButton(
              label: tr(context, 'Clear', 'Limpiar'),
              onPressed: () => Navigator.of(context).pop(const JxFilter()),
            ),
            PrismButton(
              label: tr(context, 'Save filter', 'Guardar filtro'),
              icon: Icons.bookmark_add_outlined,
              enabled: !f.isEmpty,
              onPressed: () async {
                final name = TextEditingController();
                final ok = await PrismDialog.show<bool>(
                  context: context,
                  title: tr(context, 'Name this filter', 'Nombra este filtro'),
                  builder: (ctx) => PrismTextField(controller: name, autofocus: true),
                  actions: [
                    Builder(
                      builder: (ctx) => PrismButton(
                        label: tr(ctx, 'Cancel', 'Cancelar'),
                        onPressed: () => Navigator.of(ctx).pop(false),
                      ),
                    ),
                    Builder(
                      builder: (ctx) => PrismButton(
                        label: tr(ctx, 'Save', 'Guardar'),
                        tone: PrismButtonTone.filled,
                        onPressed: () => Navigator.of(ctx).pop(true),
                      ),
                    ),
                  ],
                );
                if (ok == true && name.text.trim().isNotEmpty) {
                  await ref
                      .read(jxActionsProvider)
                      .createItem(JxKind.filter, name.text, fields: {'filter': f.toJson()});
                }
                name.dispose();
              },
            ),
            PrismButton(
              label: tr(context, 'Apply', 'Aplicar'),
              tone: PrismButtonTone.filled,
              onPressed: () => Navigator.of(context).pop(f),
            ),
          ],
        ),
        Text(
          es
              ? 'Consejo: usa "frases exactas" y -palabra para excluir.'
              : 'Tip: use "exact phrases" and -word to exclude.',
          style: t.labelSmall,
        ),
      ],
    );
  }
}

// ── Layouts ──────────────────────────────────────────────────────────────────

class JxLayoutView extends ConsumerWidget {
  const JxLayoutView({
    super.key,
    required this.entries,
    required this.layout,
    required this.onTap,
    this.onLongPress,
    this.selected = const {},
  });
  final List<JxEntry> entries;
  final JxLayout layout;
  final void Function(JxEntry) onTap;
  final void Function(JxEntry)? onLongPress;
  final Set<String> selected;

  Widget _card(JxEntry e, JxCardStyle style) => JxEntryCard(
    key: ValueKey(e.id),
    entry: e,
    style: style,
    selected: selected.contains(e.id),
    onTap: () => onTap(e),
    onLongPress: onLongPress == null ? null : () => onLongPress!(e),
  );

  Widget _months(BuildContext context, JxCardStyle style) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (m, list) in jxByMonth(entries)) ...[
        JxMonthHeader(month: m, count: list.length),
        for (final e in list) Padding(padding: const EdgeInsets.only(bottom: 8), child: _card(e, style)),
      ],
    ],
  );

  Widget _grid(List<JxEntry> list, JxCardStyle style, {int minCols = 2}) => LayoutBuilder(
    builder: (context, c) {
      final cols = math.max(minCols, (c.maxWidth / 260).floor());
      final w = (c.maxWidth - (cols - 1) * 10) / cols;
      return Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [for (final e in list) SizedBox(width: w, child: _card(e, style))],
      );
    },
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final es = jxEs(context);
    switch (layout) {
      case JxLayout.timeline:
        return _months(context, JxCardStyle.timeline);
      case JxLayout.diary:
        return _months(context, JxCardStyle.diary);
      case JxLayout.compact:
        return _months(context, JxCardStyle.compact);
      case JxLayout.notebook:
        return _months(context, JxCardStyle.notebook);
      case JxLayout.gallery:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (m, list) in jxByMonth(entries)) ...[
              JxMonthHeader(month: m, count: list.length),
              _grid(list, JxCardStyle.gallery),
            ],
          ],
        );
      case JxLayout.scrapbook:
        return Padding(padding: const EdgeInsets.only(top: 8), child: _grid(entries, JxCardStyle.scrapbook));
      case JxLayout.magazine:
        if (entries.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 8),
            _card(entries.first, JxCardStyle.magazine),
            const SizedBox(height: 10),
            _grid(entries.skip(1).toList(), JxCardStyle.timeline),
          ],
        );
      case JxLayout.calendar:
        return JxCalendar(entries: entries, onTapEntry: onTap);
      case JxLayout.headmate:
        final members = ref.watch(jxMembersProvider);
        final groups = <String, List<JxEntry>>{};
        for (final e in entries) {
          for (final a in e.authors.isEmpty ? ['__anon'] : e.authors) {
            (groups[a] ??= []).add(e);
          }
        }
        final keys = groups.keys.toList()
          ..sort(
            (a, b) => (a == '__anon' ? '￿' : jxMemberName(members, a, es)).compareTo(
              b == '__anon' ? '￿' : jxMemberName(members, b, es),
            ),
          );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final k in keys) ...[
              JxSectionTitle(
                k == '__anon'
                    ? tr(context, 'Anonymous / no author', 'Anónimo / sin autor')
                    : jxMemberName(members, k, es),
                trailing: Text('${groups[k]!.length}'),
              ),
              for (final e in groups[k]!.take(30))
                Padding(padding: const EdgeInsets.only(bottom: 8), child: _card(e, JxCardStyle.timeline)),
            ],
          ],
        );
      case JxLayout.collections:
        final cols = {for (final c in ref.watch(jxItemsProvider(JxKind.collection))) c.id: c};
        final groups = <String, List<JxEntry>>{};
        for (final e in entries) {
          final ids = e.collections.where(cols.containsKey).toList();
          for (final c in ids.isEmpty ? ['__none'] : ids) {
            (groups[c] ??= []).add(e);
          }
        }
        final keys = groups.keys.toList()
          ..sort((a, b) => (a == '__none' ? 1 : 0).compareTo(b == '__none' ? 1 : 0));
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final k in keys) ...[
              JxSectionTitle(
                k == '__none'
                    ? tr(context, 'Not in a collection', 'Sin colección')
                    : '${cols[k]!.emoji ?? '📁'} ${cols[k]!.name}',
                trailing: Text('${groups[k]!.length}'),
              ),
              for (final e in groups[k]!.take(30))
                Padding(padding: const EdgeInsets.only(bottom: 8), child: _card(e, JxCardStyle.compact)),
            ],
          ],
        );
    }
  }
}

// ── Calendar ─────────────────────────────────────────────────────────────────

class JxCalendar extends StatefulWidget {
  const JxCalendar({super.key, required this.entries, required this.onTapEntry, this.onNewForDay});
  final List<JxEntry> entries;
  final void Function(JxEntry) onTapEntry;
  final void Function(DateTime)? onNewForDay;

  @override
  State<JxCalendar> createState() => _JxCalendarState();
}

class _JxCalendarState extends State<JxCalendar> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime? _day;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final byDay = <DateTime, List<JxEntry>>{};
    for (final e in widget.entries) {
      (byDay[DateTime(e.at.year, e.at.month, e.at.day)] ??= []).add(e);
    }
    final first = DateTime(_month.year, _month.month);
    final days = DateTime(_month.year, _month.month + 1, 0).day;
    final lead = (first.weekday - 1) % 7;
    final today = DateTime.now();
    final dayEntries = _day == null ? const <JxEntry>[] : (byDay[_day] ?? const []);
    final weekdays = [for (var i = 0; i < 7; i++) DateFormat.E(locale).format(DateTime(2024, 1, 1 + i))];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PrismSurface(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Row(
                children: [
                  PrismIconButton(
                    icon: Icons.chevron_left,
                    tooltip: tr(context, 'Previous month', 'Mes anterior'),
                    onPressed: () => setState(() => _month = DateTime(_month.year, _month.month - 1)),
                  ),
                  Expanded(
                    child: Text(
                      DateFormat.yMMMM(locale).format(_month),
                      textAlign: TextAlign.center,
                      style: t.titleMedium,
                    ),
                  ),
                  PrismIconButton(
                    icon: Icons.chevron_right,
                    tooltip: tr(context, 'Next month', 'Mes siguiente'),
                    onPressed: () => setState(() => _month = DateTime(_month.year, _month.month + 1)),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  for (final w in weekdays)
                    Expanded(
                      child: Text(w, textAlign: TextAlign.center, style: t.labelSmall),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              GridView.count(
                crossAxisCount: 7,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (var i = 0; i < lead; i++) const SizedBox.shrink(),
                  for (var d = 1; d <= days; d++)
                    Builder(
                      builder: (ctx) {
                        final date = DateTime(_month.year, _month.month, d);
                        final n = byDay[date]?.length ?? 0;
                        final isToday =
                            date.year == today.year && date.month == today.month && date.day == today.day;
                        final sel = _day == date;
                        return Semantics(
                          button: true,
                          selected: sel,
                          label: '${DateFormat.MMMMd(locale).format(date)}, $n',
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => setState(() => _day = sel ? null : date),
                            child: Container(
                              margin: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(10),
                                color: sel
                                    ? cs.primary
                                    : n > 0
                                    ? cs.primaryContainer.withValues(alpha: math.min(1, 0.35 + n * 0.2))
                                    : null,
                                border: isToday ? Border.all(color: cs.primary) : null,
                              ),
                              alignment: Alignment.center,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    '$d',
                                    style: t.labelMedium?.copyWith(color: sel ? cs.onPrimary : null),
                                  ),
                                  if (n > 0)
                                    Text(
                                      '•' * math.min(n, 3),
                                      style: TextStyle(
                                        fontSize: 8,
                                        height: 1,
                                        color: sel ? cs.onPrimary : cs.primary,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
        if (_day != null) ...[
          JxSectionTitle(
            DateFormat.yMMMMEEEEd(locale).format(_day!),
            trailing: widget.onNewForDay == null
                ? null
                : PrismButton(
                    label: tr(context, 'Write', 'Escribir'),
                    icon: Icons.add,
                    density: PrismControlDensity.compact,
                    onPressed: () => widget.onNewForDay!(_day!),
                  ),
          ),
          if (dayEntries.isEmpty)
            Text(tr(context, 'No entries this day.', 'No hay entradas este día.'), style: t.bodySmall),
          for (final e in dayEntries)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: JxEntryCard(entry: e, onTap: () => widget.onTapEntry(e)),
            ),
        ],
      ],
    );
  }
}

// ── Pages ────────────────────────────────────────────────────────────────────

class JxEntriesPage extends ConsumerWidget {
  const JxEntriesPage({super.key, required this.page, required this.goPage});
  final String page;
  final void Function(String) goPage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    switch (page) {
      case 'all':
        return JxEntryBrowser(source: ref.watch(jxEntriesProvider), goPage: goPage);
      case 'drafts':
        return JxEntryBrowser(
          source: ref.watch(jxDraftsProvider),
          goPage: goPage,
          showLayoutPicker: false,
          emptyTitle: tr(context, 'No drafts', 'No hay borradores'),
          onTapEntry: (e) => showJxEditor(context, editing: e.r),
        );
      case 'favorites':
        return JxEntryBrowser(
          source: [
            for (final e in ref.watch(jxEntriesProvider))
              if (e.favorite) e,
          ],
          goPage: goPage,
          emptyTitle: tr(
            context,
            'Star an entry to keep it here',
            'Marca una entrada con estrella para verla aquí',
          ),
        );
      case 'archived':
        return JxEntryBrowser(
          source: ref.watch(jxArchivedProvider),
          goPage: goPage,
          emptyTitle: tr(context, 'Nothing archived', 'Nada archivado'),
        );
      case 'deleted':
        final days = ref.watch(jxSettingsProvider).trashDays;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              tr(
                context,
                'Entries here are removed for good after $days days. Long-press to select.',
                'Las entradas se eliminan definitivamente tras $days días. Mantén pulsado para seleccionar.',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            JxEntryBrowser(
              source: ref.watch(jxDeletedProvider),
              goPage: goPage,
              showLayoutPicker: false,
              trash: true,
              emptyTitle: tr(context, 'Recently Deleted is empty', 'No hay entradas eliminadas'),
              onTapEntry: (e) => _trashActions(context, ref, e),
            ),
          ],
        );
      case 'calendar':
        return JxCalendar(
          entries: ref.watch(jxEntriesProvider),
          onTapEntry: (e) => showJxEntry(context, e.id),
          onNewForDay: (d) => showJxEditor(
            context,
            date: DateTime(d.year, d.month, d.day, DateTime.now().hour, DateTime.now().minute),
          ),
        );
      case 'collections':
        return const JxCollectionsPage();
      case 'insights':
        return const JxInsightsPage();
      case 'templates':
        return const JxTemplatesPage();
      case 'io':
        return const JxImportExportPage();
    }
    return const SizedBox.shrink();
  }

  Future<void> _trashActions(BuildContext context, WidgetRef ref, JxEntry e) async {
    final a = ref.read(jxActionsProvider);
    final v = await PrismSheet.show<String>(
      context: context,
      title: e.displayTitle(jxEs(context)),
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PrismListRow(
            leading: const Icon(Icons.restore),
            title: Text(tr(ctx, 'Restore', 'Restaurar')),
            onTap: () => Navigator.of(ctx).pop('restore'),
          ),
          PrismListRow(
            leading: const Icon(Icons.delete_forever_outlined),
            title: Text(tr(ctx, 'Delete forever', 'Eliminar para siempre')),
            destructive: true,
            onTap: () => Navigator.of(ctx).pop('purge'),
          ),
        ],
      ),
    );
    if (v == 'restore') await a.restore(e.r);
    if (v == 'purge') await a.purge(e.id);
  }
}

class JxCollectionsPage extends ConsumerStatefulWidget {
  const JxCollectionsPage({super.key, this.kind = JxKind.collection});
  final String kind;
  @override
  ConsumerState<JxCollectionsPage> createState() => _JxCollectionsPageState();
}

class _JxCollectionsPageState extends ConsumerState<JxCollectionsPage> {
  String? _open;

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(jxItemsProvider(widget.kind));
    final entries = ref.watch(jxEntriesProvider);
    final current = all.where((c) => c.id == _open).firstOrNull;
    final children = all.where((c) => c.parent == _open).toList();
    final t = Theme.of(context).textTheme;
    final crumbs = <JxItem>[];
    var p = current;
    while (p != null) {
      crumbs.insert(0, p);
      p = all.where((c) => c.id == p!.parent).firstOrNull;
    }
    final isDream = widget.kind == JxKind.dreamCollection;
    final dreams = isDream ? ref.watch(jxDreamsProvider) : const <JxDream>[];
    int countIn(String id) => isDream
        ? dreams.where((d) => d.collections.contains(id)).length
        : entries.where((e) => e.collections.contains(id)).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            PrismChip(
              label: tr(context, 'All collections', 'Todas'),
              selected: _open == null,
              onTap: () => setState(() => _open = null),
            ),
            for (final c in crumbs) ...[
              const Icon(Icons.chevron_right, size: 18),
              PrismChip(
                label: '${c.emoji ?? '📁'} ${c.name}',
                selected: c.id == _open,
                onTap: () => setState(() => _open = c.id),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            PrismButton(
              label: _open == null
                  ? tr(context, 'New collection', 'Nueva colección')
                  : tr(context, 'New folder inside', 'Nueva carpeta dentro'),
              icon: Icons.create_new_folder_outlined,
              onPressed: () => jxEditCollection(context, ref, kind: widget.kind, parentId: _open),
            ),
            if (current != null) ...[
              const SizedBox(width: 8),
              PrismPopupMenu<String>(
                icon: Icons.more_horiz,
                items: [
                  PrismMenuItem(
                    value: 'edit',
                    label: tr(context, 'Edit', 'Editar'),
                    icon: Icons.edit_outlined,
                  ),
                  PrismMenuItem(
                    value: 'export',
                    label: tr(context, 'Export entries', 'Exportar entradas'),
                    icon: Icons.ios_share,
                  ),
                  PrismMenuItem(
                    value: 'delete',
                    label: tr(context, 'Delete collection', 'Eliminar colección'),
                    icon: Icons.delete_outline,
                    destructive: true,
                  ),
                ],
                onSelected: (v) async {
                  switch (v) {
                    case 'edit':
                      await jxEditCollection(context, ref, editing: current, kind: widget.kind);
                    case 'export':
                      await jxShareEntries(
                        context,
                        ref,
                        isDream ? const [] : entries.where((e) => e.collections.contains(current.id)).toList(),
                        dreams: isDream ? dreams.where((d) => d.collections.contains(current.id)).toList() : const [],
                      );
                    case 'delete':
                      final ok = await PrismDialog.confirm(
                        context: context,
                        title: tr(context, 'Delete “${current.name}”?', '¿Eliminar “${current.name}”?'),
                        message: tr(
                          context,
                          'Entries stay in your journal; only the collection is removed.',
                          'Las entradas se quedan en tu diario; solo se quita la colección.',
                        ),
                        confirmLabel: tr(context, 'Delete', 'Eliminar'),
                        cancelLabel: tr(context, 'Cancel', 'Cancelar'),
                        destructive: true,
                      );
                      if (ok) {
                        final parent = current.parent;
                        await ref.read(jxActionsProvider).deleteItem(widget.kind, current.id);
                        setState(() => _open = parent);
                      }
                  }
                },
              ),
            ],
          ],
        ),
        if (current != null && current.notes.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(current.notes, style: t.bodyMedium),
          ),
        const SizedBox(height: 8),
        if (children.isEmpty && current == null)
          EmptyState(
            icon: const Icon(Icons.folder_outlined),
            title: tr(context, 'No collections yet', 'Aún no hay colecciones'),
            subtitle: tr(
              context,
              'Collections are like notebooks. An entry can be in several.',
              'Las colecciones son como cuadernos. Una entrada puede estar en varias.',
            ),
          ),
        LayoutBuilder(
          builder: (context, c) {
            final cols = math.max(2, (c.maxWidth / 220).floor());
            final w = (c.maxWidth - (cols - 1) * 10) / cols;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final col in children)
                  SizedBox(
                    width: w,
                    child: PrismSurface(
                      padding: EdgeInsets.zero,
                      onTap: () => setState(() => _open = col.id),
                      onLongPress: () => jxEditCollection(context, ref, editing: col, kind: widget.kind),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (col.cover != null)
                            ClipRRect(
                              borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                              child: SizedBox(
                                height: 90,
                                width: double.infinity,
                                child: PrismMediaView(id: col.cover!),
                              ),
                            ),
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                Text(col.emoji ?? '📁', style: const TextStyle(fontSize: 24)),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        col.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: t.titleSmall,
                                      ),
                                      Text(
                                        [
                                          tr(
                                            context,
                                            isDream ? '${countIn(col.id)} dreams' : '${countIn(col.id)} entries',
                                            isDream ? '${countIn(col.id)} sueños' : '${countIn(col.id)} entradas',
                                          ),
                                          if (all.any((x) => x.parent == col.id))
                                            tr(context, 'folders', 'carpetas'),
                                        ].join(' · '),
                                        style: t.labelSmall,
                                      ),
                                    ],
                                  ),
                                ),
                                if (col.isPrivate) const Icon(Icons.lock_outline, size: 16),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        if (current != null && isDream) ...[
          const SizedBox(height: 8),
          JxDreamBrowser(
            source: dreams.where((d) => d.collections.contains(current.id)).toList(),
            emptyTitle: tr(context, 'No dreams in this collection', 'No hay sueños en esta colección'),
          ),
        ] else if (current != null) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: PrismButton(
              label: tr(context, 'Write in this collection', 'Escribir en esta colección'),
              icon: Icons.edit_outlined,
              tone: PrismButtonTone.filled,
              onPressed: () => showJxEditor(context, collectionId: current.id),
            ),
          ),
          JxEntryBrowser(
            source: entries.where((e) => e.collections.contains(current.id)).toList(),
            goPage: (_) {},
            emptyTitle: tr(context, 'No entries in this collection', 'No hay entradas en esta colección'),
          ),
        ],
      ],
    );
  }
}

class JxInsightsPage extends ConsumerWidget {
  const JxInsightsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final es = jxEs(context);
    final entries = ref.watch(jxEntriesProvider);
    final i = JxInsights.of(entries, DateTime.now());
    final members = ref.watch(jxMembersProvider);
    final types = ref.watch(jxTypesProvider);
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final locale = Localizations.localeOf(context).toLanguageTag();
    Widget bars(List<MapEntry<String, int>> rows) {
      if (rows.isEmpty) {
        return Text(tr(context, 'Nothing to show yet.', 'Aún no hay datos.'), style: t.bodySmall);
      }
      final max = rows.map((r) => r.value).reduce(math.max);
      return Column(
        children: [
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  SizedBox(
                    width: 120,
                    child: Text(r.key, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.labelMedium),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: r.value / max,
                        minHeight: 10,
                        backgroundColor: cs.surfaceContainerHighest,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 36,
                    child: Text('${r.value}', textAlign: TextAlign.end, style: t.labelMedium),
                  ),
                ],
              ),
            ),
        ],
      );
    }

    final weekdays = [for (var d = 0; d < 7; d++) DateFormat.E(locale).format(DateTime(2024, 1, 1 + d))];
    final months = (i.byMonth.entries.toList()..sort((a, b) => a.key.compareTo(b.key))).reversed
        .take(12)
        .toList()
        .reversed;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr(
            context,
            'Descriptive counts only. Nothing here is a score or a diagnosis.',
            'Solo recuentos descriptivos. Nada de esto es una puntuación ni un diagnóstico.',
          ),
          style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 10),
        JxStatRow(
          tiles: [
            JxStatTile(label: tr(context, 'Entries', 'Entradas'), value: '${i.total}'),
            JxStatTile(
              label: tr(context, 'Words', 'Palabras'),
              value: NumberFormat.compact().format(i.words),
            ),
            JxStatTile(label: tr(context, 'Days written', 'Días con entradas'), value: '${i.days}'),
            JxStatTile(
              label: tr(context, 'Days in a row (current)', 'Días seguidos (actual)'),
              value: '${i.streak}',
            ),
          ],
        ),
        JxSectionTitle(tr(context, 'By month', 'Por mes')),
        bars([for (final m in months) MapEntry(DateFormat.yMMM(locale).format(m.key), m.value)]),
        JxSectionTitle(tr(context, 'By author', 'Por autor')),
        bars([
          for (final e in jxTop(i.byAuthor, 12))
            MapEntry(
              e.key == '__anon' ? tr(context, 'Anonymous', 'Anónimo') : jxMemberName(members, e.key, es),
              e.value,
            ),
        ]),
        JxSectionTitle(tr(context, 'By type', 'Por tipo')),
        bars([
          for (final e in jxTop(i.byType, 10))
            MapEntry(types.where((x) => x.id == e.key).firstOrNull?.label(es) ?? e.key, e.value),
        ]),
        JxSectionTitle(tr(context, 'Mood recorded', 'Ánimo registrado')),
        bars([
          for (var m = 5; m >= 1; m--)
            if (i.byMood[m] != null)
              MapEntry('${MoodLevel.emoji(m)} ${MoodLevel.label(context, m)}', i.byMood[m]!),
        ]),
        JxSectionTitle(tr(context, 'By weekday', 'Por día de la semana')),
        bars([for (var d = 0; d < 7; d++) MapEntry(weekdays[d], i.byWeekday[d])]),
        JxSectionTitle(tr(context, 'Tags', 'Etiquetas')),
        bars([for (final e in jxTop(i.tags, 12)) MapEntry('#${e.key}', e.value)]),
      ],
    );
  }
}

class JxTemplatesPage extends ConsumerStatefulWidget {
  const JxTemplatesPage({super.key});
  @override
  ConsumerState<JxTemplatesPage> createState() => _JxTemplatesPageState();
}

class _JxTemplatesPageState extends ConsumerState<JxTemplatesPage> {
  String? _cat;

  @override
  Widget build(BuildContext context) {
    final es = jxEs(context);
    final all = ref.watch(jxTemplatesProvider);
    final custom = ref.watch(jxItemsProvider(JxKind.template));
    final list = _cat == null ? all : all.where((t) => t.category == _cat).toList();
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            PrismButton(
              label: tr(context, 'New template', 'Nueva plantilla'),
              icon: Icons.add,
              tone: PrismButtonTone.filled,
              onPressed: () => _edit(null),
            ),
            PrismButton(
              label: tr(context, 'Import', 'Importar'),
              icon: Icons.download_outlined,
              onPressed: _import,
            ),
            PrismButton(
              label: tr(context, 'Export mine', 'Exportar las mías'),
              icon: Icons.ios_share,
              onPressed: _export,
            ),
            if (custom.any((c) => c.str('base') != null && c.archived))
              PrismButton(
                label: tr(context, 'Show hidden built-ins', 'Mostrar ocultas'),
                onPressed: () async {
                  for (final c in custom.where((c) => c.str('base') != null && c.archived)) {
                    await ref.read(jxActionsProvider).purge(c.id);
                  }
                },
              ),
          ],
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: PrismChip(
                  label: '${tr(context, 'All', 'Todas')} (${all.length})',
                  selected: _cat == null,
                  onTap: () => setState(() => _cat = null),
                ),
              ),
              for (final c in jxTemplateCategories)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: PrismChip(
                    label: '${c.emoji} ${c.label(es)}',
                    selected: _cat == c.id,
                    onTap: () => setState(() => _cat = c.id),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        for (final (idx, tpl) in list.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: PrismSurface(
              padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
              onTap: () => showJxEditor(context, templateId: tpl.id),
              child: Row(
                children: [
                  Text(tpl.emoji, style: const TextStyle(fontSize: 24)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(tpl.name, style: t.titleSmall),
                        Text(
                          jxPlain(tpl.body).replaceAll('\n', ' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  PrismPopupMenu<String>(
                    icon: Icons.more_vert,
                    items: [
                      PrismMenuItem(
                        value: 'use',
                        label: tr(context, 'Use', 'Usar'),
                        icon: Icons.edit_outlined,
                      ),
                      PrismMenuItem(value: 'edit', label: tr(context, 'Edit', 'Editar'), icon: Icons.tune),
                      PrismMenuItem(
                        value: 'dup',
                        label: tr(context, 'Duplicate', 'Duplicar'),
                        icon: Icons.copy_outlined,
                      ),
                      PrismMenuItem(
                        value: 'share',
                        label: tr(context, 'Share', 'Compartir'),
                        icon: Icons.ios_share,
                      ),
                      if (_isCustom(tpl.id) && idx > 0)
                        PrismMenuItem(
                          value: 'up',
                          label: tr(context, 'Move up', 'Subir'),
                          icon: Icons.arrow_upward,
                        ),
                      if (_isCustom(tpl.id))
                        PrismMenuItem(
                          value: 'down',
                          label: tr(context, 'Move down', 'Bajar'),
                          icon: Icons.arrow_downward,
                        ),
                      PrismMenuItem(
                        value: 'hide',
                        label: _isCustom(tpl.id)
                            ? tr(context, 'Delete', 'Eliminar')
                            : tr(context, 'Hide', 'Ocultar'),
                        icon: Icons.visibility_off_outlined,
                        destructive: true,
                      ),
                    ],
                    onSelected: (v) => _menu(v, tpl),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  bool _isCustom(String id) => !id.startsWith('t.');

  Future<void> _menu(String v, JxTemplate tpl) async {
    final a = ref.read(jxActionsProvider);
    final custom = ref.read(jxItemsProvider(JxKind.template));
    switch (v) {
      case 'use':
        await showJxEditor(context, templateId: tpl.id);
      case 'edit':
        await _edit(tpl);
      case 'dup':
        await a.createItem(
          JxKind.template,
          '${tpl.name} (2)',
          notes: tpl.body,
          fields: {'emoji': tpl.emoji, 'cat': 'custom', 'type': tpl.type},
          sortOrder: custom.length,
        );
      case 'share':
        await Clipboard.setData(
          ClipboardData(
            text: jsonEncode({
              'prismTemplate': 1,
              'name': tpl.name,
              'emoji': tpl.emoji,
              'type': tpl.type,
              'body': tpl.body,
            }),
          ),
        );
        if (mounted) {
          PrismToast.show(
            context,
            message: tr(
              context,
              'Template copied — paste it to share',
              'Plantilla copiada: pégala para compartirla',
            ),
          );
        }
      case 'up' || 'down':
        final mine = custom.where((c) => c.str('base') == null).toList();
        final i = mine.indexWhere((c) => c.id == tpl.id);
        final j = v == 'up' ? i - 1 : i + 1;
        if (i < 0 || j < 0 || j >= mine.length) return;
        final ordered = mine.map((c) => c.r).toList();
        final x = ordered.removeAt(i);
        ordered.insert(j, x);
        await a.reorder(ordered);
      case 'hide':
        if (_isCustom(tpl.id)) {
          await a.purge(tpl.id);
        } else {
          final o = custom.where((c) => c.str('base') == tpl.id).firstOrNull;
          if (o == null) {
            await a.createItem(JxKind.template, '', fields: {'base': tpl.id, 'archived': true});
          } else {
            await a.save(o.r.withFields({'archived': true}));
          }
        }
    }
  }

  Future<void> _edit(JxTemplate? tpl) async {
    final name = TextEditingController(text: tpl?.name ?? '');
    final emoji = TextEditingController(text: tpl?.emoji ?? '⭐');
    final body = TextEditingController(text: tpl?.body ?? '');
    var cat = tpl?.category ?? 'custom';
    var type = tpl?.type ?? 'journal';
    final types = ref.read(jxTypesProvider);
    final ok = await PrismSheet.show<bool>(
      context: context,
      title: tpl == null
          ? tr(context, 'New template', 'Nueva plantilla')
          : tr(context, 'Edit template', 'Editar plantilla'),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                SizedBox(
                  width: 72,
                  child: PrismTextField(controller: emoji, labelText: 'Emoji', textAlign: TextAlign.center),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: PrismTextField(controller: name, labelText: tr(ctx, 'Name', 'Nombre')),
                ),
              ],
            ),
            const SizedBox(height: 8),
            PrismSelect<String>(
              labelText: tr(ctx, 'Category', 'Categoría'),
              value: cat,
              items: [
                for (final c in jxTemplateCategories)
                  PrismSelectItem(value: c.id, label: '${c.emoji} ${c.label(jxEs(ctx))}'),
              ],
              onChanged: (v) => set(() => cat = v ?? 'custom'),
            ),
            const SizedBox(height: 8),
            PrismSelect<String>(
              labelText: tr(ctx, 'Entry type', 'Tipo de entrada'),
              value: types.any((x) => x.id == type) ? type : 'journal',
              items: [
                for (final x in types)
                  PrismSelectItem(value: x.id, label: '${x.emoji} ${x.label(jxEs(ctx))}'),
              ],
              onChanged: (v) => set(() => type = v ?? 'journal'),
            ),
            const SizedBox(height: 8),
            PrismTextField(
              controller: body,
              labelText: tr(ctx, 'Template text (Markdown)', 'Texto (Markdown)'),
              hintText: '### Question\n\n',
              minLines: 6,
              maxLines: 14,
            ),
            const SizedBox(height: 12),
            PrismButton(
              label: tr(ctx, 'Save', 'Guardar'),
              tone: PrismButtonTone.filled,
              onPressed: () => Navigator.of(ctx).pop(true),
            ),
          ],
        ),
      ),
    );
    if (ok == true && name.text.trim().isNotEmpty) {
      final a = ref.read(jxActionsProvider);
      final custom = ref.read(jxItemsProvider(JxKind.template));
      final fields = {'emoji': emoji.text.trim().isEmpty ? '⭐' : emoji.text.trim(), 'cat': cat, 'type': type};
      if (tpl == null) {
        await a.createItem(
          JxKind.template,
          name.text,
          notes: body.text,
          fields: fields,
          sortOrder: custom.length,
        );
      } else if (_isCustom(tpl.id)) {
        final r = custom.firstWhere((c) => c.id == tpl.id).r;
        await a.save(r.copyWith(title: name.text.trim(), body: body.text).withFields(fields));
      } else {
        final o = custom.where((c) => c.str('base') == tpl.id).firstOrNull;
        if (o == null) {
          await a.createItem(
            JxKind.template,
            name.text,
            notes: body.text,
            fields: {...fields, 'base': tpl.id},
          );
        } else {
          await a.save(o.r.copyWith(title: name.text.trim(), body: body.text).withFields(fields));
        }
      }
    }
    name.dispose();
    emoji.dispose();
    body.dispose();
  }

  Future<void> _export() async {
    final mine = ref
        .read(jxItemsProvider(JxKind.template))
        .where((c) => c.str('base') == null && !c.archived);
    final data = {
      'prismTemplates': 1,
      'templates': [
        for (final c in mine)
          {'name': c.name, 'emoji': c.emoji, 'cat': c.category, 'type': c.str('type'), 'body': c.notes},
      ],
    };
    await jxShareText(context, const JsonEncoder.withIndent('  ').convert(data));
  }

  Future<void> _import() async {
    final ctrl = TextEditingController();
    final ok = await PrismDialog.show<bool>(
      context: context,
      title: tr(context, 'Import templates', 'Importar plantillas'),
      message: tr(
        context,
        'Paste a shared template or a template export.',
        'Pega una plantilla compartida o una exportación.',
      ),
      builder: (ctx) => PrismTextField(controller: ctrl, minLines: 4, maxLines: 8),
      actions: [
        Builder(
          builder: (ctx) => PrismButton(
            label: tr(ctx, 'Cancel', 'Cancelar'),
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
        ),
        Builder(
          builder: (ctx) => PrismButton(
            label: tr(ctx, 'Import', 'Importar'),
            tone: PrismButtonTone.filled,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ),
      ],
    );
    final text = ctrl.text;
    ctrl.dispose();
    if (ok != true) return;
    var n = 0;
    try {
      final d = jsonDecode(text);
      final list = d is Map && d['templates'] is List ? d['templates'] as List : [d];
      final a = ref.read(jxActionsProvider);
      for (final t in list) {
        if (t is! Map || t['name'] is! String || t['body'] is! String) continue;
        await a.createItem(
          JxKind.template,
          t['name'] as String,
          notes: t['body'] as String,
          fields: {
            'emoji': t['emoji'] is String ? t['emoji'] : '⭐',
            'cat': t['cat'] is String ? t['cat'] : 'custom',
            'type': t['type'] is String ? t['type'] : 'journal',
          },
        );
        n++;
      }
    } catch (_) {}
    if (mounted) {
      PrismToast.show(
        context,
        message: n == 0
            ? tr(context, 'Nothing to import', 'Nada que importar')
            : tr(context, 'Imported $n template(s)', 'Importadas $n plantilla(s)'),
      );
    }
  }
}

Future<void> jxShareText(BuildContext context, String text) async {
  try {
    await SharePlus.instance.share(ShareParams(text: text));
  } catch (_) {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) {
      PrismToast.show(context, message: tr(context, 'Copied to clipboard', 'Copiado al portapapeles'));
    }
  }
}

class JxImportExportPage extends ConsumerStatefulWidget {
  const JxImportExportPage({super.key});
  @override
  ConsumerState<JxImportExportPage> createState() => _JxImportExportPageState();
}

class _JxImportExportPageState extends ConsumerState<JxImportExportPage> {
  bool _private = false;
  bool _dreams = true;
  String? _member;
  DateTime? _from;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final entries = ref.watch(jxEntriesProvider);
    final dreams = ref.watch(jxDreamsProvider);
    final pick = [
      for (final e in entries)
        if ((_private || !e.isPrivate) &&
            (_member == null || e.authors.contains(_member)) &&
            (_from == null || !e.at.isBefore(_from!)))
          e,
    ];
    final pickDreams = !_dreams
        ? const <JxDream>[]
        : [
            for (final d in dreams)
              if ((_private || !d.isPrivate) && (_from == null || !d.at.isBefore(_from!))) d,
          ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        JxSectionTitle(tr(context, 'Export', 'Exportar'), padding: const EdgeInsets.fromLTRB(4, 0, 4, 8)),
        PrismSurface(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              PrismSwitchRow(
                title: tr(context, 'Include private entries', 'Incluir entradas privadas'),
                value: _private,
                onChanged: (v) => setState(() => _private = v),
              ),
              PrismSwitchRow(
                title: tr(context, 'Include dreams', 'Incluir sueños'),
                value: _dreams,
                onChanged: (v) => setState(() => _dreams = v),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: TrackerMemberPicker(
                        label: tr(context, 'Only by', 'Solo de'),
                        value: _member,
                        noneLabel: tr(context, 'Everyone', 'Todos'),
                        onChanged: (v) => setState(() => _member = v),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Row(
                  children: [
                    PrismButton(
                      label: _from == null
                          ? tr(context, 'Since: any date', 'Desde: cualquier fecha')
                          : DateFormat.yMMMd().format(_from!),
                      icon: Icons.event,
                      onPressed: () async {
                        final d = await showPrismDatePicker(
                          context: context,
                          initialDate: _from ?? DateTime.now(),
                        );
                        setState(() => _from = d);
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          tr(
            context,
            '${pick.length} entries and ${pickDreams.length} dreams selected',
            '${pick.length} entradas y ${pickDreams.length} sueños seleccionados',
          ),
          style: t.bodySmall,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (id, en, es) in jxExportFormats)
              PrismButton(
                label: tr(context, en, es),
                onPressed: () => jxShareEntries(
                  context,
                  ref,
                  pick,
                  dreams: pickDreams,
                  format: id,
                  includeLibrary: id == 'native',
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          tr(
            context,
            'Exports are plain files on your device; Prism doesn’t encrypt them. Prism backups (.prismjournal) also include collections, templates, prompts and the dream library.',
            'Las exportaciones son archivos normales en tu dispositivo; Prism no las cifra. Las copias de Prism (.prismjournal) incluyen colecciones, plantillas, consignas y la biblioteca de sueños.',
          ),
          style: t.labelSmall,
        ),
        JxSectionTitle(tr(context, 'Import', 'Importar')),
        Align(
          alignment: Alignment.centerLeft,
          child: PrismButton(
            label: tr(context, 'Choose files…', 'Elegir archivos…'),
            icon: Icons.upload_file,
            onPressed: () => jxImport(context, ref),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          tr(
            context,
            'Accepts Prism backups (nothing is duplicated if imported twice) and .txt / .md files (one entry each).',
            'Acepta copias de Prism (nada se duplica si importas dos veces) y archivos .txt / .md (una entrada cada uno).',
          ),
          style: t.labelSmall,
        ),
      ],
    );
  }
}

/// Lets the user reorder, hide and compact the quick actions.
Future<void> jxArrangeActionsSheet(BuildContext context, WidgetRef ref, String tab, List<JxAction> all) =>
    PrismSheet.show<void>(
      context: context,
      title: tr(context, 'Quick actions', 'Acciones rápidas'),
      subtitle: tr(
        context,
        'Drag to reorder. Switch off to hide.',
        'Arrastra para ordenar. Desactiva para ocultar.',
      ),
      builder: (ctx) => Consumer(
        builder: (ctx, ref, _) {
          final s = ref.watch(jxSettingsProvider);
          final order = jxArrangeActions(all, s.actionOrder(tab), const {});
          final hidden = s.hiddenActions(tab);
          final a = ref.read(jxActionsProvider);
          final es = jxEs(ctx);
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PrismSwitchRow(
                title: tr(ctx, 'Compact row', 'Fila compacta'),
                value: s.compactActions,
                onChanged: (v) => a.saveSettings({'compactActions': v ? true : null}),
              ),
              SizedBox(
                height: math.min(56.0 * order.length, 420),
                child: ReorderableListView(
                  buildDefaultDragHandles: true,
                  onReorderItem: (from, to) {
                    final ids = order.map((x) => x.id).toList();
                    final x = ids.removeAt(from);
                    ids.insert(to, x);
                    a.saveSettings({'actions.$tab': ids});
                  },
                  children: [
                    for (final x in order)
                      PrismSwitchRow(
                        key: ValueKey(x.id),
                        icon: x.icon,
                        title: x.label(es),
                        value: !hidden.contains(x.id),
                        onChanged: (v) {
                          final h = {...hidden};
                          v ? h.remove(x.id) : h.add(x.id);
                          a.saveSettings({'hideActions.$tab': h.toList()});
                        },
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
