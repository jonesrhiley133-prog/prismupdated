import 'package:flutter/material.dart';

/// Put inside a page's body: when [id] (the selected tab or view) changes,
/// the page scrolls back to the very top, so a new tab never opens part-way
/// down.
///
/// Pages with a top bar scroll in a [NestedScrollView]. Only its outer
/// scroll is reset: that resets the inner list too, while jumping the inner
/// list to 0 would push the outer one to its end and leave the page
/// scrolled down (the old Cycle and Journal bug).
class TabScrollReset extends StatefulWidget {
  const TabScrollReset({super.key, required this.id, required this.child});

  final Object? id;
  final Widget child;

  /// Scrolls the page around [context] to the top, now and after the next
  /// layout. [context] must be inside the page body.
  static void toTop(BuildContext context) {
    void reset() {
      if (!context.mounted) return;
      final ns = context.findAncestorStateOfType<NestedScrollViewState>();
      final c = ns?.outerController ?? PrimaryScrollController.maybeOf(context);
      if (c == null || !c.hasClients) return;
      for (final p in c.positions) {
        if (p.pixels != p.minScrollExtent) p.jumpTo(p.minScrollExtent);
      }
    }

    reset();
    WidgetsBinding.instance.addPostFrameCallback((_) => reset());
  }

  @override
  State<TabScrollReset> createState() => _TabScrollResetState();
}

class _TabScrollResetState extends State<TabScrollReset> {
  @override
  void didUpdateWidget(TabScrollReset old) {
    super.didUpdateWidget(old);
    if (old.id != widget.id) TabScrollReset.toTop(context);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
