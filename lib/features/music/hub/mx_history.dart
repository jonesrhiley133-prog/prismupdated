import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import 'package:prism_plurality/core/database/database_providers.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/headmates/headmate_tools.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/music/hub/mx_data.dart';
import 'package:prism_plurality/features/music/hub/mx_import_parse.dart';
import 'package:prism_plurality/features/music/hub/mx_people.dart';
import 'package:prism_plurality/features/music/hub/mx_song.dart';
import 'package:prism_plurality/features/music/hub/mx_sources.dart';
import 'package:prism_plurality/features/music/hub/mx_widgets.dart';
import 'package:prism_plurality/features/music/models/music_models.dart';
import 'package:prism_plurality/features/music/services/music_library.dart';
import 'package:prism_plurality/features/music/views/music_widgets.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/share_file.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';

String originLabel(BuildContext c, String o) => switch (o) {
  MxOrigin.played => tr(c, 'Played in Prism', 'Reproducida en Prism'),
  MxOrigin.imported => tr(c, 'Imported', 'Importada'),
  MxOrigin.manual => tr(c, 'Logged by hand', 'Registrada a mano'),
  MxOrigin.external => tr(c, 'Played in another app', 'Reproducida en otra app'),
  _ => tr(c, 'Older Prism play (start time only)', 'Escucha antigua de Prism (solo inicio)'),
};

IconData originIcon(String o) => switch (o) {
  MxOrigin.played => Icons.verified_rounded,
  MxOrigin.imported => Icons.download_rounded,
  MxOrigin.manual => Icons.edit_note_rounded,
  MxOrigin.external => Icons.phone_android_rounded,
  _ => Icons.history_toggle_off_rounded,
};

const mxActivities = <(String, String, String)>[
  ('study', 'Studying', 'Estudiando'),
  ('work', 'Working', 'Trabajando'),
  ('commute', 'Travelling', 'De camino'),
  ('exercise', 'Moving', 'Ejercicio'),
  ('relax', 'Resting', 'Descansando'),
  ('sleep', 'Winding down', 'Antes de dormir'),
  ('create', 'Creating', 'Creando'),
  ('games', 'Gaming', 'Jugando'),
  ('chores', 'Chores', 'Tareas'),
  ('social', 'With people', 'Con gente'),
];

const mxMoods = ['😄', '🙂', '😌', '😐', '😔', '😢', '😠', '😰', '🥰', '🤩'];

class MxHistoryPage extends ConsumerStatefulWidget {
  const MxHistoryPage({super.key});
  @override
  ConsumerState<MxHistoryPage> createState() => _MxHistoryPageState();
}

class _MxHistoryPageState extends ConsumerState<MxHistoryPage> {
  String _view = 'timeline';
  Set<String> _members = {};
  String? _source;
  String? _origin;
  final Set<String> _selected = {};

  bool get _selecting => _selected.isNotEmpty;

