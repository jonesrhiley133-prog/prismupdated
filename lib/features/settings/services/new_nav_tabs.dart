import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:prism_plurality/core/database/database_providers.dart';
import 'package:prism_plurality/features/settings/providers/settings_providers.dart';

const _doneKey = 'nav.newTabs.v090';

/// Tabs added in 0.90, put at the front of "More" so they're on the first
/// swipe page.
const newNavTabIds = ['headmateTools', 'care', 'presences', 'triggers', 'medicalId'];

/// One-time: people with a saved navigation layout get the new tabs too
/// (a fresh layout already has them). Runs once per device; they can be
/// moved or hidden again in Settings › Navigation.
final newNavTabsOnboardingProvider = Provider<void>((ref) {
  final settings = ref.watch(systemSettingsProvider).value;
  if (settings == null) return;
  final t = Timer(const Duration(seconds: 3), () async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_doneKey) ?? false) return;
      final repo = ref.read(systemSettingsRepositoryProvider);
      final now = await repo.getSettings();
      final usesDefault = now.navBarItems.isEmpty && now.navBarOverflowItems.isEmpty;
      if (!usesDefault) {
        final missing = [
          for (final id in newNavTabIds)
            if (!now.navBarItems.contains(id) && !now.navBarOverflowItems.contains(id)) id,
        ];
        if (missing.isNotEmpty) {
          await repo.updateNavBarOverflowItems([...missing, ...now.navBarOverflowItems]);
        }
      }
      await prefs.setBool(_doneKey, true);
    } catch (_) {
      // Tried again next launch.
    }
  });
  ref.onDispose(t.cancel);
});
