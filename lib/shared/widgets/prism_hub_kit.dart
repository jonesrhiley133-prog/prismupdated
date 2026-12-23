/// Building blocks shared by the redesigned Home, Finances and Notes pages:
/// a titled page header with round actions, panel cards, icon tiles, dashed
/// "add" buttons, responsive two-column pairs and an action sheet.
///
/// Everything takes its colours from the active theme — no hardcoded hues,
/// glows or decorative gradients.
library;

import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/features/appearance/models/look.dart';
import 'package:prism_plurality/shared/theme/look_theme.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// A page header: big title, a "•"-joined subtitle, round action buttons
/// and an optional back button.
class HubHeader extends StatelessWidget {
  const HubHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    this.onBack,
    this.leading,
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final VoidCallback? onBack;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        MediaQuery.paddingOf(context).top + 10,
        12,
        10,
      ),
      child: Row(
        children: [
          if (onBack != null) ...[
            HubRoundButton(
              icon: AppIcons.arrowBack,
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              onTap: onBack!,
            ),
            const SizedBox(width: 12),
          ],
          if (leading != null) ...[leading!, const SizedBox(width: 10)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          for (final a in actions)
            Padding(padding: const EdgeInsets.only(left: 8), child: a),
        ],
      ),
    );
  }
}

/// Round outlined icon button used in [HubHeader]. [filled] uses the
/// primary colour (for the main "add" action).
class HubRoundButton extends StatelessWidget {
  const HubRoundButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.filled = false,
    this.badge = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool filled;
  final bool badge;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: Material(
          color: filled
              ? cs.primary
              : lookFillOf(context, cs.surfaceContainerHigh, element: 'button'),
          shape: CircleBorder(
            side: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.6)),
          ),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 48,
              height: 48,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Icon(
                    icon,
                    size: 22,
                    color: filled ? cs.onPrimary : cs.onSurface,
                  ),
                  if (badge)
                    Positioned(
                      top: 10,
                      right: 11,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: cs.primary,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A rounded panel with a header row (icon, title, optional trailing
/// widget / "View all" link) and content.
class HubCard extends StatelessWidget {
  const HubCard({
    super.key,
    this.title,
    this.icon,
    this.trailing,
    this.onOpen,
    this.openLabel,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(14, 12, 14, 14),
    this.background,
  });

  final String? title;
  final IconData? icon;
  final Widget? trailing;

  /// Shows a chevron (or [openLabel] + chevron) that calls this.
  final VoidCallback? onOpen;
  final String? openLabel;
  final Widget child;
  final EdgeInsets padding;

  /// Optional media id painted behind the content (user-chosen banner).
  final String? background;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final header = title == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 22, color: cs.primary),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      title!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                ?trailing,
                if (onOpen != null)
                  InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: onOpen,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 6,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (openLabel != null)
                            Text(
                              openLabel!,
                              style: theme.textTheme.labelLarge?.copyWith(
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          Icon(
                            AppIcons.chevronRight,
                            size: 18,
                            semanticLabel: openLabel ?? title,
                            color: cs.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          );
    final content = Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [?header, child],
      ),
    );
    // A theme's card style (colour, see-through, border, corners) applies
    // here just as it does to Prism's other cards.
    final look = LookTheme.of(context);
    final cardStyle = look?.style(LookElement.card);
    final radius = BorderRadius.circular(cardStyle?.radius ?? 22);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: look?.gradient(LookElement.card) != null
            ? null
            : look?.fill(LookElement.card) ??
                  lookFill(theme, cs.surfaceContainer.withValues(alpha: 0.92)),
        gradient: look?.gradient(LookElement.card),
        borderRadius: radius,
        border:
            look?.border(LookElement.card) ??
            Border.all(color: cs.outlineVariant.withValues(alpha: 0.5)),
        boxShadow: look?.shadow(LookElement.card),
      ),
      child: background == null
          ? content
          : Stack(
              children: [
                Positioned.fill(child: PrismMediaView(id: background!)),
                Positioned.fill(
                  child: ColoredBox(color: cs.surface.withValues(alpha: 0.55)),
                ),
                content,
              ],
            ),
    );
  }
}

/// A smaller inset row/box inside a [HubCard].
class HubInset extends StatelessWidget {
  const HubInset({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: lookFillOf(
        context,
        cs.surfaceContainerHigh.withValues(alpha: 0.8),
      ),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Round tinted icon "badge" used as a row leading.
class HubIconBadge extends StatelessWidget {
  const HubIconBadge(this.icon, {super.key, this.color, this.size = 40});

  final IconData icon;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.primary;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.16),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: size * 0.5, color: c),
    );
  }
}

