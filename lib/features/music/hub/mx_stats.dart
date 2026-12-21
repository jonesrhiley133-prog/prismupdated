import 'package:prism_plurality/features/fronting_stats/fs_widgets.dart';
import 'package:prism_plurality/features/headmates/headmate_tools.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/music/hub/mx_data.dart';
import 'package:prism_plurality/features/music/hub/mx_people.dart';
import 'package:prism_plurality/features/music/hub/mx_song.dart';
import 'package:prism_plurality/features/music/hub/mx_sources.dart';
import 'package:prism_plurality/features/music/services/music_library.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

class MxStatsPage extends ConsumerStatefulWidget {
  const MxStatsPage({super.key});
  @override
  ConsumerState<MxStatsPage> createState() => _MxStatsPageState();
}

class _MxStatsPageState extends ConsumerState<MxStatsPage> {
  String _range = '30';
  Set<String> _who = {};
  String _top = 'tracks';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final events = ref.watch(listenEventsProvider);
    final names = ref.watch(memberNameMapProvider);
    final now = DateTime.now();
    final earliest = events.isEmpty ? null : events.last.start;
    final (from, to) = mxRange(_range, now, earliest: earliest);
    final s = mxStats(events, from, to, members: _who.isEmpty ? null : _who);
    final span = to.difference(from);
    final prev = mxStats(events, from.subtract(span), from, members: _who.isEmpty ? null : _who);
    final lib = ref.watch(musicLibraryProvider).value;
    final total = s.totalMs == 0 ? 1 : s.totalMs;

    List<Widget> top(List<MxCount> list, IconData icon, void Function(MxCount) open) {
      final max = list.isEmpty ? 1 : list.first.plays;
      return [
        for (final (i, c) in list.take(10).indexed)
          FsBarRow(label: '${i + 1}. ${c.label}${c.sub.isEmpty ? '' : ' · ${c.sub}'}', value: '${c.plays}× · ${formatListenTime(c.ms)}', fraction: c.plays / max, onTap: () => open(c)),
        if (list.isEmpty) Text(tr(context, 'Nothing in this range.', 'Nada en este periodo.'), style: theme.textTheme.bodySmall),
      ];
    }

