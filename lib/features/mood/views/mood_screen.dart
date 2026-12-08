import 'package:flutter/widgets.dart';

import 'package:prism_plurality/features/mood/center/mood_center_screen.dart';

/// The Mood tab: the Mood & Emotional Wellbeing Center.
class MoodScreen extends StatelessWidget {
  const MoodScreen({super.key, this.showBackButton = false});

  final bool showBackButton;

  @override
  Widget build(BuildContext context) =>
      MoodCenterScreen(showBackButton: showBackButton);
}