  Future<void> _bulkAssign(List<ListenEvent> events) async {
    var who = <String>{};
    final ok = await PrismDialog.show<bool>(
      context: context,
      title: tr(context, 'Credit ${_selected.length} listens to', 'Atribuir ${_selected.length} escuchas a'),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HmMemberChips(selected: who, onChanged: (v) => set(() => who = v)),
            const SizedBox(height: 8),
            Text(tr(context, 'Choose nobody to credit the system as a whole.', 'No elijas a nadie para atribuirlo al sistema.'), style: Theme.of(ctx).textTheme.bodySmall),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: PrismButton(label: tr(context, 'Apply', 'Aplicar'), tone: PrismButtonTone.filled, onPressed: () => Navigator.of(ctx).pop(true)),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final n = ref.read(trackerNotifierProvider.notifier);
    for (final e in events) {
      if (_selected.contains(e.id) && e.record != null) {
        await n.save(e.record!.copyWith(memberId: who.firstOrNull).withFields({'members': who.toList()}));
      }
    }
    setState(_selected.clear);
  }

  Future<void> _bulkDelete() async {
    final ok = await PrismDialog.confirm(
      context: context,
      title: tr(context, 'Delete ${_selected.length} listens?', '¿Eliminar ${_selected.length} escuchas?'),
      message: tr(context, 'They’ll be removed from history and statistics.', 'Se quitarán del historial y de las estadísticas.'),
      confirmLabel: tr(context, 'Delete', 'Eliminar'),
      cancelLabel: tr(context, 'Cancel', 'Cancelar'),
      destructive: true,
    );
    if (!ok) return;
    final n = ref.read(trackerNotifierProvider.notifier);
    for (final id in [..._selected]) {
      if (!id.startsWith('legacy:')) await n.delete(id);
    }
    setState(_selected.clear);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final names = ref.watch(memberNameMapProvider);
    final all = ref.watch(listenEventsProvider);
    final events = [
      for (final e in all)
        if ((_members.isEmpty || e.members.any(_members.contains)) && (_source == null || e.source == _source) && (_origin == null || e.origin == _origin)) e,
    ];
    final sources = {for (final e in all) e.source};
    final lib = ref.watch(musicLibraryProvider).value ?? const MusicLibrary();
    final timeFmt = DateFormat.jm(context.dateLocale);

    // Group rows by the chosen view.
    String groupOf(ListenEvent e) => switch (_view) {
      'headmate' => e.members.isEmpty ? tr(context, 'System / nobody in particular', 'Sistema / nadie en concreto') : e.members.map((m) => names[m] ?? '?').join(' + '),
      'artist' => e.artist.isEmpty ? tr(context, 'Unknown artist', 'Artista desconocido') : splitArtists(e.artist).first,
      'source' => sourceName(e.source),
      'session' => e.sessionId == null ? tr(context, 'Not in a session', 'Fuera de una sesión') : (ref.read(musicSessionsProvider).where((s) => s.id == e.sessionId).firstOrNull?.title ?? '?'),
      'month' => DateFormat.yMMMM(context.dateLocale).format(e.start),
      _ => mxDay(context, e.start),
    };
    final groups = <String, List<ListenEvent>>{};
    for (final e in events) {
      groups.putIfAbsent(groupOf(e), () => []).add(e);
    }
    final keys = groups.keys.toList();
    if (_view == 'headmate' || _view == 'artist' || _view == 'source') {
      keys.sort((a, b) => groups[b]!.length.compareTo(groups[a]!.length));
    }
    final rows = <Object>[];
    for (final k in keys) {
      rows.add(k);
      rows.addAll(groups[k]!.take(_view == 'timeline' || _view == 'month' ? 100000 : 200));
    }

    final header = <Widget>[
      if (_selecting)
        HubCard(
          child: Row(
            children: [
              Expanded(child: Text(tr(context, '${_selected.length} selected', '${_selected.length} seleccionadas'), style: theme.textTheme.titleSmall)),
              PrismButton(label: tr(context, 'Credit to…', 'Atribuir a…'), onPressed: () => _bulkAssign(events)),
              const SizedBox(width: 6),
              IconButton(tooltip: tr(context, 'Delete', 'Eliminar'), icon: const Icon(Icons.delete_outline_rounded), onPressed: _bulkDelete),
              IconButton(tooltip: tr(context, 'Cancel', 'Cancelar'), icon: const Icon(Icons.close_rounded), onPressed: () => setState(_selected.clear)),
            ],
          ),
        )
      else
        Row(
          children: [
            Expanded(
              child: PrismButton(
                label: tr(context, 'Log a listen', 'Registrar escucha'),
                icon: Icons.add_rounded,
                tone: PrismButtonTone.filled,
                expanded: true,
                onPressed: () => showListenEditor(context),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: PrismButton(label: tr(context, 'Import', 'Importar'), icon: Icons.download_rounded, expanded: true, onPressed: () => showMusicImport(context)),
            ),
            const SizedBox(width: 4),
            IconButton(tooltip: tr(context, 'Export history', 'Exportar historial'), icon: const Icon(Icons.ios_share_rounded), onPressed: () => exportListenHistory(context, ref, events)),
          ],
        ),
      const SizedBox(height: 10),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final (k, en, es) in const [
              ('timeline', 'Day by day', 'Por días'),
              ('month', 'By month', 'Por mes'),
              ('headmate', 'By headmate', 'Por headmate'),
              ('artist', 'By artist', 'Por artista'),
              ('source', 'By source', 'Por origen'),
              ('session', 'By session', 'Por sesión'),
            ])
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: PrismChip(label: tr(context, en, es), selected: _view == k, onTap: () => setState(() => _view = k)),
              ),
          ],
        ),
      ),
      const SizedBox(height: 6),
      HmMemberChips(selected: _members, onChanged: (v) => setState(() => _members = v)),
      const SizedBox(height: 6),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final s in sources)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: PrismChip(label: sourceName(s), selected: _source == s, onTap: () => setState(() => _source = _source == s ? null : s)),
              ),
            for (final o in const [MxOrigin.played, MxOrigin.external, MxOrigin.imported, MxOrigin.manual, MxOrigin.legacy])
              if (all.any((e) => e.origin == o))
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: PrismChip(label: originLabel(context, o), selected: _origin == o, onTap: () => setState(() => _origin = _origin == o ? null : o)),
                ),
          ],
        ),
      ),
      const SizedBox(height: 8),
      if (events.isEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 32),
          child: Column(
            children: [
              Icon(Icons.history_rounded, size: 40, color: cs.onSurfaceVariant),
              const SizedBox(height: 8),
              Text(tr(context, 'Nothing here yet', 'Aún no hay nada'), style: theme.textTheme.titleMedium),
              Text(
                tr(
                  context,
                  'Songs you play in Prism appear here once you’ve listened past the minimum. You can also import history from other apps.',
                  'Las canciones que escuchas en Prism aparecen aquí al pasar el mínimo. También puedes importar historial de otras apps.',
                ),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
    ];

    return ListView.builder(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 120 + NavBarInset.of(context)),
      itemCount: header.length + rows.length,
      itemBuilder: (context, i) {
        if (i < header.length) return header[i];
        final r = rows[i - header.length];
        if (r is String) {
          final g = groups[r]!;
          final ms = g.fold<int>(0, (a, e) => a + e.effectiveMs);
          return Padding(
            padding: const EdgeInsets.only(top: 14, bottom: 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(r, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                ),
                Text('${g.length} · ${formatListenTime(ms)}', style: theme.textTheme.labelSmall),
              ],
            ),
          );
        }
        final e = r as ListenEvent;
        final t = lib.track(e.trackId);
        final selected = _selected.contains(e.id);
        final sub = [
          if (e.artist.isNotEmpty) e.artist,
          _view == 'timeline' ? timeFmt.format(e.start) : DateFormat.MMMd(context.dateLocale).add_jm().format(e.start),
          if (e.listenedMs > 0) formatTrackTime(Duration(milliseconds: e.listenedMs)),
          if (e.skipped) tr(context, 'skipped', 'saltada'),
          if (e.members.isNotEmpty && _view != 'headmate') e.members.map((m) => names[m] ?? '?').join(', '),
        ].join(' · ');
        return InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _selecting ? setState(() => selected ? _selected.remove(e.id) : _selected.add(e.id)) : showListenEditor(context, event: e),
          onLongPress: e.record == null ? null : () => setState(() => _selected.add(e.id)),
          child: Container(
            decoration: selected ? BoxDecoration(color: cs.primary.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)) : null,
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
            child: Row(
              children: [
                if (t != null) TrackArt(track: t, size: 40) else HubIconBadge(mxSource(e.source).icon, size: 40, color: mxSource(e.source).color),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(e.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyLarge),
                      Text(
                        sub,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                if (e.mood != null) Text(e.mood!),
                const SizedBox(width: 4),
                Tooltip(
                  message: originLabel(context, e.origin),
                  child: Icon(originIcon(e.origin), size: 16, color: cs.onSurfaceVariant),
                ),
                const SizedBox(width: 4),
                SourceMark(e.source),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ───────────────────────────── Listen editor ─────────────────────────────

Future<void> showListenEditor(BuildContext context, {ListenEvent? event}) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (_, scroll) => _ListenEditor(scroll: scroll, event: event),
);

class _ListenEditor extends ConsumerStatefulWidget {
  const _ListenEditor({required this.scroll, this.event});
  final ScrollController scroll;
  final ListenEvent? event;
  @override
  ConsumerState<_ListenEditor> createState() => _ListenEditorState();
}

class _ListenEditorState extends ConsumerState<_ListenEditor> {
  ListenEvent? get _e => widget.event;
  bool get _legacy => _e != null && _e!.record == null;
  late String? _track = _e?.trackId;
  late final _title = TextEditingController(text: _e?.title ?? '');
  late final _artist = TextEditingController(text: _e?.artist ?? '');
  late final _note = TextEditingController(text: _e?.note ?? '');
  late final _minutes = TextEditingController(text: _e == null ? '' : '${(_e!.effectiveMs / 60000).round()}');
  late DateTime _at = _e?.start ?? DateTime.now();
  late Set<String> _members = {...?_e?.members};
  late String? _mood = _e?.mood;
  late String? _activity = _e?.activity;
  late String _source = _e?.source ?? 'local';

  @override
  void initState() {
    super.initState();
    if (_e == null) _members = {for (final s in ref.read(activeSessionsProvider).value ?? const []) ?s.memberId};
  }

  @override
  void dispose() {
    _title.dispose();
    _artist.dispose();
    _note.dispose();
    _minutes.dispose();
    super.dispose();
  }

  bool get _canSave => !_legacy && (_track != null || _title.text.trim().isNotEmpty);

  Future<void> _save() async {
    final lib = ref.read(musicLibraryProvider).value ?? const MusicLibrary();
    final t = lib.track(_track);
    final mins = int.tryParse(_minutes.text.trim());
    final ms = mins == null ? 0 : mins * 60000;
    final n = ref.read(trackerNotifierProvider.notifier);
    final title = t?.title ?? _title.text.trim();
    final e = _e;
    if (e == null) {
      await n.create(
        kind: MxKind.listen,
        title: title,
        body: _note.text.trim(),
        occurredAt: _at,
        endedAt: ms > 0 ? _at.add(Duration(milliseconds: ms)) : null,
        memberId: _members.firstOrNull,
        fields: {
          ...listenFields(
            trackId: t?.id,
            artist: t?.artist ?? _artist.text.trim(),
            album: t?.album ?? '',
            source: t?.source ?? _source,
            listenedMs: ms,
            durationMs: t?.durationMs ?? 0,
            skipped: false,
            members: _members.toList(),
            origin: MxOrigin.manual,
          ),
          'mood': _mood,
          'activity': _activity,
        },
      );
    } else {
      await n.save(
        e.record!.copyWith(title: title, body: _note.text.trim(), occurredAt: _at, memberId: _members.firstOrNull).withFields({
          'members': _members.toList(),
          'mood': _mood,
          'activity': _activity,
          'artist': t?.artist ?? _artist.text.trim(),
          if (e.origin != MxOrigin.played) 'ms': ms > 0 ? ms : null,
        }),
      );
    }
    if (mounted) Navigator.of(context).pop();
  }

  /// Splits a listen in two at the middle, e.g. when fronting changed
  /// partway through; the second half can then be credited to someone else.
  Future<void> _split() async {
    final e = _e!;
    final half = e.effectiveMs ~/ 2;
    final n = ref.read(trackerNotifierProvider.notifier);
    await n.save(e.record!.copyWith(endedAt: e.start.add(Duration(milliseconds: half))).withFields({'ms': e.listenedMs > 0 ? half : null}));
    await n.create(
      kind: MxKind.listen,
      title: e.title,
      occurredAt: e.start.add(Duration(milliseconds: half)),
      endedAt: e.end,
      memberId: e.members.firstOrNull,
      fields: {...e.record!.fields, 'ms': e.listenedMs > 0 ? e.listenedMs - half : null},
    );
    if (mounted) {
      Navigator.of(context).pop();
      PrismToast.success(context, message: tr(context, 'Split in two. Tap either half to change who it’s credited to.', 'Dividida en dos. Toca cualquier mitad para cambiar a quién se atribuye.'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lib = ref.watch(musicLibraryProvider).value ?? const MusicLibrary();
    final t = lib.track(_track);
    final df = DateFormat.yMMMEd(context.dateLocale).add_jm();
    final e = _e;
    return ListView(
      controller: widget.scroll,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
      children: [
        HmSheetBar(title: e == null ? tr(context, 'Log a listen', 'Registrar escucha') : tr(context, 'Listen', 'Escucha'), canSave: _canSave, onSave: _save),
        if (e != null)
          HubInset(
            child: Row(
              children: [
                Icon(originIcon(e.origin), size: 18, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    [
                      originLabel(context, e.origin),
                      if (e.listenedMs > 0) tr(context, '${formatTrackTime(Duration(milliseconds: e.listenedMs))} heard', '${formatTrackTime(Duration(milliseconds: e.listenedMs))} escuchado'),
                      if (e.completion != null) '${(e.completion! * 100).round()}%',
                      if (e.estimated) tr(context, 'length estimated', 'duración estimada'),
                    ].join(' · '),
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        if (_legacy)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(tr(context, 'Plays from before listening records began can’t be edited.', 'Las escuchas de antes de los registros no se pueden editar.'), style: theme.textTheme.bodySmall),
          ),
        HmLabel(tr(context, 'Song', 'Canción')),
        if (t != null) MxTrackRow(track: t, trailing: const SizedBox.shrink(), onTap: () => showSongPage(context, t.id)),
        if (t == null) ...[
          PrismTextField(controller: _title, hintText: tr(context, 'Song title', 'Título'), onChanged: (_) => setState(() {})),
          const SizedBox(height: 8),
          PrismTextField(controller: _artist, hintText: tr(context, 'Artist', 'Artista')),
        ],
        if (e == null) ...[
          const SizedBox(height: 8),
          HubDashedButton(
            label: tr(context, 'Pick from library', 'Elegir de la biblioteca'),
            icon: Icons.library_music_rounded,
            onTap: () async {
              final id = await pickTrack(context);
              if (id != null) setState(() => _track = id);
            },
          ),
          if (t == null) ...[
            HmLabel(tr(context, 'Where', 'Dónde')),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final s in mxSources)
                  if (s.caps.links || s.caps.playsInPrism) PrismChip(label: s.name, selected: _source == s.key, onTap: () => setState(() => _source = s.key)),
              ],
            ),
          ],
        ],
        HmLabel(tr(context, 'When', 'Cuándo')),
        PrismSurface(
          padding: const EdgeInsets.all(12),
          onTap: _legacy
              ? null
              : () async {
                  final d = await showPrismDatePicker(context: context, initialDate: _at, firstDate: DateTime(2000), lastDate: DateTime.now());
                  if (d == null || !context.mounted) return;
                  final tm = await showPrismTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_at));
                  setState(() => _at = DateTime(d.year, d.month, d.day, tm?.hour ?? _at.hour, tm?.minute ?? _at.minute));
                },
          child: Row(children: [const Icon(Icons.schedule_rounded, size: 18), const SizedBox(width: 10), Text(df.format(_at))]),
        ),
        if (e == null || e.origin != MxOrigin.played) ...[
          HmLabel(tr(context, 'Minutes listened', 'Minutos escuchados')),
          PrismTextField(controller: _minutes, keyboardType: TextInputType.number, hintText: '3'),
        ],
        HmLabel(tr(context, 'Credited to (none = the system)', 'Atribuida a (nadie = el sistema)')),
        HmMemberChips(selected: _members, onChanged: (v) => setState(() => _members = v)),
        HmLabel(tr(context, 'Doing', 'Haciendo')),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [for (final (k, en, es) in mxActivities) PrismChip(label: tr(context, en, es), selected: _activity == k, onTap: () => setState(() => _activity = _activity == k ? null : k))],
        ),
        HmLabel(tr(context, 'Mood (yours to say, never guessed)', 'Ánimo (tú lo dices, nunca se adivina)')),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [for (final m in mxMoods) PrismChip(label: m, selected: _mood == m, onTap: () => setState(() => _mood = _mood == m ? null : m))],
        ),
        HmLabel(tr(context, 'Note', 'Nota')),
        PrismTextField(controller: _note, maxLines: 4, minLines: 2),
        if (e != null && !_legacy) ...[
          const SizedBox(height: 16),
          PrismButton(label: tr(context, 'Split in two', 'Dividir en dos'), expanded: true, onPressed: _split),
          const SizedBox(height: 8),
          PrismButton(
            label: tr(context, 'Delete this listen', 'Eliminar esta escucha'),
            tone: PrismButtonTone.destructive,
            expanded: true,
            onPressed: () async {
              await ref.read(trackerNotifierProvider.notifier).delete(e.id);
              if (context.mounted) Navigator.of(context).pop();
            },
          ),
        ],
      ],
    );
  }
}

// ───────────────────────────── Export ─────────────────────────────

Future<void> exportListenHistory(BuildContext context, WidgetRef ref, List<ListenEvent> events) async {
  final names = ref.read(memberNameMapProvider);
  final choice = await PrismDialog.show<String>(
    context: context,
    title: tr(context, 'Export listening history', 'Exportar historial'),
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr(
            context,
            '${events.length} listens (the current filters apply). Headmate names are included only if you choose so.',
            '${events.length} escuchas (se aplican los filtros actuales). Los nombres de headmates solo se incluyen si lo eliges.',
          ),
        ),
        const SizedBox(height: 12),
        PrismButton(label: 'CSV', expanded: true, onPressed: () => Navigator.of(ctx).pop('csv')),
        const SizedBox(height: 6),
        PrismButton(label: tr(context, 'CSV with headmate names', 'CSV con nombres de headmates'), expanded: true, onPressed: () => Navigator.of(ctx).pop('csvNames')),
        const SizedBox(height: 6),
        PrismButton(label: 'JSON', expanded: true, onPressed: () => Navigator.of(ctx).pop('json')),
      ],
    ),
  );
  if (choice == null || !context.mounted) return;
  String q(String s) => '"${s.replaceAll('"', '""')}"';
  if (choice == 'json') {
    final out = [
      for (final e in events)
        {
          'title': e.title,
          'artist': e.artist,
          'album': e.album,
          'start': e.start.toUtc().toIso8601String(),
          'end': e.end?.toUtc().toIso8601String(),
          'ms_listened': e.listenedMs,
          'duration_ms': e.durationMs,
          'skipped': e.skipped,
          'source': e.source,
          'origin': e.origin,
        },
    ];
    await shareTextFile(context, 'prism-listening.json', const JsonEncoder.withIndent('  ').convert(out));
    return;
  }
  final b = StringBuffer('title,artist,album,start,ms_listened,duration_ms,skipped,source,origin${choice == 'csvNames' ? ',listeners' : ''}\n');
  for (final e in events) {
    b.writeln(
      [
        q(e.title),
        q(e.artist),
        q(e.album),
        e.start.toUtc().toIso8601String(),
        e.listenedMs,
        e.durationMs,
        e.skipped,
        e.source,
        e.origin,
        if (choice == 'csvNames') q(e.members.map((m) => names[m] ?? '?').join('; ')),
      ].join(','),
    );
  }
  await shareTextFile(context, 'prism-listening.csv', b.toString());
}

