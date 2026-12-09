// Legacy entry points for the dream journal. The dream journal now lives in
// features/journal/jx; these keep older callers and field names working.
import 'package:flutter/material.dart';

import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/journal/jx/jx_dream_editor.dart';
import 'package:prism_plurality/features/journal/jx/jx_screen.dart';
import 'package:prism_plurality/features/trackers/tracker_kinds.dart';
import 'package:prism_plurality/shared/l10n/tr.dart';

/// Field keys inside a dream record's data.
abstract final class DreamField {
  static const members = 'members';
  static const emotions = 'emotions';
  static const themes = 'themes';
  static const symbols = 'symbols';
  static const rating = 'rating';
  static const types = 'types';
  static const interpretation = 'interpretation';
  static const reflection = 'reflection';
  static const media = 'media';
  static const lucidity = 'lucidity';
}

const dreamTypes = [
  ('vivid', 'Vivid', 'Vívido', '✨'),
  ('lucid', 'Lucid', 'Lúcido', '🌀'),
  ('nightmare', 'Nightmare', 'Pesadilla', '🌩️'),
  ('recurring', 'Recurring', 'Recurrente', '🔁'),
  ('fragment', 'Fragment', 'Fragmento', '🧩'),
  ('shared', 'Shared with alters', 'Compartido con alters', '👥'),
  ('calm', 'Peaceful', 'Tranquilo', '🌙'),
];

const dreamEmotions = [
  ('joy', 'Joy', 'Alegría'),
  ('fear', 'Fear', 'Miedo'),
  ('sadness', 'Sadness', 'Tristeza'),
  ('anger', 'Anger', 'Enfado'),
  ('confusion', 'Confusion', 'Confusión'),
  ('wonder', 'Wonder', 'Asombro'),
  ('calm', 'Calm', 'Calma'),
  ('anxiety', 'Anxiety', 'Ansiedad'),
  ('love', 'Love', 'Amor'),
  ('shame', 'Shame', 'Vergüenza'),
  ('excitement', 'Excitement', 'Emoción'),
  ('nostalgia', 'Nostalgia', 'Nostalgia'),
];

String emotionLabel(BuildContext c, String key) {
  final e = dreamEmotions.where((x) => x.$1 == key).firstOrNull;
  return e == null ? key : tr(c, e.$2, e.$3);
}

void registerDreamOpener(
  Map<String, void Function(BuildContext, String)> openers,
) {
  openers[TrackerKind.dreamEntry] = (context, id) => showDreamDetail(context, id);
}

/// The Dreams tab, for hosting inside another page.
class DreamJournalView extends StatelessWidget {
  const DreamJournalView({super.key});
  @override
  Widget build(BuildContext context) => const JxScreen(initialTab: 'dreams', embedded: true);
}

Future<void> showDreamDetail(BuildContext context, String id) => showJxDream(context, id);

Future<void> showDreamEditor(
  BuildContext context, {
  TrackerRecord? editing,
  DateTime? date,
}) => showJxDreamEditor(context, editing: editing, date: date);
