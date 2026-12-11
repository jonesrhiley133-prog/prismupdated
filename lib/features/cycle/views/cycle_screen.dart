import 'package:flutter/material.dart';

import 'package:prism_plurality/features/cycle/cx/cx_log.dart';
import 'package:prism_plurality/features/cycle/cx/cx_screen.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';

/// Short label for a flow level (0 none … 4 heavy).
String flowLabel(BuildContext context, int flow) {
  final l10n = context.l10n;
  return switch (flow) {
    1 => l10n.cycleFlowSpotting,
    2 => l10n.cycleFlowLight,
    3 => l10n.cycleFlowMedium,
    4 => l10n.cycleFlowHeavy,
    _ => l10n.cycleFlowNone,
  };
}

/// Opens the daily record for [day]: shared bleeding, logs, estimates and
/// everything else recorded that day across Prism.
Future<void> showCycleDaySheet(BuildContext context, DateTime day) => showCxDay(context, day);

/// Cycle tracking. Kept as the route entry point; the screen itself lives in
/// `cx_screen.dart`.
class CycleScreen extends StatelessWidget {
  const CycleScreen({super.key, this.showBackButton = false, this.initialTab = 'overview'});

  final bool showBackButton;
  final String initialTab;

  @override
  Widget build(BuildContext context) => CxScreen(showBackButton: showBackButton, initialTab: initialTab);
}
