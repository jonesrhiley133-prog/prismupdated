import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:prism_plurality/features/headmates/headmate_tools.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/music/hub/mx_embed.dart';
import 'package:prism_plurality/features/music/hub/mx_data.dart';
import 'package:prism_plurality/features/music/hub/mx_people.dart';
import 'package:prism_plurality/features/music/hub/mx_song.dart';
import 'package:prism_plurality/features/music/hub/mx_sources.dart';
import 'package:prism_plurality/features/music/models/music_models.dart';
import 'package:prism_plurality/features/music/services/music_library.dart';
import 'package:prism_plurality/features/music/services/music_player.dart';
import 'package:prism_plurality/features/music/views/music_screen.dart';
import 'package:prism_plurality/features/music/views/music_widgets.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';

/// Opens a service link in its app or browser.
Future<void> openMusicLink(BuildContext context, String url) async {
  final uri = Uri.tryParse(url);
  var ok = false;
  if (uri != null) {
    try {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }
  if (!ok && context.mounted) PrismToast.error(context, message: tr(context, 'Couldn’t open that link.', 'No se pudo abrir ese enlace.'));
}

/// Plays [tracks] from [index]. Songs that play in Prism go in the queue;
/// a song that lives on a service opens there instead.
Future<void> mxPlay(BuildContext context, WidgetRef ref, List<Track> tracks, int index, {String? name}) async {
  if (index < 0 || index >= tracks.length) return;
  final t = tracks[index];
  if (!t.playable) {
    if (canEmbed(t)) {
      await showEmbedPlayer(context, tracks, index, name: name);
    } else if (t.url != null) {
      await openMusicLink(context, t.url!);
    }
    return;
  }
  final playable = [
    for (final x in tracks)
      if (x.playable) x.id,
  ];
  await ref.read(musicControllerProvider.notifier).playTracks(playable, start: playable.indexOf(t.id), name: name);
}

Future<void> mxShuffle(WidgetRef ref, List<Track> tracks, {String? name}) async {
  final ids = [
    for (final t in tracks)
      if (t.playable) t.id,
  ]..shuffle();
  if (ids.isEmpty) return;
  await ref.read(musicControllerProvider.notifier).playTracks(ids, name: name);
}

/// A small coloured mark naming where a song comes from.
class SourceMark extends StatelessWidget {
  const SourceMark(this.source, {super.key, this.label = false});
  final String source;
  final bool label;

  @override
  Widget build(BuildContext context) {
    final s = mxSource(source);
    final icon = Icon(s.icon, size: 13, color: s.color);
    if (!label) return Tooltip(message: s.name, child: icon);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        icon,
        const SizedBox(width: 4),
        Text(s.name, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
      ],
    );
  }
}

