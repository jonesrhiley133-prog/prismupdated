import 'package:flutter/material.dart';

import 'package:prism_plurality/shared/utils/animations.dart';

/// Animates content that changes in place (tabs, segmented views, wizard
/// steps): when [id] changes, the new content fades in and rises slightly.
///
/// Only the incoming content is animated — the old content is not kept on
/// screen for a cross-fade. That keeps it cheap and means steps that share
/// form or field keys never exist twice at once. Off when the system or
/// Prism asks for reduced motion.
class SectionSwitcher extends StatefulWidget {
  const SectionSwitcher({
    super.key,
    required this.id,
    required this.child,
    this.animateOnMount = false,
  });

  final Object? id;
  final Widget child;

  /// Also fade in when first built (for items that only exist on the new
  /// tab, see [switchIn]).
  final bool animateOnMount;

  @override
  State<SectionSwitcher> createState() => _SectionSwitcherState();
}

class _SectionSwitcherState extends State<SectionSwitcher>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Anim.md,
    value: 1,
  );
  late final Animation<double> _fade = CurvedAnimation(
    parent: _c,
    curve: Curves.easeOutCubic,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.animateOnMount &&
        !_mounted &&
        !(MediaQuery.maybeDisableAnimationsOf(context) ?? false)) {
      _c.forward(from: 0);
    }
    _mounted = true;
  }

  bool _mounted = false;

  late final Animation<Offset> _slide = Tween(
    begin: const Offset(0, 0.02),
    end: Offset.zero,
  ).animate(_fade);

  @override
  void didUpdateWidget(SectionSwitcher old) {
    super.didUpdateWidget(old);
    if (old.id != widget.id && !MediaQuery.of(context).disableAnimations) {
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _fade,
    child: SlideTransition(
      position: _slide,
      child: KeyedSubtree(key: ValueKey(widget.id), child: widget.child),
    ),
  );
}

/// [SectionSwitcher] for slivers (inside a [CustomScrollView]): when [id]
/// changes, the new sliver fades in. Off when reduced motion is on.
class SliverSectionSwitcher extends StatefulWidget {
  const SliverSectionSwitcher({
    super.key,
    required this.id,
    required this.sliver,
  });

  final Object? id;
  final Widget sliver;

  @override
  State<SliverSectionSwitcher> createState() => _SliverSectionSwitcherState();
}

class _SliverSectionSwitcherState extends State<SliverSectionSwitcher>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Anim.md,
    value: 1,
  );
  late final Animation<double> _fade = CurvedAnimation(
    parent: _c,
    curve: Curves.easeOutCubic,
  );

  @override
  void didUpdateWidget(SliverSectionSwitcher old) {
    super.didUpdateWidget(old);
    if (old.id != widget.id && !MediaQuery.of(context).disableAnimations) {
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SliverFadeTransition(
    opacity: _fade,
    sliver: KeyedSubtree(key: ValueKey(widget.id), child: widget.sliver),
  );
}

/// Wraps each of a tab's items so they fade in together when [id] (the tab)
/// changes, while each stays its own child of the parent list (keeping that
/// list's own spacing).
List<Widget> switchIn(Object? id, Iterable<Widget> items) => [
  for (final w in items)
    SectionSwitcher(id: id, animateOnMount: true, child: w),
];
