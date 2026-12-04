import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:prism_plurality/core/features/feature_state.dart';
import 'package:prism_plurality/core/router/app_routes.dart';
import 'package:prism_plurality/core/services/local_notification_service.dart';
import 'package:prism_plurality/features/polls/hub/poll_data.dart';
import 'package:prism_plurality/features/polls/hub/poll_model.dart';
import 'package:prism_plurality/features/polls/hub/poll_widgets.dart';
import 'package:prism_plurality/shared/notify.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

// ─────────────────────────────── Calendar ───────────────────────────────────

/// Polls that open, close or come up for review on [day], for the Calendar
/// day view. Hidden when the Polls feature or its calendar setting is off.
class CalendarPollsForDay extends ConsumerWidget {
  const CalendarPollsForDay({super.key, required this.day});
  final DateTime day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(featureEnabledProvider('polls'))) return const SizedBox.shrink();
    if (!ref.watch(pollSettingsProvider).calendarVisible) return const SizedBox.shrink();
    final entries = pollDayEntries(ref.watch(pollViewsProvider), day);
    if (entries.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(tr(context, 'Polls', 'Encuestas'), style: theme.textTheme.labelLarge),
          for (final e in entries)
            InkWell(
              onTap: () => context.push(AppRoutePaths.poll(e.poll.id)),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Icon(switch (e.kind) {
                      PollDayKind.opens => PhosphorIcons.doorOpen(),
                      PollDayKind.closes => PhosphorIcons.lockSimple(),
                      PollDayKind.review => PhosphorIcons.gavel(),
                    }, size: 16, color: theme.colorScheme.primary),
                    const SizedBox(width: 8),
                    Expanded(child: Text(e.poll.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
                    Text(
                      switch (e.kind) {
                        PollDayKind.opens => tr(context, 'opens ${fmtTime(context, e.at)}', 'abre ${fmtTime(context, e.at)}'),
                        PollDayKind.closes => tr(context, 'closes ${fmtTime(context, e.at)}', 'cierra ${fmtTime(context, e.at)}'),
                        PollDayKind.review => tr(context, 'review', 'revisión'),
                      },
                      style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

enum PollDayKind { opens, closes, review }

typedef PollDayEntry = ({PollView poll, PollDayKind kind, DateTime at});

bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// Calendar entries for [day]. Pure, so it can be tested.
List<PollDayEntry> pollDayEntries(List<PollView> polls, DateTime day) {
  final out = <PollDayEntry>[];
  for (final p in polls) {
    if (p.meta.archived) continue;
    final o = p.opensAt;
    if (o != null && _sameDay(o, day)) out.add((poll: p, kind: PollDayKind.opens, at: o));
    final c = p.closesAt;
    if (c != null && _sameDay(c, day) && !p.poll.isClosed) out.add((poll: p, kind: PollDayKind.closes, at: c));
    final r = p.meta.date('reviewAt');
    if (r != null && _sameDay(r, day) && p.meta.decision != DecisionStatus.archived) out.add((poll: p, kind: PollDayKind.review, at: r));
  }
  out.sort((a, b) => a.at.compareTo(b.at));
  return out;
}

// ─────────────────────────────── Home card ──────────────────────────────────

/// "Polls" card for the Prism homepage: polls waiting for the current
/// voter, polls closing soon and freshly finished results.
class PollsHomeCard extends ConsumerWidget {
  const PollsHomeCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(featureEnabledProvider('polls'))) return const SizedBox.shrink();
    final s = ref.watch(pollSettingsProvider);
    if (!s.homeCard) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final now = pollNow(ref);
    final me = ref.watch(pollIdentityProvider);
    final audience = ref.watch(audienceContextProvider);
    final all = ref.watch(pollViewsProvider).where((p) => !p.meta.archived).toList();
    final waiting = [
      for (final p in all)
        if (p.isOpen(now) && canVote(p, audience, me) && !memberHasVoted(p, me)) p,
    ]..sort((a, b) => (a.closesAt ?? DateTime(9999)).compareTo(b.closesAt ?? DateTime(9999)));
    final soon = [
      for (final p in all)
        if (p.isOpen(now) && p.closesAt != null && p.closesAt!.difference(now).inHours < s.closingSoonHours && !waiting.contains(p)) p,
    ];
    final finished = [
      for (final p in all)
        if (p.finishedAt(now) case final f? when now.difference(f).inDays < 3 && canSeeResults(p, me, now)) p,
    ];
    final upcoming = [for (final p in all) if (p.status(now) == PollStatus.scheduled) p]
      ..sort((a, b) => a.opensAt!.compareTo(b.opensAt!));

    Widget row(PollView p, IconData icon, String trailing) => InkWell(
      onTap: () => context.push(AppRoutePaths.poll(p.id)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Icon(icon, size: 16, color: theme.colorScheme.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(p.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
          const SizedBox(width: 8),
          Text(trailing, style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        ]),
      ),
    );

    String left(DateTime t) {
      final d = t.difference(now);
      if (d.inDays >= 1) return tr(context, '${d.inDays} d left', 'quedan ${d.inDays} d');
      if (d.inHours >= 1) return tr(context, '${d.inHours} h left', 'quedan ${d.inHours} h');
      return tr(context, '${d.inMinutes.clamp(1, 59)} min left', 'quedan ${d.inMinutes.clamp(1, 59)} min');
    }

    final empty = waiting.isEmpty && soon.isEmpty && finished.isEmpty && upcoming.isEmpty;
    return PrismSurface(
      onTap: () => context.push(AppRoutePaths.polls),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(AppIcons.navPolls, size: 20, color: theme.colorScheme.primary),
            const SizedBox(width: 8),
            Expanded(child: Text(tr(context, 'Polls', 'Encuestas'), style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
            if (waiting.isNotEmpty) PollChipLabel(label: tr(context, '${waiting.length} waiting', '${waiting.length} pendientes')),
          ]),
          const SizedBox(height: 8),
          if (empty) Text(tr(context, 'Nothing waiting for a vote.', 'Nada pendiente de votar.'), style: theme.textTheme.bodySmall),
          for (final p in waiting.take(3)) row(p, PhosphorIcons.checkSquare(), p.closesAt == null ? tr(context, 'vote', 'votar') : left(p.closesAt!)),
          for (final p in soon.take(2)) row(p, PhosphorIcons.hourglassMedium(), left(p.closesAt!)),
          for (final p in finished.take(2)) row(p, PhosphorIcons.chartBar(), tr(context, 'results', 'resultados')),
          if (waiting.isEmpty) for (final p in upcoming.take(1)) row(p, PhosphorIcons.calendarBlank(), fmtShortDay(context, p.opensAt!)),
        ],
      ),
    );
  }
}

// ─────────────────────────────── Profile section ────────────────────────────

/// Polls a headmate created or voted in publicly. Anonymous polls never
/// appear under "voted in", and nothing about anonymous participation is
/// shown.
List<PollView> memberPublicVotes(List<PollView> polls, String memberId) => [
  for (final p in polls)
    if (!p.isAnonymous && !p.meta.hashVoters && p.hasVoted(memberId)) p,
];

class MemberPollsSection extends ConsumerWidget {
  const MemberPollsSection({super.key, required this.memberId, required this.wrap});
  final String memberId;

  /// Wraps the content in the profile's section card.
  final Widget Function(BuildContext context, String title, Widget child) wrap;

  static bool visible(WidgetRef ref, String memberId) {
    if (!ref.watch(featureEnabledProvider('polls'))) return false;
    if (!ref.watch(pollSettingsProvider).profileSection) return false;
    final all = ref.watch(pollViewsProvider);
    return all.any((p) => p.meta.creator == memberId) || memberPublicVotes(all, memberId).isNotEmpty;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!visible(ref, memberId)) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final now = pollNow(ref);
    final all = ref.watch(pollViewsProvider);
    final created = [for (final p in all) if (p.meta.creator == memberId) p]
      ..sort((a, b) => b.poll.createdAt.compareTo(a.poll.createdAt));
    final voted = memberPublicVotes(all, memberId)..sort((a, b) => b.poll.createdAt.compareTo(a.poll.createdAt));
    final open = created.where((p) => p.isOpen(now)).length;

    Widget tile(PollView p) => InkWell(
      onTap: () => context.push(AppRoutePaths.poll(p.id)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          Expanded(child: Text(p.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
          const SizedBox(width: 8),
          PollStatusBadge(poll: p, now: now, style: 'dot'),
        ]),
      ),
    );

    return wrap(
      context,
      tr(context, 'Polls', 'Encuestas'),
      PrismSurface(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 14, runSpacing: 4, children: [
            PollMetaItem(icon: PhosphorIcons.sparkle(), text: tr(context, '${created.length} created', '${created.length} creadas')),
            if (open > 0) PollMetaItem(icon: PhosphorIcons.broadcast(), text: tr(context, '$open open', '$open abiertas')),
            PollMetaItem(icon: PhosphorIcons.checkCircle(), text: tr(context, '${voted.length} public votes', '${voted.length} votos públicos')),
          ]),
          if (created.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(tr(context, 'Created', 'Creadas'), style: theme.textTheme.labelLarge),
            for (final p in created.take(3)) tile(p),
          ],
          if (voted.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(tr(context, 'Voted in', 'Votó en'), style: theme.textTheme.labelLarge),
            for (final p in voted.take(3)) tile(p),
          ],
          const SizedBox(height: 4),
          Text(tr(context, 'Anonymous polls are never listed here.', 'Las encuestas anónimas nunca aparecen aquí.'), style: theme.textTheme.bodySmall),
        ]),
      ),
    );
  }
}

