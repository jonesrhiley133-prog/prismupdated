import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:prism_plurality/core/services/local_notification_service.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_plus_data.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_threads_data.dart';
import 'package:prism_plurality/shared/notify.dart';

/// Notifications for message reminders. They are titled as reminders so
/// they can't be mistaken for an incoming message, and never include the
/// message text — only the note the person wrote, if any.
List<PrismOneShot> planMessageReminders(
  Iterable<MessageExtras> extras,
  DateTime now,
) => [
  for (final x in extras)
    if (reminderAt(x) case final at?
        when at.isAfter(now) && !x.record.flag('remindDone'))
      PrismOneShot(
        at: at,
        title: '⏰ Prism reminder',
        body: reminderNote(x) ?? 'You asked to be reminded about a message.',
      ),
];

class ChatReminderScheduler {
  ChatReminderScheduler(this.ref);
  final Ref ref;
  Timer? _debounce;
  Timer? _tick;
  bool _busy = false;

  void start() {
    void kick() {
      _debounce?.cancel();
      _debounce = Timer(const Duration(seconds: 3), _run);
    }

    ref.listen(
      messageRemindersProvider,
      (_, _) => kick(),
      fireImmediately: true,
    );
    _tick = Timer.periodic(const Duration(hours: 1), (_) => kick());
  }

  void dispose() {
    _debounce?.cancel();
    _tick?.cancel();
  }

  Future<void> _run() async {
    if (_busy || kIsWeb) return;
    _busy = true;
    try {
      await PrismNotify.syncOneShots(
        ref.read(localNotificationServiceProvider),
        base: PrismNotify.chatBase,
        plan: planMessageReminders(
          ref.read(messageRemindersProvider),
          DateTime.now(),
        ),
        details: PrismNotify.details('prism_chat_reminders', 'Chat reminders'),
      );
    } catch (e) {
      debugPrint('[Chat] reminders failed: $e');
    } finally {
      _busy = false;
    }
  }
}

final chatReminderSchedulerProvider = Provider<ChatReminderScheduler>((ref) {
  final s = ChatReminderScheduler(ref)..start();
  ref.onDispose(s.dispose);
  return s;
});

/// Starts message reminders a little after launch.
final chatRemindersBootProvider = Provider<void>((ref) {
  final t = Timer(const Duration(seconds: 50), () {
    if (!ref.mounted) return;
    ref.read(chatReminderSchedulerProvider);
  });
  ref.onDispose(t.cancel);
});
