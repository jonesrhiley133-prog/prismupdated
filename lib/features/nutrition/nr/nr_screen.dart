// The Nourish page: customisable tabs (Today, Meals, Drinks, Restaurants,
// Food Library, Recipes, Meal Planner, Pantry, Shopping, Insights) with a
// headmate filter shared between the tabs that show logs.
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/journal/jx/jx_widgets.dart' show JxTabPill;
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_data.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_drinks.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_finance.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_insights.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_library.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_log.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_meals.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_pantry.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_planner.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_profiles.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_recipes.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_restaurants.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_settings.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_shopping.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_today.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_widgets.dart';
import 'package:prism_plurality/features/settings/views/feature_data_screen.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/member_avatar.dart';

/// Tabs that show logs and so use the headmate filter.
const _filtered = {'today', 'meals', 'drinks', 'planner', 'insights'};

class NourishScreen extends ConsumerStatefulWidget {
  const NourishScreen({super.key, this.showBackButton = false, this.initialTab});
  final bool showBackButton;
  final String? initialTab;

  @override
  ConsumerState<NourishScreen> createState() => _NourishScreenState();
}

class _NourishScreenState extends ConsumerState<NourishScreen> {
  late String _tab = widget.initialTab ?? 'today';
  String? _member;
  bool _memberSet = false;
  NestedScrollViewState? _scroll;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      // Finish any purchase that was interrupted between saving the log and
      // writing its expense. Safe to run repeatedly: it never duplicates.
      try {
        await ref.read(nrLedgerProvider).reconcile();
      } catch (_) {}
      if (mounted) await nrSchedulePantryReminders(ref);
    });
  }

  void _goTab(String t) {
    if (t == _tab) return;
    setState(() => _tab = t);
    final c = _scroll?.outerController;
    if (c != null && c.hasClients) c.jumpTo(0);
  }

  Widget _content() => switch (_tab) {
    'meals' => NrMealsTab(member: _member),
    'drinks' => NrDrinksTab(member: _member),
    'restaurants' => const NrRestaurantsTab(),
    'library' => const NrLibraryTab(),
    'recipes' => const NrRecipesTab(),
    'planner' => NrPlannerTab(member: _member),
    'pantry' => const NrPantryTab(),
    'shopping' => const NrShoppingTab(),
    'insights' => NrInsightsTab(member: _member),
    _ => NrTodayTab(member: _member, goTab: _goTab),
  };

  Future<void> _add() async {
    switch (_tab) {
      case 'drinks':
        await showNrDrinkSheet(context);
      case 'restaurants':
        final r = await nrPickRestaurant(context);
        if (r != null && mounted) await showNrOrderSheet(context, restaurantKey: r.key);
      case 'library':
        await showNrTemplateEditor(context);
      case 'recipes':
        await showNrRecipeEditor(context);
      case 'planner':
        await showNrPlanEditor(context);
      case 'pantry':
        await showNrPantryEditor(context);
      default:
        await showNrLogSheet(context);
    }
  }

  String _addLabel() => switch (_tab) {
    'drinks' => nrL(context, 'Log a drink', 'Registrar bebida'),
    'restaurants' => nrL(context, 'New order', 'Nuevo pedido'),
    'library' => nrL(context, 'New food template', 'Nueva plantilla'),
    'recipes' => nrL(context, 'New recipe', 'Nueva receta'),
    'planner' => nrL(context, 'Plan a meal', 'Planificar'),
    'pantry' => nrL(context, 'Add to pantry', 'Añadir a la despensa'),
    _ => nrL(context, 'Log food', 'Registrar comida'),
  };

  Future<void> _customiseTabs() => PrismSheet.show(
    context: context,
    title: nrL(context, 'Tabs', 'Pestañas'),
    builder: (ctx) => Consumer(
      builder: (ctx, ref, _) {
        final s = ref.watch(nrSettingsProvider);
        return NrOrderEditor(
          items: {for (final (k, _, en, es) in nrTabs) k: nrL(ctx, en, es)},
          order: s.tabOrder,
          hidden: s.hiddenTabs,
          locked: const {'today'},
          onChanged: (o, h) => nrSaveSettings(ref, {'tabs': o, 'hiddenTabs': h.toList()}),
        );
      },
    ),
  );

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(nrSettingsProvider);
    final async = ref.watch(trackerKindProvider(NrKind.meal));
    if (!_memberSet && s.record != null) {
      _memberSet = true;
      if (s.filterToFronter) _member = currentFronterId(ref);
    }
    final visible = s.visibleTabs;
    if (!visible.contains(_tab)) _tab = 'today';
    final members = ref.watch(activeMembersProvider).value ?? const <Member>[];
    final tabs = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final k in visible)
            if (nrTabs.where((t) => t.$1 == k).firstOrNull case final t?)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: JxTabPill(icon: t.$2, label: nrL(context, t.$3, t.$4), selected: _tab == k, onTap: () => _goTab(k)),
              ),
          IconButton(
            tooltip: nrL(context, 'Customise tabs', 'Personalizar pestañas'),
            icon: const Icon(Icons.tune, size: 20),
            onPressed: _customiseTabs,
          ),
        ],
      ),
    );
    final filter = members.length < 2 || !_filtered.contains(_tab)
        ? null
        : SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: PrismChip(
                    label: nrL(context, 'Everyone', 'Todos'),
                    selected: _member == null,
                    onTap: () => setState(() => _member = null),
                  ),
                ),
                for (final m in members)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: PrismChip(
                      avatar: MemberAvatar(
                        avatarImageData: m.avatarImageData,
                        memberName: m.name,
                        emoji: m.emoji,
                        customColorEnabled: m.customColorEnabled,
                        customColorHex: m.customColorHex,
                        size: 18,
                      ),
                      label: m.name,
                      selected: _member == m.id,
                      onTap: () => setState(() => _member = _member == m.id ? null : m.id),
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
        title: nrL(context, 'Nourish', 'Nourish'),
        showBackButton: widget.showBackButton || Navigator.of(context).canPop(),
        actions: [
          const FeatureDataAction(featureId: 'nutrition'),
          PrismTopBarAction(
            icon: Icons.people_outline,
            tooltip: nrL(context, 'Headmate food profiles', 'Perfiles de comida'),
            onPressed: () => showNrProfiles(context),
          ),
          PrismTopBarAction(
            icon: Icons.settings_outlined,
            tooltip: nrL(context, 'Nourish settings', 'Ajustes de Nourish'),
            onPressed: () => showNrSettings(context),
          ),
          PrismTopBarAction(icon: Icons.add, tooltip: _addLabel(), onPressed: _add),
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
                tabs,
                if (filter != null) Padding(padding: const EdgeInsets.only(top: 6), child: filter),
                const SizedBox(height: 4),
                // Today staggers its own cards in; other tabs fade in as a
                // whole when Nourish opens on them.
                EntranceFade(animate: _tab != 'today', child: SectionSwitcher(id: _tab, child: body)),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Lets links elsewhere in Prism open Nourish meals and drinks.
void registerNourishOpeners(Map<String, void Function(BuildContext, String)> openers) {
  openers[NrKind.meal] = showNrMealDetail;
  openers[NrKind.drink] = (c, id) {
    final d = ProviderScope.containerOf(c).read(nrDrinksProvider).where((x) => x.id == id).firstOrNull;
    if (d != null) showNrDrinkSheet(c, editing: d);
  };
  openers[NrKind.recipe] = showNrRecipeDetail;
}

/// Home dashboard card: today's hydration and quick drinks.
class NrHydrationCard extends ConsumerWidget {
  const NrHydrationCard({super.key, this.onOpen});
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(nrSettingsProvider);
    final tpls = ref.watch(nrDrinkTplsProvider);
    final today = nrDay(DateTime.now());
    final ml = ref
        .watch(nrDrinksProvider)
        .where((d) => nrDay(nrWhen(d)) == today && nrDrinkHydrates(d, tpls))
        .fold<int>(0, (a, d) => a + nrDrinkMl(d));
    final meals = ref.watch(nrMealsProvider).where((m) => nrDay(nrWhen(m)) == today).length;
    final t = Theme.of(context);
    return PrismSurface(
      onTap: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.restaurant_outlined, color: t.colorScheme.primary, size: 20),
              const SizedBox(width: 8),
              Expanded(child: Text(nrL(context, 'Nourish', 'Nourish'), style: t.textTheme.titleSmall)),
              Text(
                [
                  nrL(context, '$meals meals', '$meals comidas'),
                  if (s.hydrationHistory) nrVolume(ml, s.volumeUnit),
                ].join(' · '),
                style: t.textTheme.bodySmall,
              ),
            ],
          ),
          if (s.hydrationHistory && s.goalMl != null) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: (ml / s.goalMl!).clamp(0, 1).toDouble(),
                minHeight: 6,
                backgroundColor: t.colorScheme.surfaceContainerHighest,
              ),
            ),
          ],
          const SizedBox(height: 8),
          const NrQuickDrinks(compact: true),
        ],
      ),
    );
  }
}