// ─────────────────────────────── Notifications ──────────────────────────────

/// One planned poll notification.
typedef PollReminder = ({DateTime at, String title, String body, String pollId});

/// Moves [t] out of the quiet window [start]–[end] (hours, may wrap past
/// midnight) to the end of it.
DateTime outsideQuiet(DateTime t, int? start, int? end) {
  if (start == null || end == null || start == end) return t;
  final h = t.hour;
  final inQuiet = start < end ? h >= start && h < end : h >= start || h < end;
  if (!inQuiet) return t;
  var out = DateTime(t.year, t.month, t.day, end);
  if (!out.isAfter(t)) out = out.add(const Duration(days: 1));
  return out;
}

bool inQuietHours(DateTime t, int? start, int? end) => outsideQuiet(t, start, end) != t;

/// Plans the next week of scheduled poll notifications for [me]: scheduled
/// polls opening, polls closing soon (only if [me] has not voted yet), polls
/// closing (for their creator and voters) and decision reviews. Pure.
List<PollReminder> planPollReminders(
  List<PollView> polls,
  PollSettings s,
  String? me,
  AudienceContext audience,
  DateTime now,
) {
  if (me != null && s.mutedMembers.contains(me)) return const [];
  final out = <PollReminder>[];
  final horizon = now.add(const Duration(days: 7));
  void add(DateTime at, String title, String body, String pollId) {
    final t = outsideQuiet(at, s.quietStart, s.quietEnd);
    if (t.isAfter(now) && t.isBefore(horizon)) out.add((at: t, title: title, body: body, pollId: pollId));
  }

  for (final p in polls) {
    if (p.meta.archived || p.poll.isClosed) continue;
    final eligible = canVote(p, audience, me);
    final voted = memberHasVoted(p, me);
    final involved = voted || (me != null && p.meta.creator == me);
    if (s.notice(PollNotice.opening) && eligible && p.opensAt != null) {
      add(p.opensAt!, p.title, 'Poll is open for voting', p.id);
    }
    final close = p.closesAt;
    if (close != null) {
      if (s.notice(PollNotice.closingSoon) && eligible && !voted) {
        add(close.subtract(Duration(hours: s.closingSoonHours)), p.title, 'Closes in ${s.closingSoonHours} h. You haven\'t voted yet.', p.id);
      }
      if (s.notice(PollNotice.closing) && involved) add(close, p.title, 'Poll closed', p.id);
    }
  }
  if (s.notice(PollNotice.review)) {
    for (final p in polls) {
      final r = p.meta.date('reviewAt');
      if (r == null || p.meta.decision == DecisionStatus.archived) continue;
      final at = r.hour == 0 && r.minute == 0 ? DateTime(r.year, r.month, r.day, 9) : r;
      add(at, 'Decision review: ${p.title}', 'Time to revisit this decision', p.id);
    }
  }
  out.sort((a, b) => a.at.compareTo(b.at));
  return out;
}

