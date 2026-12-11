// Descriptive observations from recorded fronting data, and optional
// context from other Prism features. Observations describe what was
// recorded; they never interpret it (no "dormant", "unstable", or claims
// that one thing causes another).
import 'package:prism_plurality/core/features/feature_registry.dart';
import 'package:prism_plurality/core/features/feature_state.dart';
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/calendar/providers/calendar_providers.dart';
import 'package:prism_plurality/features/calendar/utils/recurrence.dart';
import 'package:prism_plurality/features/fronting_stats/fs_data.dart';
import 'package:prism_plurality/features/fronting_stats/fs_engine.dart';
import 'package:prism_plurality/features/locations/providers/location_providers.dart';
import 'package:prism_plurality/features/mood/providers/mood_providers.dart';
import 'package:prism_plurality/features/work/providers/work_providers.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

class FsInsight {
  const FsInsight(this.category, this.icon, this.title, this.body, {this.weight = 1});
  final String category;
  final IconData icon;
  final String title;
  final String body;
  final double weight;
}

List<FsInsight> fsInsights(BuildContext context, FsReport r, FsReport? prev, Map<String, Member> members, FsSettings s) {
  if (!s.insightsOn) return const [];
  final cats = s.insightCategories;
  final min = s.insightMinSessions;
  final out = <FsInsight>[];
  String n(String id) => fsMemberName(members[id]);
  String d(Duration x) => fsDur(x, s.unit == 'percent' ? 'auto' : s.unit);
  final period = tr(context, 'this period', 'este periodo');
  final before = tr(context, 'the previous period', 'el periodo anterior');

  if (cats.contains('duration') && prev != null) {
    for (final m in r.members.values) {
      final p = prev.members[m.memberId];
      if (p == null || m.sessions < min || p.sessions < min) continue;
      final a = m.average, b = p.average;
      final diff = (a - b).abs();
      if (b == Duration.zero || diff < const Duration(minutes: 30) || diff.inSeconds / b.inSeconds < 0.25) continue;
      out.add(
        FsInsight(
          'duration',
          Icons.timelapse,
          tr(context, 'Session length changed', 'Cambió la duración de las sesiones'),
          tr(
            context,
            '${n(m.memberId)}’s recorded sessions averaged ${d(a)} $period, compared with ${d(b)} in $before.',
            'Las sesiones registradas de ${n(m.memberId)} duraron de media ${d(a)} $period, frente a ${d(b)} en $before.',
          ),
          weight: diff.inMinutes / 60,
        ),
      );
    }
  }

  if (cats.contains('timeOfDay')) {
    for (final m in r.members.values) {
      if (m.sessions < min || m.total == Duration.zero) continue;
      final part = m.topDayPart;
      if (part == null) continue;
      final share = m.dayPartTime[part].inSeconds / m.total.inSeconds;
      if (share < 0.45) continue;
      out.add(
        FsInsight(
          'timeOfDay',
          Icons.schedule,
          tr(context, 'Time-of-day pattern', 'Patrón según la hora'),
          tr(
            context,
            '${fsPct(share)} of ${n(m.memberId)}’s recorded front time fell in the ${fsDayPartName(context, part).toLowerCase()} $period.',
            'El ${fsPct(share)} del tiempo registrado de ${n(m.memberId)} fue por la ${fsDayPartName(context, part).toLowerCase()} $period.',
          ),
          weight: share,
        ),
      );
    }
  }

  if (cats.contains('shared') && r.pairTime.isNotEmpty) {
    final top = (r.pairTime.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first;
    final ids = top.key.split('|');
    out.add(
      FsInsight(
        'shared',
        Icons.join_inner,
        tr(context, 'Shared fronting', 'Frente compartido'),
        tr(
          context,
          '${n(ids[0])} and ${n(ids[1])} had ${d(top.value)} of overlapping recorded front time.',
          '${n(ids[0])} y ${n(ids[1])} compartieron ${d(top.value)} de frente registrado.',
        ),
        weight: 2,
      ),
    );
    if (prev != null && prev.elapsed > Duration.zero && r.elapsed > Duration.zero) {
      final a = r.shared.inSeconds / r.elapsed.inSeconds, b = prev.shared.inSeconds / prev.elapsed.inSeconds;
      if ((a - b).abs() >= 0.1) {
        out.add(
          FsInsight(
            'shared',
            Icons.groups_2_outlined,
            tr(context, 'Shared time changed', 'Cambió el tiempo compartido'),
            tr(
              context,
              '${fsPct(a)} of recorded elapsed time had more than one fronter $period, compared with ${fsPct(b)} in $before.',
              'El ${fsPct(a)} del tiempo registrado tuvo más de una persona al frente $period, frente al ${fsPct(b)} en $before.',
            ),
          ),
        );
      }
    }
  }

  if (cats.contains('coverage')) {
    if (r.daysWithGaps > 0) {
      out.add(
        FsInsight(
          'coverage',
          Icons.event_busy_outlined,
          tr(context, 'Logging coverage', 'Cobertura de registros'),
          tr(
            context,
            '${r.daysWithGaps} ${r.daysWithGaps == 1 ? 'day' : 'days'} $period contain at least an hour without fronting or sleep records. Unrecorded time is left out of every statistic.',
            '${r.daysWithGaps} ${r.daysWithGaps == 1 ? 'día' : 'días'} $period tienen al menos una hora sin registros de frente ni de sueño. El tiempo sin registrar no se cuenta.',
          ),
        ),
      );
    }
    if (prev != null && (r.coverage - prev.coverage).abs() >= 0.1) {
      out.add(
        FsInsight(
          'coverage',
          Icons.donut_large_outlined,
          tr(context, 'Coverage changed', 'Cambió la cobertura'),
          tr(
            context,
            'Records cover ${fsPct(r.coverage)} of $period, compared with ${fsPct(prev.coverage)} of $before.',
            'Los registros cubren el ${fsPct(r.coverage)} de $period, frente al ${fsPct(prev.coverage)} de $before.',
          ),
        ),
      );
    }
  }

  if (cats.contains('switching')) {
    if (prev != null && prev.switches.length >= min && r.switches.length >= min) {
      final a = r.switchesPerDay, b = prev.switchesPerDay;
      if (b > 0 && (a - b).abs() / b >= 0.3) {
        out.add(
          FsInsight(
            'switching',
            Icons.swap_horiz,
            tr(context, 'Switch frequency', 'Frecuencia de cambios'),
            tr(
              context,
              '${a.toStringAsFixed(1)} recorded switches per day $period, compared with ${b.toStringAsFixed(1)} in $before.',
              '${a.toStringAsFixed(1)} cambios registrados por día $period, frente a ${b.toStringAsFixed(1)} en $before.',
            ),
          ),
        );
      }
    }
    if (r.transitions.isNotEmpty) {
      final top = (r.transitions.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first;
      if (top.value >= min) {
        final ids = top.key.split('>');
        out.add(
          FsInsight(
            'switching',
            Icons.east,
            tr(context, 'Most recorded transition', 'Transición más registrada'),
            tr(
              context,
              '${n(ids[0])} → ${n(ids[1])} was recorded ${top.value} times $period.',
              '${n(ids[0])} → ${n(ids[1])} se registró ${top.value} veces $period.',
            ),
          ),
        );
      }
    }
  }

  if (cats.contains('firsts')) {
    for (final m in r.members.values) {
      if (m.firstEver != null && !m.firstEver!.isBefore(r.from) && m.total > Duration.zero) {
        out.add(
          FsInsight(
            'firsts',
            Icons.flag_outlined,
            tr(context, 'First recorded front', 'Primer frente registrado'),
            tr(
              context,
              '${n(m.memberId)}’s first recorded front was on ${fsDate(context, m.firstEver!)}.',
              'El primer frente registrado de ${n(m.memberId)} fue el ${fsDate(context, m.firstEver!)}.',
            ),
          ),
        );
      } else if (prev != null && m.total > Duration.zero && (prev.members[m.memberId]?.total ?? Duration.zero) == Duration.zero) {
        out.add(
          FsInsight(
            'firsts',
            Icons.history_toggle_off,
            tr(context, 'Recorded again', 'Registrado de nuevo'),
            tr(
              context,
              '${n(m.memberId)} has recorded front time $period and none in $before.',
              '${n(m.memberId)} tiene tiempo de frente registrado $period y ninguno en $before.',
            ),
          ),
        );
      }
    }
  }

  out.sort((a, b) => b.weight.compareTo(a.weight));
  // Vary categories: round-robin so one kind doesn't fill the list.
  final byCat = <String, List<FsInsight>>{};
  for (final i in out) {
    byCat.putIfAbsent(i.category, () => []).add(i);
  }
  final mixed = <FsInsight>[];
  while (byCat.values.any((l) => l.isNotEmpty)) {
    for (final l in byCat.values) {
      if (l.isNotEmpty) mixed.add(l.removeAt(0));
    }
  }
  final limit = switch (s.insightFrequency) {
    'few' => 3,
    'all' => 1 << 20,
    _ => 6,
  };
  return mixed.take(limit).toList();
}

// ── Context from other features ─────────────────────────────────────────────

/// Features that can add context, with how their data is read.
const fsContextFeatures = <(String, IconData, String, String)>[
  ('mood', Icons.mood_outlined, 'Mood', 'Ánimo'),
  ('sleep', Icons.bedtime_outlined, 'Sleep', 'Sueño'),
  ('journal', Icons.menu_book_outlined, 'Journal', 'Diario'),
  ('locations', Icons.place_outlined, 'Locations', 'Lugares'),
  ('school', Icons.school_outlined, 'School Life', 'Vida escolar'),
  ('work', Icons.work_outline, 'Work', 'Trabajo'),
  ('music', Icons.music_note_outlined, 'Music', 'Música'),
  ('calendar', Icons.event_outlined, 'Calendar', 'Calendario'),
  ('nutrition', Icons.restaurant_outlined, 'Nourish', 'Nourish'),
  ('games', Icons.sports_esports_outlined, 'Games', 'Juegos'),
  ('habits', Icons.check_circle_outline, 'Habits', 'Hábitos'),
];

/// One feature's recorded context for the period.
class FsContext {
  FsContext(this.featureId);
  final String featureId;
  int total = 0; // entries in the period
  int during = 0; // entries made while someone had recorded front time
  final perMember = <String, int>{}; // entries during each headmate's runs
  final attributed = <String, int>{}; // entries the headmate is named on
  final overlap = <String, Duration>{}; // interval sources: time overlapping runs
  final labels = <String, Map<String, int>>{}; // headmate → label → count
}

class _Item {
  const _Item(this.at, {this.end, this.member, this.label});
  final DateTime at;
  final DateTime? end;
  final String? member;
  final String? label;
}

/// Context results for [r] from the features turned on in settings.
final fsContextProvider = Provider.autoDispose.family<List<FsContext>, FsRange>((ref, range) {
  final s = ref.watch(fsSettingsProvider);
  final r = ref.watch(fsReportProvider(range)).value;
  if (r == null || s.contextFeatures.isEmpty) return const [];
  final out = <FsContext>[];
  for (final (id, _, _, _) in fsContextFeatures) {
    if (!s.contextFeatures.contains(id) || !ref.watch(featureEnabledProvider(id))) continue;
    final items = <_Item>[];
    switch (id) {
      case 'mood':
        for (final m in ref.watch(moodEntriesProvider).value ?? const []) {
          items.add(_Item(m.recordedAt, member: m.memberId, label: '${m.mood}/5'));
        }
      case 'sleep':
        for (final sp in ref.watch(fsSourceProvider).value?.sleeps ?? const <FsSpan>[]) {
          items.add(_Item(sp.start, end: sp.end));
        }
      case 'locations':
        final names = {for (final l in ref.watch(savedLocationsProvider).value ?? const []) l.id: l.name};
        for (final v in ref.watch(locationSessionsProvider).value ?? const []) {
          items.add(_Item(v.startedAt, end: v.endedAt ?? DateTime.now(), label: names[v.locationId]));
        }
      case 'work':
        for (final w in ref.watch(workSessionsProvider).value ?? const []) {
          items.add(_Item(w.startedAt, end: w.endedAt ?? DateTime.now(), member: w.memberId));
        }
      case 'calendar':
        for (final o in expandCalendarEvents(ref.watch(calendarEventsProvider).value ?? const [], r.from, r.to)) {
          items.add(_Item(o.start, end: o.end, label: o.event.title));
        }
      default:
        final f = prismFeatureIndex[id];
        for (final k in f?.data.activityKinds ?? const <String>[]) {
          for (final rec in ref.watch(trackerKindProvider(k)).value ?? const []) {
            items.add(_Item(rec.occurredAt ?? rec.createdAt, member: rec.memberId, label: rec.title.isEmpty ? null : rec.title));
          }
        }
    }
    final c = FsContext(id);
    for (final it in items) {
      final end = it.end;
      final inRange = end == null
          ? !it.at.isBefore(r.from) && it.at.isBefore(r.to)
          : end.isAfter(r.from) && it.at.isBefore(r.to);
      if (!inRange) continue;
      c.total++;
      if (it.member != null) c.attributed[it.member!] = (c.attributed[it.member!] ?? 0) + 1;
      var hit = false;
      for (final m in r.members.values) {
        for (final run in m.runs) {
          if (end == null) {
            if (!it.at.isBefore(run.start) && it.at.isBefore(run.end)) {
              c.perMember[m.memberId] = (c.perMember[m.memberId] ?? 0) + 1;
              if (it.label != null) {
                final l = c.labels.putIfAbsent(m.memberId, () => {});
                l[it.label!] = (l[it.label!] ?? 0) + 1;
              }
              hit = true;
              break;
            }
          } else {
            final a = it.at.isAfter(run.start) ? it.at : run.start;
            final b = end.isBefore(run.end) ? end : run.end;
            if (b.isAfter(a)) {
              c.overlap[m.memberId] = (c.overlap[m.memberId] ?? Duration.zero) + b.difference(a);
              c.perMember[m.memberId] = (c.perMember[m.memberId] ?? 0) + 1;
              if (it.label != null) {
                final l = c.labels.putIfAbsent(m.memberId, () => {});
                l[it.label!] = (l[it.label!] ?? 0) + 1;
              }
              hit = true;
            }
          }
        }
      }
      if (hit) c.during++;
    }
    out.add(c);
  }
  return out;
});
