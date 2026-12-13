// The Journal screen: four tabs (Journal, Dreams, Prompts, Reflections), a
// sidebar on wide screens and a page menu sheet on phones.
import 'dart:async';

import 'package:prism_plurality/features/health/hub/health_lock.dart';
import 'package:prism_plurality/features/journal/jx/jx_data.dart';
import 'package:prism_plurality/features/journal/jx/jx_dream_editor.dart';
import 'package:prism_plurality/features/journal/jx/jx_dreams.dart';
import 'package:prism_plurality/features/journal/jx/jx_editor.dart';
import 'package:prism_plurality/features/journal/jx/jx_journal.dart';
import 'package:prism_plurality/features/journal/jx/jx_library.dart';
import 'package:prism_plurality/features/journal/jx/jx_prompts.dart';
import 'package:prism_plurality/features/journal/jx/jx_settings.dart';
import 'package:prism_plurality/features/journal/jx/jx_widgets.dart';
import 'package:prism_plurality/features/settings/views/feature_data_screen.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

const jxTabs = <JxAction>[
  JxAction('journal', 'Journal', 'Diario', Icons.menu_book_outlined),
  JxAction('dreams', 'Dreams', 'Sueños', Icons.nightlight_outlined),
  JxAction('prompts', 'Prompts', 'Consignas', Icons.lightbulb_outline),
  JxAction('reflections', 'Reflections', 'Reflexiones', Icons.self_improvement),
];

class JxScreen extends ConsumerStatefulWidget {
  const JxScreen({
    super.key,
    this.showBackButton = false,
    this.initialTab = 'journal',
    this.initialPage,
    this.embedded = false,
  });
  final bool showBackButton;
  final String initialTab;

  /// A page inside the Journal or Dreams tab to open first.
  final String? initialPage;

  /// When true only the body is built (for hosting inside another page).
  final bool embedded;

  @override
  ConsumerState<JxScreen> createState() => _JxScreenState();
}