/// One immediate poll notification. [key] identifies it so it is shown at
/// most once.
typedef PollEvent = ({String key, String title, String body, String pollId});

/// Works out immediate notifications for [me] about things that happened
/// after [since]: new polls, follow-ups, results, option changes, replies
/// and mentions. Keys in [delivered] are skipped. Anonymous comments never
/// name their author. Pure.
List<PollEvent> planPollEvents({
  required List<PollView> polls,
  required List<TrackerRecord> comments,
  required PollSettings s,
  required String? me,
  required AudienceContext audience,
  required DateTime since,
  required DateTime now,
  required Set<String> delivered,
  Map<String, String> names = const {},
}) {
  if (me == null || s.mutedMembers.contains(me)) return const [];
  final out = <PollEvent>[];
  void add(String key, String title, String body, String pollId) {
    if (!delivered.contains(key)) out.add((key: key, title: title, body: body, pollId: pollId));
  }

  bool after(DateTime? t) => t != null && t.isAfter(since) && !t.isAfter(now);
  final byId = {for (final p in polls) p.id: p};

  for (final p in polls) {
    if (p.meta.archived) continue;
    final mine = p.meta.creator == me;
    final followUp = p.meta.followUpOf ?? p.meta.str('previous');
    if (after(p.poll.createdAt) && !mine && canVote(p, audience, me) && p.status(now) != PollStatus.scheduled && !memberHasVoted(p, me)) {
      if (followUp != null && s.notice(PollNotice.followUp)) {
        add('follow:${p.id}', 'Follow-up poll', p.title, p.id);
      } else if (s.notice(PollNotice.newPoll)) {
        add('new:${p.id}', 'New poll', p.title, p.id);
      }
    }
    final done = p.finishedAt(now);
    if (s.notice(PollNotice.results) && after(done) && (mine || memberHasVoted(p, me)) && canSeeResults(p, me, now)) {
      add('results:${p.id}:${p.meta.round}', 'Results are in', p.title, p.id);
    }
    final edited = p.meta.date('optionsEdited');
    if (s.notice(PollNotice.optionChange) && after(edited) && !mine && memberHasVoted(p, me)) {
      add('options:${p.id}:${edited!.millisecondsSinceEpoch}', 'Options changed', p.title, p.id);
    }
  }

  final myComments = {for (final c in comments) if (c.memberId == me) c.id};
  for (final c in comments) {
    if (!after(c.createdAt) || c.memberId == me || c.flag('deleted')) continue;
    final p = byId[c.parentId];
    if (p == null) continue;
    final who = c.flag('anon') || c.memberId == null ? 'Someone' : (names[c.memberId] ?? 'Someone');
    final text = c.title.replaceAllMapped(RegExp(r'@\[([^\]]+)\]'), (m) => '@${names[m[1]] ?? '…'}');
    final preview = text.length > 80 ? '${text.substring(0, 80)}…' : text;
    if (s.notice(PollNotice.mention) && c.strings('mentions').contains(me)) {
      add('mention:${c.id}', '$who mentioned you · ${p.title}', preview, p.id);
    } else if (s.notice(PollNotice.reply) && myComments.contains(c.str('replyTo'))) {
      add('reply:${c.id}', '$who replied · ${p.title}', preview, p.id);
    }
  }
  return out;
}

