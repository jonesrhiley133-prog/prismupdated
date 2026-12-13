import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:prism_plurality/shared/theme/app_theme.dart';

const _key = 'prism.theme.mediumSaturation';

/// How colourful the Medium brightness is, 0 (grey) to 1 (rich).
final mediumSaturationProvider =
    NotifierProvider<MediumSaturationNotifier, double>(
      MediumSaturationNotifier.new,
    );

class MediumSaturationNotifier extends Notifier<double> {
  @override
  double build() {
    _load();
    return AppTheme.defaultMediumSaturation;
  }

  Future<void> _load() async {
    try {
      final v = (await SharedPreferences.getInstance()).getDouble(_key);
      if (v != null) state = v.clamp(0.0, 1.0);
    } catch (_) {}
  }

  Future<void> set(double value) async {
    state = value.clamp(0.0, 1.0);
    try {
      await (await SharedPreferences.getInstance()).setDouble(_key, state);
    } catch (_) {}
  }
}
