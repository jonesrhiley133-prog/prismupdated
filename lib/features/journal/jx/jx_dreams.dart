// The Dreams tab: home, diary, calendar, patterns, recurring dreams, the
// symbol / people / place libraries, themes, collections, the Dream Atlas
// and dream prompts.
import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:prism_plurality/features/journal/jx/jx_data.dart';
import 'package:prism_plurality/features/journal/jx/jx_dream_editor.dart';
import 'package:prism_plurality/features/journal/jx/jx_entry.dart';
import 'package:prism_plurality/features/journal/jx/jx_journal.dart';
import 'package:prism_plurality/features/journal/jx/jx_library.dart';
import 'package:prism_plurality/features/journal/jx/jx_share.dart';
import 'package:prism_plurality/features/journal/jx/jx_widgets.dart';
import 'package:prism_plurality/features/scrapbook/scrap_draw.dart';
import 'package:prism_plurality/features/social/services/social_media.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// True when low-brightness mode should apply right now.
bool jxLowLightNow(JxSettings s, [DateTime? now]) {
  if (s.lowLight) return true;
  if (!s.autoLowLight) return false;
  final h = (now ?? DateTime.now()).hour;
  return h >= 21 || h < 7;
}

/// Dims its child for night-time use. The overlay ignores touches.
class JxLowLight extends ConsumerWidget {
  const JxLowLight({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = jxLowLightNow(ref.watch(jxSettingsProvider));
    if (!on) return child;
    return Stack(
      children: [
        child,
        Positioned.fill(
          child: IgnorePointer(
            child: ColoredBox(color: Theme.of(context).colorScheme.scrim.withValues(alpha: 0.38)),
          ),
        ),
      ],
    );
  }
}

Future<void> jxRunDreamAction(
  BuildContext context,
  WidgetRef ref,
  String id, {
  void Function(String)? goPage,
}) async {
  switch (id) {
    case 'log':
      await showJxDreamEditor(context);
    case 'quick':
      await showJxQuickDream(context, ref);
    case 'fragment':
      await showJxQuickDream(context, ref, fragment: true);
    case 'voice':
      final a = await PrismMedia.recordAudio(context);
      if (a != null && context.mounted) await showJxDreamEditor(context, media: [a]);
    case 'media':
      final ids = await PrismMedia.pickImages(ref);
      if (ids.isNotEmpty && context.mounted) await showJxDreamEditor(context, media: ids);
    case 'draw':
      final png = await ScrapDrawingPad.show(context);
      if (png == null) return;
      final mid = await ref.read(socialMediaStoreProvider).addImage(Uint8List.fromList(png));
      if (mid != null && context.mounted) await showJxDreamEditor(context, media: [mid]);
    case 'reflect':
      final recent = ref.read(jxDreamsProvider).take(1).map((d) => d.id).toList();
      await jxAddReflection(context, ref, kind: 'dream', links: recent);
    case 'guide':
      await showJxDreamGuide(context);
    case 'draft':
      final drafts = ref.read(jxDreamDraftsProvider);
      if (drafts.isEmpty) {
        PrismToast.show(context, message: tr(context, 'No dream drafts', 'No hay borradores de sueños'));
      } else if (drafts.length == 1) {
        await showJxDreamEditor(context, editing: drafts.first.r);
      } else {
        final pick = await PrismSheet.show<JxDream>(
          context: context,
          title: tr(context, 'Continue a draft', 'Seguir un borrador'),
          builder: (ctx) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final d in drafts.take(20))
                PrismListRow(
                  title: Text(d.displayTitle(jxEs(ctx))),
                  subtitle: Text(jxDateLabel(ctx, d.at)),
                  onTap: () => Navigator.of(ctx).pop(d),
                ),
            ],
          ),
        );
        if (pick != null && context.mounted) await showJxDreamEditor(context, editing: pick.r);
      }
    case 'random':
      final list = ref.read(jxDreamsProvider).where((d) => !d.isPrivate).toList();
      if (list.isEmpty) {
        PrismToast.show(context, message: tr(context, 'No dreams yet', 'Aún no hay sueños'));
        return;
      }
      await showJxDream(context, list[math.Random().nextInt(list.length)].id);
  }
}

Future<void> showJxDreamGuide(BuildContext context) => PrismSheet.show<void>(
  context: context,
  title: tr(context, 'Dream guide', 'Guía de sueños'),
  subtitle: tr(context, 'Gentle tips — none of them are rules.', 'Consejos suaves; ninguno es una regla.'),
  builder: (ctx) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (title, body) in jxDreamGuide)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: PrismSurface(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(ctx).textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(body, style: Theme.of(ctx).textTheme.bodySmall),
              ],
            ),
          ),
        ),
    ],
  ),
);

// ── Home ─────────────────────────────────────────────────────────────────────