NotificationDetails _pollDetails(bool silent) {
  if (!silent) return PrismNotify.details('prism_polls', 'Polls');
  const android = AndroidNotificationDetails(
    'prism_polls_silent',
    'Polls (silent)',
    importance: Importance.low,
    priority: Priority.low,
    playSound: false,
    enableVibration: false,
  );
  const darwin = DarwinNotificationDetails(presentSound: false);
  return const NotificationDetails(android: android, iOS: darwin, macOS: darwin);
}

class PollReminderScheduler {
  PollReminderScheduler(this.ref);
  final Ref ref;
  String _sig = '';
  Timer? _debounce;
  Timer? _tick;
  bool _busy = false;

  static const _deliveredKey = 'polls.notify.delivered';
  static const _baselineKey = 'polls.notify.baseline';

  void start() {
    void kick() {
      _debounce?.cancel();
      _debounce = Timer(const Duration(seconds: 3), _run);
    }

    ref.listen(pollViewsProvider, (_, _) => kick(), fireImmediately: true);
    ref.listen(pollCommentsProvider, (_, _) => kick());
    ref.listen(pollSettingsProvider, (_, _) => kick());
    ref.listen(pollIdentityProvider, (_, _) => kick());
    // Quiet hours end and polls finish on their own; check again now and then.
    _tick = Timer.periodic(const Duration(minutes: 15), (_) => kick());
  }

  void dispose() {
    _debounce?.cancel();
    _tick?.cancel();
  }

