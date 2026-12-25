import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether Prism is behind its PIN / biometric lock right now. Set by the
/// app shell; features that share data off the device (Discord presence)
/// pause while it's true.
class AppLockedNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool locked) {
    if (state != locked) state = locked;
  }
}

final appLockedProvider = NotifierProvider<AppLockedNotifier, bool>(AppLockedNotifier.new);