class JxDreamsHome extends ConsumerWidget {
  const JxDreamsHome({super.key, required this.goPage});
  final void Function(String) goPage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(jxSettingsProvider);
    final dreams = ref.watch(jxDreamsProvider);
    final drafts = ref.watch(jxDreamDraftsProvider);
    final banner = s.banner('dreams');
    final actions = jxArrangeActions(jxDreamActions, s.actionOrder('dreams'), s.hiddenActions('dreams'));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (banner.visible) ...[
          JxBannerView(
            banner: banner,
            night: true,
            title: banner.title ?? tr(context, 'Dream Journal', 'Diario de sueños'),
            subtitle:
                banner.subtitle ??
                tr(context, 'Remember the worlds you wander', 'Recuerda los mundos que recorres'),
            onEdit: () => goPage('banner'),
          ),
          const SizedBox(height: 14),
        ],
        if (actions.isNotEmpty) ...[
          JxSectionTitle(
            tr(context, 'Quick actions', 'Acciones rápidas'),
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
            trailing: PrismIconButton(
              icon: Icons.tune,
              size: 34,
              iconSize: 18,
              tooltip: tr(context, 'Arrange actions', 'Ordenar acciones'),
              onPressed: () => jxArrangeActionsSheet(context, ref, 'dreams', jxDreamActions),
            ),
          ),
          JxActionGrid(
            actions: actions,
            compact: s.compactActions,
            onTap: (id) => jxRunDreamAction(context, ref, id, goPage: goPage),
          ),
        ],
        if (drafts.isNotEmpty) ...[
          JxSectionTitle(tr(context, 'Unfinished dreams', 'Sueños sin terminar')),
          for (final d in drafts.take(3))
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: PrismSurface(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                onTap: () => showJxDreamEditor(context, editing: d.r),
                child: Row(
                  children: [
                    const Icon(Icons.edit_note, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        d.displayTitle(jxEs(context)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      jxDateLabel(context, d.at, time: false),
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
            ),
        ],
        JxDreamStats(dreams: dreams, collapsed: s.dreamStatsCollapsed),
        JxSectionTitle(tr(context, 'Dream diary', 'Diario de sueños')),
        JxDreamBrowser(source: dreams),
      ],
    );
  }
}

class JxDreamStats extends ConsumerWidget {
  const JxDreamStats({super.key, required this.dreams, required this.collapsed});
  final List<JxDream> dreams;
  final bool collapsed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (dreams.isEmpty) return const SizedBox.shrink();
    final i = JxDreamInsights.of(dreams);
    final now = DateTime.now();
    final month = dreams.where((d) => d.at.year == now.year && d.at.month == now.month).length;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: PrismSurface(
        padding: EdgeInsets.zero,
        child: JxCollapsible(
          title: tr(context, 'Overview', 'Resumen'),
          subtitle: tr(
            context,
            '${i.total} dreams · $month this month',
            '${i.total} sueños · $month este mes',
          ),
          initiallyExpanded: !collapsed,
          onChanged: (open) =>
              ref.read(jxActionsProvider).saveSettings({'dreamStatsOpen': open ? true : null}),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: JxStatRow(
              tiles: [
                JxStatTile(
                  label: tr(context, 'Dreams', 'Sueños'),
                  value: '${i.total}',
                  icon: Icons.nightlight_outlined,
                ),
                JxStatTile(
                  label: tr(context, 'This month', 'Este mes'),
                  value: '$month',
                  icon: Icons.calendar_today_outlined,
                ),
                JxStatTile(
                  label: tr(context, 'Lucid', 'Lúcidos'),
                  value: '${i.lucid}',
                  icon: Icons.auto_awesome_outlined,
                ),
                JxStatTile(
                  label: tr(context, 'Recurring', 'Recurrentes'),
                  value: '${i.recurring}',
                  icon: Icons.repeat,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Diary list ───────────────────────────────────────────────────────────────

class JxDreamBrowser extends ConsumerStatefulWidget {
  const JxDreamBrowser({super.key, required this.source, this.emptyTitle, this.trash = false});
  final List<JxDream> source;
  final String? emptyTitle;
  final bool trash;

  @override
  ConsumerState<JxDreamBrowser> createState() => _JxDreamBrowserState();
}

class _JxDreamBrowserState extends ConsumerState<JxDreamBrowser> {
  final _q = TextEditingController();
  Timer? _debounce;
  String _query = '';
  String? _member;
  final _classes = <String>{};
  bool _favorites = false;
  int _limit = 40;

  @override
  void dispose() {
    _debounce?.cancel();
    _q.dispose();
    super.dispose();
  }

  bool _match(JxDream d) {
    if (_favorites && !d.favorite) return false;
    if (_member != null && !(d.authors.contains(_member) || d.appearing.contains(_member))) return false;
    if (_classes.isNotEmpty && !_classes.any(d.classes.contains)) return false;
    if (_query.isEmpty) return true;
    final hay = '${d.title}\n${d.plain}\n${d.themes.join(' ')}\n${d.symbolWords.join(' ')}'.toLowerCase();
    return _query.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).every(hay.contains);
  }

  @override
  Widget build(BuildContext context) {
    final es = jxEs(context);
    final s = ref.watch(jxSettingsProvider);
    final classes = {for (final c in ref.watch(jxDreamClassesProvider)) c.id: c};
    final list = widget.source.where(_match).toList();
    final ids = {for (final d in widget.source) ...d.authors};
    final usedClasses = {for (final d in widget.source) ...d.classes}.where(classes.containsKey).toList();
    final shown = list.take(_limit).toList();
    final groups = <(DateTime, List<JxDream>)>[];
    for (final d in shown) {
      final m = DateTime(d.at.year, d.at.month);
      if (groups.isEmpty || groups.last.$1 != m) groups.add((m, []));
      groups.last.$2.add(d);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: PrismTextField(
                controller: _q,
                hintText: tr(context, 'Search dreams', 'Buscar sueños'),
                prefixIcon: const Icon(Icons.search),
                onChanged: (v) {
                  _debounce?.cancel();
                  _debounce = Timer(
                    const Duration(milliseconds: 280),
                    () => setState(() => _query = v.trim()),
                  );
                },
              ),
            ),
            const SizedBox(width: 6),
            PrismIconButton(
              icon: _favorites ? Icons.star : Icons.star_border,
              tooltip: tr(context, 'Favorites only', 'Solo favoritos'),
              onPressed: () => setState(() => _favorites = !_favorites),
            ),
          ],
        ),
        if (s.showPills && ids.length > 1) ...[
          const SizedBox(height: 8),
          JxHeadmatePills(value: _member, ids: ids, onChanged: (v) => setState(() => _member = v)),
        ],
        if (usedClasses.length > 1) ...[
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final c in usedClasses)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: PrismChip(
                      label: '${classes[c]!.emoji} ${classes[c]!.label(es)}',
                      selected: _classes.contains(c),
                      onTap: () =>
                          setState(() => _classes.contains(c) ? _classes.remove(c) : _classes.add(c)),
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 8),
        if (list.isEmpty)
          EmptyState(
            icon: const Icon(Icons.nightlight_outlined),
            title: widget.emptyTitle ?? tr(context, 'No dreams here yet', 'Aún no hay sueños aquí'),
            subtitle: widget.source.isEmpty
                ? tr(
                    context,
                    'Even a single image or feeling is worth logging.',
                    'Incluso una imagen o sensación vale la pena.',
                  )
                : tr(context, 'Try a different search or filter.', 'Prueba otra búsqueda o filtro.'),
          ),
        for (final (m, ds) in groups) ...[
          JxMonthHeader(
            month: m,
            count: list.where((d) => d.at.year == m.year && d.at.month == m.month).length,
          ),
          for (final d in ds)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: JxDreamCard(dream: d, trash: widget.trash),
            ),
        ],
        if (list.length > shown.length)
          Center(
            child: PrismButton(
              label: tr(context, 'Show more', 'Mostrar más'),
              icon: Icons.expand_more,
              onPressed: () => setState(() => _limit += 40),
            ),
          ),
      ],
    );
  }
}

class JxDreamCard extends ConsumerWidget {
  const JxDreamCard({super.key, required this.dream, this.trash = false});
  final JxDream dream;
  final bool trash;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = dream;
    final es = jxEs(context);
    final theme = Theme.of(context);
    final t = theme.textTheme;
    final cs = theme.colorScheme;
    final s = ref.watch(jxSettingsProvider);
    final classes = {for (final c in ref.watch(jxDreamClassesProvider)) c.id: c};
    final members = ref.watch(jxMembersProvider);
    final hide = d.cw != null || s.hidePreviews || (d.isPrivate && s.blurPrivate);
    final emotions = d.allEmotions
        .take(4)
        .map((e) => jxDreamEmotions.where((x) => x.id == e).firstOrNull?.emoji ?? '')
        .join(' ');
    return PrismSurface(
      padding: const EdgeInsets.all(14),
      accentColor: d.isNightmare ? cs.error : (d.isLucid ? cs.tertiary : null),
      onTap: trash ? null : () => showJxDream(context, d.id),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  d.displayTitle(es),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              if (d.favorite) Icon(Icons.star, size: 16, color: cs.primary),
              if (d.isPrivate)
                const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.lock_outline, size: 16)),
              if (trash) ...[
                PrismIconButton(
                  icon: Icons.restore,
                  size: 32,
                  iconSize: 18,
                  tooltip: tr(context, 'Restore', 'Restaurar'),
                  onPressed: () => ref.read(jxActionsProvider).restore(d.r),
                ),
                PrismIconButton(
                  icon: Icons.delete_forever_outlined,
                  size: 32,
                  iconSize: 18,
                  tooltip: tr(context, 'Delete forever', 'Eliminar para siempre'),
                  onPressed: () async {
                    final ok = await PrismDialog.confirm(
                      context: context,
                      title: tr(context, 'Delete forever?', '¿Eliminar para siempre?'),
                      message: tr(context, 'This can’t be undone.', 'No se puede deshacer.'),
                      confirmLabel: tr(context, 'Delete', 'Eliminar'),
                      cancelLabel: tr(context, 'Cancel', 'Cancelar'),
                      destructive: true,
                    );
                    if (ok) await ref.read(jxActionsProvider).purge(d.id);
                  },
                ),
              ],
            ],
          ),
          const SizedBox(height: 2),
          Text(
            [
              jxDateLabel(context, d.at),
              if (d.nap) tr(context, 'nap', 'siesta'),
              if (d.authors.isNotEmpty) d.authors.map((x) => jxMemberName(members, x, es)).join(', '),
            ].join(' · '),
            style: t.labelSmall?.copyWith(color: cs.onSurfaceVariant),
          ),
          if (hide)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                d.cw != null ? '⚠️ ${d.cw}' : tr(context, 'Preview hidden', 'Vista previa oculta'),
                style: t.bodySmall?.copyWith(fontStyle: FontStyle.italic),
              ),
            )
          else if (d.plain.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(d.plain.trim(), maxLines: 3, overflow: TextOverflow.ellipsis, style: t.bodyMedium),
            ),
          if (d.classes.isNotEmpty || emotions.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final c in d.classes.take(4))
                  Text(
                    '${classes[c]?.emoji ?? '✳️'} ${classes[c]?.label(es) ?? c}',
                    style: t.labelSmall?.copyWith(color: cs.primary),
                  ),
                if (emotions.trim().isNotEmpty) Text(emotions, style: t.labelMedium),
                if (d.scenes.isNotEmpty)
                  Text(
                    tr(context, '${d.scenes.length} scenes', '${d.scenes.length} escenas'),
                    style: t.labelSmall,
                  ),
                if (d.media.isNotEmpty) Icon(Icons.image_outlined, size: 14, color: cs.onSurfaceVariant),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// ── Pages ────────────────────────────────────────────────────────────────────

