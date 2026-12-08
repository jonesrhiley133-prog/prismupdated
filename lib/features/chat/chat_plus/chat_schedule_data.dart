import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:prism_plurality/domain/models/models.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/calendar/providers/calendar_providers.dart';
import 'package:prism_plurality/features/chat/providers/chat_providers.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/members/utils/birthday.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';

abstract final class ChatScheduleKind {
  static const scheduled = 'chatplus.sched';
}

/// When a scheduled message goes out.
enum SchedTrigger {
  /// A date and time.
  at,

  /// A set time from when it was scheduled (stored as [at]).
  delay,

  /// Chosen weekdays at a time of day.
  weekly,

  /// The same day each month.
  monthly,

  /// The same date each year.
  yearly,

  /// A member's birthday (from their profile), at a time of day.
  birthday,

  /// When a calendar event starts.
  event,

  /// The next time any front is recorded in Prism.
  frontAny,

  /// The next time a chosen member's front is recorded in Prism.
  frontMember,

  /// Kept ready; sent only when someone taps Send now.
  manual;

  static SchedTrigger parse(String? s) =>
      values.where((v) => v.name == s).firstOrNull ?? SchedTrigger.at;

  bool get recurring =>
      this == weekly || this == monthly || this == yearly || this == birthday;
  bool get frontBased => this == frontAny || this == frontMember;
}

enum SchedStatus {
  pending,
  delivered,
  canceled,
  failed;

  static SchedStatus parse(String? s) =>
      values.where((v) => v.name == s).firstOrNull ?? SchedStatus.pending;
}

@immutable
class ScheduledMessage {
  const ScheduledMessage(this.record);
  final TrackerRecord record;
  String get id => record.id;
  String get conversationId => record.str('conv') ?? '';
  String? get authorId => record.memberId;
  String get text => record.body ?? '';
  SchedTrigger get trigger => SchedTrigger.parse(record.str('trig'));
  SchedStatus get status => SchedStatus.parse(record.str('status'));
  DateTime? get at => DateTime.tryParse(record.str('at') ?? '');
  List<int> get weekdays => [
    for (final v in (record.fields['days'] as List?) ?? const [])
      if (v is int && v >= 1 && v <= 7) v,
  ];
  String? get memberId => record.str('member');
  String? get eventId => record.str('event');
  String? get error => record.str('err');
  DateTime? get lastSent => DateTime.tryParse(record.str('last') ?? '');
  DateTime get since =>
      DateTime.tryParse(record.str('since') ?? '') ?? record.createdAt;
  int get sentCount => ((record.fields['sent'] as List?) ?? const []).length;
}

/// What the planner needs to know about the rest of Prism.
class ScheduleContext {
  const ScheduleContext({
    this.birthdays = const {},
    this.events = const {},
    this.frontStarts = const {},
  });

  /// Member id → birthday.
  final Map<String, DateTime> birthdays;

  /// Calendar event id → start.
  final Map<String, DateTime> events;

  /// Member id → start of their current recorded front.
  final Map<String, DateTime> frontStarts;
}

DateTime _atTime(DateTime day, DateTime time) =>
    DateTime(day.year, day.month, day.day, time.hour, time.minute);

