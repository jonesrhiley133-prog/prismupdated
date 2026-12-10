import 'package:intl/intl.dart';

import 'package:prism_plurality/features/social/widgets/social_widgets.dart' show SocialImage;
import 'package:prism_plurality/features/work/center/work_calc.dart';
import 'package:prism_plurality/features/work/center/work_data.dart';
import 'package:prism_plurality/features/work/utils/money.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Shared building blocks for the Work pages. Colours come from the theme,
/// so the navy-and-lavender look follows whatever theme is active.

String workMoney(int cents, String currency) => formatMoneyCents(cents, currency);

String workTime(BuildContext context, DateTime t, {bool h24 = false}) =>
    (h24 ? DateFormat.Hm() : DateFormat.jm()).format(t);

String workRangeLabel(DateTime from, DateTime toExclusive) {
  final last = addDays(toExclusive, -1);
  if (last == from) return DateFormat('MMM d').format(from);
  if (from.year != last.year) {
    return '${DateFormat('MMM d, y').format(from)} – ${DateFormat('MMM d, y').format(last)}';
  }
  if (from.month == last.month) return '${DateFormat('MMM d').format(from)} – ${last.day}';
  return '${DateFormat('MMM d').format(from)} – ${DateFormat('MMM d').format(last)}';
}

Color workJobColor(BuildContext context, JobProfile? p) {
  final v = p?.colorValue;
  return v == null ? Theme.of(context).colorScheme.primary : Color(v);
}

/// A rounded card with the reference's soft border.
class WorkPanel extends StatelessWidget {
  const WorkPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.accent = false,
    this.radius = 22,
  });
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  /// A primary-tinted border and fill (the predictor card).
  final bool accent;
  final double radius;

  @override
  Widget build(BuildContext context) {
    if (!accent) {
      return PrismSurface(padding: padding, borderRadius: radius, onTap: onTap, child: child);
    }
    final c = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            color: c.primary.withValues(alpha: 0.10),
            border: Border.all(color: c.primary.withValues(alpha: 0.45)),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Outlined or tinted box used inside panels (stat tiles, sidebar).
class WorkInset extends StatelessWidget {
  const WorkInset({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(12),
    this.radius = 16,
    this.onTap,
  });
  final Widget child;
  final EdgeInsets padding;
  final double radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            color: c.onSurface.withValues(alpha: 0.035),
            border: Border.all(color: c.onSurface.withValues(alpha: 0.13)),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// One of the pill tabs under the header.
class WorkTabPill extends StatelessWidget {
  const WorkTabPill({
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
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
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
            duration: const Duration(milliseconds: 180),
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              color: selected ? c.primary.withValues(alpha: 0.85) : c.surface.withValues(alpha: 0.35),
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

/// A date-range button with a subtitle (Today / Dec 8).
class WorkRangeButton extends StatelessWidget {
  const WorkRangeButton({
    super.key,
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    return Semantics(
      selected: selected,
      button: true,
      label: '$label, $subtitle',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.fromLTRB(8, 9, 8, 9),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              color: selected ? c.primary.withValues(alpha: 0.18) : c.surface.withValues(alpha: 0.30),
              border: Border.all(
                color: selected ? c.primary : c.onSurface.withValues(alpha: 0.16),
                width: selected ? 1.6 : 1,
              ),
            ),
            child: Row(
              children: [
                Icon(icon, size: 18, color: c.onSurface.withValues(alpha: 0.9)),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          label,
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          subtitle,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: c.onSurface.withValues(alpha: 0.75),
                          ),
                        ),
                      ),
                    ],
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

/// An icon + label + value tile (Time Worked, Total Earnings, Shifts).
class WorkStatTile extends StatelessWidget {
  const WorkStatTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.onTap,
    this.stacked = false,
  });

  /// Icon above the text, for tiles too narrow to sit side by side.
  final bool stacked;
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final circle = Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: theme.colorScheme.onSurface.withValues(alpha: 0.06),
      ),
      child: Icon(icon, size: 20),
    );
    Widget texts(CrossAxisAlignment align) => Column(
      crossAxisAlignment: align,
      children: [
        Text(
          label,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: align == CrossAxisAlignment.center ? TextAlign.center : null,
          style: theme.textTheme.labelSmall?.copyWith(height: 1.15),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: align == CrossAxisAlignment.center ? Alignment.center : Alignment.centerLeft,
          child: Text(value, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
        ),
      ],
    );
    return WorkInset(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(10, 10, 8, 10),
      // Stack icon over text on small phones, where three tiles side by
      // side leave no room for both. (Screen width, not LayoutBuilder:
      // these tiles sit inside IntrinsicHeight rows.)
      child: stacked || MediaQuery.sizeOf(context).width < 400
          ? Column(children: [circle, const SizedBox(height: 6), texts(CrossAxisAlignment.center)])
          : Row(
              children: [
                circle,
                const SizedBox(width: 8),
                Expanded(child: texts(CrossAxisAlignment.start)),
              ],
            ),
    );
  }
}

/// Small rounded badge (duration outlined, money tinted).
class WorkBadge extends StatelessWidget {
  const WorkBadge({
    super.key,
    required this.label,
    this.icon,
    this.leading,
    this.filled = false,
    this.color,
    this.maxLines = 1,
  });
  final int maxLines;
  final String label;
  final IconData? icon;
  final Widget? leading;
  final bool filled;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = color ?? theme.colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: filled ? c.withValues(alpha: 0.22) : theme.colorScheme.onSurface.withValues(alpha: 0.05),
        border: Border.all(
          color: filled ? c.withValues(alpha: 0.7) : theme.colorScheme.onSurface.withValues(alpha: 0.14),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 6)],
          if (icon != null) ...[Icon(icon, size: 16), const SizedBox(width: 6)],
          Flexible(
            child: Text(
              label,
              maxLines: maxLines,
              textAlign: maxLines > 1 ? TextAlign.center : null,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

/// The job's logo, or a coloured tile with its initial.
class WorkJobLogo extends StatelessWidget {
  const WorkJobLogo({super.key, required this.profile, this.size = 44, this.radius});
  final JobProfile? profile;
  final double size;
  final double? radius;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius ?? size * 0.22);
    final logo = profile?.logo;
    if (logo != null) {
      return ClipRRect(
        borderRadius: r,
        child: SizedBox(
          width: size,
          height: size,
          child: SocialImage(id: logo, width: size, height: size),
        ),
      );
    }
    final c = workJobColor(context, profile);
    final name = profile?.name ?? '';
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(borderRadius: r, color: c.withValues(alpha: 0.85)),
      child: name.isEmpty
          ? Icon(Icons.work_outline, color: Colors.white, size: size * 0.5)
          : Text(
              name.characters.first.toUpperCase(),
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: size * 0.45),
            ),
    );
  }
}

