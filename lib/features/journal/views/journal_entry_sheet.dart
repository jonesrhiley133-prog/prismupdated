// Legacy entry point; the entry page now lives in features/journal/jx.
import 'package:flutter/material.dart';

import 'package:prism_plurality/features/journal/jx/jx_entry.dart';

Future<void> showJournalEntry(BuildContext context, String id) => showJxEntry(context, id);
