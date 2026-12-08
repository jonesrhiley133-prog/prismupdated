import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:prism_plurality/domain/models/mood_entry.dart';
import 'package:prism_plurality/features/mood/center/mood_center_data.dart';
import 'package:prism_plurality/features/mood/providers/mood_providers.dart';

/// Session toggle: private check-ins stay hidden on Mood pages until this
/// is turned on. It resets when the app restarts.
final moodShowPrivateProvider = NotifierProvider<_ShowPrivate, bool>(
  _ShowPrivate.new,
);

class _ShowPrivate extends Notifier<bool> {
  @override
  bool build() => false;
  void toggle() => state = !state;
  void set(bool v) => state = v;
}

/// Check-ins the Mood pages show, newest first: private ones are left out
/// unless [moodShowPrivateProvider] is on.
final moodVisibleEntriesProvider = Provider<List<MoodEntry>>((ref) {
  final all = ref.watch(moodEntriesProvider).value ?? const <MoodEntry>[];
  if (ref.watch(moodShowPrivateProvider)) return all;
  final meta = ref.watch(moodMetaProvider);
  return [
    for (final e in all)
      if (!(meta[e.id]?.isPrivate ?? false)) e,
  ];
});

/// How many check-ins are hidden because they're private.
final moodHiddenCountProvider = Provider<int>((ref) {
  if (ref.watch(moodShowPrivateProvider)) return 0;
  final meta = ref.watch(moodMetaProvider);
  return meta.values.where((m) => m.isPrivate).length;
});