/// A section header with an icon (Shift History, Earnings Overview).
class WorkSectionHeader extends StatelessWidget {
  const WorkSectionHeader({super.key, required this.icon, required this.title, this.trailing});
  final IconData icon;
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(icon, size: 26, color: theme.colorScheme.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        ?trailing,
      ],
    );
  }
}

/// A −/value/+ control.
class WorkStepper extends StatelessWidget {
  const WorkStepper({
    super.key,
    required this.value,
    required this.onMinus,
    required this.onPlus,
    this.semanticLabel,
  });
  final String value;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    Widget btn(IconData i, VoidCallback? f, String tip) => Semantics(
      button: true,
      label: '$tip ${semanticLabel ?? ''}',
      child: InkWell(
        onTap: f,
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          width: 38,
          height: 40,
          child: Icon(i, size: 20, color: f == null ? c.onSurface.withValues(alpha: 0.3) : null),
        ),
      ),
    );
    return Container(
      height: 42,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.onSurface.withValues(alpha: 0.22)),
        color: c.surface.withValues(alpha: 0.25),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          btn(Icons.remove, onMinus, 'Decrease'),
          Container(
            constraints: const BoxConstraints(minWidth: 44),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              border: Border.symmetric(vertical: BorderSide(color: c.onSurface.withValues(alpha: 0.18))),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 6),
            height: double.infinity,
            child: Text(value, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
          ),
          btn(Icons.add, onPlus, 'Increase'),
        ],
      ),
    );
  }
}

