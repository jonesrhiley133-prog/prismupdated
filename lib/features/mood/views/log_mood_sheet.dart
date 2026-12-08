import 'package:flutter/widgets.dart';

import 'package:prism_plurality/domain/models/mood_entry.dart';
import 'package:prism_plurality/features/mood/center/mood_check_in.dart';

/// Opens the mood check-in, optionally editing [editing]. Every place in
/// the app that logs a mood goes through here, so they all get the Mood
/// Center check-in. [initialMood] pre-picks a feeling from the older 1–5
/// scale.
Future<void> showLogMoodSheet(
  BuildContext context, {
  MoodEntry? editing,
  int? initialMood,
}) {
  return showMoodCheckIn(
    context,
    editing: editing,
    emotion: switch (initialMood) {
      1 => 'sad',
      2 => 'uneasy',
      3 => 'okay',
      4 => 'content',
      5 => 'happy',
      _ => null,
    },
  );
}