    final days = <DateTime>[];
    final nDays = span.inDays.clamp(1, 60);
    for (var i = nDays - 1; i >= 0; i--) {
      final d = DateTime(to.year, to.month, to.day - 1 - i);
      days.add(d);
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 120 + NavBarInset.of(context)),
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (k, en, es) in mxRanges)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: PrismChip(label: tr(context, en, es), selected: _range == k, onTap: () => setState(() => _range = k)),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        HmMemberChips(selected: _who, onChanged: (v) => setState(() => _who = v)),
        const SizedBox(height: 4),
        Text(
          _who.isEmpty
              ? tr(context, 'Everyone’s listening, the whole system.', 'Las escuchas de todos, todo el sistema.')
              : tr(context, 'Listening credited to ${_who.map((m) => names[m] ?? '?').join(', ')}.', 'Escuchas atribuidas a ${_who.map((m) => names[m] ?? '?').join(', ')}.'),
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        FsStatGrid(
          children: [
            FsStatCell(
              label: tr(context, 'Listening time', 'Tiempo escuchando'),
              value: formatListenTime(s.totalMs),
              delta: FsDelta(now: s.totalMs.toDouble(), before: prev.totalMs.toDouble(), format: (v) => formatListenTime(v.round())),
            ),
            FsStatCell(
              label: tr(context, 'Songs played', 'Canciones'),
              value: '${s.events}',
              delta: FsDelta(now: s.events.toDouble(), before: prev.events.toDouble(), format: (v) => '${v.round()}'),
            ),
            FsStatCell(label: tr(context, 'Different songs', 'Canciones distintas'), value: '${s.uniqueTracks}'),
            FsStatCell(label: tr(context, 'Artists', 'Artistas'), value: '${s.uniqueArtists}'),
            FsStatCell(label: tr(context, 'Daily average', 'Media diaria'), value: formatListenTime(s.averageDailyMs), hint: tr(context, 'on days with listening', 'en días con escuchas')),
            FsStatCell(label: tr(context, 'Streak', 'Racha'), value: tr(context, '${s.streak} days', '${s.streak} días')),
            FsStatCell(label: tr(context, 'Longest run', 'Racha más larga'), value: formatListenTime(s.longestSessionMs), hint: tr(context, 'back-to-back listening', 'escucha seguida')),
            FsStatCell(label: tr(context, 'New songs', 'Canciones nuevas'), value: '${s.newTracks}', hint: tr(context, 'first heard in this range', 'escuchadas por primera vez')),
            if (s.completion != null) FsStatCell(label: tr(context, 'Heard to the end', 'Escuchadas enteras'), value: '${(s.completion! * 100).round()}%'),
            if (s.skipRate != null) FsStatCell(label: tr(context, 'Skipped', 'Saltadas'), value: '${(s.skipRate! * 100).round()}%'),
            if (s.busiestHour != null) FsStatCell(label: tr(context, 'Busiest hour', 'Hora más activa'), value: '${s.busiestHour.toString().padLeft(2, '0')}:00'),
          ],
        ),
        const SizedBox(height: 12),
        FsSection(
          title: tr(context, 'Top', 'Lo más escuchado'),
          trailing: Wrap(
            spacing: 4,
            children: [
              for (final (k, en, es) in const [('tracks', 'Songs', 'Canciones'), ('artists', 'Artists', 'Artistas'), ('albums', 'Albums', 'Álbumes')])
                PrismChip(label: tr(context, en, es), selected: _top == k, onTap: () => setState(() => _top = k)),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: switch (_top) {
              'artists' => top(s.artists, Icons.person_rounded, (c) => showArtistPage(context, c.label)),
              'albums' => top(s.albums, Icons.album_rounded, (c) => showAlbumPage(context, c.label, c.sub)),
              _ => top(s.tracks, Icons.music_note_rounded, (c) {
                final t = lib?.tracks.where((x) => x.id == c.trackId || trackKey(x.title, x.artist) == trackKey(c.label, c.sub)).firstOrNull;
                if (t != null) showSongPage(context, t.id);
              }),
            },
          ),
        ),
        const SizedBox(height: 12),
        FsSection(
          title: tr(context, 'Day by day', 'Día a día'),
          child: FsTrendChart(
            labels: [for (final d in days) '${d.day}/${d.month}'],
            series: [
              (cs.primary, [for (final d in days) (s.byDay[d] ?? 0) / 60000]),
            ],
            format: (v) => '${v.round()}m',
          ),
        ),
        const SizedBox(height: 12),
        FsSection(
          title: tr(context, 'When you listen', 'Cuándo escuchas'),
          caption: tr(context, 'Minutes by weekday and hour.', 'Minutos por día y hora.'),
          child: FsHeatmap(values: s.heat, color: cs.primary, format: (v) => '${v.round()}m'),
        ),
        const SizedBox(height: 12),
        FsSection(
          title: tr(context, 'Weekdays and weekends', 'Entre semana y fin de semana'),
          child: Builder(
            builder: (_) {
              final wk = s.byWeekday.take(5).fold<int>(0, (a, b) => a + b), we = s.byWeekday.skip(5).fold<int>(0, (a, b) => a + b);
              final max = [wk / 5, we / 2, 1].reduce((a, b) => a > b ? a : b);
              return Column(
                children: [
                  FsBarRow(label: tr(context, 'Average weekday', 'Día laborable medio'), value: formatListenTime(wk ~/ 5), fraction: (wk / 5) / max),
                  FsBarRow(label: tr(context, 'Average weekend day', 'Día de fin de semana medio'), value: formatListenTime(we ~/ 2), fraction: (we / 2) / max),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        FsSection(
          title: tr(context, 'Where it came from', 'De dónde vino'),
          child: Column(
            children: [
              for (final e in (s.sources.entries.toList()..sort((a, b) => b.value.compareTo(a.value))))
                FsBarRow(
                  leading: Icon(mxSource(e.key).icon, size: 16, color: mxSource(e.key).color),
                  label: mxSource(e.key).name,
                  value: '${formatListenTime(e.value)} · ${(e.value * 100 / total).round()}%',
                  fraction: e.value / total,
                  color: mxSource(e.key).color,
                ),
            ],
          ),
        ),
        if (_who.isEmpty && (s.members.isNotEmpty || s.unattributedMs > 0)) ...[
          const SizedBox(height: 12),
          FsSection(
            title: tr(context, 'Who was listening', 'Quién escuchaba'),
            caption: tr(context, 'Shared listening counts for each person. This describes, it doesn’t rank.', 'La escucha compartida cuenta para cada persona. Describe, no clasifica.'),
            child: Column(
              children: [
                for (final e in (s.members.entries.toList()..sort((a, b) => b.value.compareTo(a.value))))
                  Builder(
                    builder: (_) {
                      final m = hmMembers(ref).where((x) => x.id == e.key).firstOrNull;
                      return FsBarRow(
                        leading: m == null ? null : memberAvatar(m, size: 22),
                        label: names[e.key] ?? '?',
                        value: formatListenTime(e.value),
                        fraction: e.value / total,
                        color: m == null ? null : memberTint(m),
                        onTap: () => showMusicProfile(context, e.key),
                      );
                    },
                  ),
                if (s.unattributedMs > 0)
                  FsBarRow(label: tr(context, 'System / nobody in particular', 'Sistema / nadie en concreto'), value: formatListenTime(s.unattributedMs), fraction: s.unattributedMs / total),
              ],
            ),
          ),
        ],
        if (s.newArtists.isNotEmpty) ...[
          const SizedBox(height: 12),
          FsSection(
            title: tr(context, 'Artists discovered', 'Artistas descubiertos'),
            caption: tr(context, 'First heard in this range.', 'Escuchados por primera vez en este periodo.'),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [for (final a in s.newArtists.take(30)) PrismChip(label: a, selected: false, onTap: () => showArtistPage(context, a))],
            ),
          ),
        ],
        const SizedBox(height: 12),
        Text(
          tr(
            context,
            'Listens timed by Prism’s player count real playing time. Imported and older listens without a length are estimated from the song’s duration.',
            'Las escuchas cronometradas por Prism cuentan el tiempo real. Las importadas y antiguas sin duración se estiman con la duración de la canción.',
          ),
          style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
        ),
      ],
    );
  }
}
