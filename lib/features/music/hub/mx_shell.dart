import 'package:prism_plurality/features/music/hub/mx_data.dart';
import 'package:prism_plurality/features/music/hub/mx_device.dart';
import 'package:prism_plurality/features/music/hub/mx_history.dart';
import 'package:prism_plurality/features/music/hub/mx_home.dart';
import 'package:prism_plurality/features/music/hub/mx_manage.dart';
import 'package:prism_plurality/features/music/hub/mx_people.dart';
import 'package:prism_plurality/features/music/hub/mx_stats.dart';
import 'package:prism_plurality/features/music/hub/mx_tracker.dart';
import 'package:prism_plurality/features/music/hub/mx_widgets.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';
import 'package:prism_plurality/shared/widgets/tab_scroll_reset.dart';

/// Music: one page in the app's navigation, with its own pages inside.
/// Pinned pages sit in a chip row; everything else is one tap away in More.
class MusicScreen extends ConsumerStatefulWidget {
  const MusicScreen({super.key, this.initialPage = 'listen'});
  final String initialPage;
  @override
  ConsumerState<MusicScreen> createState() => _MusicScreenState();
}

class _MusicScreenState extends ConsumerState<MusicScreen> {
  late String _page = widget.initialPage;

  void _open(String page) => setState(() => _page = page);

  bool _offered = false;

  /// First time Music opens on Android: offer the phone's own music once.
  void _maybeOffer(DeviceMusicState s) {
    if (_offered || !s.loaded || s.asked || s.on || !deviceMusicSupported) return;
    _offered = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) maybeOfferDeviceMusic(context, ref);
    });
  }

  Future<void> _more() async {
    final pick = await PrismSheet.show<String>(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: GridView.count(
          shrinkWrap: true,
          crossAxisCount: 4,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 0.9,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (final k in mxPages)
              Semantics(
                button: true,
                selected: k == _page,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => Navigator.of(ctx).pop(k),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      HubIconBadge(mxPageIcon(k), size: 44, color: k == _page ? Theme.of(ctx).colorScheme.primary : null),
                      const SizedBox(height: 6),
                      Text(mxPageLabel(ctx, k), maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(ctx).textTheme.labelMedium),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    if (pick != null) _open(pick);
  }

  @override
  Widget build(BuildContext context) {
    _maybeOffer(ref.watch(deviceMusicProvider));
    // Keep the listening tracker alive while Music is open, too.
    ref.watch(listenTrackerProvider);
    final settings = ref.watch(mxSettingsProvider);
    final listeners = ref.watch(mxListenersNowProvider);
    final pinned = settings.primaryPages;
    final body = switch (_page) {
      'discover' => const MxDiscoverPage(),
      'search' => const MxSearchPage(),
      'library' => const MxLibraryPage(),
      'playlists' => const MxPlaylistsPage(),
      'headmates' => const MxHeadmatesPage(),
      'history' => const MxHistoryPage(),
      'stats' => const MxStatsPage(),
      'sessions' => const MxSessionsPage(),
      'inbox' => const MxInboxPage(),
      'memories' => const MxMemoriesPage(),
      'connections' => const MxConnectionsPage(),
      _ => MxListenPage(onOpenPage: _open),
    };
    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: tr(context, 'Music', 'Música'),
        actions: [
          PrismTopBarAction(icon: Icons.search_rounded, tooltip: tr(context, 'Search', 'Buscar'), onPressed: () => _open('search')),
          PrismTopBarAction(icon: Icons.add_rounded, tooltip: tr(context, 'Add music', 'Añadir música'), onPressed: () => showAddMusic(context)),
          PrismTopBarAction(icon: Icons.settings_rounded, tooltip: tr(context, 'Music settings', 'Ajustes de Música'), onPressed: () => showMusicSettings(context)),
        ],
      ),
      topBarMaxWidth: PrismTokens.contentMaxWidth,
      bodyPadding: EdgeInsets.zero,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Column(
            children: [
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    for (final k in pinned)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: PrismChip(label: mxPageLabel(context, k), selected: _page == k, onTap: () => _open(k)),
                      ),
                    if (!pinned.contains(_page))
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: PrismChip(label: mxPageLabel(context, _page), selected: true, onTap: () {}),
                      ),
                    PrismChip(label: tr(context, 'More', 'Más'), selected: false, onTap: _more),
                  ],
                ),
              ),
              if (_page != 'listen')
                Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: ListeningAsChip(listeners: listeners),
                ),
              ),
              Expanded(
                child: TabScrollReset(id: _page, child: body),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
