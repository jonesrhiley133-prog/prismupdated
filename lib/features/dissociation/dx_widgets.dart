import 'package:collection/collection.dart';
import 'package:intl/intl.dart';

import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/dissociation/dx_data.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Shared building blocks for the Dissociation pages. Colours come from the
/// theme only: no glow, no heavy gradients, no space effects.

bool dxEs(BuildContext context) => Localizations.localeOf(context).languageCode == 'es';

/// True when animations should be skipped (setting, low-stimulation mode or
/// the platform's reduce-motion switch).
bool dxCalm(WidgetRef ref, BuildContext context) {
  final s = ref.watch(dxSettingsProvider);
  return s.reducedMotion || s.lowStim || MediaQuery.maybeDisableAnimationsOf(context) == true;
}

String dxTime(DateTime t, {bool h24 = false}) => (h24 ? DateFormat.Hm() : DateFormat.jm()).format(t);

String dxDate(DateTime t, {bool es = false}) {
  final now = DateTime.now();
  final d = dxDay(t), today = dxDay(now);
  if (d == today) return es ? 'Hoy' : 'Today';
  if (d == today.subtract(const Duration(days: 1))) return es ? 'Ayer' : 'Yesterday';
  return DateFormat(d.year == today.year ? 'EEE, MMM d' : 'MMM d, y', es ? 'es' : null).format(t);
}

String dxDuration(Duration d, {bool es = false}) {
  if (d.inMinutes < 1) return es ? 'menos de 1 min' : 'under 1 min';
  final h = d.inHours, m = d.inMinutes % 60;
  if (h == 0) return '$m min';
  return m == 0 ? '$h h' : '$h h $m min';
}

String dxClock(Duration d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.inHours)}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}';
}

/// "Around 3:10 PM", "Time unknown", or the exact time.
String dxWhen(DxEntry e, {bool h24 = false, bool es = false}) {
  final s = e.start;
  if (e.timeNote != null && (e.startCertainty == DxCertainty.unknown || e.approxDate)) return e.timeNote!;
  if (s == null || e.startCertainty == DxCertainty.unknown) return es ? 'Hora desconocida' : 'Time unknown';
  final t = dxTime(s, h24: h24);
  final base = e.startCertainty == DxCertainty.approx ? (es ? 'Hacia las $t' : 'Around $t') : t;
  final end = e.end;
  if (end == null) return base;
  final et = dxTime(end, h24: h24);
  return '$base – ${e.endCertainty == DxCertainty.approx ? '~$et' : et}';
}

/// The label for an intensity value under the entry's own scale.
String dxIntensityText(DxEntry e, {bool es = false}) {
  final v = e.intensity;
  if (v == null) return '';
  if (v < 0) return es ? 'No sé' : 'Unsure';
  return e.intensityLabel ?? '$v';
}

Color dxCategoryColor(BuildContext context, String cat) {
  final c = Theme.of(context).colorScheme;
  return switch (cat) {
    'dp' => c.primary,
    'dr' => c.tertiary,
    'cog' => c.secondary,
    'emo' => Color.alphaBlend(c.primary.withValues(alpha: 0.5), c.tertiary),
    'sen' => Color.alphaBlend(c.secondary.withValues(alpha: 0.5), c.tertiary),
    'mem' => Color.alphaBlend(c.primary.withValues(alpha: 0.5), c.secondary),
    _ => c.onSurfaceVariant,
  };
}

/// A plain Prism card.
class DxPanel extends StatelessWidget {
  const DxPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.accent = false,
  });
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final bool accent;

  @override
  Widget build(BuildContext context) => PrismSurface(
    padding: padding,
    borderRadius: 22,
    onTap: onTap,
    tone: accent ? PrismSurfaceTone.accent : PrismSurfaceTone.subtle,
    child: child,
  );
}