/// Renders one Dreams-tab page other than home and settings.
class JxDreamPageView extends ConsumerWidget {
  const JxDreamPageView({super.key, required this.page});
  final String page;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dreams = ref.watch(jxDreamsProvider);
    switch (page) {
      case 'diary':
        return JxDreamBrowser(source: dreams);
      case 'calendar':
        return JxCalendar(
          entries: [for (final d in dreams) JxEntry(d.r)],
          onTapEntry: (e) => showJxDream(context, e.id),
          onNewForDay: (day) => showJxDreamEditor(context, date: DateTime(day.year, day.month, day.day, 7)),
        );
      case 'patterns':
      case 'insights':
        return JxDreamInsightsPage(dreams: dreams);
      case 'recurring':
        return const JxDreamLibraryPage(kind: JxKind.dreamRecurring);
      case 'symbols':
        return const JxDreamLibraryPage(kind: JxKind.dreamSymbol);
      case 'people':
        return const JxDreamLibraryPage(kind: JxKind.dreamPerson);
      case 'places':
        return const JxDreamLibraryPage(kind: JxKind.dreamPlace);
      case 'themes':
        return JxDreamThemesPage(dreams: dreams);
      case 'collections':
        return const JxCollectionsPage(kind: JxKind.dreamCollection);
      case 'atlas':
        return JxDreamAtlas(dreams: dreams);
      case 'prompts':
        return const JxDreamPromptsPage();
      case 'deleted':
        return JxDreamBrowser(
          source: ref.watch(jxDeletedDreamsProvider),
          trash: true,
          emptyTitle: tr(context, 'Nothing recently deleted', 'Nada eliminado recientemente'),
        );
      case 'archived':
        return JxDreamBrowser(
          source: ref.watch(jxAllDreamsProvider).where((d) => d.archived && !d.deleted && !d.draft).toList(),
          emptyTitle: tr(context, 'No archived dreams', 'No hay sueños archivados'),
        );
    }
    return const SizedBox.shrink();
  }
}

