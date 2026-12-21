import 'package:intl/intl.dart';

import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/headmates/headmate_tools.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/music/hub/mx_data.dart';
import 'package:prism_plurality/features/music/hub/mx_song.dart';
import 'package:prism_plurality/features/music/hub/mx_sources.dart';
import 'package:prism_plurality/features/music/hub/mx_widgets.dart';
import 'package:prism_plurality/features/music/models/music_models.dart';
import 'package:prism_plurality/features/music/services/music_library.dart';
import 'package:prism_plurality/features/music/views/music_widgets.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/theme/app_colors.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/member_avatar.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';

/// Song lists a profile can hold: (field, English, Spanish).
const profileTrackFields = <(String, String, String)>[
  ('theme', 'Theme song', 'Canción tema'),
  ('current', 'Current favourite', 'Favorita del momento'),
  ('favs', 'Favourite songs', 'Canciones favoritas'),
  ('comfort', 'Comfort songs', 'Canciones de consuelo'),
  ('pinned', 'Pinned', 'Fijadas'),
];

Widget memberAvatar(Member m, {double size = 40}) =>
    MemberAvatar(avatarImageData: m.avatarImageData, memberName: m.name, emoji: m.emoji, customColorEnabled: m.customColorEnabled, customColorHex: m.customColorHex, size: size, memberId: m.id);

Color? memberTint(Member m) => m.customColorEnabled && m.customColorHex != null ? AppColors.fromHex(m.customColorHex!) : null;

/// Picks a song from the library.
Future<String?> pickTrack(BuildContext context, {String? title}) => PrismSheet.showFullScreen<String>(
  context: context,
  builder: (_, scroll) => _TrackPicker(scroll: scroll, title: title),
);

class _TrackPicker extends ConsumerStatefulWidget {
  const _TrackPicker({required this.scroll, this.title});
  final ScrollController scroll;
  final String? title;
  @override
  ConsumerState<_TrackPicker> createState() => _TrackPickerState();
}

class _TrackPickerState extends ConsumerState<_TrackPicker> {
  String _q = '';
  @override
  Widget build(BuildContext context) {
    final lib = ref.watch(musicLibraryProvider).value ?? const MusicLibrary();
    final tracks = filterTracks(lib.tracks, query: _q);
    return Column(
      children: [
        PrismSheetTopBar(title: widget.title ?? tr(context, 'Choose a song', 'Elige una canción')),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: PrismTextField(hintText: context.l10n.musSearch, prefixIcon: const Icon(Icons.search_rounded), onChanged: (v) => setState(() => _q = v)),
        ),
        Expanded(
          child: tracks.isEmpty
              ? Center(child: Text(tr(context, 'No songs yet. Add some in Library.', 'Aún no hay canciones. Añade algunas en Biblioteca.')))
              : ListView.builder(
                  controller: widget.scroll,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                  itemCount: tracks.length,
                  itemBuilder: (_, i) => MxTrackRow(track: tracks[i], trailing: const SizedBox.shrink(), onTap: () => Navigator.of(context).pop(tracks[i].id)),
                ),
        ),
      ],
    );
  }
}

// ───────────────────────────── Headmates page ─────────────────────────────