  Future<void> _run() async {
    if (kIsWeb || _busy) return;
    _busy = true;
    try {
      await _schedule();
      await _immediate();
    } catch (e) {
      debugPrint('[Polls] notifications failed: $e');
    } finally {
      _busy = false;
    }
  }

  Future<void> _schedule() async {
    final on = isFeatureOn(ref, 'polls');
    final s = ref.read(pollSettingsProvider);
    final plan = on
        ? planPollReminders(ref.read(pollViewsProvider), s, ref.read(pollIdentityProvider), ref.read(audienceContextProvider), DateTime.now())
        : const <PollReminder>[];
    final sig = '${s.notifySilently}|${plan.map((p) => '${p.at.millisecondsSinceEpoch}${p.title}${p.body}').join('|')}';
    if (sig == _sig) return;
    _sig = sig;
    final svc = ref.read(localNotificationServiceProvider);
    await svc.cancelRange(PrismNotify.pollBase, 500);
    for (final (i, p) in plan.take(500).indexed) {
      await svc.scheduleOneShot(
        id: PrismNotify.pollBase + i,
        title: p.title,
        body: p.body,
        scheduledFor: p.at,
        details: _pollDetails(s.notifySilently),
        payload: 'prism:poll:${p.pollId}',
      );
    }
  }

  Future<void> _immediate() async {
    if (!isFeatureOn(ref, 'polls')) return;
    if (ref.read(pollsLoadingProvider)) return;
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    final baseMs = prefs.getInt(_baselineKey);
    if (baseMs == null) {
      // First run: nothing that happened before now is news.
      await prefs.setInt(_baselineKey, now.millisecondsSinceEpoch);
      return;
    }
    final s = ref.read(pollSettingsProvider);
    if (inQuietHours(now, s.quietStart, s.quietEnd)) return; // held until quiet hours end
    final delivered = (prefs.getStringList(_deliveredKey) ?? const <String>[]).toList();
    final events = planPollEvents(
      polls: ref.read(pollViewsProvider),
      comments: ref.read(pollCommentsProvider),
      s: s,
      me: ref.read(pollIdentityProvider),
      audience: ref.read(audienceContextProvider),
      since: _latest(DateTime.fromMillisecondsSinceEpoch(baseMs), now.subtract(const Duration(days: 7))),
      now: now,
      delivered: delivered.toSet(),
      names: ref.read(pollNamesProvider),
    );
    if (events.isEmpty) return;
    final svc = ref.read(localNotificationServiceProvider);
    final details = _pollDetails(s.notifySilently);
    final slot = prefs.getInt('polls.notify.slot') ?? 0;
    if (events.length > 4) {
      // A burst (sync after a while offline): one summary instead of many.
      await svc.showImmediate(
        id: PrismNotify.pollBase + 500 + slot % 500,
        title: 'Polls',
        body: '${events.length} updates: ${events.take(3).map((e) => e.body).join(', ')}…',
        details: details,
        payload: 'prism:polls',
      );
    } else {
      for (final (i, e) in events.indexed) {
        await svc.showImmediate(
          id: PrismNotify.pollBase + 500 + (slot + i) % 500,
          title: e.title,
          body: e.body,
          details: details,
          payload: 'prism:poll:${e.pollId}',
        );
      }
    }
    delivered.addAll(events.map((e) => e.key));
    await prefs.setStringList(_deliveredKey, delivered.length > 800 ? delivered.sublist(delivered.length - 800) : delivered);
    await prefs.setInt('polls.notify.slot', (slot + events.length) % 500);
  }
}

DateTime _latest(DateTime a, DateTime b) => a.isAfter(b) ? a : b;

final pollReminderSchedulerProvider = Provider<PollReminderScheduler>((ref) {
  final s = PollReminderScheduler(ref)..start();
  ref.onDispose(s.dispose);
  return s;
});

/// Starts poll notifications, recurring polls and trash clean-up a few
/// seconds after launch.
final pollBootProvider = Provider<void>((ref) {
  final t = Timer(const Duration(seconds: 10), () async {
    if (!ref.mounted || !isFeatureOn(ref, 'polls')) return;
    ref.read(pollReminderSchedulerProvider);
    try {
      final actions = ref.read(pollActionsProvider);
      await actions.spawnRecurring();
      await actions.purgeOldTrash();
    } catch (e) {
      debugPrint('[Polls] boot maintenance failed: $e');
    }
  });
  ref.onDispose(t.cancel);
});
