import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Keeps its child fully above the on-screen keyboard.
///
/// Flutter already lifts layouts by the keyboard inset the engine reports,
/// but on some Android devices (seen on Samsung phones with button
/// navigation) that inset comes up short by about the height of the system
/// navigation bar, leaving text boxes partly behind the keyboard. This widget
/// asks Android for the keyboard's real height once the keyboard settles and
/// adds exactly the missing space to the keyboard inset every page sees:
/// nothing on devices that already report the right value.
class KeyboardClearance extends StatefulWidget {
  const KeyboardClearance({super.key, required this.child});

  final Widget child;

  static const _channel = MethodChannel('com.prismplural.prism/keyboard');

  /// Physical pixels of keyboard the engine is missing, or 0. Exposed for
  /// tests.
  @visibleForTesting
  static double deficitPhysical({
    required double nativeImeBottom,
    required double engineInsetBottom,
  }) {
    if (engineInsetBottom <= 0 || nativeImeBottom <= 0) return 0;
    final gap = nativeImeBottom - engineInsetBottom;
    return gap > 2 ? gap : 0;
  }

  @override
  State<KeyboardClearance> createState() => _KeyboardClearanceState();
}

class _KeyboardClearanceState extends State<KeyboardClearance>
    with WidgetsBindingObserver {
  /// Missing space in the view's logical pixels (before any UI scaling).
  double _extra = 0;
  Timer? _settle;
  int _generation = 0;

  bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    if (_supported) {
      WidgetsBinding.instance.addObserver(this);
      _schedule();
    }
  }

  @override
  void dispose() {
    _settle?.cancel();
    if (_supported) WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeMetrics() => _schedule();

  void _schedule() {
    _settle?.cancel();
    // Wait for the keyboard animation to finish before measuring.
    _settle = Timer(const Duration(milliseconds: 320), _measure);
  }

  Future<void> _measure() async {
    if (!mounted) return;
    final gen = ++_generation;
    final view = View.maybeOf(context);
    if (view == null) return;
    final engineInset = view.viewInsets.bottom;
    double extra = 0;
    if (engineInset > 0) {
      try {
        final res = await KeyboardClearance._channel
            .invokeMapMethod<String, Object?>('imeBottom');
        final ime = (res?['ime'] as num?)?.toDouble() ?? 0;
        final visible = res?['visible'] as bool? ?? true;
        if (visible) {
          final px = KeyboardClearance.deficitPhysical(
            nativeImeBottom: ime,
            engineInsetBottom: engineInset,
          );
          // Never more than a navigation bar's worth plus a little.
          extra = math.min(px / view.devicePixelRatio, 96);
        }
      } catch (_) {
        extra = 0;
      }
    }
    if (!mounted || gen != _generation) return;
    if ((extra - _extra).abs() > 0.5) setState(() => _extra = extra);
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    var add = 0.0;
    if (_extra > 0 && mq.viewInsets.bottom > 0) {
      // Convert view pixels to this subtree's pixels (accessibility UI scale).
      final view = View.of(context);
      final viewWidth = view.physicalSize.width / view.devicePixelRatio;
      final localWidth = mq.size.width;
      final scale = viewWidth > 0 && localWidth > 0
          ? localWidth / viewWidth
          : 1.0;
      add = _extra * scale;
    }
    // Always the same widget shape so pages below never lose their state.
    return MediaQuery(
      data: mq.copyWith(
        viewInsets: mq.viewInsets.copyWith(bottom: mq.viewInsets.bottom + add),
      ),
      child: widget.child,
    );
  }
}