/// Dreams that reference [id] for a library [kind].
List<JxDream> jxDreamsFor(String kind, String id, List<JxDream> all) => [
  for (final d in all)
    if (switch (kind) {
      JxKind.dreamSymbol => d.symbolRefs.contains(id),
      JxKind.dreamPerson => d.personRefs.contains(id),
      JxKind.dreamPlace => d.placeRefs.contains(id) || d.scenes.any((s) => s.place == id),
      JxKind.dreamRecurring => d.recurringRefs.contains(id),
      JxKind.dreamCollection => d.collections.contains(id),
      JxKind.dreamClass => d.classes.contains(id),
      _ => false,
    })
      d,
];

List<JxOption> _categoriesFor(String kind) => switch (kind) {
  JxKind.dreamSymbol => jxSymbolCategories,
  JxKind.dreamPerson => jxPersonRoles,
  JxKind.dreamPlace => jxPlaceTypes,
  _ => const [],
};

class JxDreamLibraryPage extends ConsumerStatefulWidget {
  const JxDreamLibraryPage({super.key, required this.kind});
  final String kind;
  @override
  ConsumerState<JxDreamLibraryPage> createState() => _JxDreamLibraryPageState();
}

class _JxDreamLibraryPageState extends ConsumerState<JxDreamLibraryPage> {
  String _q = '';
  String? _cat;
  bool _archived = false;

  String _title(BuildContext c) => switch (widget.kind) {
    JxKind.dreamSymbol => tr(c, 'Symbol library', 'Biblioteca de símbolos'),
    JxKind.dreamPerson => tr(c, 'Dream people', 'Personas de sueños'),
    JxKind.dreamPlace => tr(c, 'Dream places', 'Lugares de sueños'),
    _ => tr(c, 'Recurring dreams', 'Sueños recurrentes'),
  };

  String _about(BuildContext c) => switch (widget.kind) {
    JxKind.dreamSymbol => tr(
      c,
      'What a symbol means is up to you. Prism only counts where it appears.',
      'El significado de un símbolo es tuyo. Prism solo cuenta dónde aparece.',
    ),
    JxKind.dreamPerson => tr(
      c,
      'People from dreams stay here — they are never added as headmates.',
      'Las personas de los sueños se quedan aquí; nunca se añaden como integrantes.',
    ),
    JxKind.dreamPlace => tr(
      c,
      'Dream places are separate from your real-world Locations.',
      'Los lugares de sueños son distintos de tus Lugares reales.',
    ),
    _ => tr(c, 'A profile for a dream that keeps coming back.', 'Un perfil para un sueño que vuelve.'),
  };