/// Icon-over-label tile (quick actions, note categories).
class HubTile extends StatelessWidget {
  const HubTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.count,
    this.selected = false,
    this.onLongPress,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final String? count;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: count == null ? label : '$label, $count',
      excludeSemantics: true,
      child: Material(
        color: selected
            ? cs.primaryContainer
            : lookFill(theme, cs.surfaceContainerHigh.withValues(alpha: 0.85)),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: selected
                ? cs.primary.withValues(alpha: 0.7)
                : cs.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          onLongPress: onLongPress,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 72),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    size: 26,
                    color: selected ? cs.onPrimaryContainer : cs.onSurface,
                  ),
                  const SizedBox(height: 6),
                  // One word never breaks mid-word: it shrinks to fit.
                  if (!label.trim().contains(' '))
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        maxLines: 1,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: selected ? cs.onPrimaryContainer : null,
                        ),
                      ),
                    )
                  else
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: selected ? cs.onPrimaryContainer : null,
                      ),
                    ),
                  if (count != null)
                    Text(
                      count!,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: selected
                            ? cs.onPrimaryContainer
                            : cs.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A grid of [HubTile]s with [columns] per row (fewer on narrow widths).
class HubTileGrid extends StatelessWidget {
  const HubTileGrid({super.key, required this.tiles, this.columns = 5});

  final List<Widget> tiles;
  final int columns;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final scale = MediaQuery.textScalerOf(context).scale(1);
        var cols = columns;
        while (cols > 2 && c.maxWidth / cols < 64 * scale) {
          cols--;
        }
        final w = (c.maxWidth - 8 * (cols - 1)) / cols;
        // Rows keep one height, so a label that wraps doesn't leave its
        // neighbours shorter.
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var r = 0; r < tiles.length; r += cols)
              Padding(
                padding: EdgeInsets.only(top: r == 0 ? 0 : 8),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = r; i < r + cols; i++) ...[
                        if (i > r) const SizedBox(width: 8),
                        SizedBox(
                          width: w,
                          child: i < tiles.length ? tiles[i] : null,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Dashed outline "+ label" button.
class HubDashedButton extends StatelessWidget {
  const HubDashedButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.vertical = false,
  });

  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final bool vertical;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final ic = Icon(icon ?? AppIcons.add, size: vertical ? 26 : 18);
    final txt = Text(
      label,
      textAlign: TextAlign.center,
      style: theme.textTheme.labelLarge,
    );
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: CustomPaint(
          painter: _DashPainter(cs.outline.withValues(alpha: 0.7)),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 14,
              vertical: vertical ? 14 : 10,
            ),
            child: vertical
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [ic, const SizedBox(height: 4), txt],
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      ic,
                      const SizedBox(width: 6),
                      Flexible(child: txt),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _DashPainter extends CustomPainter {
  _DashPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(18)),
      );
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, d + 6), p);
        d += 10;
      }
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}

/// Two widgets side by side on wide enough screens, stacked otherwise.
class HubPair extends StatelessWidget {
  const HubPair({
    super.key,
    required this.left,
    required this.right,
    this.leftFlex = 1,
    this.rightFlex = 1,
    this.minWidth = 520,
  });

  final Widget left;
  final Widget right;
  final int leftFlex;
  final int rightFlex;

  /// Below this width the two stack.
  final double minWidth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final scale = MediaQuery.textScalerOf(context).scale(1);
        if (c.maxWidth < minWidth * scale) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [left, const SizedBox(height: 12), right],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: leftFlex, child: left),
              const SizedBox(width: 12),
              Expanded(flex: rightFlex, child: right),
            ],
          ),
        );
      },
    );
  }
}

/// An action for [showHubActions].
class HubAction {
  const HubAction(
    this.icon,
    this.label,
    this.onTap, {
    this.destructive = false,
    this.subtitle,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool destructive;
  final String? subtitle;
}

/// A bottom sheet of actions (overflow menus).
Future<void> showHubActions(
  BuildContext context, {
  required String title,
  required List<HubAction> actions,
}) {
  return PrismSheet.show(
    context: context,
    title: title,
    builder: (ctx) => Flexible(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
        children: [
          for (final a in actions)
            PrismListRow(
              leading: Icon(
                a.icon,
                color: a.destructive ? Theme.of(ctx).colorScheme.error : null,
              ),
              title: Text(
                a.label,
                style: a.destructive
                    ? TextStyle(color: Theme.of(ctx).colorScheme.error)
                    : null,
              ),
              subtitle: a.subtitle == null ? null : Text(a.subtitle!),
              onTap: () {
                Navigator.of(ctx).pop();
                a.onTap();
              },
            ),
        ],
      ),
    ),
  );
}

/// Small "pill" label (status, category, tag).
class HubPill extends StatelessWidget {
  const HubPill(this.label, {super.key, this.icon, this.color, this.onTap});

  final String label;
  final IconData? icon;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final c = color ?? cs.primary;
    final body = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: c),
            const SizedBox(width: 5),
          ],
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
    if (onTap == null) return body;
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: body,
    );
  }
}

/// A full-width search field styled like the references.
class HubSearchField extends StatelessWidget {
  const HubSearchField({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
    this.trailing,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return PrismTextField(
      controller: controller,
      hintText: hint,
      prefixIcon: Icon(AppIcons.search),
      suffix: trailing,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
    );
  }
}
