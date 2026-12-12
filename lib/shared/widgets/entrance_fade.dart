import 'package:flutter/material.dart';

/// Fades a child in and lifts it a few pixels into place the first time it
/// is built. [index] staggers items in a list (capped so long lists don't
/// wait). Set [animate] to false to show the child straight away, e.g. for
/// items that have already been seen once. Off with reduced motion.
///
/// Once finished it costs nothing: the fade sits at full opacity, which
/// Flutter draws without an extra layer.
class EntranceFade extends StatefulWidget {
  const EntranceFade({super.key, required this.child, this.index = 0, this.animate = true, this.rise = 10});

  final Widget child;
  final int index;
  final bool animate;
  final double rise;

  @override
  State<EntranceFade> createState() => _EntranceFadeState();
}

class _EntranceFadeState extends State<EntranceFade> with SingleTickerProviderStateMixin {
  static const _step = 40;
  static const _run = 280;

  late final int _delay = widget.index.clamp(0, 8) * _step;
  late final AnimationController _c = AnimationController(vsync: this, duration: Duration(milliseconds: _run + _delay), value: widget.animate ? 0 : 1);
  late final Animation<double> _t = CurvedAnimation(parent: _c, curve: Interval(_delay / (_run + _delay), 1, curve: Curves.easeOutCubic));
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (_c.value >= 1) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _t,
    child: AnimatedBuilder(
      animation: _t,
      // Always the same widget type, so the child keeps its state when the
      // animation ends.
      builder: (context, child) => Transform.translate(offset: Offset(0, (1 - _t.value) * widget.rise), child: child),
      child: widget.child,
    ),
  );
}
