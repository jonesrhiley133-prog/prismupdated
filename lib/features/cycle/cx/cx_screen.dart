// The Cycle feature: one screen with Overview, Calendar, Insights, History
// and Settings tabs. Insights used to be a separate page; it now lives here.
import 'package:go_router/go_router.dart';

import 'package:prism_plurality/core/router/app_routes.dart';
import 'package:prism_plurality/features/cycle/cx/cx_calendar.dart';
import 'package:prism_plurality/features/cycle/cx/cx_data.dart';
import 'package:prism_plurality/features/cycle/cx/cx_history.dart';
import 'package:prism_plurality/features/cycle/cx/cx_insights.dart';
import 'package:prism_plurality/features/cycle/cx/cx_log.dart';
import 'package:prism_plurality/features/cycle/cx/cx_overview.dart';
import 'package:prism_plurality/features/cycle/cx/cx_settings.dart';
import 'package:prism_plurality/features/cycle/cx/cx_widgets.dart';
import 'package:prism_plurality/features/cycle/providers/cycle_providers.dart';
import 'package:prism_plurality/features/health/hub/health_lock.dart';
import 'package:prism_plurality/features/journal/jx/jx_widgets.dart' show JxTabPill;
import 'package:prism_plurality/features/settings/views/feature_data_screen.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/section_switcher.dart';

const cxTabs = <(String, IconData, String, String)>[
  ('overview', Icons.donut_large_outlined, 'Overview', 'Resumen'),
  ('calendar', Icons.calendar_month_outlined, 'Calendar', 'Calendario'),
  ('insights', Icons.insights_outlined, 'Insights', 'Patrones'),
  ('history', Icons.history, 'History', 'Historial'),
  ('settings', Icons.tune, 'Settings', 'Ajustes'),
];

class CxScreen extends ConsumerStatefulWidget {
  const CxScreen({super.key, this.showBackButton = false, this.initialTab = 'overview'});
  final bool showBackButton;
  final String initialTab;

  @override
  ConsumerState<CxScreen> createState() => _CxScreenState();
}

class _CxScreenState extends ConsumerState<CxScreen> {
  late String _tab = widget.initialTab;
  bool _unlocked = false;
  // The page's nested scroll view (found while the list is built). The list
  // scrolls with it rather than on its own so content passes under the
  // fading top bar.
  NestedScrollViewState? _scroll;

  void _goTab(String t) {
    if (t == _tab) return;
    setState(() => _tab = t);
    // Back to the very top. Jumping the outer scroll to 0 resets the inner
    // list too; jumping the inner list to 0 would instead push the outer one
    // to its end and hide the tab row under the top bar.
    final c = _scroll?.outerController;
    if (c != null && c.hasClients) c.jumpTo(0);
  }

  List<Widget> _content(BuildContext context) => switch (_tab) {
    'calendar' => [const CxCalendar()],
    'insights' => [const CxInsights()],
    'history' => [const CxHistory()],
    'settings' => [const CxSettingsTab()],
    _ => cxOverviewSections(context, ref, goTab: _goTab),
  };

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(cxSettingsProvider);
    final es = cxEs(context);
    if (s.lock && !_unlocked) {
      return PrismPageScaffold(
        bodyPadding: EdgeInsets.zero,
        body: HealthLockGate(
          onUnlocked: () => setState(() => _unlocked = true),
          showBack: widget.showBackButton,
        ),
      );
    }
    final async = ref.watch(cycleEntriesProvider);
    final tabs = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final t in cxTabs)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: JxTabPill(
                icon: t.$2,
                label: es ? t.$4 : t.$3,
                selected: _tab == t.$1,
                onTap: () => _goTab(t.$1),
              ),
            ),
        ],
      ),
    );
    final children = async.hasError
        ? [Padding(padding: const EdgeInsets.all(24), child: Text('${async.error}'))]
        : !async.hasValue
        ? const [Padding(padding: EdgeInsets.all(48), child: PrismLoadingState())]
        : _content(context);
    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: cxCap(cxCycleWord(context, s)),
        showBackButton: widget.showBackButton,
        actions: [
          const FeatureDataAction(featureId: 'cycle'),
          PrismTopBarAction(
            icon: Icons.upload_file_outlined,
            tooltip: tr(context, 'Import history', 'Importar historial'),
            onPressed: () => context.push(AppRoutePaths.cycleImport),
          ),
          PrismTopBarAction(
            icon: Icons.add,
            tooltip: tr(context, 'Log', 'Registrar'),
            onPressed: () => showCxLog(context),
          ),
        ],
      ),
      topBarMaxWidth: PrismTokens.contentMaxWidth,
      bodyPadding: EdgeInsets.zero,
      body: ClampedBody(
        child: Builder(
          builder: (context) {
            _scroll = context.findAncestorStateOfType<NestedScrollViewState>();
            return ListView.builder(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + NavBarInset.of(context)),
              itemCount: children.length + 1,
              itemBuilder: (context, i) => i == 0
                  ? Padding(padding: const EdgeInsets.only(bottom: 6), child: tabs)
                  // Each row fades in when the tab changes, like other pages.
                  : SectionSwitcher(
                      key: ValueKey(i),
                      id: _tab,
                      child: KeyedSubtree(key: ValueKey('$_tab/$i'), child: children[i - 1]),
                    ),
            );
          },
        ),
      ),
    );
  }
}
