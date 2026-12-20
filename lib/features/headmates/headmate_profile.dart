import 'package:intl/intl.dart';

import 'package:prism_plurality/features/headmates/headmate_cues.dart';
import 'package:prism_plurality/features/headmates/headmate_data.dart';
import 'package:prism_plurality/features/headmates/headmate_plans.dart';
import 'package:prism_plurality/features/headmates/headmate_rules.dart';
import 'package:prism_plurality/features/headmates/headmate_tools.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_section_card.dart';

/// Body-sharing rules, triggers & glimmers and front plans on a profile.
class MemberHeadmateSection extends ConsumerWidget {
  const MemberHeadmateSection({super.key, required this.memberId});
  final String memberId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final perms = ref.watch(headmatePermissionsProvider)[memberId];
    final cues = [for (final c in ref.watch(cuesProvider)) if (c.members.contains(memberId)) c];
    final plans = [for (final p in ref.watch(frontPlansProvider)) if (p.memberId == memberId && !p.past) p].take(2).toList();
    final agreements = [for (final a in ref.watch(agreementsProvider)) if (a.agreed.contains(memberId) && a.status != AgreementStatus.retired) a];
    final rules = perms?.rules ?? const <String, String>{};
    String act(String k) {
      for (final (key, en, es, _) in permissionActivities) {
        if (key == k) return tr(context, en, es);
      }
      return k;
    }

    Widget heading(String title, IconData icon, VoidCallback onOpen) => Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 6),
      child: Row(
        children: [
          Icon(icon, size: 16, color: cs.primary),
          const SizedBox(width: 6),
          Expanded(child: Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
          PrismIconButton(icon: PhosphorIcons.caretRight(), tooltip: title, size: 30, onPressed: onOpen),
        ],
      ),
    );
    Widget muted(String t) => Text(t, style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant));

    final ask = [for (final e in rules.entries) if (e.value == Allow.ask) act(e.key)];
    final no = [for (final e in rules.entries) if (e.value == Allow.no) act(e.key)];
    final yes = [for (final e in rules.entries) if (e.value == Allow.yes) act(e.key)];

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(PhosphorIcons.usersThree(), size: 18, color: cs.primary),
              const SizedBox(width: 8),
              Text(
                tr(context, 'Sharing the body', 'Compartir el cuerpo'),
                style: theme.textTheme.labelLarge?.copyWith(color: cs.primary, fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: PrismSectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  heading(tr(context, 'Body-sharing', 'Compartir cuerpo'), PhosphorIcons.shieldCheck(), () => openHeadmateTools(context, tab: HmTab.permissions, memberId: memberId)),
                  if (rules.isEmpty)
                    muted(tr(context, 'No rules set. Tap to choose what they do on their own, check first, or leave to others.', 'Sin normas. Toca para elegir qué hace por su cuenta, qué consulta o qué deja a otros.'))
                  else
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final a in yes) _Tag(a, allowColor(cs, Allow.yes)),
                        for (final a in ask) _Tag(a, allowColor(cs, Allow.ask), icon: PhosphorIcons.question()),
                        for (final a in no) _Tag(a, allowColor(cs, Allow.no), icon: PhosphorIcons.prohibit()),
                      ],
                    ),
                  const SizedBox(height: 10),
                  heading(tr(context, 'Triggers & glimmers', 'Detonantes y destellos'), PhosphorIcons.sparkle(), () => openHeadmateTools(context, tab: HmTab.cues, memberId: memberId)),
                  if (cues.isEmpty)
                    muted(tr(context, 'None noted yet.', 'Aún no hay ninguno.'))
                  else
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final c in cues.take(8))
                          InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: () => showCueEditor(context, existing: c),
                            child: _Tag(c.title, c.glimmer ? cs.tertiary : cs.error, icon: cueIcon(c)),
                          ),
                      ],
                    ),
                  if (plans.isNotEmpty || agreements.isNotEmpty) const SizedBox(height: 10),
                  if (plans.isNotEmpty) ...[
                    heading(tr(context, 'Planned time out', 'Tiempo planeado'), PhosphorIcons.calendarCheck(), () => openHeadmateTools(context, tab: HmTab.plans)),
                    for (final p in plans)
                      InkWell(
                        onTap: () => showFrontPlanEditor(context, existing: p),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(
                            children: [
                              Expanded(child: Text(p.title, style: theme.textTheme.bodyMedium)),
                              Text(DateFormat.MMMEd(context.dateLocale).add_jm().format(p.start), style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
                            ],
                          ),
                        ),
                      ),
                  ],
                  if (agreements.isNotEmpty) ...[
                    heading(tr(context, 'Agreed to', 'De acuerdo con'), PhosphorIcons.handshake(), () => openHeadmateTools(context, tab: HmTab.agreements)),
                    for (final a in agreements.take(4))
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Text('•  ${a.title}', style: theme.textTheme.bodyMedium),
                      ),
                  ],
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: PrismButton(
                      label: tr(context, 'Catch up on what I missed', 'Ponerme al día'),
                      icon: PhosphorIcons.clockCounterClockwise(),
                      density: PrismControlDensity.compact,
                      onPressed: () => openHeadmateTools(context, memberId: memberId),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.label, this.color, {this.icon});
  final String label;
  final Color color;
  final IconData? icon;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 13, color: color), const SizedBox(width: 4)],
          Text(label, style: theme.textTheme.labelMedium),
        ],
      ),
    );
  }
}