/// When [s] is next due, or null when it isn't waiting on a time. For
/// front-based triggers this is the start of the matching recorded front,
/// once there is one.
DateTime? nextDue(ScheduledMessage s, DateTime now, ScheduleContext ctx) {
  if (s.status != SchedStatus.pending) return null;
  final at = s.at;
  final after = s.lastSent ?? s.since;
  switch (s.trigger) {
    case SchedTrigger.at:
    case SchedTrigger.delay:
      return s.lastSent == null ? at : null;
    case SchedTrigger.manual:
      return null;
    case SchedTrigger.event:
      final start = ctx.events[s.eventId];
      return s.lastSent == null ? start : null;
    case SchedTrigger.frontAny:
      final starts = ctx.frontStarts.values.where((t) => t.isAfter(after));
      if (starts.isEmpty) return null;
      return starts.reduce((a, b) => a.isBefore(b) ? a : b);
    case SchedTrigger.frontMember:
      final t = ctx.frontStarts[s.memberId];
      return t != null && t.isAfter(after) ? t : null;
    case SchedTrigger.weekly:
      if (at == null || s.weekdays.isEmpty) return null;
      var d = DateTime(after.year, after.month, after.day);
      for (var i = 0; i < 8; i++) {
        final c = _atTime(d, at);
        if (c.isAfter(after) && s.weekdays.contains(c.weekday)) return c;
        d = DateTime(d.year, d.month, d.day + 1);
      }
      return null;
    case SchedTrigger.monthly:
      if (at == null) return null;
      for (var i = 0; i < 24; i++) {
        final m = DateTime(after.year, after.month + i);
        final last = DateTime(m.year, m.month + 1, 0).day;
        final c = DateTime(
          m.year,
          m.month,
          at.day > last ? last : at.day,
          at.hour,
          at.minute,
        );
        if (c.isAfter(after) && !c.isBefore(at)) return c;
      }
      return null;
    case SchedTrigger.yearly:
    case SchedTrigger.birthday:
      final base = s.trigger == SchedTrigger.birthday
          ? ctx.birthdays[s.memberId]
          : at;
      if (base == null) return null;
      final time = at ?? DateTime(2000, 1, 1, 9);
      for (var y = after.year; y <= after.year + 1; y++) {
        // Feb 29 falls back to Feb 28 in non-leap years.
        final last = DateTime(y, base.month + 1, 0).day;
        final c = DateTime(
          y,
          base.month,
          base.day > last ? last : base.day,
          time.hour,
          time.minute,
        );
        if (c.isAfter(after)) return c;
      }
      return null;
  }
}

/// Whether [s] should be sent now.
bool isDue(ScheduledMessage s, DateTime now, ScheduleContext ctx) {
  final d = nextDue(s, now, ctx);
  return d != null && !d.isAfter(now);
}

final scheduledMessagesProvider = Provider<List<ScheduledMessage>>((ref) {
  final rows =
      ref.watch(trackerKindProvider(ChatScheduleKind.scheduled)).value ??
      const [];
  return [for (final r in rows) ScheduledMessage(r)]
    ..sort((a, b) => b.record.createdAt.compareTo(a.record.createdAt));
});

final scheduleContextProvider = Provider<ScheduleContext>((ref) {
  final members = ref.watch(allMembersProvider).value ?? const <Member>[];
  final events =
      ref.watch(calendarEventsProvider).value ?? const <CalendarEvent>[];
  final sessions =
      ref.watch(activeSessionsProvider).value ?? const <FrontingSession>[];
  return ScheduleContext(
    birthdays: {
      for (final m in members)
        if (parseBirthday(m.birthday) case final b?) m.id: b,
    },
    events: {for (final e in events) e.id: e.startAt},
    frontStarts: {
      for (final s in sessions)
        if (s.memberId != null) s.memberId!: s.startTime,
    },
  );
});

class ChatScheduleActions {
  ChatScheduleActions(this.ref);
  final Ref ref;
  TrackerNotifier get _t => ref.read(trackerNotifierProvider.notifier);

  Future<TrackerRecord> create({
    required String conversationId,
    required String authorId,
    required String text,
    required SchedTrigger trigger,
    DateTime? at,
    List<int> weekdays = const [],
    String? memberId,
    String? eventId,
  }) => _t.create(
    kind: ChatScheduleKind.scheduled,
    body: text.trim(),
    memberId: authorId,
    fields: {
      'conv': conversationId,
      'trig': trigger.name,
      'status': SchedStatus.pending.name,
      'at': ?at?.toIso8601String(),
      if (weekdays.isNotEmpty) 'days': weekdays,
      'member': ?memberId,
      'event': ?eventId,
      'since': DateTime.now().toIso8601String(),
    },
  );

  Future<void> update(
    ScheduledMessage s, {
    String? text,
    String? authorId,
    required SchedTrigger trigger,
    DateTime? at,
    List<int> weekdays = const [],
    String? memberId,
    String? eventId,
  }) => _t.save(
    s.record
        .copyWith(
          body: text?.trim() ?? s.text,
          memberId: authorId ?? s.authorId,
        )
        .withFields({
          ...s.record.fields,
          'trig': trigger.name,
          'at': at?.toIso8601String(),
          'days': weekdays.isEmpty ? null : weekdays,
          'member': memberId,
          'event': eventId,
          'status': SchedStatus.pending.name,
          'err': null,
          'since': DateTime.now().toIso8601String(),
        }),
  );

