import 'package:prism_plurality/shared/widgets/tab_scroll_reset.dart';
import 'package:prism_plurality/features/dissociation/dx_builder.dart';
import 'package:prism_plurality/features/dissociation/dx_calendar.dart';
import 'package:prism_plurality/features/safety_plan/safety_plan.dart';
import 'package:prism_plurality/features/dissociation/dx_data.dart';
import 'package:prism_plurality/features/dissociation/dx_grounding.dart';
import 'package:prism_plurality/features/dissociation/dx_insights.dart';
import 'package:prism_plurality/features/dissociation/dx_log.dart';
import 'package:prism_plurality/features/dissociation/dx_overview.dart';
import 'package:prism_plurality/features/dissociation/dx_settings.dart';
import 'package:prism_plurality/features/dissociation/dx_timeline.dart';
import 'package:prism_plurality/features/dissociation/dx_widgets.dart';
import 'package:prism_plurality/features/health/hub/health_lock.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

enum DxPage {
  overview(Icons.dashboard_outlined, 'Overview', 'Resumen'),
  log(Icons.edit_note, 'Log Experience', 'Registrar'),
  timeline(Icons.view_timeline_outlined, 'Timeline', 'Línea de tiempo'),
  calendar(Icons.calendar_month_outlined, 'Calendar', 'Calendario'),
  insights(Icons.insights_outlined, 'Insights', 'Patrones'),
  grounding(Icons.spa_outlined, 'Grounding', 'Anclaje'),
  settings(Icons.settings_outlined, 'Settings', 'Ajustes');

  const DxPage(this.icon, this.en, this.es);
  final IconData icon;
  final String en;
  final String es;

  String label(BuildContext context, DxSettings s) {
    final custom = s.navLabels[name];
    if (custom != null && custom.trim().isNotEmpty) return custom;
    if (this == grounding) return s.groundingWord(dxEs(context));
    return tr(context, en, es);
  }

  static DxPage? named(String? n) => DxPage.values.where((p) => p.name == n).firstOrNull;
}

/// Dissociation tracker. Private by design: nothing here is shared, posted or
/// sent anywhere.
class DissociationScreen extends ConsumerStatefulWidget {
  const DissociationScreen({super.key, this.initialTab, this.showBackButton = false});
  final String? initialTab;
  final bool showBackButton;

  @override
  ConsumerState<DissociationScreen> createState() => _DissociationScreenState();
}

class _DissociationScreenState extends ConsumerState<DissociationScreen> {
  late DxPage _page = DxPage.named(widget.initialTab) ?? DxPage.overview;
  bool _unlocked = false;
  bool _retentionChecked = false;

  void go(DxPage p) => setState(() => _page = p);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = ref.watch(dxSettingsProvider);
    final es = dxEs(context);
    final loading = !ref.watch(trackerKindProvider(DxKind.settings)).hasValue;
    final canBack = widget.showBackButton || Navigator.of(context).canPop();

