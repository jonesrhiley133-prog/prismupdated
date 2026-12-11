import 'package:flutter_test/flutter_test.dart';
import 'package:prism_plurality/features/fronting_stats/fs_engine.dart';

DateTime _t(int day, int h, [int m = 0]) => DateTime(2026, 3, day, h, m);
FsSession _s(String id, String m, DateTime a, DateTime? b, {String? notes}) =>
    FsSession(id: id, memberId: m, start: a, end: b, notes: notes);

FsReport _run(List<FsSession> s, {List<FsSpan> sleeps = const [], List<FsRole> roles = const [], DateTime? now, Set<String>? status, Map<String, Set<String>> groups = const {}}) =>
    computeFrontingStats(
      FsInput(
        sessions: s,
        sleeps: sleeps,
        roles: roles,
        from: _t(2, 0),
        to: _t(3, 0),
        now: now ?? _t(10, 0),
        statusFilter: status,
        groups: groups,
      ),
    );

void main() {
  test('elapsed, headmate-hours and individual time stay separate', () {
    // A and B front together 10:00–12:00.
    final r = _run([_s('1', 'a', _t(2, 10), _t(2, 12)), _s('2', 'b', _t(2, 10), _t(2, 12))]);
    expect(r.elapsed, const Duration(hours: 2));
    expect(r.headmateHours, const Duration(hours: 4));
    expect(r.members['a']!.total, const Duration(hours: 2));
    expect(r.members['b']!.total, const Duration(hours: 2));
    expect(r.shareOfElapsed('a') + r.shareOfElapsed('b'), closeTo(2, 1e-9));
    expect(r.shareOfHeadmateHours('a') + r.shareOfHeadmateHours('b'), closeTo(1, 1e-9));
    expect(r.shared, const Duration(hours: 2));
    expect(r.solo, Duration.zero);
    expect(r.pairTime[fsPairKey('a', 'b')], const Duration(hours: 2));
    expect(r.largestGroup, 2);
  });

  test('missing logs are unrecorded, and sleep is not a gap', () {
    final r = _run(
      [_s('1', 'a', _t(2, 8), _t(2, 12))],
      sleeps: [FsSpan(_t(2, 0), _t(2, 7))],
    );
    expect(r.elapsed, const Duration(hours: 4));
    expect(r.sleep, const Duration(hours: 7));
    expect(r.gap, const Duration(hours: 13));
    expect(r.coverage, closeTo(11 / 24, 1e-9));
    expect(r.daysWithGaps, 1);
  });

  test('a hand-over is one switch; a start after a gap is marked as such', () {
    final r = _run([
      _s('1', 'a', _t(2, 8), _t(2, 12)),
      _s('2', 'b', _t(2, 12), _t(2, 14), notes: 'after lunch'),
      _s('3', 'c', _t(2, 16), _t(2, 18)),
    ]);
    expect(r.switches.length, 3); // 8:00 (after gap), 12:00, 16:00 (after gap)
    final hand = r.switches[1];
    expect(hand.before, ['a']);
    expect(hand.after, ['b']);
    expect(hand.afterGap, isFalse);
    expect(r.switches[2].afterGap, isTrue);
    expect(r.transitions['a>b'], 1);
    expect(r.members['b']!.preceding['a'], 1);
    expect(r.members['a']!.following['b'], 1);
    expect(r.notes.single.note, 'after lunch');
  });

  test('changes within the tolerance merge into one switch', () {
    final r = _run([
      _s('1', 'a', _t(2, 8), _t(2, 12)),
      _s('2', 'b', DateTime(2026, 3, 2, 12, 0, 20), _t(2, 14)),
    ]);
    expect(r.switches.where((s) => !s.afterGap).length, 1);
  });

  test('status changes alone are not switches', () {
    final r = _run(
      [_s('1', 'a', _t(2, 8), _t(2, 12))],
      roles: [
        FsRole(memberId: 'a', at: _t(2, 9), statusId: 'primary'),
        FsRole(memberId: 'a', at: _t(2, 10), statusId: 'cofront'),
      ],
    );
    expect(r.switches.length, 1); // only the 8:00 start
    expect(r.statusChanges, 1);
    expect(r.members['a']!.statusTime['cofront'], const Duration(hours: 2));
    expect(r.members['a']!.statusTime['primary'], const Duration(hours: 2));
  });

  test('ongoing sessions run until now and can be excluded', () {
    final s = [_s('1', 'a', _t(2, 20), null)];
    final r = _run(s, now: _t(2, 22));
    expect(r.members['a']!.total, const Duration(hours: 2));
    expect(r.rangeLength, const Duration(hours: 22));
    final ex = computeFrontingStats(FsInput(sessions: s, from: _t(2, 0), to: _t(3, 0), now: _t(2, 22), includeOngoing: false));
    expect(ex.members, isEmpty);
  });

  test('overlapping rows of one headmate count once', () {
    final r = _run([_s('1', 'a', _t(2, 8), _t(2, 12)), _s('2', 'a', _t(2, 10), _t(2, 14))]);
    expect(r.members['a']!.total, const Duration(hours: 6));
    expect(r.members['a']!.sessions, 1);
    expect(r.members['a']!.runs.single.sessionIds, {'1', '2'});
  });

  test('awareness statuses are reported separately', () {
    final r = _run(
      [_s('1', 'a', _t(2, 8), _t(2, 12))],
      roles: [
        FsRole(memberId: 'b', at: _t(2, 9), statusId: 'coconscious'),
        FsRole(memberId: 'b', at: _t(2, 11), statusId: 'none'),
      ],
    );
    expect(r.members['b']!.awareness, const Duration(hours: 2));
    expect(r.members['b']!.total, Duration.zero);
    expect(r.uniqueFronters, 1);
  });

  test('status filter keeps only time in those statuses', () {
    final r = _run(
      [_s('1', 'a', _t(2, 8), _t(2, 12)), _s('2', 'b', _t(2, 10), _t(2, 12))],
      status: {'primary'},
    );
    expect(r.members['a']!.total, const Duration(hours: 4));
    expect(r.members.containsKey('b'), isFalse);
  });

  test('groups combine their members', () {
    final r = _run(
      [_s('1', 'a', _t(2, 8), _t(2, 12)), _s('2', 'b', _t(2, 10), _t(2, 14))],
      groups: {
        'g': {'a', 'b'},
      },
    );
    expect(r.groups['g']!.elapsed, const Duration(hours: 6));
    expect(r.groups['g']!.headmateHours, const Duration(hours: 8));
  });

  test('rapid transitions are counted in clusters', () {
    final r = _run([
      _s('1', 'a', _t(2, 8), _t(2, 8, 5)),
      _s('2', 'b', _t(2, 8, 5), _t(2, 8, 10)),
      _s('3', 'a', _t(2, 8, 10), _t(2, 12)),
      _s('4', 'b', _t(2, 15), _t(2, 16)),
    ]);
    final rapid = r.rapid(const Duration(minutes: 15));
    expect(rapid.clusters, 1);
    expect(rapid.switches, 3);
  });

  test('heatmap cells and drill-down find the runs', () {
    final r = _run([_s('1', 'a', _t(2, 8), _t(2, 10))]);
    final cell = (_t(2, 8).weekday - 1) * 24 + 8;
    expect(r.heatElapsed[cell], 60);
    expect(r.runsInCell(cell).single.memberId, 'a');
    expect(r.switchesInCell(cell).length, 1);
  });
}