/// A shortcut card (Add Shift, Schedule, Paycheck, Goals).
class WorkQuickCard extends StatelessWidget {
  const WorkQuickCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return WorkPanel(
      onTap: onTap,
      radius: 20,
      padding: const EdgeInsets.fromLTRB(12, 12, 10, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 28, color: theme.colorScheme.primary),
          const SizedBox(height: 8),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.8),
            ),
          ),
        ],
      ),
    );
  }
}

/// A round icon button matching the header actions.
class WorkCircleButton extends StatelessWidget {
  const WorkCircleButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.size = 44,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          customBorder: const CircleBorder(),
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: c.surface.withValues(alpha: 0.35),
              border: Border.all(color: c.onSurface.withValues(alpha: 0.18)),
            ),
            child: Icon(icon, size: size * 0.48),
          ),
        ),
      ),
    );
  }
}

/// A status dot chip ("● Active").
class WorkStatusChip extends StatelessWidget {
  const WorkStatusChip({super.key, required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: color.withValues(alpha: 0.14),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(label, style: theme.textTheme.labelMedium),
        ],
      ),
    );
  }
}

const workActiveGreen = Color(0xFF4ADE80);

String statusLabel(BuildContext context, String s) => switch (s) {
  'active' => tr(context, 'Active', 'Activo'),
  'leave' => tr(context, 'On leave', 'De baja'),
  'former' => tr(context, 'Former', 'Anterior'),
  _ => s,
};

/// Lays out a Work chart inside its own box.
///
/// Measures the real width it is given (so it follows sidebars, rotation and
/// window resizes), works out how many x-axis labels fit, and when there are
/// more points than fit at [minSlot] pixels each it scrolls sideways inside
/// the box instead of squeezing — the page around it stays put. The chart
/// area is clipped to the box as a last guard; values are sized to fit first.
class WorkChartFrame extends StatefulWidget {
  const WorkChartFrame({
    super.key,
    required this.height,
    required this.count,
    required this.builder,
    this.minSlot = 14,
    this.labelWidth = 34,
  });

  final double height;

  /// Number of x positions (bars or points).
  final int count;

  /// Narrowest a single x position may get before the chart scrolls.
  final double minSlot;

  /// Room one bottom label needs; decides label density.
  final double labelWidth;

  /// Builds the chart for [width]; show every [labelEvery]th bottom label.
  final Widget Function(BuildContext context, double width, int labelEvery) builder;

  @override
  State<WorkChartFrame> createState() => _WorkChartFrameState();
}

class _WorkChartFrameState extends State<WorkChartFrame> {
  final _scroll = ScrollController();
  bool _jumped = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: widget.height,
    child: LayoutBuilder(
      builder: (context, box) {
        final avail = box.maxWidth.isFinite ? box.maxWidth : 320.0;
        final n = widget.count < 1 ? 1 : widget.count;
        final needed = n * widget.minSlot + 48;
        // Squeeze a little before scrolling: a month on a small phone
        // should fit without hiding the axis labels off to the left.
        final width = needed > avail * 1.3 ? needed : avail;
        final slot = (width - 48) / n;
        final every = (widget.labelWidth / slot).ceil().clamp(1, n);
        final chart = ClipRect(
          child: SizedBox(
            width: width,
            height: widget.height,
            // Room above for the top axis label, which the chart centres on
            // the top grid line, and to the right for the last bar.
            child: Padding(
              padding: const EdgeInsets.only(top: 10, right: 6),
              child: widget.builder(context, width - 6, every),
            ),
          ),
        );
        if (width <= avail) return chart;
        // Start at the latest data, which is what people look for first.
        if (!_jumped) {
          _jumped = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
          });
        }
        return Scrollbar(
          controller: _scroll,
          child: SingleChildScrollView(
            controller: _scroll,
            scrollDirection: Axis.horizontal,
            physics: const ClampingScrollPhysics(),
            child: chart,
          ),
        );
      },
    ),
  );
}

/// Room the left axis needs for the widest of [labels].
double workAxisReserve(BuildContext context, Iterable<String> labels) {
  final style = Theme.of(context).textTheme.labelSmall;
  var w = 24.0;
  for (final l in labels) {
    final tp = TextPainter(
      text: TextSpan(text: l, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    if (tp.width > w) w = tp.width;
  }
  return (w + 14).clamp(28.0, 80.0);
}