class MxHeadmatesPage extends ConsumerWidget {
  const MxHeadmatesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final members = hmMembers(ref);
    final profiles = ref.watch(musicProfilesProvider);
    final events = ref.watch(listenEventsProvider);
    final lib = ref.watch(musicLibraryProvider).value ?? const MusicLibrary();
    final now = DateTime.now();
    final month = DateTime(now.year, now.month - 1, now.day);
    final stats = mxStats(events, month, now.add(const Duration(days: 1)));
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 120 + NavBarInset.of(context)),
      children: [
        Text(
          tr(
            context,
            'Every headmate can have their own music: theme songs, comfort songs, favourites and their own listening. Nothing here decides who is fronting.',
            'Cada headmate puede tener su propia música: canciones tema, de consuelo, favoritas y sus propias escuchas. Nada de esto decide quién está al frente.',
          ),
          style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        if (members.length > 1) PrismButton(label: tr(context, 'Compare tastes', 'Comparar gustos'), expanded: true, onPressed: () => showCompare(context)),
        const SizedBox(height: 12),
        if (members.isEmpty) Text(tr(context, 'Add headmates to give them music profiles.', 'Añade headmates para darles perfiles musicales.')),
        for (final m in members)
          Builder(
            builder: (context) {
              final p = profiles[m.id];
              if (p?.off ?? false) return const SizedBox.shrink();
              final theme0 = lib.track(p?.themeSong);
              final ms = stats.members[m.id] ?? 0;
              final mine = mxStats(events, month, now.add(const Duration(days: 1)), members: {m.id});
              final top = mine.artists.take(3).map((a) => a.label).join(', ');
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: HubInset(
                  onTap: () => showMusicProfile(context, m.id),
                  child: Row(
                    children: [
                      memberAvatar(m, size: 46),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(m.name, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                            if (theme0 != null)
                              Text('♪ ${theme0.title}', maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall)
                            else if (top.isNotEmpty)
                              Text(top, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall)
                            else
                              Text(tr(context, 'No music yet', 'Aún sin música'), style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                          ],
                        ),
                      ),
                      if (ms > 0) HubPill(formatListenTime(ms), icon: Icons.headphones_rounded),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}

// ───────────────────────────── Profile sheet ─────────────────────────────

Future<void> showMusicProfile(BuildContext context, String memberId) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (_, scroll) => _ProfileSheet(memberId: memberId, scroll: scroll),
);

class _ProfileSheet extends ConsumerStatefulWidget {
  const _ProfileSheet({required this.memberId, required this.scroll});
  final String memberId;
  final ScrollController scroll;
  @override
  ConsumerState<_ProfileSheet> createState() => _ProfileSheetState();
}

class _ProfileSheetState extends ConsumerState<_ProfileSheet> {
  late final _bio = TextEditingController(text: ref.read(musicProfilesProvider)[widget.memberId]?.bio ?? '');
  late final _dislikes = TextEditingController(text: ref.read(musicProfilesProvider)[widget.memberId]?.dislikes ?? '');
  late final ProviderContainer _container = ProviderScope.containerOf(context, listen: false);

  @override
  void initState() {
    super.initState();
    _container; // captured while mounted, used when closing
  }

  @override
  void dispose() {
    final profiles = _container.read(musicProfilesProvider);
    final p = profiles[widget.memberId];
    if (_bio.text.trim() != (p?.bio ?? '') || _dislikes.text.trim() != (p?.dislikes ?? '')) {
      saveMusicProfileIn(_container.read(trackerNotifierProvider.notifier), profiles, widget.memberId, {'dislikes': _dislikes.text.trim().isEmpty ? null : _dislikes.text.trim()}, bio: _bio.text.trim());
    }
    _bio.dispose();
    _dislikes.dispose();
    super.dispose();
  }

  Future<void> _addWord(String field, String label) async {
    final c = TextEditingController();
    final v = await PrismDialog.show<String>(
      context: context,
      title: label,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PrismTextField(controller: c, autofocus: true, onSubmitted: (v) => Navigator.of(ctx).pop(v)),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: PrismButton(label: tr(context, 'Add', 'Añadir'), tone: PrismButtonTone.filled, onPressed: () => Navigator.of(ctx).pop(c.text)),
          ),
        ],
      ),
    );
    if (v == null || v.trim().isEmpty) return;
    final cur = ref.read(musicProfilesProvider)[widget.memberId]?.record.strings(field) ?? const [];
    if (!cur.contains(v.trim()))
      await saveMusicProfile(ref, widget.memberId, {
        field: [...cur, v.trim()],
      });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final m = hmMembers(ref).where((x) => x.id == widget.memberId).firstOrNull;
    if (m == null) return const SizedBox.shrink();
    final p = ref.watch(musicProfilesProvider)[m.id];
    final lib = ref.watch(musicLibraryProvider).value ?? const MusicLibrary();
    final events = ref.watch(listenEventsProvider);
    final now = DateTime.now();
    final stats = mxStats(events, DateTime(now.year, now.month - 3, now.day), now.add(const Duration(days: 1)), members: {m.id});
    final hidden = p?.hidden ?? const <String>{};
    final tint = p?.color != null ? Color(p!.color!) : (memberTint(m) ?? cs.primary);
    bool shown(String k) => !hidden.contains(k);

    Widget songList(String field, String en, String es) {
      final ids = field == 'theme' || field == 'current' ? [?p?.record.str(field)] : (p?.record.strings(field) ?? const <String>[]);
      final tracks = lib.resolve(ids);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HmLabelText(tr(context, en, es)),
          for (var i = 0; i < tracks.length; i++)
            MxTrackRow(
              track: tracks[i],
              onTap: () => mxPlay(context, ref, tracks, i, name: '${m.name} · ${tr(context, en, es)}'),
              trailing: IconButton(
                tooltip: tr(context, 'Remove', 'Quitar'),
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: () => field == 'theme' || field == 'current' ? saveMusicProfile(ref, m.id, {field: null}) : toggleProfileTrack(ref, m.id, field, tracks[i].id),
              ),
            ),
          HubDashedButton(
            label: tr(context, 'Choose a song', 'Elegir canción'),
            icon: Icons.add_rounded,
            onTap: () async {
              final id = await pickTrack(context, title: tr(context, en, es));
              if (id == null) return;
              if (field == 'theme' || field == 'current') {
                await saveMusicProfile(ref, m.id, {field: id});
              } else if (!(p?.record.strings(field).contains(id) ?? false)) {
                await toggleProfileTrack(ref, m.id, field, id);
              }
            },
          ),
        ],
      );
    }

    Widget words(String field, String en, String es) {
      final list = p?.record.strings(field) ?? const <String>[];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HmLabelText(tr(context, en, es)),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final w in list)
                HubPill(
                  w,
                  icon: Icons.close_rounded,
                  onTap: () => saveMusicProfile(ref, m.id, {
                    field: [
                      for (final x in list)
                        if (x != w) x,
                    ],
                  }),
                ),
              HubPill(tr(context, 'Add', 'Añadir'), icon: Icons.add_rounded, onTap: () => _addWord(field, tr(context, en, es))),
            ],
          ),
        ],
      );
    }

    final mix = <Track>[
      ...lib.resolve([...?p?.favorites, ...?p?.comfort, ...?p?.pinned]),
      for (final c in stats.tracks.take(30)) ?lib.tracks.where((t) => t.id == c.trackId || trackKey(t.title, t.artist) == trackKey(c.label, c.sub)).firstOrNull,
    ];
    final mixIds = <String>{};
    mix.retainWhere((t) => mixIds.add(t.id));

    return ListView(
      controller: widget.scroll,
      padding: const EdgeInsets.only(bottom: 40),
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [tint.withValues(alpha: 0.35), tint.withValues(alpha: 0)]),
          ),
          child: Column(
            children: [
              memberAvatar(m, size: 84),
              const SizedBox(height: 8),
              Text(m.name, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
              Text(tr(context, 'Music profile', 'Perfil musical'), style: theme.textTheme.bodySmall),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: PrismButton(
                      label: tr(context, 'Play their mix', 'Su mezcla'),
                      tone: PrismButtonTone.filled,
                      expanded: true,
                      enabled: mix.any((t) => t.playable),
                      onPressed: () => mxShuffle(ref, mix, name: '${m.name} · Mix'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: PrismButton(
                      label: tr(context, 'Listen as ${m.name}', 'Escuchar como ${m.name}'),
                      expanded: true,
                      onPressed: () => saveMxSettings(ref, {
                        'listener': MxListener.chosen,
                        'chosen': [m.id],
                      }),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (shown('bio')) ...[
                HmLabelText(tr(context, 'About their music', 'Sobre su música')),
                PrismTextField(controller: _bio, maxLines: 4, minLines: 2, hintText: tr(context, 'What music means to them…', 'Lo que la música significa para ellos…')),
              ],
              for (final (f, en, es) in profileTrackFields)
                if (shown(f)) songList(f, en, es),
              if (shown('artists')) words('artists', 'Favourite artists', 'Artistas favoritos'),
              if (shown('albums')) words('albums', 'Favourite albums', 'Álbumes favoritos'),
              if (shown('genres')) words('genres', 'Favourite genres', 'Géneros favoritos'),
              if (shown('dislikes')) ...[
                HmLabelText(tr(context, 'Not for them', 'No es para ellos')),
                PrismTextField(
                  controller: _dislikes,
                  maxLines: 3,
                  minLines: 1,
                  hintText: tr(context, 'Songs, artists or sounds they’d rather skip', 'Canciones, artistas o sonidos que prefieren evitar'),
                ),
              ],
              if (shown('platform')) ...[
                HmLabelText(tr(context, 'Usually listens on', 'Suele escuchar en')),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final s in mxSources)
                      if (s.caps.playsInPrism || s.caps.links)
                        PrismChip(label: s.name, selected: p?.platform == s.key, onTap: () => saveMusicProfile(ref, m.id, {'platform': p?.platform == s.key ? null : s.key})),
                  ],
                ),
              ],
              if (shown('stats')) ...[
                HmLabelText(tr(context, 'Their listening (90 days)', 'Sus escuchas (90 días)')),
                if (stats.events == 0)
                  Text(tr(context, 'Nothing credited to ${m.name} yet.', 'Aún no hay nada atribuido a ${m.name}.'), style: theme.textTheme.bodySmall)
                else ...[
                  Text(
                    tr(
                      context,
                      '${formatListenTime(stats.totalMs)} · ${stats.events} listens · ${stats.uniqueArtists} artists',
                      '${formatListenTime(stats.totalMs)} · ${stats.events} escuchas · ${stats.uniqueArtists} artistas',
                    ),
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 6),
                  for (final a in stats.artists.take(5)) ListTileLike(icon: Icons.person_rounded, label: a.label, subtitle: '${a.plays}×', onTap: () => showArtistPage(context, a.label)),
                ],
              ],
              HmLabelText(tr(context, 'Profile colour', 'Color del perfil')),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in const [0xFF8FA8FF, 0xFFFF8FB1, 0xFF7FD1AE, 0xFFFFC36B, 0xFFB68CFF, 0xFFFF7A6B, 0xFF6BCBFF, 0xFFA0A0A0])
                    Semantics(
                      button: true,
                      selected: p?.color == c,
                      child: GestureDetector(
                        onTap: () => saveMusicProfile(ref, m.id, {'color': p?.color == c ? null : c}),
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: Color(c),
                            shape: BoxShape.circle,
                            border: Border.all(color: p?.color == c ? cs.onSurface : Colors.transparent, width: 2),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              HmLabelText(tr(context, 'Show on this profile', 'Mostrar en este perfil')),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final (k, en, es) in [
                    ('bio', 'About', 'Sobre'),
                    ...profileTrackFields,
                    ('artists', 'Artists', 'Artistas'),
                    ('albums', 'Albums', 'Álbumes'),
                    ('genres', 'Genres', 'Géneros'),
                    ('dislikes', 'Not for them', 'No es para ellos'),
                    ('platform', 'Platform', 'Plataforma'),
                    ('stats', 'Listening', 'Escuchas'),
                  ])
                    PrismChip(
                      label: tr(context, en, es),
                      selected: shown(k),
                      onTap: () => saveMusicProfile(ref, m.id, {
                        'hidden': shown(k)
                            ? [...hidden, k]
                            : [
                                for (final x in hidden)
                                  if (x != k) x,
                              ],
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              PrismSwitchRow(
                title: tr(context, 'Music profile on', 'Perfil musical activado'),
                subtitle: tr(context, 'Off hides it from Music and their headmate profile.', 'Desactivado lo oculta de Música y de su perfil.'),
                value: !(p?.off ?? false),
                onChanged: (v) => saveMusicProfile(ref, m.id, {'off': !v}),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Adds a song to a headmate's profile lists.
Future<void> showAddToProfile(BuildContext context, String trackId) => PrismSheet.show<void>(
  context: context,
  builder: (_) => _AddToProfile(trackId: trackId),
);

class _AddToProfile extends ConsumerStatefulWidget {
  const _AddToProfile({required this.trackId});
  final String trackId;
  @override
  ConsumerState<_AddToProfile> createState() => _AddToProfileState();
}

class _AddToProfileState extends ConsumerState<_AddToProfile> {
  late Set<String> _who = {?ref.read(currentFronterProvider).value?.id};

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final profiles = ref.watch(musicProfilesProvider);
    final id = _who.firstOrNull;
    final p = id == null ? null : profiles[id];
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(tr(context, 'Add to a headmate’s music', 'Añadir a la música de un headmate'), style: theme.textTheme.titleLarge),
          const HmLabel('', top: 4),
          HmMemberChips(selected: _who, multi: false, onChanged: (v) => setState(() => _who = v)),
          if (id != null) ...[
            const SizedBox(height: 12),
            for (final (f, en, es) in profileTrackFields)
              Builder(
                builder: (_) {
                  final on = f == 'theme' || f == 'current' ? p?.record.str(f) == widget.trackId : (p?.record.strings(f).contains(widget.trackId) ?? false);
                  return PrismSwitchRow(
                    title: tr(context, en, es),
                    value: on,
                    onChanged: (v) => f == 'theme' || f == 'current' ? saveMusicProfile(ref, id, {f: v ? widget.trackId : null}) : toggleProfileTrack(ref, id, f, widget.trackId),
                  );
                },
              ),
          ],
        ],
      ),
    );
  }
}

// ───────────────────────────── Compare ─────────────────────────────

Future<void> showCompare(BuildContext context) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (_, scroll) => _Compare(scroll: scroll),
);

class _Compare extends ConsumerStatefulWidget {
  const _Compare({required this.scroll});
  final ScrollController scroll;
  @override
  ConsumerState<_Compare> createState() => _CompareState();
}

class _CompareState extends ConsumerState<_Compare> {
  Set<String> _who = {};

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final names = ref.watch(memberNameMapProvider);
    final events = ref.watch(listenEventsProvider);
    final o = _who.length < 2 ? null : mxOverlap(events, _who.toList());
    return ListView(
      controller: widget.scroll,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
      children: [
        PrismSheetTopBar(title: tr(context, 'Compare tastes', 'Comparar gustos')),
        Text(
          tr(
            context,
            'What headmates’ listening has in common, and what’s theirs alone. Nobody wins: it’s just a look at what each person likes.',
            'Lo que las escuchas de los headmates tienen en común y lo que es solo de cada uno. Nadie gana: es solo una mirada a lo que le gusta a cada quien.',
          ),
          style: theme.textTheme.bodySmall,
        ),
        const HmLabel('Who'),
        HmMemberChips(selected: _who, onChanged: (v) => setState(() => _who = v)),
        if (o == null)
          Padding(padding: const EdgeInsets.only(top: 16), child: Text(tr(context, 'Choose two or more headmates.', 'Elige dos o más headmates.')))
        else ...[
          HmLabelText(tr(context, 'Artists you share', 'Artistas en común')),
          if (o.sharedArtists.isEmpty) Text(tr(context, 'None yet.', 'Ninguno aún.'), style: theme.textTheme.bodySmall),
          Wrap(spacing: 6, runSpacing: 6, children: [for (final a in o.sharedArtists.take(40)) HubPill(a, onTap: () => showArtistPage(context, a))]),
          HmLabelText(tr(context, 'Songs more than one of you played', 'Canciones que más de uno escuchó')),
          if (o.sharedTracks.isEmpty) Text(tr(context, 'None yet.', 'Ninguna aún.'), style: theme.textTheme.bodySmall),
          for (final t in o.sharedTracks.take(30)) Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('• $t')),
          for (final e in o.only.entries) ...[
            HmLabelText(tr(context, 'Only ${names[e.key] ?? '?'}', 'Solo ${names[e.key] ?? '?'}')),
            if (e.value.isEmpty) Text('—', style: theme.textTheme.bodySmall),
            Wrap(spacing: 6, runSpacing: 6, children: [for (final a in e.value.take(20)) HubPill(a)]),
          ],
        ],
      ],
    );
  }
}