/// A soft inner box.
class DxInset extends StatelessWidget {
  const DxInset({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(12),
    this.onTap,
    this.selected = false,
  });
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: selected ? c.primary.withValues(alpha: 0.14) : c.onSurface.withValues(alpha: 0.035),
            border: Border.all(color: selected ? c.primary : c.onSurface.withValues(alpha: 0.13)),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// A titled card that can collapse. Collapsed state is remembered.
class DxBlock extends ConsumerWidget {
  const DxBlock({
    super.key,
    required this.id,
    required this.title,
    required this.icon,
    required this.child,
    this.trailing,
    this.collapsible = true,
    this.subtitle,
  });
  final String id;
  final String title;
  final String? subtitle;
  final IconData icon;
  final Widget child;
  final Widget? trailing;
  final bool collapsible;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final s = ref.watch(dxSettingsProvider);
    final collapsed = collapsible && s.collapsed.contains(id);
    void toggle() {
      final set = {...s.collapsed};
      collapsed ? set.remove(id) : set.add(id);
      ref.read(dxActionsProvider).saveSettings({'collapsed': set.toList()});
    }

    final header = Row(
      children: [
        Icon(icon, size: 22, color: theme.colorScheme.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              if (subtitle != null)
                Text(
                  subtitle!,
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
            ],
          ),
        ),
        ?trailing,
        if (collapsible)
          PrismIconButton(
            icon: collapsed ? Icons.expand_more : Icons.expand_less,
            tooltip: collapsed ? tr(context, 'Expand', 'Expandir') : tr(context, 'Collapse', 'Contraer'),
            onPressed: toggle,
            size: 36,
          ),
      ],
    );
    final body = collapsed
        ? const SizedBox(width: double.infinity)
        : Padding(padding: const EdgeInsets.only(top: 12), child: child);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: DxPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header,
            dxCalm(ref, context)
                ? body
                : AnimatedSize(
                    duration: const Duration(milliseconds: 180),
                    alignment: Alignment.topCenter,
                    child: body,
                  ),
          ],
        ),
      ),
    );
  }
}

/// A pill tab under the header.
class DxTabPill extends ConsumerWidget {
  const DxTabPill({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final large = ref.watch(dxSettingsProvider).lowStim && ref.watch(dxSettingsProvider).lowStimLargeButtons;
    final fg = selected ? c.onPrimary : c.onSurface;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: AnimatedContainer(
            duration: dxCalm(ref, context) ? Duration.zero : const Duration(milliseconds: 180),
            height: large ? 52 : 44,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              color: selected ? c.primary : c.surface.withValues(alpha: 0.35),
              border: Border.all(color: selected ? c.primary : c.onSurface.withValues(alpha: 0.18)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 20, color: fg),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: theme.textTheme.labelLarge?.copyWith(color: fg, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A big tappable action used on Overview (Quick Log, Start timer …).
class DxAction extends ConsumerWidget {
  const DxAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.primary = false,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final s = ref.watch(dxSettingsProvider);
    final large = s.lowStim && s.lowStimLargeButtons;
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            constraints: BoxConstraints(minHeight: large ? 72 : 60),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              color: primary ? c.primary : c.onSurface.withValues(alpha: 0.04),
              border: Border.all(color: primary ? c.primary : c.onSurface.withValues(alpha: 0.14)),
            ),
            child: Row(
              children: [
                Icon(icon, size: large ? 26 : 22, color: primary ? c.onPrimary : c.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: (large ? theme.textTheme.titleMedium : theme.textTheme.titleSmall)?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: primary ? c.onPrimary : null,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A small outlined tag.
class DxTag extends StatelessWidget {
  const DxTag(this.label, {super.key, this.color, this.icon});
  final String label;
  final Color? color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = color ?? theme.colorScheme.onSurface;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: c.withValues(alpha: 0.10),
        border: Border.all(color: c.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 14), const SizedBox(width: 4)],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelMedium,
            ),
          ),
        ],
      ),
    );
  }
}

/// Muted helper line.
class DxHint extends StatelessWidget {
  const DxHint(this.text, {super.key, this.icon});
  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    if (icon == null) return Text(text, style: style);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(width: 6),
        Expanded(child: Text(text, style: style)),
      ],
    );
  }
}

/// A row of selectable chips.
class DxChoiceWrap<T> extends StatelessWidget {
  const DxChoiceWrap({
    super.key,
    required this.options,
    required this.label,
    required this.selected,
    required this.onTap,
    this.colorOf,
  });
  final List<T> options;
  final String Function(T) label;
  final bool Function(T) selected;
  final void Function(T) onTap;
  final Color? Function(T)? colorOf;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final o in options)
        PrismChip(
          label: label(o),
          selected: selected(o),
          onTap: () => onTap(o),
          selectedColor: colorOf?.call(o),
        ),
    ],
  );
}

