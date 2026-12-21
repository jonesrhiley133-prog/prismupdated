import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/headmates/headmate_catch_up.dart';
import 'package:prism_plurality/features/headmates/headmate_cues.dart';
import 'package:prism_plurality/features/headmates/headmate_plans.dart';
import 'package:prism_plurality/features/headmates/headmate_rules.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_glass_icon_button.dart';
import 'package:prism_plurality/shared/widgets/tab_scroll_reset.dart';

/// Sections of the headmate tools page.
enum HmTab { catchUp, agreements, plans, permissions, cues }

String hmTabLabel(BuildContext c, HmTab t) => switch (t) {
  HmTab.catchUp => tr(c, 'Catch-up', 'Ponerse al día'),
  HmTab.agreements => tr(c, 'Agreements', 'Acuerdos'),
  HmTab.plans => tr(c, 'Front plans', 'Planes de frente'),
  HmTab.permissions => tr(c, 'Body-sharing', 'Compartir cuerpo'),
  HmTab.cues => tr(c, 'Triggers & glimmers', 'Detonantes y destellos'),
};

IconData hmTabIcon(HmTab t) => switch (t) {
  HmTab.catchUp => PhosphorIcons.clockCounterClockwise(),
  HmTab.agreements => PhosphorIcons.handshake(),
  HmTab.plans => PhosphorIcons.calendarCheck(),
  HmTab.permissions => PhosphorIcons.shieldCheck(),
  HmTab.cues => PhosphorIcons.sparkle(),
};

/// Opens the headmate tools, optionally on one section and headmate.
Future<void> openHeadmateTools(BuildContext context, {HmTab tab = HmTab.catchUp, String? memberId}) =>
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(builder: (_) => HeadmateToolsScreen(tab: tab, memberId: memberId)),
    );

class HeadmateToolsScreen extends ConsumerStatefulWidget {
  const HeadmateToolsScreen({super.key, this.tab = HmTab.catchUp, this.memberId});
  final HmTab tab;
  final String? memberId;
  @override
  ConsumerState<HeadmateToolsScreen> createState() => _HeadmateToolsScreenState();
}

class _HeadmateToolsScreenState extends ConsumerState<HeadmateToolsScreen> {
  late HmTab _tab = widget.tab;

  @override
  Widget build(BuildContext context) {
    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: tr(context, 'Headmate tools', 'Herramientas de headmates'),
        subtitle: tr(context, 'Sharing a body, together', 'Compartir un cuerpo, juntos'),
        showBackButton: Navigator.of(context).canPop(),
      ),
      topBarMaxWidth: PrismTokens.contentMaxWidth,
      bodyPadding: EdgeInsets.zero,
      body: TabScrollReset(
        id: _tab,
        child: ClampedBody(
          child: ListView(
            padding: EdgeInsets.only(top: 8, bottom: 32 + NavBarInset.of(context)),
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    for (final t in HmTab.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: PrismChip(
                          label: hmTabLabel(context, t),
                          avatar: Icon(hmTabIcon(t), size: 16),
                          selected: _tab == t,
                          onTap: () => setState(() => _tab = t),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SectionSwitcher(
                  id: _tab,
                  child: switch (_tab) {
                    HmTab.catchUp => CatchUpView(memberId: widget.memberId),
                    HmTab.agreements => const AgreementsView(),
                    HmTab.plans => const FrontPlansView(),
                    HmTab.permissions => PermissionsView(memberId: widget.memberId),
                    HmTab.cues => CuesView(memberId: widget.memberId),
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ───────────────────────────── Shared widgets ─────────────────────────────

/// Headmates sorted by name.
List<Member> hmMembers(WidgetRef ref) {
  final prefer = ref.watch(memberNamePreferDisplayProvider);
  return [
    for (final m in ref.watch(allMembersProvider).value ?? const <Member>[])
      if (m.isActive) m,
  ]..sort((a, b) => memberLabel(a, preferDisplayName: prefer).toLowerCase().compareTo(memberLabel(b, preferDisplayName: prefer).toLowerCase()));
}

/// Chips to pick one headmate ([multi] false) or several.
class HmMemberChips extends ConsumerWidget {
  const HmMemberChips({super.key, required this.selected, required this.onChanged, this.multi = true, this.exclude = const {}});
  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;
  final bool multi;
  final Set<String> exclude;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefer = ref.watch(memberNamePreferDisplayProvider);
    final members = [for (final m in hmMembers(ref)) if (!exclude.contains(m.id)) m];
    if (members.isEmpty) {
      return Text(tr(context, 'Add headmates to choose them here.', 'Añade headmates para elegirlos aquí.'), style: Theme.of(context).textTheme.bodySmall);
    }
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final m in members)
          PrismChip(
            label: memberLabel(m, preferDisplayName: prefer),
            selected: selected.contains(m.id),
            onTap: () {
              final next = multi ? {...selected} : <String>{};
              selected.contains(m.id) ? next.remove(m.id) : next.add(m.id);
              onChanged(next);
            },
          ),
      ],
    );
  }
}

/// A small label above a group of fields.
class HmLabel extends StatelessWidget {
  const HmLabel(this.text, {super.key, this.top = 16});
  final String text;
  final double top;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(top: top, bottom: 8),
      child: Text(text.toUpperCase(), style: theme.textTheme.labelMedium?.copyWith(letterSpacing: 1.1, fontWeight: FontWeight.w700, color: theme.colorScheme.onSurfaceVariant)),
    );
  }
}

/// Top bar for an editor sheet: close, title, save.
class HmSheetBar extends StatelessWidget {
  const HmSheetBar({super.key, required this.title, required this.canSave, required this.onSave});
  final String title;
  final bool canSave;
  final VoidCallback onSave;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PrismSheetTopBar(
      title: title,
      trailing: PrismGlassIconButton(
        icon: AppIcons.check,
        tooltip: tr(context, 'Save', 'Guardar'),
        size: PrismTokens.topBarActionSize,
        tint: canSave ? theme.colorScheme.primary : null,
        accentIcon: canSave,
        onPressed: canSave ? onSave : null,
      ),
    );
  }
}
