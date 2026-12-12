import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:prism_plurality/core/features/feature_state.dart';
import 'package:prism_plurality/core/services/local_notification_service.dart';
import 'package:prism_plurality/features/notes/hub/notes_data.dart';
import 'package:prism_plurality/features/notes/studio/notes_studio_data.dart';
import 'package:prism_plurality/shared/notify.dart';

/// One scheduled note reminder.
class NoteReminderPlan {
  const NoteReminderPlan({required this.at, required this.title, required this.body});
  final DateTime at;
  final String title;
  final String body;
}

/// Future reminders on live notes (not trashed, not done), soonest first.
/// Personal notes don't show their text in the notification.
List<NoteReminderPlan> planNoteReminders(List<NoteView> views, DateTime now, {int max = 500, bool showText = true}) {
  final out = <NoteReminderPlan>[
    for (final v in views)
      if (!v.inTrash && !v.reminderDone && v.reminder != null && v.reminder!.isAfter(now))
        NoteReminderPlan(
          at: v.reminder!,
          title: v.shared && !v.isPrivate ? (v.title.isEmpty ? 'Note reminder' : v.title) : 'Note reminder',
          body: v.shared && !v.isPrivate ? (showText ? notePreview(v.note.body, max: 120) : 'Open Prism to see it.') : 'A private note has a reminder.',
        ),
  ]..sort((a, b) => a.at.compareTo(b.at));
  return out.take(max).toList();
}

class NotesNotificationScheduler {
  NotesNotificationScheduler(this.ref);
  final Ref ref;
  Timer? _debounce;
  Timer? _tick;
  bool _busy = false;
  String? _sig;
  DateTime? _lastPurge;

  void start() {
    void kick() {
      _debounce?.cancel();
      _debounce = Timer(const Duration(seconds: 3), _run);
    }

    ref.listen(noteViewsProvider, (_, _) => kick(), fireImmediately: true);
    _tick = Timer.periodic(const Duration(hours: 1), (_) => kick());
  }

  void dispose() {
    _debounce?.cancel();
    _tick?.cancel();
  }

  Future<void> _run() async {
    if (_busy) return;
    _busy = true;
    try {
      final now = DateTime.now();
      if (_lastPurge == null || now.difference(_lastPurge!).inHours >= 12) {
        _lastPurge = now;
        await ref.read(noteActionsProvider).purgeTrash(now: now);
      }
      if (kIsWeb) return;
      final plan = isFeatureOn(ref, 'notes') ? planNoteReminders(ref.read(noteViewsProvider), now, showText: ref.read(notesSettingsProvider).record?.fields['notifyText'] != false) : const <NoteReminderPlan>[];
      final sig = plan.map((p) => '${p.at.millisecondsSinceEpoch}${p.title}${p.body}').join('|');
      if (sig == _sig) return;
      _sig = sig;
      final svc = ref.read(localNotificationServiceProvider);
      await PrismNotify.syncOneShots(
        svc,
        base: PrismNotify.notesBase,
        plan: [for (final p in plan) PrismOneShot(at: p.at, title: p.title, body: p.body)],
        details: PrismNotify.details('prism_notes', 'Notes'),
      );
    } catch (e) {
      debugPrint('[Notes] reminders failed: $e');
    } finally {
      _busy = false;
    }
  }
}

final notesNotificationSchedulerProvider = Provider<NotesNotificationScheduler>((ref) {
  final s = NotesNotificationScheduler(ref)..start();
  ref.onDispose(s.dispose);
  return s;
});

/// Starts note reminders and the trash clean-up a little after launch.
final notesBootProvider = Provider<void>((ref) {
  final t = Timer(const Duration(seconds: 45), () {
    if (!ref.mounted || !isFeatureOn(ref, 'notes')) return;
    ref.read(notesNotificationSchedulerProvider);
  });
  ref.onDispose(t.cancel);
});
