import 'package:flutter/material.dart';

import 'package:prism_plurality/shared/utils/animations.dart';

/// Shows or hides [child] with the app's drop-down motion: the space opens
/// from the top while the content fades in, and closes the same way.
/// Matches [PrismExpandableSection]. Instant when reduced motion is on.
///
/// Use in place of `if (open) child` so a section, menu or chart slides
/// open instead of popping in.
class PrismReveal extends StatelessWidget {
  const PrismReveal({
    super.key,
    required this.open,
    required this.child,
    this.axis = Axis.vertical,
  });

  final bool open;
  final Widget child;

  /// Vertical (default) opens downwards; horizontal opens sideways.
  final Axis axis;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return ClipRect(
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: open ? 1 : 0),
        duration: still
            ? Duration.zero
            : Anim.md + const Duration(milliseconds: 40),
        curve: Curves.easeOutCubic,
        // Content that grows after opening (a report that loads, a list
        // that fills in) keeps sliding instead of snapping to its new size.
        child: AnimatedSize(
          duration: still ? Duration.zero : Anim.md,
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: child,
        ),
        builder: (context, value, child) {
          if (value == 0) return const SizedBox.shrink();
          // One shape throughout, so the child keeps its state when the
          // animation settles.
          return Align(
            alignment: axis == Axis.vertical
                ? Alignment.topCenter
                : AlignmentDirectional.centerStart,
            heightFactor: axis == Axis.vertical ? value : null,
            widthFactor: axis == Axis.horizontal ? value : null,
            child: Opacity(opacity: value, child: child),
          );
        },
      ),
    );
  }
}