// ───────────────────────────── Recommendations ─────────────────────────────

const mxReactions = ['❤️', '🔥', '😌', '😢', '🎶', '👀'];

Future<void> showRecommend(BuildContext context, {String? trackId}) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (_, scroll) => _Recommend(scroll: scroll, trackId: trackId),
);

class _Recommend extends ConsumerStatefulWidget {
  const _Recommend({required this.scroll, this.trackId});
  final ScrollController scroll;
  final String? trackId;
  @override
  ConsumerState<_Recommend> createState() => _RecommendState();
}

class _RecommendState extends ConsumerState<_Recommend> {
  late String? _track = widget.trackId;
  late Set<String> _from = {?ref.read(currentFronterProvider).value?.id};
  Set<String> _to = {};
  bool _dedication = false;
  final _msg = TextEditingController();

  @override
  void dispose() {
    _msg.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final lib = ref.read(musicLibraryProvider).value ?? const MusicLibrary();
    final t = lib.track(_track);
    if (t == null) return;
    await ref
        .read(trackerNotifierProvider.notifier)
        .create(
          kind: MxKind.rec,
          title: t.title,
          body: _msg.text.trim(),
          memberId: _from.firstOrNull,
          occurredAt: DateTime.now(),
          fields: {'track': t.id, 'artist': t.artist, 'url': t.url, 'to': _to.toList(), if (_dedication) 'dedication': true},
        );
    if (mounted) {
      Navigator.of(context).pop();
      PrismToast.success(context, message: _dedication ? tr(context, 'Dedicated', 'Dedicada') : tr(context, 'Sent to the music inbox', 'Enviada al buzón de música'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final lib = ref.watch(musicLibraryProvider).value ?? const MusicLibrary();
    final t = lib.track(_track);
    return ListView(
      controller: widget.scroll,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
      children: [
        HmSheetBar(title: tr(context, 'Recommend a song', 'Recomendar una canción'), canSave: t != null, onSave: _save),
        const HmLabel('Song'),
        if (t != null) MxTrackRow(track: t, trailing: const SizedBox.shrink(), onTap: () {}),
        HubDashedButton(
          label: t == null ? tr(context, 'Choose a song', 'Elegir canción') : tr(context, 'Change', 'Cambiar'),
          icon: Icons.music_note_rounded,
          onTap: () async {
            final id = await pickTrack(context);
            if (id != null) setState(() => _track = id);
          },
        ),
        HmLabel(tr(context, 'From', 'De')),
        HmMemberChips(selected: _from, multi: false, onChanged: (v) => setState(() => _from = v)),
        HmLabel(tr(context, 'For (none = everyone)', 'Para (nadie = todos)')),
        HmMemberChips(selected: _to, onChanged: (v) => setState(() => _to = v)),
        HmLabel(tr(context, 'Message', 'Mensaje')),
        PrismTextField(controller: _msg, maxLines: 4, minLines: 2, hintText: tr(context, 'Why you think they’ll like it…', 'Por qué crees que les gustará…')),
        const SizedBox(height: 8),
        PrismSwitchRow(
          title: tr(context, 'Make it a dedication', 'Que sea una dedicatoria'),
          subtitle: tr(context, 'A song for them, not just a suggestion.', 'Una canción para ellos, no solo una sugerencia.'),
          value: _dedication,
          onChanged: (v) => setState(() => _dedication = v),
        ),
      ],
    );
  }
}

class MxInboxPage extends ConsumerStatefulWidget {
  const MxInboxPage({super.key});
  @override
  ConsumerState<MxInboxPage> createState() => _MxInboxPageState();
}

class _MxInboxPageState extends ConsumerState<MxInboxPage> {
  Set<String> _for = {};

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final names = ref.watch(memberNameMapProvider);
    final lib = ref.watch(musicLibraryProvider).value ?? const MusicLibrary();
    final recs = [
      for (final r in ref.watch(musicRecsProvider))
        if (_for.isEmpty || r.to.isEmpty || r.to.any(_for.contains)) r,
    ];
    final df = DateFormat.MMMd(context.dateLocale);
    final n = ref.read(trackerNotifierProvider.notifier);
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 120 + NavBarInset.of(context)),
      children: [
        Text(
          tr(context, 'Songs headmates have recommended or dedicated to each other.', 'Canciones que los headmates se han recomendado o dedicado.'),
          style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 10),
        PrismButton(label: tr(context, 'Recommend a song', 'Recomendar una canción'), tone: PrismButtonTone.filled, expanded: true, onPressed: () => showRecommend(context)),
        HmLabel(tr(context, 'Show what’s for', 'Mostrar lo que es para')),
        HmMemberChips(selected: _for, onChanged: (v) => setState(() => _for = v)),
        const SizedBox(height: 8),
        if (recs.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 24),
            child: Center(child: Text(tr(context, 'Nothing here yet.', 'Aún no hay nada.'))),
          ),
        for (final r in recs)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: HubCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(r.dedication ? Icons.favorite_rounded : Icons.send_rounded, size: 16, color: theme.colorScheme.primary),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${names[r.from] ?? tr(context, 'Someone', 'Alguien')} → ${r.to.isEmpty ? tr(context, 'everyone', 'todos') : r.to.map((x) => names[x] ?? '?').join(', ')}',
                          style: theme.textTheme.labelLarge,
                        ),
                      ),
                      Text(df.format(r.at), style: theme.textTheme.labelSmall),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (lib.track(r.trackId) case final t?)
                    MxTrackRow(track: t, onTap: () => mxPlay(context, ref, [t], 0))
                  else
                    Text('${r.title}${r.artist.isEmpty ? '' : ' · ${r.artist}'}', style: theme.textTheme.bodyLarge),
                  if (r.message != null && r.message!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text('“${r.message}”', style: theme.textTheme.bodyMedium?.copyWith(fontStyle: FontStyle.italic)),
                    ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: 4,
                          runSpacing: 4,
                          children: [
                            for (final e in mxReactions)
                              PrismChip(label: e, selected: r.reaction == e, onTap: () => n.save(r.record.withFields({'reaction': r.reaction == e ? null : e}))),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: r.saved ? tr(context, 'Saved', 'Guardada') : tr(context, 'Save', 'Guardar'),
                        icon: Icon(r.saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded),
                        onPressed: () => n.save(r.record.withFields({'saved': !r.saved})),
                      ),
                      IconButton(tooltip: tr(context, 'Delete', 'Eliminar'), icon: const Icon(Icons.delete_outline_rounded), onPressed: () => n.delete(r.id)),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

// ───────────────────────────── Memories ─────────────────────────────

Future<void> showMemoryEditor(BuildContext context, {String? trackId, MusicMemory? memory}) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (_, scroll) => _MemoryEditor(scroll: scroll, trackId: trackId, memory: memory),
);

class _MemoryEditor extends ConsumerStatefulWidget {
  const _MemoryEditor({required this.scroll, this.trackId, this.memory});
  final ScrollController scroll;
  final String? trackId;
  final MusicMemory? memory;
  @override
  ConsumerState<_MemoryEditor> createState() => _MemoryEditorState();
}

class _MemoryEditorState extends ConsumerState<_MemoryEditor> {
  MusicMemory? get _m => widget.memory;
  late String? _track = _m?.trackId ?? widget.trackId;
  late final _title = TextEditingController(text: _m?.title ?? '');
  late final _body = TextEditingController(text: _m?.body ?? '');
  late final _at = TextEditingController(text: _m?.at == null ? '' : formatTrackTime(Duration(seconds: _m!.at!)));
  late DateTime _date = _m?.date ?? DateTime.now();
  late Set<String> _members = {...?_m?.members};

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _at.dispose();
    super.dispose();
  }