// ───────────────────────────── Import ─────────────────────────────

Future<void> showMusicImport(BuildContext context) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (_, scroll) => _ImportSheet(scroll: scroll),
);

class _ImportSheet extends ConsumerStatefulWidget {
  const _ImportSheet({required this.scroll});
  final ScrollController scroll;
  @override
  ConsumerState<_ImportSheet> createState() => _ImportSheetState();
}

class _ImportSheetState extends ConsumerState<_ImportSheet> {
  final _lbUser = TextEditingController();
  ImportParse? _parsed;
  List<ImportedListen> _fresh = const [];
  String _credit = 'none';
  Set<String> _members = {};
  bool _addToLibrary = false;
  bool _busy = false;
  bool _videos = false;
  String _status = '';
  int _done = 0;
  final List<(String, String)> _files = [];

  @override
  void dispose() {
    _lbUser.dispose();
    super.dispose();
  }

  void _take(ImportParse p) {
    final existing = ref.read(listenEventsProvider);
    final fresh = dedupeListens<ImportedListen>(p.listens, existing, keyOf: (i) => trackKey(i.title, i.artist), startOf: (i) => i.start);
    setState(() {
      _parsed = p;
      _fresh = fresh;
      _status = '';
    });
  }

  Future<void> _pick() async {
    if (kIsWeb) return;
    FilePickerResult? r;
    try {
      r = await FilePicker.pickFiles(allowMultiple: true, type: FileType.any);
    } catch (_) {}
    if (r == null) return;
    setState(() {
      _busy = true;
      _status = tr(context, 'Reading…', 'Leyendo…');
    });
    _files.clear();
    for (final f in r.files) {
      if (f.path == null) continue;
      try {
        _files.add((f.name, await File(f.path!).readAsString()));
      } catch (_) {}
    }
    _reparse();
    setState(() => _busy = false);
  }

