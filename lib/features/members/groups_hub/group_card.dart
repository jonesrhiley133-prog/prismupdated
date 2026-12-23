import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/domain/models/member_group.dart';
import 'package:prism_plurality/features/members/groups_hub/group_meta.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/shared/fonts/prism_fonts.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/group_avatar.dart';
import 'package:prism_plurality/shared/widgets/member_avatar.dart';

/// The group's icon: its own image, emoji or built-in icon, else the
/// group's picture/emoji, else a folder.
class GroupIcon extends ConsumerWidget {
  const GroupIcon({super.key, required this.group, this.size = 36});
  final MemberGroup group;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meta = ref.watch(groupMetaProvider(group.id));
    final look = ref.watch(groupLookProvider(group.id));
    final theme = Theme.of(context);
    final accent = look.accent ?? theme.colorScheme.primary;
    final radius = BorderRadius.circular(size * 0.3);
    Widget box(Widget child) => Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.16),
        borderRadius: radius,
      ),
      child: child,
    );
    if (meta.iconMedia case final id?) {
      return ClipRRect(
        borderRadius: radius,
        child: SizedBox(
          width: size,
          height: size,
          child: PrismMediaView(id: id, width: size, height: size),
        ),
      );
    }
    if (meta.iconEmoji case final e? when e.isNotEmpty) {
      return box(Text(e, style: TextStyle(fontSize: size * 0.52)));
    }
    if (iconChoices[meta.iconSymbol] case final icon?) {
      return box(Icon(icon, size: size * 0.52, color: accent));
    }
    if (group.avatarImageData != null ||
        (group.emoji != null && group.emoji!.isNotEmpty)) {
      return GroupAvatar(group: group, size: size);
    }
    return box(
      Icon(PhosphorIcons.folderSimple(), size: size * 0.5, color: accent),
    );
  }
}