  @override
  Widget build(BuildContext context) {
    final es = jxEs(context);
    final t = Theme.of(context).textTheme;
    final cats = _categoriesFor(widget.kind);
    final dreams = ref.watch(jxDreamsProvider);
    final all = ref.watch(jxItemsProvider(widget.kind));
    final items =
        all.where((i) {
          if (i.archived != _archived) return false;
          if (_cat != null && i.category != _cat) return false;
          if (_q.isEmpty) return true;
          final hay = '${i.name} ${i.aliases.join(' ')} ${i.notes}'.toLowerCase();
          return hay.contains(_q.toLowerCase());
        }).toList()..sort((a, b) {
          if (a.favorite != b.favorite) return a.favorite ? -1 : 1;
          return jxDreamsFor(
            widget.kind,
            b.id,
            dreams,
          ).length.compareTo(jxDreamsFor(widget.kind, a.id, dreams).length);
        });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(_title(context), style: t.titleLarge),
        const SizedBox(height: 2),
        Text(_about(context), style: t.bodySmall),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: PrismTextField(
                hintText: tr(context, 'Search', 'Buscar'),
                prefixIcon: const Icon(Icons.search),
                onChanged: (v) => setState(() => _q = v.trim()),
              ),
            ),
            const SizedBox(width: 8),
            PrismButton(
              label: tr(context, 'New', 'Nuevo'),
              icon: Icons.add,
              tone: PrismButtonTone.filled,
              onPressed: () => jxEditDreamItem(context, ref, widget.kind),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            if (cats.isNotEmpty) ...[
              PrismChip(
                label: tr(context, 'All', 'Todo'),
                selected: _cat == null,
                onTap: () => setState(() => _cat = null),
              ),
              for (final c in cats)
                if (all.any((i) => i.category == c.id))
                  PrismChip(
                    label: '${c.emoji} ${c.label(es)}',
                    selected: _cat == c.id,
                    onTap: () => setState(() => _cat = _cat == c.id ? null : c.id),
                  ),
            ],
            if (all.any((i) => i.archived))
              PrismChip(
                label: tr(context, 'Archived', 'Archivados'),
                selected: _archived,
                onTap: () => setState(() => _archived = !_archived),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (items.isEmpty)
          EmptyState(
            icon: Text(jxKindEmoji(widget.kind), style: const TextStyle(fontSize: 32)),
            title: tr(context, 'Nothing here yet', 'Aún no hay nada aquí'),
            subtitle: tr(
              context,
              'Add one here or while logging a dream.',
              'Añade uno aquí o al registrar un sueño.',
            ),
          ),
        for (final i in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: PrismSurface(
              padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
              onTap: () => showJxDreamItem(context, widget.kind, i.id),
              child: Row(
                children: [
                  Text(i.emoji ?? jxKindEmoji(widget.kind), style: const TextStyle(fontSize: 26)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(i.name, style: t.titleSmall),
                        Text(
                          [
                            tr(
                              context,
                              '${jxDreamsFor(widget.kind, i.id, dreams).length} dreams',
                              '${jxDreamsFor(widget.kind, i.id, dreams).length} sueños',
                            ),
                            if (i.category != null && cats.isNotEmpty) jxLabel(cats, i.category!, es),
                            if (i.aliases.isNotEmpty) i.aliases.join(', '),
                          ].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.labelSmall,
                        ),
                      ],
                    ),
                  ),
                  if (i.favorite) const Icon(Icons.star, size: 16),
                  if (i.isPrivate)
                    const Padding(
                      padding: EdgeInsets.only(left: 4),
                      child: Icon(Icons.lock_outline, size: 16),
                    ),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Create or edit a symbol, person, place or recurring profile.
Future<String?> jxEditDreamItem(BuildContext context, WidgetRef ref, String kind, {JxItem? editing}) async {
  final name = TextEditingController(text: editing?.name ?? '');
  final emoji = TextEditingController(text: editing?.emoji ?? jxKindEmoji(kind));
  final notes = TextEditingController(text: editing?.notes ?? '');
  final aliases = TextEditingController(text: editing?.aliases.join(', ') ?? '');
  final extra = TextEditingController(text: editing?.str('extra') ?? '');
  var cat = editing?.category;
  var private = editing?.isPrivate ?? false;
  var fav = editing?.favorite ?? false;
  final cats = _categoriesFor(kind);
  final extraLabel = switch (kind) {
    JxKind.dreamPerson => tr(context, 'How they usually appear', 'Cómo suelen aparecer'),
    JxKind.dreamPlace => tr(context, 'What it looks like', 'Cómo es'),
    JxKind.dreamRecurring => tr(context, 'What usually happens', 'Qué suele pasar'),
    _ => tr(context, 'Where it shows up', 'Dónde aparece'),
  };
  final ok = await PrismSheet.show<bool>(
    context: context,
    title: editing == null ? tr(context, 'New', 'Nuevo') : tr(context, 'Edit', 'Editar'),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SizedBox(
                width: 64,
                child: PrismTextField(controller: emoji, textAlign: TextAlign.center),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: PrismTextField(
                  controller: name,
                  autofocus: editing == null,
                  labelText: tr(ctx, 'Name', 'Nombre'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (cats.isNotEmpty) ...[
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final c in cats)
                  PrismChip(
                    label: '${c.emoji} ${c.label(jxEs(ctx))}',
                    selected: cat == c.id,
                    onTap: () => set(() => cat = cat == c.id ? null : c.id),
                  ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          PrismTextField(
            controller: aliases,
            labelText: tr(ctx, 'Other names (commas)', 'Otros nombres (comas)'),
          ),
          const SizedBox(height: 8),
          PrismTextField(controller: extra, labelText: extraLabel, minLines: 1, maxLines: 4),
          const SizedBox(height: 8),
          PrismTextField(
            controller: notes,
            labelText: tr(ctx, 'My notes', 'Mis notas'),
            minLines: 2,
            maxLines: 6,
          ),
          PrismSwitchRow(
            title: tr(ctx, 'Favorite', 'Favorito'),
            value: fav,
            onChanged: (v) => set(() => fav = v),
          ),
          PrismSwitchRow(
            title: tr(ctx, 'Private', 'Privado'),
            value: private,
            onChanged: (v) => set(() => private = v),
          ),
          const SizedBox(height: 8),
          PrismButton(
            label: tr(ctx, 'Save', 'Guardar'),
            tone: PrismButtonTone.filled,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    ),
  );
  String? id = editing?.id;
  if (ok == true && name.text.trim().isNotEmpty) {
    final a = ref.read(jxActionsProvider);
    final fields = <String, Object?>{
      'emoji': emoji.text.trim().isEmpty ? null : emoji.text.trim(),
      'cat': cat,
      'aliases': aliases.text.split(',').map((x) => x.trim()).where((x) => x.isNotEmpty).toList(),
      'extra': extra.text.trim().isEmpty ? null : extra.text.trim(),
      'fav': fav ? true : null,
    };
    if ((fields['aliases']! as List).isEmpty) fields['aliases'] = null;
    if (editing == null) {
      id = (await a.createItem(
        kind,
        name.text.trim(),
        notes: notes.text.trim(),
        fields: fields,
        isPrivate: private,
      )).id;
    } else {
      await a.save(
        editing.r
            .copyWith(title: name.text.trim(), body: notes.text.trim(), isPrivate: private)
            .withFields(fields),
      );
    }
  }
  for (final c in [name, emoji, notes, aliases, extra]) {
    c.dispose();
  }
  return id;
}

Future<void> showJxDreamItem(BuildContext context, String kind, String id) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _DreamItemPage(kind: kind, id: id, scroll: scroll),
);

class _DreamItemPage extends ConsumerWidget {
  const _DreamItemPage({required this.kind, required this.id, this.scroll});
  final String kind;
  final String id;
  final ScrollController? scroll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final es = jxEs(context);
    final t = Theme.of(context).textTheme;
    final i = ref.watch(jxItemsProvider(kind)).where((x) => x.id == id).firstOrNull;
    if (i == null) return const SizedBox.shrink();
    final dreams = jxDreamsFor(kind, id, ref.watch(jxDreamsProvider));
    final cats = _categoriesFor(kind);
    final sorted = [...dreams]..sort((a, b) => a.at.compareTo(b.at));
    // Co-occurrence with other symbols, people and places — counts only.
    final co = <String, int>{};
    for (final d in dreams) {
      for (final r in [...d.symbolRefs, ...d.personRefs, ...d.placeRefs]) {
        if (r != id) co.update(r, (v) => v + 1, ifAbsent: () => 1);
      }
    }
    final names = {
      for (final k in [JxKind.dreamSymbol, JxKind.dreamPerson, JxKind.dreamPlace])
        for (final x in ref.watch(jxItemsProvider(k))) x.id: '${x.emoji ?? jxKindEmoji(k)} ${x.name}',
    };
    final emotions = <String, int>{};
    for (final d in dreams) {
      for (final e in d.allEmotions) {
        emotions.update(e, (v) => v + 1, ifAbsent: () => 1);
      }
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
          child: Row(
            children: [
              PrismIconButton(
                icon: Icons.close,
                tooltip: tr(context, 'Close', 'Cerrar'),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
              const Spacer(),
              PrismIconButton(
                icon: Icons.edit_outlined,
                tooltip: tr(context, 'Edit', 'Editar'),
                onPressed: () => jxEditDreamItem(context, ref, kind, editing: i),
              ),
              PrismPopupMenu<String>(
                icon: Icons.more_vert,
                items: [
                  PrismMenuItem(
                    value: 'archive',
                    label: i.archived
                        ? tr(context, 'Unarchive', 'Desarchivar')
                        : tr(context, 'Archive', 'Archivar'),
                    icon: Icons.archive_outlined,
                  ),
                  PrismMenuItem(
                    value: 'delete',
                    label: tr(context, 'Delete', 'Eliminar'),
                    icon: Icons.delete_outline,
                    destructive: true,
                  ),
                ],
                onSelected: (v) async {
                  final a = ref.read(jxActionsProvider);
                  if (v == 'archive') {
                    await a.save(i.r.withFields({'archived': i.archived ? null : true}));
                  } else {
                    final ok = await PrismDialog.confirm(
                      context: context,
                      title: tr(context, 'Delete “${i.name}”?', '¿Eliminar “${i.name}”?'),
                      message: tr(
                        context,
                        'Dreams stay; only this link is removed from them.',
                        'Los sueños se quedan; solo se quita este vínculo.',
                      ),
                      confirmLabel: tr(context, 'Delete', 'Eliminar'),
                      cancelLabel: tr(context, 'Cancel', 'Cancelar'),
                      destructive: true,
                    );
                    if (ok) {
                      await a.deleteItem(kind, id);
                      if (context.mounted) unawaited(Navigator.of(context).maybePop());
                    }
                  }
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              Row(
                children: [
                  Text(i.emoji ?? jxKindEmoji(kind), style: const TextStyle(fontSize: 40)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(i.name, style: t.headlineSmall),
                        if (i.category != null && cats.isNotEmpty)
                          Text(jxLabel(cats, i.category!, es), style: t.labelMedium),
                        if (i.aliases.isNotEmpty) Text(i.aliases.join(', '), style: t.labelSmall),
                      ],
                    ),
                  ),
                ],
              ),
              if (i.str('extra') != null) ...[
                const SizedBox(height: 12),
                Text(i.str('extra')!, style: t.bodyMedium),
              ],
              if (i.notes.isNotEmpty) ...[
                JxSectionTitle(tr(context, 'My notes', 'Mis notas')),
                Text(i.notes, style: t.bodyMedium),
              ],
              const SizedBox(height: 12),
              JxStatRow(
                tiles: [
                  JxStatTile(label: tr(context, 'Dreams', 'Sueños'), value: '${dreams.length}'),
                  if (sorted.isNotEmpty)
                    JxStatTile(
                      label: tr(context, 'First', 'Primero'),
                      value: DateFormat.yMMMd().format(sorted.first.at),
                    ),
                  if (sorted.isNotEmpty)
                    JxStatTile(
                      label: tr(context, 'Latest', 'Último'),
                      value: DateFormat.yMMMd().format(sorted.last.at),
                    ),
                ],
              ),
              if (emotions.isNotEmpty) ...[
                JxSectionTitle(tr(context, 'Feelings in these dreams', 'Sensaciones en estos sueños')),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final e in jxTop(emotions, 8))
                      PrismChip(
                        label:
                            '${jxDreamEmotions.where((x) => x.id == e.key).firstOrNull?.emoji ?? ''} ${jxLabel(jxDreamEmotions, e.key, es)} ${e.value}',
                        selected: false,
                        onTap: () {},
                      ),
                  ],
                ),
              ],
              if (co.isNotEmpty) ...[
                JxSectionTitle(tr(context, 'Often appears with', 'Suele aparecer con')),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final e in jxTop(co, 10))
                      if (names[e.key] != null)
                        PrismChip(label: '${names[e.key]} ${e.value}', selected: false, onTap: () {}),
                  ],
                ),
              ],
              JxSectionTitle(tr(context, 'Dreams', 'Sueños')),
              if (dreams.isEmpty)
                Text(
                  tr(context, 'Not linked to any dream yet.', 'Aún no está vinculado a ningún sueño.'),
                  style: t.bodySmall,
                ),
              for (final d in dreams)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: JxDreamCard(dream: d),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class JxDreamThemesPage extends StatelessWidget {
  const JxDreamThemesPage({super.key, required this.dreams});
  final List<JxDream> dreams;

  @override
  Widget build(BuildContext context) {
    final counts = <String, int>{};
    final display = <String, String>{};
    for (final d in dreams) {
      for (final th in d.themes) {
        final k = th.toLowerCase();
        display.putIfAbsent(k, () => th);
        counts.update(k, (v) => v + 1, ifAbsent: () => 1);
      }
    }
    final t = Theme.of(context).textTheme;
    final sorted = counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(tr(context, 'Themes', 'Temas'), style: t.titleLarge),
        Text(
          tr(context, 'Themes you’ve added to dreams.', 'Temas que has añadido a tus sueños.'),
          style: t.bodySmall,
        ),
        const SizedBox(height: 10),
        if (sorted.isEmpty)
          EmptyState(
            icon: const Icon(Icons.style_outlined),
            title: tr(context, 'No themes yet', 'Aún no hay temas'),
            subtitle: tr(
              context,
              'Add themes in the dream editor under Symbols, people & places.',
              'Añade temas en el editor, en Símbolos, personas y lugares.',
            ),
          ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final e in sorted)
              PrismChip(
                label: '${display[e.key]} · ${e.value}',
                selected: false,
                onTap: () => PrismSheet.showFullScreen<void>(
                  context: context,
                  builder: (ctx, scroll) => ListView(
                    controller: scroll,
                    padding: const EdgeInsets.all(16),
                    children: [
                      Text(display[e.key]!, style: Theme.of(ctx).textTheme.headlineSmall),
                      const SizedBox(height: 10),
                      for (final d in dreams.where((d) => d.themes.any((x) => x.toLowerCase() == e.key)))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: JxDreamCard(dream: d),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Dream places grouped by type, with how often each appears.
class JxDreamAtlas extends ConsumerWidget {
  const JxDreamAtlas({super.key, required this.dreams});
  final List<JxDream> dreams;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final es = jxEs(context);
    final t = Theme.of(context).textTheme;
    final places = ref.watch(jxItemsProvider(JxKind.dreamPlace)).where((p) => !p.archived).toList();
    final groups = <String, List<JxItem>>{};
    for (final p in places) {
      groups.putIfAbsent(p.category ?? 'other', () => []).add(p);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(tr(context, 'Dream Atlas', 'Atlas de sueños'), style: t.titleLarge),
        Text(
          tr(
            context,
            'The places your dreams return to. Separate from real Locations.',
            'Los lugares a los que vuelven tus sueños. Distinto de Lugares reales.',
          ),
          style: t.bodySmall,
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: PrismButton(
            label: tr(context, 'Add place', 'Añadir lugar'),
            icon: Icons.add_location_alt_outlined,
            onPressed: () => jxEditDreamItem(context, ref, JxKind.dreamPlace),
          ),
        ),
        if (places.isEmpty)
          EmptyState(
            icon: const Icon(Icons.public),
            title: tr(context, 'Your atlas is empty', 'Tu atlas está vacío'),
            subtitle: tr(
              context,
              'Places you add to dreams or scenes appear here.',
              'Los lugares que añadas a sueños o escenas aparecen aquí.',
            ),
          ),
        for (final type in jxPlaceTypes)
          if (groups[type.id] != null) ...[
            JxSectionTitle('${type.emoji} ${type.label(es)}'),
            LayoutBuilder(
              builder: (context, c) {
                final cols = math.max(2, (c.maxWidth / 200).floor());
                final w = (c.maxWidth - (cols - 1) * 10) / cols;
                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final p in groups[type.id]!)
                      SizedBox(
                        width: w,
                        child: PrismSurface(
                          padding: const EdgeInsets.all(12),
                          onTap: () => showJxDreamItem(context, JxKind.dreamPlace, p.id),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(p.emoji ?? '📍', style: const TextStyle(fontSize: 28)),
                              const SizedBox(height: 4),
                              Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.titleSmall),
                              Text(
                                tr(
                                  context,
                                  '${jxDreamsFor(JxKind.dreamPlace, p.id, dreams).length} dreams',
                                  '${jxDreamsFor(JxKind.dreamPlace, p.id, dreams).length} sueños',
                                ),
                                style: t.labelSmall,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
      ],
    );
  }
}

class JxDreamInsightsPage extends ConsumerWidget {
  const JxDreamInsightsPage({super.key, required this.dreams});
  final List<JxDream> dreams;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final es = jxEs(context);
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final s = ref.watch(jxSettingsProvider);
    if (dreams.isEmpty) {
      return EmptyState(
        icon: const Icon(Icons.insights_outlined),
        title: tr(context, 'No patterns yet', 'Aún no hay patrones'),
        subtitle: tr(
          context,
          'Patterns show up once you’ve logged a few dreams.',
          'Los patrones aparecen después de registrar algunos sueños.',
        ),
      );
    }
    final i = JxDreamInsights.of(dreams);
    final classes = {for (final c in ref.watch(jxDreamClassesProvider)) c.id: c};
    final names = {
      for (final k in [JxKind.dreamSymbol, JxKind.dreamPerson, JxKind.dreamPlace])
        for (final x in ref.watch(jxItemsProvider(k))) x.id: '${x.emoji ?? jxKindEmoji(k)} ${x.name}',
    };
    Widget bars(String title, Map<String, int> m, String Function(String) label) {
      final top = jxTop(m, 8);
      if (top.isEmpty) return const SizedBox.shrink();
      final max = top.first.value;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          JxSectionTitle(title),
          PrismSurface(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                for (final e in top)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 130,
                          child: Text(
                            label(e.key),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.bodySmall,
                          ),
                        ),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: e.value / max,
                              minHeight: 8,
                              backgroundColor: cs.surfaceContainerHighest,
                              color: cs.primary,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 34,
                          child: Text('${e.value}', textAlign: TextAlign.end, style: t.labelSmall),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      );
    }

    // Dreams per month for the last 12 months.
    final now = DateTime.now();
    final months = [for (var k = 11; k >= 0; k--) DateTime(now.year, now.month - k)];
    final perMonth = {
      for (final m in months) m: dreams.where((d) => d.at.year == m.year && d.at.month == m.month).length,
    };
    final maxMonth = perMonth.values.fold(1, math.max);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(tr(context, 'Patterns', 'Patrones'), style: t.titleLarge),
        Text(
          tr(
            context,
            'Counts from what you’ve logged. No interpretations.',
            'Cuentas de lo que registraste. Sin interpretaciones.',
          ),
          style: t.bodySmall,
        ),
        const SizedBox(height: 10),
        JxStatRow(
          tiles: [
            JxStatTile(label: tr(context, 'Dreams', 'Sueños'), value: '${i.total}'),
            JxStatTile(label: tr(context, 'Lucid', 'Lúcidos'), value: '${i.lucid}'),
            JxStatTile(label: tr(context, 'Nightmares', 'Pesadillas'), value: '${i.nightmares}'),
            JxStatTile(label: tr(context, 'Recurring', 'Recurrentes'), value: '${i.recurring}'),
          ],
        ),
        JxSectionTitle(tr(context, 'Last 12 months', 'Últimos 12 meses')),
        PrismSurface(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
          child: SizedBox(
            height: 120,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final m in months)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text('${perMonth[m]}', style: t.labelSmall),
                          const SizedBox(height: 2),
                          Container(
                            height: 70 * perMonth[m]! / maxMonth + 2,
                            decoration: BoxDecoration(
                              color: cs.primary.withValues(alpha: 0.7),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            DateFormat.MMM(
                              Localizations.localeOf(context).toLanguageTag(),
                            ).format(m).substring(0, 1),
                            style: t.labelSmall,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        bars(
          tr(context, 'Classifications', 'Clasificaciones'),
          i.classes,
          (k) => '${classes[k]?.emoji ?? ''} ${classes[k]?.label(es) ?? k}',
        ),
        bars(
          tr(context, 'Emotions', 'Emociones'),
          i.emotions,
          (k) =>
              '${jxDreamEmotions.where((x) => x.id == k).firstOrNull?.emoji ?? ''} ${jxLabel(jxDreamEmotions, k, es)}',
        ),
        bars(tr(context, 'Symbols', 'Símbolos'), i.symbols, (k) => names[k] ?? k),
        bars(tr(context, 'People', 'Personas'), i.people, (k) => names[k] ?? k),
        bars(tr(context, 'Places', 'Lugares'), i.places, (k) => names[k] ?? k),
        bars(tr(context, 'Themes', 'Temas'), i.themes, (k) => k),
        if (i.avgChars.isNotEmpty) ...[
          JxSectionTitle(tr(context, 'Average characteristics', 'Características promedio')),
          PrismSurface(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                for (final e in i.avgChars.entries)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            s.charLabels[e.key] ?? jxLabel(jxDreamCharacteristics, e.key, es),
                            style: t.bodySmall,
                          ),
                        ),
                        Text('${e.value.toStringAsFixed(1)} / ${s.charMax}', style: t.labelMedium),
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

class JxDreamPromptsPage extends ConsumerStatefulWidget {
  const JxDreamPromptsPage({super.key});
  @override
  ConsumerState<JxDreamPromptsPage> createState() => _JxDreamPromptsPageState();
}

class _JxDreamPromptsPageState extends ConsumerState<JxDreamPromptsPage> {
  int _seed = DateTime.now().day;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final s = ref.watch(jxSettingsProvider);
    final prompts = ref
        .watch(jxPromptsProvider)
        .where((p) => p.category == 'dreams' && !s.hiddenPrompts.contains(p.id))
        .toList();
    if (prompts.isEmpty) {
      return EmptyState(
        icon: const Icon(Icons.lightbulb_outline),
        title: tr(context, 'No dream prompts', 'No hay consignas de sueños'),
        subtitle: '',
      );
    }
    final pick = prompts[_seed % prompts.length];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(tr(context, 'Dream prompts', 'Consignas de sueños'), style: t.titleLarge),
        Text(
          tr(
            context,
            'Use one if it helps. You never have to answer.',
            'Úsala si te ayuda. Nunca tienes que responder.',
          ),
          style: t.bodySmall,
        ),
        const SizedBox(height: 10),
        PrismSurface(
          padding: const EdgeInsets.all(16),
          tone: PrismSurfaceTone.strong,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(pick.text, style: t.titleMedium),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: [
                  PrismButton(
                    label: tr(context, 'Write about this', 'Escribir sobre esto'),
                    tone: PrismButtonTone.filled,
                    icon: Icons.edit_outlined,
                    onPressed: () async {
                      await ref.read(jxActionsProvider).usePrompt(pick.id);
                      if (context.mounted) await showJxDreamEditor(context, prompt: pick.text);
                    },
                  ),
                  PrismButton(
                    label: tr(context, 'Another', 'Otra'),
                    icon: Icons.casino_outlined,
                    onPressed: () => setState(() => _seed = math.Random().nextInt(1 << 20)),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        for (final p in prompts)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: PrismSurface(
              padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
              onTap: () async {
                await ref.read(jxActionsProvider).usePrompt(p.id);
                if (context.mounted) await showJxDreamEditor(context, prompt: p.text);
              },
              child: Row(
                children: [
                  Expanded(child: Text(p.text, style: t.bodyMedium)),
                  PrismIconButton(
                    icon: s.favoritePrompts.contains(p.id) ? Icons.bookmark : Icons.bookmark_border,
                    size: 34,
                    iconSize: 18,
                    tooltip: tr(context, 'Save', 'Guardar'),
                    onPressed: () => ref.read(jxActionsProvider).toggleFavoritePrompt(p.id),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Export all dreams (used from settings and the Dreams menu).
Future<void> jxExportDreams(BuildContext context, WidgetRef ref) =>
    jxShareEntries(context, ref, const [], dreams: ref.read(jxDreamsProvider), includeLibrary: true);