  void _reparse() {
    final listens = <ImportedListen>[];
    ImportedPlaylist? playlist;
    var skipped = 0;
    var format = '';
    for (final (name, text) in _files) {
      final p = parseMusicImport(name, text, includeVideos: _videos);
      listens.addAll(p.listens);
      skipped += p.skipped;
      playlist ??= p.playlist;
      if (p.format.isNotEmpty) format = p.format;
    }
    if (listens.isEmpty && playlist == null && mounted) {
      setState(
        () => _status = tr(
          context,
          'Prism didn’t recognise that file. Supported: Spotify history (JSON), Google Takeout watch-history.json, Last.fm CSV, ListenBrainz export, CSV with title/artist/date columns, M3U and PLS playlists.',
          'Prism no reconoció ese archivo. Compatibles: historial de Spotify (JSON), watch-history.json de Google Takeout, CSV de Last.fm, exportación de ListenBrainz, CSV con columnas título/artista/fecha, listas M3U y PLS.',
        ),
      );
      return;
    }
    _take(ImportParse(format: format, listens: listens, playlist: playlist, skipped: skipped));
  }

  Future<void> _fetchLb() async {
    final u = _lbUser.text.trim();
    if (u.isEmpty) return;
    setState(() {
      _busy = true;
      _status = tr(context, 'Fetching listens for $u…', 'Trayendo escuchas de $u…');
    });
    try {
      _take(await fetchListenBrainz(u));
    } catch (_) {
      if (mounted)
        setState(() => _status = tr(context, 'Couldn’t reach ListenBrainz or that user has no public listens.', 'No se pudo conectar con ListenBrainz o ese usuario no tiene escuchas públicas.'));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _import() async {
    final p = _parsed;
    if (p == null) return;
    setState(() {
      _busy = true;
      _done = 0;
    });
    final n = ref.read(trackerNotifierProvider.notifier);
    final libN = ref.read(musicLibraryProvider.notifier);
    if (p.playlist != null && p.playlist!.items.isNotEmpty) {
      final lib = ref.read(musicLibraryProvider).value ?? const MusicLibrary();
      final byKey = {for (final t in lib.tracks) trackKey(t.title, t.artist): t.id};
      final missing = <String>[];
      final items = [
        for (final it in p.playlist!.items)
          if (it.source != 'local' || byKey.containsKey(trackKey(it.title, it.artist)))
            it
          else
            () {
              missing.add(it.artist.isEmpty ? it.title : '${it.artist} - ${it.title}');
              return null;
            }(),
      ].nonNulls.toList();
      final ids = await libN.matchOrAdd(items);
      await libN.createPlaylist(p.playlist!.name, trackIds: ids);
      if (mounted) {
        Navigator.of(context).pop();
        PrismToast.success(
          context,
          message: missing.isEmpty
              ? tr(context, 'Playlist “${p.playlist!.name}” added (${ids.length} songs).', 'Lista «${p.playlist!.name}» añadida (${ids.length} canciones).')
              : tr(
                  context,
                  'Playlist added with ${ids.length} songs. ${missing.length} local files weren’t in your library.',
                  'Lista añadida con ${ids.length} canciones. ${missing.length} archivos locales no estaban en tu biblioteca.',
                ),
        );
      }
      return;
    }
    List<dynamic> sessions = const [];
    if (_credit == 'front' && _fresh.isNotEmpty) {
      final starts = _fresh.map((e) => e.start).reduce((a, b) => a.isBefore(b) ? a : b);
      final ends = _fresh.map((e) => e.start).reduce((a, b) => a.isAfter(b) ? a : b);
      sessions = await ref.read(frontingSessionRepositoryProvider).getSessionsBetween(starts.subtract(const Duration(days: 1)), ends.add(const Duration(days: 1)));
    }
    if (_addToLibrary) {
      await libN.matchOrAdd([
        for (final e in {for (final e in _fresh) trackKey(e.title, e.artist): e}.values) (title: e.title, artist: e.artist, album: e.album, source: e.source, url: e.url),
      ]);
    }
    final lib = ref.read(musicLibraryProvider).value ?? const MusicLibrary();
    final byKey = {for (final t in lib.tracks) trackKey(t.title, t.artist): t.id};
    for (final e in _fresh) {
      final members = switch (_credit) {
        'members' => _members.toList(),
        'front' => frontersAt([...sessions.cast()], e.start),
        _ => <String>[],
      };
      await n.create(
        kind: MxKind.listen,
        title: e.title,
        occurredAt: e.start,
        endedAt: e.ms > 0 ? e.start.add(Duration(milliseconds: e.ms)) : null,
        memberId: members.firstOrNull,
        fields: {
          ...listenFields(
            trackId: byKey[trackKey(e.title, e.artist)],
            artist: e.artist,
            album: e.album,
            source: e.source,
            listenedMs: e.ms,
            durationMs: e.durationMs,
            skipped: false,
            members: members,
            origin: MxOrigin.imported,
          ),
          'via': p.format,
          'recordedBy': '',
        },
      );
      _done++;
      if (_done % 50 == 0 && mounted) setState(() {});
    }
    if (mounted) {
      Navigator.of(context).pop();
      PrismToast.success(context, message: tr(context, 'Imported ${_fresh.length} listens.', 'Importadas ${_fresh.length} escuchas.'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = _parsed;
    final df = DateFormat.yMMMd(context.dateLocale);
    final noArtist = _fresh.where((e) => e.artist.isEmpty).length;
    final dupes = (p?.listens.length ?? 0) - _fresh.length;
    DateTime? first, last;
    for (final e in _fresh) {
      if (first == null || e.start.isBefore(first)) first = e.start;
      if (last == null || e.start.isAfter(last)) last = e.start;
    }
    return ListView(
      controller: widget.scroll,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
      children: [
        PrismSheetTopBar(title: tr(context, 'Import music', 'Importar música')),
        Text(
          tr(
            context,
            'Bring in listening history or playlists. Nothing about your system is sent anywhere; files are read on this device.',
            'Trae historial o listas. No se envía nada sobre tu sistema; los archivos se leen en este dispositivo.',
          ),
          style: theme.textTheme.bodySmall,
        ),
        HmLabel(tr(context, 'From a file', 'Desde un archivo')),
        for (final (en, es) in const [
          (
            'Spotify: Account › Privacy › Download your data (“Extended streaming history” has the most detail)',
            'Spotify: Cuenta › Privacidad › Descargar tus datos («Historial de reproducción ampliado» es el más detallado)',
          ),
          ('YouTube Music: Google Takeout › YouTube › history › watch-history.json (choose JSON)', 'YouTube Music: Google Takeout › YouTube › historial › watch-history.json (elige JSON)'),
          ('Last.fm: a CSV export of your scrobbles', 'Last.fm: una exportación CSV de tus scrobbles'),
          ('ListenBrainz: Settings › Export listens', 'ListenBrainz: Ajustes › Exportar escuchas'),
          ('Playlists: M3U, M3U8 or PLS', 'Listas: M3U, M3U8 o PLS'),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text('• ${tr(context, en, es)}', style: theme.textTheme.bodySmall),
          ),
        const SizedBox(height: 8),
        PrismButton(label: tr(context, 'Choose files', 'Elegir archivos'), icon: Icons.upload_file_rounded, expanded: true, enabled: !_busy, onPressed: _pick),
        if (_files.isNotEmpty && p?.format == 'takeout') ...[
          const SizedBox(height: 4),
          PrismSwitchRow(
            title: tr(context, 'Include regular YouTube videos', 'Incluir vídeos normales de YouTube'),
            subtitle: tr(context, 'Off: only YouTube Music.', 'Desactivado: solo YouTube Music.'),
            value: _videos,
            onChanged: (v) {
              setState(() => _videos = v);
              _reparse();
            },
          ),
        ],
        HmLabel(tr(context, 'From ListenBrainz', 'Desde ListenBrainz')),
        Row(
          children: [
            Expanded(
              child: PrismTextField(controller: _lbUser, hintText: tr(context, 'Username', 'Usuario'), onSubmitted: (_) => _fetchLb()),
            ),
            const SizedBox(width: 8),
            PrismButton(label: tr(context, 'Fetch', 'Traer'), enabled: !_busy, onPressed: _fetchLb),
          ],
        ),
        if (_status.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(_status, style: theme.textTheme.bodySmall),
          ),
        if (p != null && p.playlist != null) ...[
          HmLabel(tr(context, 'Preview', 'Vista previa')),
          HubCard(
            title: p.playlist!.name,
            icon: Icons.queue_music_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr(context, '${p.playlist!.items.length} songs', '${p.playlist!.items.length} canciones')),
                for (final it in p.playlist!.items.take(8))
                  Text('• ${it.artist.isEmpty ? it.title : '${it.artist} – ${it.title}'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        ] else if (p != null) ...[
          HmLabel(tr(context, 'Preview', 'Vista previa')),
          HubCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr(context, '${_fresh.length} new listens', '${_fresh.length} escuchas nuevas'), style: theme.textTheme.titleMedium),
                if (first != null) Text('${df.format(first)} – ${df.format(last!)}', style: theme.textTheme.bodySmall),
                if (dupes > 0) Text(tr(context, '$dupes already in your history (left out)', '$dupes ya están en tu historial (omitidas)'), style: theme.textTheme.bodySmall),
                if (p.skipped > 0) Text(tr(context, '${p.skipped} entries that aren’t songs (left out)', '${p.skipped} entradas que no son canciones (omitidas)'), style: theme.textTheme.bodySmall),
                if (noArtist > 0) Text(tr(context, '$noArtist without an artist', '$noArtist sin artista'), style: theme.textTheme.bodySmall),
                const SizedBox(height: 6),
                for (final e in _fresh.take(5)) Text('• ${e.title}${e.artist.isEmpty ? '' : ' · ${e.artist}'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          HmLabel(tr(context, 'Credit these to', 'Atribuir a')),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              PrismChip(label: tr(context, 'The system / nobody', 'El sistema / nadie'), selected: _credit == 'none', onTap: () => setState(() => _credit = 'none')),
              PrismChip(label: tr(context, 'Who was fronting then', 'Quien estaba al frente'), selected: _credit == 'front', onTap: () => setState(() => _credit = 'front')),
              PrismChip(label: tr(context, 'Headmates I choose', 'Headmates que elija'), selected: _credit == 'members', onTap: () => setState(() => _credit = 'members')),
            ],
          ),
          if (_credit == 'front')
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                tr(
                  context,
                  'Matched against your fronting history. Listens with no recorded front stay uncredited, and you can change any of them later.',
                  'Se cruza con tu historial de frente. Las escuchas sin frente registrado quedan sin atribuir, y puedes cambiarlas luego.',
                ),
                style: theme.textTheme.bodySmall,
              ),
            ),
          if (_credit == 'members')
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: HmMemberChips(selected: _members, onChanged: (v) => setState(() => _members = v)),
            ),
          const SizedBox(height: 8),
          PrismSwitchRow(
            title: tr(context, 'Also add the songs to my library', 'Añadir también las canciones a mi biblioteca'),
            subtitle: tr(context, 'As links to their service, without duplicates.', 'Como enlaces a su servicio, sin duplicados.'),
            value: _addToLibrary,
            onChanged: (v) => setState(() => _addToLibrary = v),
          ),
        ],
        if (p != null && !p.empty) ...[
          const SizedBox(height: 16),
          PrismButton(
            label: _busy ? tr(context, 'Importing… $_done', 'Importando… $_done') : tr(context, 'Import', 'Importar'),
            tone: PrismButtonTone.filled,
            expanded: true,
            enabled: !_busy && (p.playlist != null || _fresh.isNotEmpty) && (_credit != 'members' || _members.isNotEmpty),
            onPressed: _import,
          ),
        ],
      ],
    );
  }
}