  int? _seconds() {
    final parts = _at.text.trim().split(':').map(int.tryParse).toList();
    if (parts.isEmpty || parts.any((x) => x == null)) return null;
    return parts.fold<int>(0, (a, x) => a * 60 + x!);
  }

  Future<void> _save() async {
    final lib = ref.read(musicLibraryProvider).value ?? const MusicLibrary();
    final t = lib.track(_track);
    final fields = {'track': _track, 'trackTitle': t?.title, 'artist': t?.artist, 'at': _seconds(), 'members': _members.toList()};
    final n = ref.read(trackerNotifierProvider.notifier);
    final m = _m;
    if (m == null) {
      await n.create(kind: MxKind.memory, title: _title.text.trim(), body: _body.text.trim(), occurredAt: _date, fields: fields);
    } else {
      await n.save(m.record.copyWith(title: _title.text.trim(), body: _body.text.trim(), occurredAt: _date).withFields(fields));
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final lib = ref.watch(musicLibraryProvider).value ?? const MusicLibrary();
    final t = lib.track(_track);
    final df = DateFormat.yMMMEd(context.dateLocale);
    return ListView(
      controller: widget.scroll,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
      children: [
        HmSheetBar(title: tr(context, 'Music memory', 'Recuerdo musical'), canSave: _title.text.trim().isNotEmpty || t != null, onSave: _save),
        HmLabel(tr(context, 'Song', 'Canción')),
        if (t != null) MxTrackRow(track: t, trailing: const SizedBox.shrink(), onTap: () {}),
        HubDashedButton(
          label: t == null ? tr(context, 'Choose a song', 'Elegir canción') : tr(context, 'Change', 'Cambiar'),
          icon: Icons.music_note_rounded,
          onTap: () async {
            final id = await pickTrack(context);
            if (id != null) setState(() => _track = id);
          },
        ),
        HmLabel(tr(context, 'Title', 'Título')),
        PrismTextField(controller: _title, hintText: tr(context, 'e.g. The drive home', 'p. ej. El viaje a casa'), onChanged: (_) => setState(() {})),
        HmLabel(tr(context, 'When', 'Cuándo')),
        PrismSurface(
          padding: const EdgeInsets.all(12),
          onTap: () async {
            final d = await showPrismDatePicker(context: context, initialDate: _date, firstDate: DateTime(1950), lastDate: DateTime.now().add(const Duration(days: 3650)));
            if (d != null) setState(() => _date = d);
          },
          child: Row(children: [const Icon(Icons.event_rounded, size: 18), const SizedBox(width: 10), Text(df.format(_date))]),
        ),
        HmLabel(tr(context, 'Moment in the song (m:ss)', 'Momento de la canción (m:ss)')),
        PrismTextField(controller: _at, hintText: '1:42', keyboardType: TextInputType.datetime),
        HmLabel(tr(context, 'Who it belongs to', 'De quién es')),
        HmMemberChips(selected: _members, onChanged: (v) => setState(() => _members = v)),
        HmLabel(tr(context, 'The memory', 'El recuerdo')),
        PrismTextField(controller: _body, maxLines: 6, minLines: 3, hintText: tr(context, 'Why this song matters…', 'Por qué importa esta canción…')),
        if (_m != null) ...[
          const SizedBox(height: 16),
          PrismButton(
            label: tr(context, 'Delete memory', 'Eliminar recuerdo'),
            tone: PrismButtonTone.destructive,
            expanded: true,
            onPressed: () async {
              await ref.read(trackerNotifierProvider.notifier).delete(_m!.id);
              if (context.mounted) Navigator.of(context).pop();
            },
          ),
        ],
      ],
    );
  }
}

class MemoryTile extends ConsumerWidget {
  const MemoryTile({super.key, required this.memory});
  final MusicMemory memory;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final lib = ref.watch(musicLibraryProvider).value ?? const MusicLibrary();
    final t = lib.track(memory.trackId);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: HubInset(
        onTap: () => showMemoryEditor(context, memory: memory),
        child: Row(
          children: [
            if (t != null) TrackArt(track: t, size: 44) else const HubIconBadge(Icons.bookmark_rounded, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(memory.title.isEmpty ? (t?.title ?? memory.trackTitle) : memory.title, style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
                  Text(
                    [
                      DateFormat.yMMMd(context.dateLocale).format(memory.date),
                      if (t != null && memory.title.isNotEmpty) t.title,
                      if (memory.at != null) '@ ${formatTrackTime(Duration(seconds: memory.at!))}',
                    ].join(' · '),
                    style: theme.textTheme.bodySmall,
                  ),
                  if (memory.body != null && memory.body!.isNotEmpty) Text(memory.body!, maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class MxMemoriesPage extends ConsumerWidget {
  const MxMemoriesPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final memories = ref.watch(musicMemoriesProvider);
    final now = DateTime.now();
    final settings = ref.watch(mxSettingsProvider);
    final otd = settings.memories ? onThisDay(ref.watch(listenEventsProvider), now) : const <(int, ListenEvent)>[];
    final memOtd = [
      for (final m in memories)
        if (m.date.month == now.month && m.date.day == now.day && m.date.year < now.year) m,
    ];
    final lib = ref.watch(musicLibraryProvider).value ?? const MusicLibrary();
    final byYear = <int, List<MusicMemory>>{};
    for (final m in memories) {
      byYear.putIfAbsent(m.date.year, () => []).add(m);
    }
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 120 + NavBarInset.of(context)),
      children: [
        Text(
          tr(context, 'Tie songs to moments: a trip, a birthday, a hard week you got through.', 'Une canciones a momentos: un viaje, un cumpleaños, una semana difícil que superaste.'),
          style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 10),
        PrismButton(label: tr(context, 'Add a memory', 'Añadir un recuerdo'), tone: PrismButtonTone.filled, expanded: true, onPressed: () => showMemoryEditor(context)),
        if (otd.isNotEmpty || memOtd.isNotEmpty) ...[
          HmLabelText(tr(context, 'On this day', 'Un día como hoy')),
          for (final m in memOtd) MemoryTile(memory: m),
          for (final (years, e) in otd.take(10))
            Builder(
              builder: (_) {
                final t = lib.track(e.trackId) ?? lib.tracks.where((x) => trackKey(x.title, x.artist) == e.key).firstOrNull;
                final sub = tr(context, '$years ${years == 1 ? 'year' : 'years'} ago', 'Hace $years ${years == 1 ? 'año' : 'años'}');
                return t == null
                    ? ListTileLike(icon: Icons.history_rounded, label: e.title, subtitle: '${e.artist} · $sub', onTap: () {})
                    : MxTrackRow(track: t, subtitle: '${t.artist} · $sub', onTap: () => mxPlay(context, ref, [t], 0));
              },
            ),
        ],
        for (final y in byYear.keys.toList()..sort((a, b) => b.compareTo(a))) ...[HmLabelText('$y'), for (final m in byYear[y]!) MemoryTile(memory: m)],
        if (memories.isEmpty && otd.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 24),
            child: Center(child: Text(tr(context, 'No memories yet.', 'Aún no hay recuerdos.'))),
          ),
      ],
    );
  }
}

/// The Music section on a headmate's profile.
class MemberMusicSection extends ConsumerWidget {
  const MemberMusicSection({super.key, required this.memberId});
  final String memberId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(musicProfilesProvider)[memberId];
    if (p?.off ?? false) return const SizedBox.shrink();
    final lib = ref.watch(musicLibraryProvider).value ?? const MusicLibrary();
    final theme0 = lib.track(p?.themeSong);
    final current = lib.track(p?.current);
    final now = DateTime.now();
    final stats = mxStats(ref.watch(listenEventsProvider), DateTime(now.year, now.month - 1, now.day), now.add(const Duration(days: 1)), members: {memberId});
    if (p == null && stats.events == 0) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: HubDashedButton(label: tr(context, 'Set up their music profile', 'Crear su perfil musical'), icon: Icons.music_note_rounded, onTap: () => showMusicProfile(context, memberId)),
      );
    }
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: HubCard(
        title: tr(context, 'Music', 'Música'),
        icon: Icons.music_note_rounded,
        onOpen: () => showMusicProfile(context, memberId),
        openLabel: tr(context, 'Open', 'Abrir'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (theme0 != null) MxTrackRow(track: theme0, subtitle: tr(context, 'Theme song', 'Canción tema'), onTap: () => mxPlay(context, ref, [theme0], 0)),
            if (current != null) MxTrackRow(track: current, subtitle: tr(context, 'Current favourite', 'Favorita del momento'), onTap: () => mxPlay(context, ref, [current], 0)),
            if (stats.events > 0)
              Text(
                tr(
                  context,
                  'This month: ${formatListenTime(stats.totalMs)}${stats.artists.isEmpty ? '' : ' · mostly ${stats.artists.take(2).map((a) => a.label).join(', ')}'}',
                  'Este mes: ${formatListenTime(stats.totalMs)}${stats.artists.isEmpty ? '' : ' · sobre todo ${stats.artists.take(2).map((a) => a.label).join(', ')}'}',
                ),
                style: theme.textTheme.bodySmall,
              ),
            if (p != null && p.artists.isNotEmpty) ...[
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, children: [for (final a in p.artists.take(6)) HubPill(a)]),
            ],
          ],
        ),
      ),
    );
  }
}