  Future<void> setStatus(ScheduledMessage s, SchedStatus st) =>
      _t.save(s.record.withFields({...s.record.fields, 'status': st.name}));

  Future<void> delete(ScheduledMessage s) => _t.delete(s.id, children: false);

  Future<TrackerRecord> duplicate(ScheduledMessage s) => _t.create(
    kind: ChatScheduleKind.scheduled,
    body: s.text,
    memberId: s.authorId,
    fields: {
      ...s.record.fields,
      'status': SchedStatus.pending.name,
      'last': null,
      'sent': null,
      'err': null,
      'since': DateTime.now().toIso8601String(),
    },
  );

  /// Sends now. One-off triggers become delivered; recurring and
  /// front-based ones stay pending for their next occurrence.
  Future<bool> deliver(ScheduledMessage s, {DateTime? now}) async {
    final t = now ?? DateTime.now();
    final author = s.authorId;
    try {
      if (author == null) throw StateError('No sender chosen');
      if (s.text.trim().isEmpty) throw StateError('The message is empty');
      final msgId = await ref
          .read(chatNotifierProvider.notifier)
          .sendMessage(
            conversationId: s.conversationId,
            content: s.text,
            authorId: author,
          );
      final keep = s.trigger.recurring;
      await _t.save(
        s.record.withFields({
          ...s.record.fields,
          'status': keep
              ? SchedStatus.pending.name
              : SchedStatus.delivered.name,
          'last': t.toIso8601String(),
          'err': null,
          'sent': [
            ...((s.record.fields['sent'] as List?) ?? const []),
            {'at': t.toIso8601String(), 'msg': msgId},
          ].reversed.take(50).toList().reversed.toList(),
        }),
      );
      return true;
    } catch (e) {
      await _t.save(
        s.record.withFields({
          ...s.record.fields,
          'status': SchedStatus.failed.name,
          'err': '$e',
        }),
      );
      return false;
    }
  }
}

final chatScheduleActionsProvider = Provider<ChatScheduleActions>(
  ChatScheduleActions.new,
);

/// Delivers due scheduled messages while Prism is running: on launch, when
/// schedules or recorded fronts change, and every 30 seconds.
class ChatScheduleEngine {
  ChatScheduleEngine(this.ref);
  final Ref ref;
  Timer? _tick;
  Timer? _debounce;
  bool _busy = false;

  void start() {
    void kick() {
      _debounce?.cancel();
      _debounce = Timer(const Duration(seconds: 2), run);
    }

    ref.listen(scheduledMessagesProvider, (_, _) => kick());
    ref.listen(
      scheduleContextProvider,
      (_, _) => kick(),
      fireImmediately: true,
    );
    _tick = Timer.periodic(const Duration(seconds: 30), (_) => run());
  }

  void dispose() {
    _tick?.cancel();
    _debounce?.cancel();
  }

  Future<void> run() async {
    if (_busy) return;
    _busy = true;
    try {
      final now = DateTime.now();
      final ctx = ref.read(scheduleContextProvider);
      final a = ref.read(chatScheduleActionsProvider);
      for (final s in ref.read(scheduledMessagesProvider)) {
        if (isDue(s, now, ctx)) await a.deliver(s, now: now);
      }
    } catch (e) {
      debugPrint('[Chat] scheduled delivery failed: $e');
    } finally {
      _busy = false;
    }
  }
}

final chatScheduleEngineProvider = Provider<ChatScheduleEngine>((ref) {
  final e = ChatScheduleEngine(ref)..start();
  ref.onDispose(e.dispose);
  return e;
});

/// Starts the delivery engine shortly after launch.
final chatScheduleBootProvider = Provider<void>((ref) {
  final t = Timer(const Duration(seconds: 8), () {
    if (!ref.mounted) return;
    ref.read(chatScheduleEngineProvider);
  });
  ref.onDispose(t.cancel);
});
