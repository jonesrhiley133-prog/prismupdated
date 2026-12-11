// Route entry for Fitness. The screen itself lives in `fx/fx_screen.dart`.
import 'package:flutter/material.dart';

import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/fitness/fx/fx_data.dart';
import 'package:prism_plurality/features/fitness/fx/fx_screen.dart';

String formatElapsed(Duration d) => fxClock(d);

bool isLiveWorkout(TrackerRecord w) => fxIsLive(w);

class FitnessScreen extends StatelessWidget {
  const FitnessScreen({super.key, this.showBackButton = false, this.initialTab = 'overview'});

  final bool showBackButton;
  final String initialTab;

  @override
  Widget build(BuildContext context) => FxScreen(showBackButton: showBackButton, initialTab: initialTab);
}