class _JxScreenState extends ConsumerState<JxScreen> {
  late String _tab = widget.initialTab;
  late final _page = <String, String>{
    'journal': widget.initialTab == 'journal' ? (widget.initialPage ?? 'home') : 'home',
    'dreams': widget.initialTab == 'dreams' ? (widget.initialPage ?? 'home') : 'home',
  };
  bool _unlocked = false;
  // The page scaffold's own scroll controller (set while the list is built).
  // The list uses it so content scrolls under the fading top bar.
  ScrollController? _scroll;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(ref.read(jxActionsProvider).purgeExpired());
    });
  }

  void _goTab(String t) {
    setState(() => _tab = t);
    _top();
  }

  void _goPage(String p) {
    final tab = _tab == 'dreams' ? 'dreams' : 'journal';
    setState(() {
      _tab = tab;
      _page[tab] = p;
    });
    _top();
  }

  // Back to the very top: the page sits in a NestedScrollView (pinned top
  // bar), so both the outer header scroll and the inner list are reset,
  // now and again once the new tab has laid out.
  void _top() {
    void reset() {
      final ctx = _bodyContext;
      final ns = ctx != null && ctx.mounted ? ctx.findAncestorStateOfType<NestedScrollViewState>() : null;
      if (ns != null) {
        if (ns.innerController.hasClients) ns.innerController.jumpTo(0);
        if (ns.outerController.hasClients) ns.outerController.jumpTo(0);
      }
      final c = _scroll;
      if (c != null && c.hasClients) c.jumpTo(0);
    }

    reset();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) reset();
    });
  }

  // A context inside the body, to find the page's NestedScrollView.
  BuildContext? _bodyContext;

  // Keeps the tab/page fade-in alive when the layout around it changes
  // (Dreams' low-light layer, the wide sidebar), so every switch animates.
  final _switcherKey = GlobalKey();

  List<JxAction> get _pages => _tab == 'dreams'
      ? [
          const JxAction('home', 'Dreams', 'Sueños', Icons.home_outlined),
          ...jxDreamPages,
          const JxAction('archived', 'Archived', 'Archivados', Icons.archive_outlined),
          const JxAction('deleted', 'Recently Deleted', 'Eliminados', Icons.delete_outline),
        ]
      : jxJournalPages;

  String get _current => _page[_tab == 'dreams' ? 'dreams' : 'journal'] ?? 'home';

  Widget _sidebar(BuildContext context, {VoidCallback? after}) {
    final es = jxEs(context);
    final cs = Theme.of(context).colorScheme;
    final inSub = _tab == 'journal' || _tab == 'dreams';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final p in _pages)
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: PrismSurface(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              tone: inSub && _current == p.id ? PrismSurfaceTone.strong : PrismSurfaceTone.subtle,
              accentColor: inSub && _current == p.id ? cs.primary : null,
              semanticLabel: p.label(es),
              onTap: () {
                _goPage(p.id);
                after?.call();
              },
              child: Row(
                children: [
                  Icon(p.icon, size: 20, color: inSub && _current == p.id ? cs.primary : cs.onSurfaceVariant),
                  const SizedBox(width: 10),
                  Expanded(child: Text(p.label(es), maxLines: 1, overflow: TextOverflow.ellipsis)),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _openMenu() => PrismSheet.show<void>(
    context: context,
    title: _tab == 'dreams' ? tr(context, 'Dreams', 'Sueños') : tr(context, 'Journal', 'Diario'),
    builder: (ctx) => _sidebar(ctx, after: () => Navigator.of(ctx).pop()),
  );

  Widget _tabs(BuildContext context) {
    final es = jxEs(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final t in jxTabs)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: JxTabPill(icon: t.icon, label: t.label(es), selected: _tab == t.id, onTap: () => _goTab(t.id)),
            ),
        ],
      ),
    );
  }

  Widget _content(BuildContext context) {
    switch (_tab) {
      case 'prompts':
        return JxPromptsTab(onDreamPrompt: (ctx, p) async => showJxDreamEditor(ctx, prompt: p.text));
      case 'reflections':
        return const JxReflectionsTab(openDream: showJxDream);
      case 'dreams':
        final p = _current;
        return switch (p) {
          'home' => JxDreamsHome(goPage: _goPage),
          'settings' => JxSettingsPage(goPage: _goPage, dreams: true),
          'banner' => const JxBannerStudio(tab: 'dreams'),
          'io' || 'templates' => JxEntriesPage(page: p, goPage: _goPage),
          _ => JxDreamPageView(page: p),
        };
      default:
        final p = _current;
        return switch (p) {
          'home' => JxJournalHome(goTab: _goTab, goPage: _goPage),
          'settings' => JxSettingsPage(goPage: _goPage),
          'banner' => const JxBannerStudio(tab: 'journal'),
          _ => JxEntriesPage(page: p, goPage: _goPage),
        };
    }
  }

  Widget _body(BuildContext context, {required bool wide}) {
    final es = jxEs(context);
    final sub = (_tab == 'journal' || _tab == 'dreams') && _current != 'home';
    final pageLabel = [
      ..._pages,
      const JxAction('banner', 'Banner', 'Banner', Icons.wallpaper_outlined),
    ].where((p) => p.id == _current).firstOrNull?.label(es);
    Widget content = Builder(
      builder: (context) {
        _scroll = PrimaryScrollController.maybeOf(context);
        _bodyContext = context;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          children: [
            _tabs(context),
            const SizedBox(height: 12),
            // Fades in when the tab or page changes, like other pages.
            SectionSwitcher(
              key: _switcherKey,
              id: '$_tab/$_current',
              child: KeyedSubtree(
                key: ValueKey('$_tab/$_current'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (sub)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          children: [
                            PrismButton(
                              label: _tab == 'dreams' ? tr(context, 'Dreams', 'Sueños') : tr(context, 'Journal', 'Diario'),
                              icon: Icons.arrow_back,
                              density: PrismControlDensity.compact,
                              onPressed: () => _goPage('home'),
                            ),
                            const SizedBox(width: 10),
                            if (pageLabel != null)
                              Expanded(child: Text(pageLabel, style: Theme.of(context).textTheme.titleMedium)),
                          ],
                        ),
                      ),
                    _content(context),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
    if (_tab == 'dreams') content = JxLowLight(child: content);
    final clamped = Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: PrismTokens.contentMaxWidth),
        child: content,
      ),
    );
    if (!wide || _tab == 'prompts' || _tab == 'reflections') return clamped;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 240,
          child: ListView(
            primary: false,
            padding: const EdgeInsets.fromLTRB(12, 8, 4, 24),
            children: [_sidebar(context)],
          ),
        ),
        Expanded(child: clamped),
      ],
    );
  }

  Future<void> _new() async {
    if (_tab == 'dreams') {
      await showJxDreamEditor(context);
    } else {
      await showJxEditor(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(jxSettingsProvider);
    if (s.lock && !_unlocked) {
      final gate = HealthLockGate(onUnlocked: () => setState(() => _unlocked = true), showBack: widget.showBackButton);
      return widget.embedded ? gate : PrismPageScaffold(bodyPadding: EdgeInsets.zero, body: gate);
    }
    return LayoutBuilder(
      builder: (context, c) {
        final wide = c.maxWidth >= 900;
        final body = _body(context, wide: wide);
        if (widget.embedded) return body;
        final journalish = _tab == 'journal' || _tab == 'dreams';
        return PrismPageScaffold(
          topBar: PrismTopBar(
            title: tr(context, 'Journal', 'Diario'),
            showBackButton: widget.showBackButton,
            actions: [
              if (journalish && !wide)
                PrismTopBarAction(icon: Icons.menu, tooltip: tr(context, 'Pages', 'Páginas'), onPressed: _openMenu),
              if (journalish)
                PrismTopBarAction(
                  icon: Icons.calendar_month_outlined,
                  tooltip: tr(context, 'Calendar', 'Calendario'),
                  onPressed: () => _goPage('calendar'),
                ),
              if (journalish && wide)
                PrismTopBarAction(
                  icon: Icons.collections_bookmark_outlined,
                  tooltip: tr(context, 'Collections', 'Colecciones'),
                  onPressed: () => _goPage('collections'),
                ),
              const FeatureDataAction(featureId: 'journal'),
              PrismTopBarAction(
                icon: Icons.add,
                tooltip: _tab == 'dreams'
                    ? tr(context, 'Log a dream', 'Registrar sueño')
                    : tr(context, 'New entry', 'Nueva entrada'),
                onPressed: _new,
              ),
            ],
          ),
          bodyPadding: EdgeInsets.zero,
          body: body,
        );
      },
    );
  }
}
