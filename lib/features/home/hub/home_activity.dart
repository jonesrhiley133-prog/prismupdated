import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:prism_plurality/core/features/feature_state.dart';
import 'package:prism_plurality/domain/models/fronting_session.dart';
import 'package:prism_plurality/domain/models/mood_entry.dart';
import 'package:prism_plurality/domain/models/note.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/finance/providers/finance_providers.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/home/hub/home_data.dart';
import 'package:prism_plurality/features/notes/studio/notes_studio_data.dart';
import 'package:prism_plurality/features/mood/providers/mood_providers.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';
import 'package:prism_plurality/features/trackers/tracker_kinds.dart';

/// One entry in the Home activity timeline. Everything here comes from a
/// saved record; nothing is inferred.
class ActivityItem {
  const ActivityItem({
    required this.id,
    required this.kind,
    required this.at,
    required this.title,
    this.detail,
    this.memberId,
    this.sensitive = false,
    this.route,
    this.ongoing = false,
  });

  final String id;
  final String kind;
  final DateTime at;
  final String title;
  final String? detail;
  final String? memberId;

  /// Private records; hidden while "Hide sensitive entries" is on.
  final bool sensitive;
  final String? route;
  final bool ongoing;
}

const _trackerKinds = <String, String>{
  TrackerKind.journalEntry: ActivityKind.journal,
  TrackerKind.sleepLog: ActivityKind.sleep,
  TrackerKind.statusCurrent: ActivityKind.statuses,
  TrackerKind.fitnessWorkout: ActivityKind.fitness,
  TrackerKind.achievementUnlock: ActivityKind.achievements,
  TrackerKind.financeTxn: ActivityKind.finance,
};

const _routes = <String, String>{
  ActivityKind.fronting: '/system-timeline',
  ActivityKind.mood: '/mood',
  ActivityKind.journal: '/journal',
  ActivityKind.notes: '/notes',
  ActivityKind.sleep: '/sleep',
  ActivityKind.statuses: '/statuses',
  ActivityKind.fitness: '/fitness',
  ActivityKind.achievements: '/achievements',
  ActivityKind.finance: '/finance',
};

/// Builds the timeline from records, newest first. Pure, for testing.
///
/// [financeAllowed] is false unless Finance is on and its "Show in
/// timeline" setting is on; [kinds] are the sources the system chose.
List<ActivityItem> buildActivity({
  required List<FrontingSession> sessions,
  required List<MoodEntry> moods,
  required List<Note> notes,
  required List<TrackerRecord> records,
  required Set<String> kinds,
  required bool hideSensitive,
  required bool financeAllowed,
  DateTime? since,
  int limit = 200,
}) {
  final out = <ActivityItem>[];
  bool want(String k) => kinds.contains(k) && (k != ActivityKind.finance || financeAllowed);
  bool after(DateTime t) => since == null || !t.isBefore(since);

  if (want(ActivityKind.fronting) || want(ActivityKind.sleep)) {
    for (final s in sessions) {
      if (s.isDeleted || !after(s.startTime)) continue;
      if (s.isSleep) {
        if (!want(ActivityKind.sleep)) continue;
        out.add(ActivityItem(
          id: 'sleep:${s.id}',
          kind: ActivityKind.sleep,
          at: s.startTime,
          title: 'sleep',
          ongoing: s.isActive,
          route: _routes[ActivityKind.sleep],
        ));
      } else if (want(ActivityKind.fronting) && s.memberId != null) {
        out.add(ActivityItem(
          id: 'front:${s.id}',
          kind: ActivityKind.fronting,
          at: s.startTime,
          title: 'front',
          memberId: s.memberId,
          ongoing: s.isActive,
          route: _routes[ActivityKind.fronting],
        ));
      }
    }
  }
  if (want(ActivityKind.mood)) {
    for (final m in moods) {
      if (!after(m.recordedAt)) continue;
      out.add(ActivityItem(
        id: 'mood:${m.id}',
        kind: ActivityKind.mood,
        at: m.recordedAt,
        title: 'mood:${m.mood}',
        detail: m.emotions.take(3).join(', '),
        memberId: m.memberId,
        route: _routes[ActivityKind.mood],
      ));
    }
  }
  if (want(ActivityKind.notes)) {
    for (final n in notes) {
      if (!after(n.modifiedAt)) continue;
      out.add(ActivityItem(
        id: 'note:${n.id}',
        kind: ActivityKind.notes,
        at: n.modifiedAt,
        title: n.title,
        memberId: n.memberId,
        route: _routes[ActivityKind.notes],
      ));
    }
  }
  for (final r in records) {
    final k = _trackerKinds[r.kind];
    if (k == null || !want(k)) continue;
    final at = r.occurredAt ?? r.createdAt;
    if (!after(at)) continue;
    if (hideSensitive && r.isPrivate) continue;
    out.add(ActivityItem(
      id: 'rec:${r.id}',
      kind: k,
      at: at,
      title: r.title,
      memberId: r.memberId,
      sensitive: r.isPrivate,
      route: _routes[k],
    ));
  }
  out.sort((a, b) => b.at.compareTo(a.at));
  return out.length > limit ? out.sublist(0, limit) : out;
}

/// The activity timeline for Home (last 14 days, at most 200 entries).
final homeActivityProvider = Provider<List<ActivityItem>>((ref) {
  final s = ref.watch(homeSettingsProvider);
  final financeAllowed =
      ref.watch(featureEnabledProvider('finance')) && ref.watch(financeSettingsProvider).showInTimeline;
  final now = DateTime.now();
  return buildActivity(
    sessions: ref.watch(frontingHistoryProvider(120)).value ?? const [],
    moods: ref.watch(moodEntriesProvider).value ?? const [],
    notes: ref.watch(previewableNotesProvider),
    // Only the record kinds the timeline shows (and only those the system
    // chose), so other writes don't rebuild it.
    records: [
      for (final e in _trackerKinds.entries)
        if (s.activityKinds.contains(e.value))
          ...?ref.watch(trackerKindProvider(e.key)).value,
    ],
    kinds: s.activityKinds,
    hideSensitive: s.hideSensitive,
    financeAllowed: financeAllowed,
    since: DateTime(now.year, now.month, now.day).subtract(const Duration(days: 14)),
  );
});
