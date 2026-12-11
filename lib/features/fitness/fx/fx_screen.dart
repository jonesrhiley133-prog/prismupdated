// The Fitness feature: Overview, Workouts, Activity, Health, Recovery,
// Goals and History, with Devices & apps in the header.
import 'package:go_router/go_router.dart';

import 'package:prism_plurality/core/features/feature_state.dart';
import 'package:prism_plurality/features/fitness/fx/fx_activity.dart';
import 'package:prism_plurality/features/fitness/fx/fx_goals_history.dart';
import 'package:prism_plurality/features/fitness/fx/fx_health.dart';
import 'package:prism_plurality/features/fitness/fx/fx_overview.dart';
import 'package:prism_plurality/features/fitness/fx/fx_workouts.dart';
import 'package:prism_plurality/features/fitness/views/fitness_editors.dart';
import 'package:prism_plurality/features/journal/jx/jx_widgets.dart' show JxTabPill;
import 'package:prism_plurality/features/settings/views/feature_data_screen.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/section_switcher.dart';

const fxTabs = <(String, IconData, String, String)>[
  ('overview', Icons.space_dashboard_outlined, 'Overview', 'Resumen'),
  ('workouts', Icons.fitness_center, 'Workouts', 'Entrenamientos'),
  ('activity', Icons.directions_walk, 'Activity', 'Actividad'),
  ('health', Icons.monitor_heart_outlined, 'Health', 'Salud'),
  ('recovery', Icons.spa_outlined, 'Recovery', 'Recuperación'),
  ('goals', Icons.flag_outlined, 'Goals', 'Metas'),
  ('history', Icons.history, 'History', 'Historial'),
];

class FxScreen extends ConsumerStatefulWidget {
  const FxScreen({super.key, this.showBackButton = false, this.initialTab = 'overview'});
  final bool showBackButton;
  final String initialTab;

  @override
  ConsumerState<FxScreen> createState() => _FxScreenState();
}

class _FxScreenState extends ConsumerState<FxScreen> {
  late String _tab = widget.initialTab;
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

  Widget _content() => switch (_tab) {
    'workouts' => FxWorkoutsTab(goTab: _goTab),
    'activity' => const FxActivityTab(),
    'health' => const FxHealthTab(),
    'recovery' => const FxRecoveryTab(),
    'goals' => const FxGoalsTab(),
    'history' => const FxHistoryTab(),
    _ => FxOverviewTab(goTab: _goTab),
  };

  @override
  Widget build(BuildContext context) {
    final es = Localizations.localeOf(context).languageCode == 'es';
    final async = ref.watch(trackerKindProvider(TrackerKind.fitnessWorkout));
    final integration = ref.watch(featureEnabledProvider('healthIntegration'));
    final tabs = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final t in fxTabs)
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
    final body = async.hasError
        ? Padding(padding: const EdgeInsets.all(24), child: Text('${async.error}'))
        : !async.hasValue
        ? const Padding(padding: EdgeInsets.all(48), child: PrismLoadingState())
        : _content();
    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: context.l10n.navFitness,
        showBackButton: widget.showBackButton,
        actions: [
          const FeatureDataAction(featureId: 'fitness'),
          if (integration)
            PrismTopBarAction(
              icon: Icons.watch_outlined,
              tooltip: tr(context, 'Devices & apps', 'Dispositivos y apps'),
              onPressed: () => context.push('/fitness/devices'),
            ),
          PrismTopBarAction(
            icon: Icons.add,
            tooltip: _tab == 'goals'
                ? tr(context, 'New goal', 'Nueva meta')
                : tr(context, 'Log workout', 'Registrar entrenamiento'),
            onPressed: () => _tab == 'goals' ? showFitnessGoalEditor(context) : showWorkoutEditor(context),
          ),
        ],
      ),
      topBarMaxWidth: PrismTokens.contentMaxWidth,
      bodyPadding: EdgeInsets.zero,
      body: ClampedBody(
        child: Builder(
          builder: (context) {
            _scroll = context.findAncestorStateOfType<NestedScrollViewState>();
            return ListView(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + NavBarInset.of(context)),
              children: [
                Padding(padding: const EdgeInsets.only(bottom: 10), child: tabs),
                SectionSwitcher(id: _tab, child: body),
              ],
            );
          },
        ),
      ),
    );
  }
}