/// Up to [max] overlapping member pictures, then "+N".
class GroupAvatarStack extends ConsumerWidget {
  const GroupAvatarStack({
    super.key,
    required this.memberIds,
    this.size = 24,
    this.max = 4,
  });
  final Iterable<String> memberIds;
  final double size;
  final int max;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final members = {
      for (final m
          in ref.watch(userVisibleAllMemberListProvider).value ??
              const <Member>[])
        m.id: m,
    };
    final shown = [for (final id in memberIds) ?members[id]];
    if (shown.isEmpty) return const SizedBox.shrink();
    final visible = shown.take(max).toList();
    final extra = shown.length - visible.length;
    final step = size * 0.68;
    final count = visible.length + (extra > 0 ? 1 : 0);
    return SizedBox(
      height: size,
      width: step * (count - 1) + size,
      child: Stack(
        children: [
          for (var i = 0; i < visible.length; i++)
            Positioned(
              left: i * step,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: theme.colorScheme.surface,
                    width: 1.5,
                  ),
                ),
                child: MemberAvatar(
                  avatarImageData: visible[i].avatarImageData,
                  memberName: groupMemberName(ref, visible[i]),
                  emoji: visible[i].emoji,
                  customColorEnabled: visible[i].customColorEnabled,
                  customColorHex: visible[i].customColorHex,
                  size: size - 3,
                ),
              ),
            ),
          if (extra > 0)
            Positioned(
              left: visible.length * step,
              child: Container(
                width: size,
                height: size,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: lookFillOf(context, theme.colorScheme.surfaceContainerHighest),
                  border: Border.all(
                    color: theme.colorScheme.surface,
                    width: 1.5,
                  ),
                ),
                child: Text(
                  '+$extra',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontSize: size * 0.36,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A banner image kept inside its box, shifted by [align] (-1 top … 1
/// bottom).
class GroupBanner extends StatelessWidget {
  const GroupBanner({
    super.key,
    required this.id,
    required this.height,
    this.align = 0,
    this.opacity = 1,
  });
  final String id;
  final double height;
  final double align;
  final double opacity;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    width: double.infinity,
    child: ClipRect(
      child: Opacity(
        opacity: opacity.clamp(0.1, 1),
        child: LayoutBuilder(
          builder: (context, c) => OverflowBox(
            maxHeight: double.infinity,
            alignment: Alignment(0, align.clamp(-1, 1)),
            child: PrismMediaView(
              id: id,
              fit: BoxFit.fitWidth,
              width: c.maxWidth,
            ),
          ),
        ),
      ),
    ),
  );
}

/// Everything a card needs to know about where it sits.
class GroupCardInfo {
  const GroupCardInfo({
    required this.group,
    this.depth = 0,
    this.subCount = 0,
    this.collapsed = false,
  });
  final MemberGroup group;
  final int depth;
  final int subCount;
  final bool collapsed;
}

/// One group in the hub, drawn in the chosen [layout].
class GroupCard extends ConsumerWidget {
  const GroupCard({
    super.key,
    required this.info,
    required this.layout,
    required this.onTap,
    this.onToggle,
    this.onMenu,
    this.onDrill,
    this.selecting = false,
    this.selected = false,
    this.highlight = false,
  });
  final GroupCardInfo info;
  final String layout;
  final VoidCallback onTap;
  final VoidCallback? onToggle;
  final VoidCallback? onMenu;

  /// Grid layout: open the subgroups level.
  final VoidCallback? onDrill;
  final bool selecting;
  final bool selected;

  /// A drag is hovering over this card ("drop to nest").
  final bool highlight;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = info.group;
    final theme = Theme.of(context);
    final meta = ref.watch(groupMetaProvider(g.id));
    final look = ref.watch(groupLookProvider(g.id));
    final direct =
        ref.watch(groupDirectMembersProvider.select((m) => m[g.id])) ??
        const <String>{};
    final accent = look.accent ?? theme.colorScheme.primary;
    final textColor = look.textColor ?? theme.colorScheme.onSurface;
    final nameStyle = PrismFonts.style(
      look.font,
      theme.textTheme.titleSmall?.copyWith(
        fontWeight: FontWeight.w700,
        color: textColor,
      ),
    );
    final sub = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final hasKids = info.subCount > 0;

    final counts = <String>[
      if (meta.showMemberCount)
        tr(
          context,
          direct.length == 1 ? '1 member' : '${direct.length} members',
          direct.length == 1 ? '1 miembro' : '${direct.length} miembros',
        ),
      if (meta.showSubCount && hasKids)
        tr(
          context,
          info.subCount == 1 ? '1 subgroup' : '${info.subCount} subgroups',
          info.subCount == 1 ? '1 subgrupo' : '${info.subCount} subgrupos',
        ),
    ];

    Widget chevron() => SizedBox(
      width: 28,
      child: hasKids && onToggle != null
          ? Semantics(
              button: true,
              label: info.collapsed
                  ? tr(context, 'Expand ${g.name}', 'Expandir ${g.name}')
                  : tr(context, 'Collapse ${g.name}', 'Contraer ${g.name}'),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onToggle,
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: AnimatedRotation(
                    turns: info.collapsed ? 0 : 0.25,
                    duration: const Duration(milliseconds: 160),
                    child: Icon(
                      PhosphorIcons.caretRight(PhosphorIconsStyle.bold),
                      size: 16,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            )
          : null,
    );

    Widget lead() => selecting
        ? Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Icon(
              selected
                  ? PhosphorIcons.checkSquare(PhosphorIconsStyle.fill)
                  : PhosphorIcons.square(),
              color: selected ? accent : theme.colorScheme.outline,
              size: 22,
            ),
          )
        : chevron();

    Widget menu() => onMenu == null || selecting
        ? const SizedBox(width: 4)
        : PrismIconButton(
            icon: PhosphorIcons.dotsThreeVertical(PhosphorIconsStyle.bold),
            tooltip: tr(context, 'Group actions', 'Acciones del grupo'),
            size: 36,
            iconSize: 18,
            onPressed: onMenu!,
          );

    Widget badges() => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (meta.pinned)
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Icon(
              PhosphorIcons.pushPin(PhosphorIconsStyle.fill),
              size: 13,
              color: accent,
            ),
          ),
        if (meta.rule != null)
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Tooltip(
              message: tr(context, 'Has a smart rule', 'Tiene una regla'),
              child: Icon(
                PhosphorIcons.magicWand(),
                size: 13,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        if (meta.archived)
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Icon(
              PhosphorIcons.archive(),
              size: 13,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
      ],
    );

    Widget title() => Row(
      children: [
        Flexible(
          child: Text(
            g.name,
            style: nameStyle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        badges(),
      ],
    );

    Widget labelChips() {
      final labels = [...meta.labels, ...meta.tags];
      if (labels.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Wrap(
          spacing: 4,
          runSpacing: 4,
          children: [
            for (final l in labels.take(4))
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  l,
                  style: theme.textTheme.labelSmall?.copyWith(color: textColor),
                ),
              ),
          ],
        ),
      );
    }

    Widget footer() => Row(
      children: [
        if (meta.showAvatars && direct.isNotEmpty) ...[
          GroupAvatarStack(memberIds: direct),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: Text(
            counts.join(' · '),
            style: sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );

    final border = highlight
        ? accent
        : selected
        ? accent.withValues(alpha: 0.7)
        : null;
    final semantic = [g.name, ...counts].join(', ');
    final desc = (g.description ?? '').trim();

    Widget surface({required Widget child, EdgeInsets? padding}) =>
        PrismSurface(
          onTap: onTap,
          padding: padding ?? const EdgeInsets.fromLTRB(4, 8, 4, 8),
          borderColor: border,
          fillColor: highlight ? accent.withValues(alpha: 0.10) : null,
          semanticLabel: semantic,
          child: child,
        );

    switch (layout) {
      case 'compact':
        return surface(
          padding: const EdgeInsets.fromLTRB(2, 4, 2, 4),
          child: Row(
            children: [
              lead(),
              GroupIcon(group: g, size: 28),
              const SizedBox(width: 10),
              Expanded(child: title()),
              if (counts.isNotEmpty) Text('${direct.length}', style: sub),
              menu(),
            ],
          ),
        );
      case 'folder':
        return surface(
          padding: const EdgeInsets.fromLTRB(2, 4, 2, 4),
          child: Row(
            children: [
              lead(),
              Icon(
                hasKids && !info.collapsed
                    ? PhosphorIcons.folderOpen(PhosphorIconsStyle.fill)
                    : PhosphorIcons.folder(PhosphorIconsStyle.fill),
                color: accent,
                size: 24,
              ),
              const SizedBox(width: 6),
              GroupIcon(group: g, size: 22),
              const SizedBox(width: 8),
              Expanded(child: title()),
              if (counts.isNotEmpty)
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 132),
                  child: Text(
                    counts.join(' · '),
                    style: sub,
                    maxLines: 1,
                    textAlign: TextAlign.end,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              menu(),
            ],
          ),
        );
      case 'grid':
        return PrismSurface(
          onTap: onTap,
          padding: EdgeInsets.zero,
          borderColor: border,
          fillColor: highlight ? accent.withValues(alpha: 0.10) : null,
          semanticLabel: semantic,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(PrismTokens.radiusMedium),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (look.banner case final b?)
                  GroupBanner(
                    id: b,
                    height: 56,
                    align: look.bannerAlign,
                    opacity: look.bannerOpacity,
                  )
                else
                  Container(height: 6, color: accent.withValues(alpha: 0.55)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 10, 4, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (selecting) lead(),
                          GroupIcon(group: g, size: 32),
                          const Spacer(),
                          menu(),
                        ],
                      ),
                      const SizedBox(height: 8),
                      title(),
                      const SizedBox(height: 4),
                      footer(),
                      if (hasKids && onDrill != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: PrismChip(
                            label: info.subCount == 1
                                ? tr(context, 'Open subgroup', 'Abrir subgrupo')
                                : tr(
                                    context,
                                    'Open ${info.subCount} subgroups',
                                    'Abrir ${info.subCount} subgrupos',
                                  ),
                            selected: false,
                            onTap: onDrill,
                            avatar: Icon(PhosphorIcons.folderOpen(), size: 14),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      case 'banner':
        return PrismSurface(
          onTap: onTap,
          padding: EdgeInsets.zero,
          borderColor: border,
          fillColor: highlight ? accent.withValues(alpha: 0.10) : null,
          semanticLabel: semantic,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(PrismTokens.radiusMedium),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (look.banner case final b?)
                  GroupBanner(
                    id: b,
                    height: look.bannerHeight,
                    align: look.bannerAlign,
                    opacity: look.bannerOpacity,
                  )
                else
                  Container(height: 4, color: accent.withValues(alpha: 0.6)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 10, 4, 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: lead(),
                      ),
                      GroupIcon(group: g, size: 40),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            title(),
                            if (desc.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(
                                  desc,
                                  style: sub,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            labelChips(),
                            const SizedBox(height: 8),
                            footer(),
                          ],
                        ),
                      ),
                      menu(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      default: // comfortable
        return surface(
          child: Row(
            children: [
              lead(),
              GroupIcon(group: g, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    title(),
                    if (desc.isNotEmpty)
                      Text(
                        desc,
                        style: sub,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    const SizedBox(height: 4),
                    footer(),
                  ],
                ),
              ),
              menu(),
            ],
          ),
        );
    }
  }
}