/// A song row used across Music.
class MxTrackRow extends ConsumerWidget {
  const MxTrackRow({super.key, required this.track, required this.onTap, this.subtitle, this.trailing, this.leading});
  final Track track;
  final VoidCallback onTap;
  final String? subtitle;
  final Widget? trailing;
  final Widget? leading;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final current = ref.watch(musicControllerProvider.select((s) => s.currentId == track.id));
    final playing = ref.watch(musicControllerProvider.select((s) => s.playing && s.currentId == track.id));
    return Semantics(
      button: true,
      label: track.artist.isEmpty ? track.title : '${track.title}, ${track.artist}',
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        onLongPress: () => showMxTrackMenu(context, track.id),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 2),
          child: Row(
            children: [
              if (leading != null) ...[leading!, const SizedBox(width: 8)],
              Stack(
                alignment: Alignment.center,
                children: [
                  TrackArt(track: track, size: 46),
                  if (playing) const Icon(Icons.graphic_eq_rounded, color: Colors.white, shadows: [Shadow(blurRadius: 6)]),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ExcludeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        track.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyLarge?.copyWith(color: current ? cs.primary : null, fontWeight: current ? FontWeight.w600 : null),
                      ),
                      Row(
                        children: [
                          if (!track.isLocal && !track.isDevice) ...[SourceMark(track.source), const SizedBox(width: 4)],
                          Expanded(
                            child: Text(
                              subtitle ?? [if (track.artist.isNotEmpty) track.artist else tr(context, 'Unknown artist', 'Artista desconocido'), if (track.album.isNotEmpty) track.album].join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              trailing ??
                  IconButton(
                    tooltip: tr(context, 'More', 'Más'),
                    icon: Icon(Icons.more_vert_rounded, size: 20, color: cs.onSurfaceVariant),
                    onPressed: () => showMxTrackMenu(context, track.id),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A square artwork card for shelves.
class MxCard extends ConsumerWidget {
  const MxCard({super.key, required this.title, this.subtitle, this.track, this.icon, this.color, required this.onTap, this.size = 132, this.badge});
  final String title;
  final String? subtitle;
  final Track? track;
  final IconData? icon;
  final Color? color;
  final VoidCallback onTap;
  final double size;
  final String? badge;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final tint = color ?? cs.primary;
    return SizedBox(
      width: size,
      child: Semantics(
        button: true,
        label: subtitle == null ? title : '$title, $subtitle',
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          onLongPress: track == null ? null : () => showMxTrackMenu(context, track!.id),
          child: ExcludeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  children: [
                    track != null
                        ? TrackArt(track: track!, size: size, radius: 14)
                        : Container(
                            width: size,
                            height: size,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [tint.withValues(alpha: 0.85), Color.lerp(tint, cs.surface, 0.55)!]),
                            ),
                            child: Icon(icon ?? Icons.queue_music_rounded, color: Colors.white, size: size * 0.32),
                          ),
                    if (badge != null)
                      Positioned(
                        left: 6,
                        top: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.55), borderRadius: BorderRadius.circular(8)),
                          child: Text(badge!, style: theme.textTheme.labelSmall?.copyWith(color: Colors.white)),
                        ),
                      ),
                    if (track != null && !track!.isLocal && !track!.isDevice)
                      Positioned(
                        right: 6,
                        bottom: 6,
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.55), shape: BoxShape.circle),
                          child: SourceMark(track!.source),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A titled, horizontally scrolling row.
class MxShelf extends StatelessWidget {
  const MxShelf({super.key, required this.title, required this.children, this.onMore, this.height = 186, this.subtitle});
  final String title;
  final String? subtitle;
  final List<Widget> children;
  final VoidCallback? onMore;
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MxHeading(title, subtitle: subtitle, onMore: onMore),
          SizedBox(
            height: height,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.zero,
              itemCount: children.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (_, i) => children[i],
            ),
          ),
          if (children.isEmpty) Text('—', style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

class MxHeading extends StatelessWidget {
  const MxHeading(this.title, {super.key, this.subtitle, this.onMore, this.top = 0});
  final String title;
  final String? subtitle;
  final VoidCallback? onMore;
  final double top;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(top: top, bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                ),
                if (subtitle != null) Text(subtitle!, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              ],
            ),
          ),
          if (onMore != null) TextButtonLike(label: tr(context, 'See all', 'Ver todo'), onTap: onMore!),
        ],
      ),
    );
  }
}

/// A plain text link (Prism avoids stock Material buttons).
class TextButtonLike extends StatelessWidget {
  const TextButtonLike({super.key, required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Text(label, style: Theme.of(context).textTheme.labelLarge?.copyWith(color: Theme.of(context).colorScheme.primary)),
      ),
    ),
  );
}

/// Names for member ids, joined.
String memberNames(WidgetRef ref, Iterable<String> ids, {String? none}) {
  final names = ref.read(memberNameMapProvider);
  final l = [for (final i in ids) names[i] ?? '?'];
  return l.isEmpty ? (none ?? '') : l.join(', ');
}

/// "Listening as" — whose music this is right now.
String listeningAsLabel(BuildContext context, WidgetRef ref, MxSettings s, List<String> now) => switch (s.listener) {
  MxListener.system => tr(context, 'The whole system', 'Todo el sistema'),
  MxListener.none => tr(context, 'Not credited to anyone', 'Sin atribuir'),
  MxListener.chosen => memberNames(ref, s.chosen, none: tr(context, 'No one chosen', 'Nadie elegido')),
  MxListener.primary => now.isEmpty ? tr(context, 'Primary fronter', 'Frente principal') : memberNames(ref, now),
  _ => now.isEmpty ? tr(context, 'Whoever is fronting', 'Quien esté al frente') : memberNames(ref, now),
};

/// Picks who listening is credited to. Never changes who is fronting.
Future<void> showListeningAsSheet(BuildContext context) => PrismSheet.show<void>(context: context, builder: (_) => const _ListeningAs());

class _ListeningAs extends ConsumerStatefulWidget {
  const _ListeningAs();
  @override
  ConsumerState<_ListeningAs> createState() => _ListeningAsState();
}

class _ListeningAsState extends ConsumerState<_ListeningAs> {
  @override
  Widget build(BuildContext context) {
    final s = ref.watch(mxSettingsProvider);
    final theme = Theme.of(context);
    Widget option(String key, IconData icon, String title, String sub) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: PrismSurface(
        tone: s.listener == key ? PrismSurfaceTone.accent : PrismSurfaceTone.subtle,
        padding: const EdgeInsets.all(12),
        onTap: () => saveMxSettings(ref, {'listener': key}),
        child: Row(
          children: [
            Icon(icon, color: theme.colorScheme.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
                  Text(sub, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            if (s.listener == key) Icon(Icons.check_rounded, color: theme.colorScheme.primary),
          ],
        ),
      ),
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(tr(context, 'Listening as', 'Escuchando como'), style: theme.textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
            tr(context, 'Who your listening is credited to. This never changes who is fronting.', 'A quién se atribuye lo que escuchas. Esto nunca cambia quién está al frente.'),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          option(
            MxListener.fronting,
            Icons.groups_rounded,
            tr(context, 'Whoever is fronting', 'Quien esté al frente'),
            tr(context, 'Co-fronters share the credit.', 'Los co-frentes comparten el crédito.'),
          ),
          option(MxListener.primary, Icons.person_rounded, tr(context, 'Primary fronter', 'Frente principal'), tr(context, 'Only the primary fronter.', 'Solo el frente principal.')),
          option(MxListener.chosen, Icons.how_to_reg_rounded, tr(context, 'Headmates I choose', 'Headmates que yo elija'), tr(context, 'Pick one or more below.', 'Elige uno o más abajo.')),
          if (s.listener == MxListener.chosen)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
              child: HmMemberChips(selected: s.chosen.toSet(), onChanged: (v) => saveMxSettings(ref, {'chosen': v.toList()})),
            ),
          option(
            MxListener.system,
            Icons.blur_on_rounded,
            tr(context, 'The whole system', 'Todo el sistema'),
            tr(context, 'Counted for the system, not anyone in particular.', 'Cuenta para el sistema, no para alguien en concreto.'),
          ),
          option(
            MxListener.none,
            Icons.person_off_rounded,
            tr(context, 'Not credited to anyone', 'Sin atribuir'),
            tr(context, 'Still recorded, without a listener.', 'Se registra igual, sin oyente.'),
          ),
          const SizedBox(height: 8),
          PrismSwitchRow(
            title: tr(context, 'Private listening', 'Escucha privada'),
            subtitle: tr(context, 'Nothing is recorded while this is on.', 'No se registra nada mientras esté activado.'),
            value: s.private,
            onChanged: (v) => saveMxSettings(ref, {'private': v}),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────────── Track menu ─────────────────────────────

Future<void> showMxTrackMenu(BuildContext context, String trackId) => PrismSheet.show<void>(
  context: context,
  builder: (_) => _MxTrackMenu(trackId: trackId),
);

class _MxTrackMenu extends ConsumerWidget {
  const _MxTrackMenu({required this.trackId});
  final String trackId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lib = ref.watch(musicLibraryProvider).value ?? const MusicLibrary();
    final t = lib.track(trackId);
    if (t == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final c = ref.read(musicControllerProvider.notifier);
    final n = ref.read(musicLibraryProvider.notifier);
    Widget item(IconData icon, String label, Future<void> Function() onTap, {bool destructive = false}) => ListTileLike(
      icon: icon,
      label: label,
      destructive: destructive,
      onTap: () {
        Navigator.of(context).pop();
        onTap();
      },
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            child: Row(
              children: [
                TrackArt(track: t, size: 52),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t.title, style: theme.textTheme.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
                      if (t.artist.isNotEmpty) Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 2),
                      SourceMark(t.source, label: true),
                    ],
                  ),
                ),
              ],
            ),
          ),
          item(Icons.info_outline_rounded, tr(context, 'Song page', 'Página de la canción'), () async => showSongPage(context, t.id)),
          if (t.url != null && !t.byAddress)
            item(mxSource(t.source).icon, tr(context, 'Open in ${mxSource(t.source).name}', 'Abrir en ${mxSource(t.source).name}'), () => openMusicLink(context, t.url!)),
          if (t.playable) ...[
            item(Icons.playlist_play_rounded, context.l10n.musPlayNext, () => c.playNext(t.id)),
            item(Icons.queue_music_rounded, context.l10n.musAddToQueue, () => c.addToQueue(t.id)),
          ],
          item(t.favorite ? Icons.favorite_rounded : Icons.favorite_border_rounded, t.favorite ? context.l10n.musUnfavorite : context.l10n.musFavorite, () => n.toggleFavorite(t.id)),
          item(Icons.playlist_add_rounded, context.l10n.musAddToPlaylist, () => showAddToPlaylist(context, t.id)),
          item(Icons.person_pin_rounded, tr(context, 'Add to a headmate’s music', 'Añadir a la música de un headmate'), () => showAddToProfile(context, t.id)),
          item(Icons.send_rounded, tr(context, 'Recommend or dedicate', 'Recomendar o dedicar'), () => showRecommend(context, trackId: t.id)),
          item(Icons.bookmark_add_outlined, tr(context, 'Add a memory', 'Añadir un recuerdo'), () => showMemoryEditor(context, trackId: t.id)),
          item(Icons.edit_rounded, context.l10n.musEditInfo, () => showTrackEditor(context, t.id)),
          item(Icons.delete_outline_rounded, context.l10n.musDeleteTrack, () async {
            final ok = await PrismDialog.confirm(
              context: context,
              title: context.l10n.musDeleteTrackTitle,
              message: context.l10n.musDeleteTrackMessage(t.title),
              confirmLabel: context.l10n.delete,
              cancelLabel: context.l10n.cancel,
              destructive: true,
            );
            if (!ok) return;
            await c.forgetTrack(t.id);
            await n.deleteTrack(t.id);
          }, destructive: true),
        ],
      ),
    );
  }
}

