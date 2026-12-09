// Legacy entry point; the editor now lives in features/journal/jx.
import 'package:flutter/material.dart';

import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/journal/jx/jx_editor.dart';

Future<void> showJournalEditor(
  BuildContext context, {
  TrackerRecord? editing,
  String? categoryId,
}) => showJxEditor(context, editing: editing, categoryId: categoryId);