    if (!loading && !_retentionChecked) {
      _retentionChecked = true;
      if (s.retentionDays != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(dxActionsProvider).applyRetention());
      }
    }

    if (s.lock && !_unlocked) {
      return PrismPageScaffold(
        bodyPadding: EdgeInsets.zero,
        body: TabScrollReset(
        id: _page,
        child: HealthLockGate(showBack: canBack, onUnlocked: () => setState(() => _unlocked = true)),
      ),
      );
    }

    final body = loading
        ? const PrismLoadingState()
        : ClampedBody(
            child: ListView(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + NavBarInset.of(context)),
              children: [
                if (s.lowStim) ...[
                  DxPanel(
                    padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
                    child: Row(
                      children: [
                        const Icon(Icons.visibility_off_outlined),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            tr(context, 'Low-stimulation mode is on', 'Modo de baja estimulación activado'),
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                        PrismButton(
                          label: tr(context, 'Turn off', 'Desactivar'),
                          tone: PrismButtonTone.filled,
                          onPressed: () => ref.read(dxActionsProvider).saveSettings({'lowStim': false}),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  child: Row(
                    children: [
                      for (final p in DxPage.values) ...[
                        DxTabPill(
                          icon: p.icon,
                          label: p.label(context, s),
                          selected: _page == p,
                          onTap: () => go(p),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _content(s),
              ],
            ),
          );

    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: s.featureName(es),
        subtitle: tr(
          context,
          'Private · only on this device and your backups',
          'Privado · solo en este dispositivo y tus copias',
        ),
        showBackButton: canBack,
        actions: [
          PrismTopBarAction(
            icon: Icons.health_and_safety_outlined,
            tooltip: tr(context, 'Grounding & support plan', 'Plan de anclaje y apoyo'),
            onPressed: () => openSafetyPlans(context),
          ),
          PrismTopBarAction(
            icon: Icons.spa_outlined,
            tooltip: s.groundingWord(es),
            onPressed: () => go(DxPage.grounding),
          ),
          PrismTopBarAction(
            icon: Icons.timer_outlined,
            tooltip: tr(context, 'Ongoing timer', 'Temporizador'),
            onPressed: () => startDxTimer(context, ref),
          ),
          PrismTopBarAction(
            icon: Icons.add,
            tooltip: tr(context, 'Quick log', 'Registro rápido'),
            onPressed: () => showDxLog(context, mode: 'quick'),
          ),
        ],
      ),
      topBarMaxWidth: PrismTokens.contentMaxWidth,
      bodyPadding: EdgeInsets.zero,
      body: TabScrollReset(
        id: _page,
        child: body,
      ),
    );
  }

  Widget _content(DxSettings s) {
    final child = switch (_page) {
      DxPage.overview => DxOverview(open: go),
      DxPage.log => DxLogPage(open: go),
      DxPage.timeline => const DxTimelinePage(),
      DxPage.calendar => const DxCalendarPage(),
      DxPage.insights => const DxInsightsPage(),
      DxPage.grounding => const DxGroundingPage(),
      DxPage.settings => const DxSettingsPage(),
    };
    return dxCalm(ref, context)
        ? KeyedSubtree(key: ValueKey(_page), child: child)
        : SectionSwitcher(id: _page, child: child);
  }
}

/// The Log Experience tab: every way to log, drafts and the builder.
class DxLogPage extends ConsumerWidget {
  const DxLogPage({super.key, required this.open});
  final void Function(DxPage) open;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final es = dxEs(context);
    final drafts = ref.watch(dxDraftsProvider);
    final ongoing = ref.watch(dxOngoingProvider);
    final templates = ref.watch(dxTemplatesProvider(es));
    final custom = templates.where((t) => !t.builtIn).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DxBlock(
          id: 'log.modes',
          title: tr(context, 'How would you like to log?', '¿Cómo quieres registrar?'),
          icon: Icons.edit_note,
          collapsible: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DxAction(
                icon: Icons.bolt,
                label: tr(context, 'Quick log — just the essentials', 'Registro rápido — lo esencial'),
                primary: true,
                onTap: () => showDxLog(context, mode: 'quick'),
              ),
              const SizedBox(height: 8),
              DxAction(
                icon: Icons.list_alt,
                label: tr(context, 'Detailed log', 'Registro detallado'),
                onTap: () => showDxLog(context, mode: 'detailed'),
              ),
              const SizedBox(height: 8),
              DxAction(
                icon: Icons.timer_outlined,
                label: ongoing.isEmpty
                    ? tr(context, 'Start an ongoing timer', 'Iniciar un temporizador')
                    : tr(context, 'Open the running timer', 'Abrir el temporizador'),
                onTap: () => startDxTimer(context, ref),
              ),
              const SizedBox(height: 8),
              DxAction(
                icon: Icons.history,
                label: tr(context, 'Log something from earlier', 'Registrar algo anterior'),
                onTap: () => showDxLog(context, mode: 'retro'),
              ),
            ],
          ),
        ),
        DxBlock(
          id: 'log.drafts',
          title: tr(context, 'Drafts', 'Borradores'),
          subtitle: drafts.isEmpty
              ? null
              : tr(context, '${drafts.length} waiting', '${drafts.length} pendientes'),
          icon: Icons.drafts_outlined,
          child: drafts.isEmpty
              ? DxHint(
                  tr(
                    context,
                    'Nothing waiting. Anything you close before saving is kept here.',
                    'Nada pendiente. Lo que cierres sin guardar se guarda aquí.',
                  ),
                )
              : Column(
                  children: [
                    for (final d in drafts.take(20)) ...[
                      DxEntryTile(
                        entry: d,
                        onTap: () => showDxLog(context, editing: d),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ],
                ),
        ),
        DxBlock(
          id: 'log.templates',
          title: tr(context, 'Templates', 'Plantillas'),
          icon: Icons.dashboard_customize_outlined,
          trailing: PrismButton(
            label: tr(context, 'Log Builder', 'Constructor'),
            icon: Icons.build_outlined,
            density: PrismControlDensity.compact,
            onPressed: () => showDxBuilder(context),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final t in [...custom, ...templates.where((t) => t.builtIn).take(custom.isEmpty ? 6 : 3)])
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: DxInset(
                    onTap: () => showDxLog(context, mode: 'detailed', templateId: t.id),
                    child: Row(
                      children: [
                        Icon(t.builtIn ? Icons.article_outlined : Icons.person_outline, size: 20),
                        const SizedBox(width: 10),
                        Expanded(child: Text(t.name, style: Theme.of(context).textTheme.titleSmall)),
                        Text(
                          tr(context, '${t.sections.length} sections', '${t.sections.length} secciones'),
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.chevron_right),
                      ],
                    ),
                  ),
                ),
              PrismButton(
                label: tr(context, 'All templates', 'Todas las plantillas'),
                onPressed: () => showDxBuilder(context),
              ),
            ],
          ),
        ),
        DxBlock(
          id: 'log.library',
          title: tr(context, 'Descriptor library', 'Biblioteca de descriptores'),
          icon: Icons.local_library_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DxHint(
                tr(
                  context,
                  'Rename, hide or favourite built-in words, and add as many of your own as you need.',
                  'Renombra, oculta o marca como favoritas las palabras incluidas y añade todas las tuyas.',
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: PrismButton(
                      label: tr(context, 'Manage', 'Gestionar'),
                      icon: Icons.tune,
                      expanded: true,
                      onPressed: () => showDxLibrary(context),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: PrismButton(
                      label: tr(context, 'New', 'Nuevo'),
                      icon: Icons.add,
                      expanded: true,
                      onPressed: () => showDxDescriptorEditor(context),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