class ListTileLike extends StatelessWidget {
  const ListTileLike({super.key, required this.icon, required this.label, required this.onTap, this.destructive = false, this.subtitle, this.trailing});
  final IconData icon;
  final String label;
  final String? subtitle;
  final VoidCallback onTap;
  final bool destructive;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = destructive ? theme.colorScheme.error : theme.colorScheme.onSurface;
    return Semantics(
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              Icon(icon, color: color, size: 22),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: theme.textTheme.bodyLarge?.copyWith(color: color)),
                    if (subtitle != null) Text(subtitle!, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      ),
    );
  }
}

String mxDay(BuildContext context, DateTime d) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(d.year, d.month, d.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return tr(context, 'Today', 'Hoy');
  if (diff == 1) return tr(context, 'Yesterday', 'Ayer');
  return DateFormat.yMMMEd(context.dateLocale).format(d);
}

String sourceName(String key) => mxSource(key).name;

/// Small header-style chip showing listening-as; opens the picker.
class ListeningAsChip extends ConsumerWidget {
  const ListeningAsChip({super.key, required this.listeners});
  final List<String> listeners;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(mxSettingsProvider);
    return HubPill(
      s.private ? tr(context, 'Private listening', 'Escucha privada') : listeningAsLabel(context, ref, s, listeners),
      icon: s.private ? Icons.visibility_off_rounded : Icons.headphones_rounded,
      onTap: () => showListeningAsSheet(context),
    );
  }
}