/// Names for member ids.
final dxMemberNamesProvider = Provider<Map<String, String>>((ref) {
  final members = ref.watch(allMembersProvider).value ?? const <Member>[];
  final prefer = ref.watch(memberNamePreferDisplayProvider);
  return {for (final m in members) m.id: m.effectiveName(preferDisplayName: prefer)};
});

/// Active members for pickers.
final dxMembersProvider = Provider<List<Member>>((ref) {
  final members = ref.watch(allMembersProvider).value ?? const <Member>[];
  return [
    for (final m in members)
      if (m.isActive && !m.isDeleted) m,
  ];
});

String dxWhoText(WidgetRef ref, DxEntry e, {bool es = false}) {
  final names = ref.watch(dxMemberNamesProvider);
  return switch (e.who) {
    DxWho.none => '',
    DxWho.unknown => es ? 'Desconocido' : 'Unknown',
    DxWho.system => es ? 'Todo el sistema' : 'Whole system',
    DxWho.subsystem => es ? 'Subsistema' : 'Subsystem',
    _ => e.members.map((m) => names[m] ?? '?').join(', '),
  };
}

/// Choice labels lookup in the current language.
List<DxChoice> dxChoices(WidgetRef ref, BuildContext context) => ref.watch(dxChoicesProvider(dxEs(context)));

String dxEntryTitle(WidgetRef ref, BuildContext context, DxEntry e) {
  final es = dxEs(context);
  if (e.experiences.isEmpty) {
    return e.describeLater
        ? tr(context, 'To describe later', 'Describir después')
        : tr(context, 'Experience', 'Experiencia');
  }
  final choices = dxChoices(ref, context);
  final first = dxLabel(e.experiences.first, choices, snapshot: e.labels, es: es);
  return e.experiences.length == 1 ? first : '$first +${e.experiences.length - 1}';
}

/// A compact entry row used on Overview and Timeline.
class DxEntryTile extends ConsumerWidget {
  const DxEntryTile({super.key, required this.entry, required this.onTap, this.showDate = true});
  final DxEntry entry;
  final VoidCallback onTap;
  final bool showDate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final es = dxEs(context);
    final s = ref.watch(dxSettingsProvider);
    final cat = entry.experiences.isEmpty
        ? 'gen'
        : (dxBuiltInDescriptors.firstWhereOrNull((d) => d.key == entry.experiences.first)?.cat ??
              ref
                  .watch(dxCustomDescriptorsProvider)
                  .firstWhereOrNull((d) => d.key == entry.experiences.first)
                  ?.category ??
              'gen');
    final color = dxCategoryColor(context, cat);
    final dur = entry.durationAt(DateTime.now());
    final who = dxWhoText(ref, entry, es: es);
    final sub = [
      if (showDate) dxDate(entry.sortTime, es: es),
      dxWhen(entry, h24: s.h24, es: es),
      if (dur != null && s.showNumbers) dxDuration(dur, es: es),
    ].join(' · ');
    return DxInset(
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 6,
            height: 40,
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        dxEntryTitle(ref, context, entry),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (entry.isPrivate) ...[
                      const SizedBox(width: 6),
                      Icon(Icons.lock_outline, size: 14, color: theme.colorScheme.onSurfaceVariant),
                    ],
                    if (entry.isApproximate) ...[
                      const SizedBox(width: 6),
                      Tooltip(
                        message: tr(context, 'Approximate time', 'Hora aproximada'),
                        child: Icon(Icons.blur_on, size: 14, color: theme.colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
                if (who.isNotEmpty)
                  Text(
                    who,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
              ],
            ),
          ),
          if (entry.intensity != null && s.showNumbers) ...[
            const SizedBox(width: 8),
            DxTag(dxIntensityText(entry, es: es)),
          ],
        ],
      ),
    );
  }
}

/// Empty state that never implies a day without entries was a day without
/// dissociation.
class DxEmpty extends StatelessWidget {
  const DxEmpty({super.key, required this.title, this.body, this.action});
  final String title;
  final String? body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        children: [
          Icon(Icons.cloud_outlined, size: 32, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(height: 8),
          Text(title, textAlign: TextAlign.center, style: theme.textTheme.titleSmall),
          if (body != null) ...[
            const SizedBox(height: 4),
            Text(
              body!,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ],
          if (action != null) ...[const SizedBox(height: 10), action!],
        ],
      ),
    );
  }
}
