// The Journal screen. The implementation lives in features/journal/jx.
import 'package:flutter/material.dart';

import 'package:prism_plurality/features/journal/jx/jx_screen.dart';

class JournalScreen extends StatelessWidget {
  const JournalScreen({super.key, this.showBackButton = false});

  final bool showBackButton;

  @override
  Widget build(BuildContext context) => JxScreen(showBackButton: showBackButton);
}
