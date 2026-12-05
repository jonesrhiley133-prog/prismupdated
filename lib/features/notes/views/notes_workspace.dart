import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/fronting_roles/roles_data.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/members/providers/notes_providers.dart';
import 'package:prism_plurality/features/members/widgets/note_sheet.dart';
import 'package:prism_plurality/features/notes/hub/notes_data.dart';
import 'package:prism_plurality/features/notes/hub/notes_templates.dart';
import 'package:prism_plurality/features/notes/providers/pending_note_selection_provider.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/utils/prism_image_picker.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_markdown_text.dart';

part 'notes_library.dart';
part 'notes_note_page.dart';

/// Where the workspace is looking.
abstract final class NotePlace {
  static const home = 'home';
  static const all = 'all';
  static const pinned = 'pinned';
  static const favorites = 'favorites';
  static const recent = 'recent';
  static const folders = 'folders';
  static const notebooks = 'notebooks';
  static const shared = 'shared';
  static const personal = 'personal';
  static const reminders = 'reminders';
  static const templates = 'templates';
  static const archive = 'archive';
  static const trash = 'trash';
  static const tags = 'tags';
  static const map = 'map';

  static const nav = [all, pinned, favorites, recent, folders, notebooks, shared, personal, reminders, templates, archive, trash];
  static String folder(String id) => 'folder:$id';
  static String notebook(String id) => 'notebook:$id';
  static String tag(String t) => 'tag:$t';
}

String notePlaceLabel(BuildContext context, String place) => switch (place) {
  NotePlace.home => tr(context, 'Overview', 'Resumen'),
  NotePlace.all => tr(context, 'All notes', 'Todas las notas'),
  NotePlace.pinned => tr(context, 'Pinned', 'Fijadas'),
  NotePlace.favorites => tr(context, 'Favorites', 'Favoritas'),
  NotePlace.recent => tr(context, 'Recent', 'Recientes'),
  NotePlace.folders => tr(context, 'Folders', 'Carpetas'),
  NotePlace.notebooks => tr(context, 'Notebooks', 'Cuadernos'),
  NotePlace.shared => tr(context, 'Shared', 'Compartidas'),
  NotePlace.personal => tr(context, 'Personal', 'Personales'),
  NotePlace.reminders => tr(context, 'Reminders', 'Recordatorios'),
  NotePlace.templates => tr(context, 'Templates', 'Plantillas'),
  NotePlace.archive => tr(context, 'Archive', 'Archivo'),
  NotePlace.trash => tr(context, 'Trash', 'Papelera'),
  NotePlace.tags => tr(context, 'Tags', 'Etiquetas'),
  NotePlace.map => tr(context, 'Note map', 'Mapa de notas'),
  _ => place,
};

IconData notePlaceIcon(String place) => switch (place) {
  NotePlace.home => PhosphorIcons.house(),
  NotePlace.all => PhosphorIcons.notepad(),
  NotePlace.pinned => PhosphorIcons.pushPin(),
  NotePlace.favorites => PhosphorIcons.star(),
  NotePlace.recent => PhosphorIcons.clockCounterClockwise(),
  NotePlace.folders => PhosphorIcons.folder(),
  NotePlace.notebooks => PhosphorIcons.notebook(),
  NotePlace.shared => PhosphorIcons.usersThree(),
  NotePlace.personal => PhosphorIcons.user(),
  NotePlace.reminders => PhosphorIcons.bell(),
  NotePlace.templates => PhosphorIcons.copy(),
  NotePlace.archive => PhosphorIcons.archive(),
  NotePlace.trash => PhosphorIcons.trash(),
  NotePlace.tags => PhosphorIcons.tag(),
  NotePlace.map => PhosphorIcons.graph(),
  _ => PhosphorIcons.folder(),
};

/// The Notes workspace.
class NotesWorkspaceScreen extends ConsumerStatefulWidget {
  const NotesWorkspaceScreen({super.key, this.showBackButton = false, this.initialPlace});
  final bool showBackButton;
  final String? initialPlace;

  @override
  ConsumerState<NotesWorkspaceScreen> createState() => _NotesWorkspaceState();
}

class _NotesWorkspaceState extends ConsumerState<NotesWorkspaceScreen> {
  late String _place = widget.initialPlace ?? NotePlace.home;
  final _search = TextEditingController();
  String _query = '';
  Timer? _debounce;
  int _limit = 60;
  String? _personalMember;
  final _selected = <String>{};

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _set(VoidCallback f) {
    if (mounted) setState(f);
  }

  void _go(String place) => _set(() {
    _place = place;
    _limit = 60;
    _selected.clear();
  });

  void _onSearch(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () => _set(() {
      _query = v.trim();
      _limit = 60;
    }));
  }

  @override
  Widget build(BuildContext context) {
    // Another screen asked for a note to be opened here.
    final pending = ref.watch(pendingNoteSelectionProvider);
    if (pending != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref.read(pendingNoteSelectionProvider.notifier).clear();
        openNotePage(context, pending);
      });
    }
    final all = ref.watch(noteViewsProvider);
    final folders = ref.watch(noteFoldersProvider);
    final wide = MediaQuery.sizeOf(context).width >= 1000;
    final content = _content(context, all, folders);
    final header = HubHeader(
      title: tr(context, 'Notes', 'Notas'),
      subtitle: tr(context, 'Ideas • Plans • Thoughts • Lists', 'Ideas • Planes • Pensamientos • Listas'),
      onBack: widget.showBackButton ? () => Navigator.of(context).maybePop() : null,
      actions: [
        HubRoundButton(
          icon: PhosphorIcons.checkSquare(),
          tooltip: tr(context, 'Checklists', 'Listas de tareas'),
          onTap: () {
            _go(NotePlace.all);
            ref.read(noteActionsProvider).rememberLayout(NotePlace.all, NoteLayout.checklist);
          },
        ),
        HubRoundButton(
          icon: PhosphorIcons.dotsThreeOutline(),
          tooltip: tr(context, 'More', 'Más'),
          onTap: () => _moreMenu(context, all),
        ),
      ],
    );

    final body = CustomScrollView(
      slivers: [
        SliverToBoxAdapter(child: header),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          sliver: SliverToBoxAdapter(
            child: HubSearchField(
              controller: _search,
              hint: tr(context, 'Search notes, tags, folders…', 'Buscar notas, etiquetas, carpetas…'),
              onChanged: _onSearch,
            ),
          ),
        ),
        if (!wide && _place != NotePlace.home)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            sliver: SliverToBoxAdapter(
              child: Row(children: [
                HubPill(tr(context, 'Overview', 'Resumen'), icon: PhosphorIcons.caretLeft(), onTap: () => _go(NotePlace.home)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(_placeTitle(context, folders), maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                ),
              ]),
            ),
          ),
        ...content,
        SliverPadding(padding: EdgeInsets.only(bottom: NavBarInset.of(context) + 88)),
      ],
    );

    return PrismPageScaffold(
      body: Stack(
        children: [
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 248, child: _Sidebar(place: _place, onGo: _go)),
                Expanded(child: body),
              ],
            )
          else
            body,
          Positioned(
            right: 16,
            bottom: NavBarInset.of(context) + 16,
            child: _CreateButton(onTap: () => _create(context)),
          ),
        ],
      ),
    );
  }

  String _placeTitle(BuildContext context, List<NoteFolder> folders) {
    if (_place.startsWith('folder:')) {
      return folderPath(folders, _place.substring(7)).join(' › ');
    }
    if (_place.startsWith('notebook:')) {
      final id = _place.substring(9);
      return ref.read(noteNotebooksProvider).where((b) => b.id == id).firstOrNull?.name ?? '';
    }
    if (_place.startsWith('tag:')) return '#${_place.substring(4)}';
    return notePlaceLabel(context, _place);
  }

  /// Notes for the current place and search.
  List<NoteView> _notesFor(List<NoteView> all, List<NoteFolder> folders) {
    final now = DateTime.now();
    final Iterable<NoteView> live = all.where((v) => !v.inTrash);
    final Iterable<NoteView> active = live.where((v) => !v.archived);
    Iterable<NoteView> out;
    if (_place.startsWith('folder:')) {
      final id = _place.substring(7);
      final f = folders.where((x) => x.id == id).firstOrNull;
      if (f?.smart != null) {
        out = active.where((v) => matchesSmart(v, f!.smart!, now));
      } else {
        final ids = folderSubtree(folders, id);
        out = active.where((v) => v.folder != null && ids.contains(v.folder));
      }
    } else if (_place.startsWith('notebook:')) {
      final id = _place.substring(9);
      out = active.where((v) => v.notebook == id);
    } else if (_place.startsWith('tag:')) {
      final t = _place.substring(4);
      out = active.where((v) => v.tags.contains(t));
    } else {
      out = switch (_place) {
        NotePlace.pinned => active.where((v) => v.pinned),
        NotePlace.favorites => active.where((v) => v.favorite),
        NotePlace.recent => active.where((v) => now.difference(v.updated).inDays <= 7),
        NotePlace.shared => active.where((v) => v.shared),
        NotePlace.personal => active.where((v) => v.personalFor != null && (_personalMember == null || v.personalFor == _personalMember)),
        NotePlace.reminders => active.where((v) => v.reminder != null),
        NotePlace.archive => live.where((v) => v.archived),
        NotePlace.trash => all.where((v) => v.inTrash),
        _ => active,
      };
    }
    final q = _query.toLowerCase();
    if (q.length >= 2) {
      final fnames = {for (final f in folders) f.id: f.name.toLowerCase()};
      out = out.where((v) =>
          v.title.toLowerCase().contains(q) ||
          v.note.body.toLowerCase().contains(q) ||
          v.tags.any((t) => t.contains(q.replaceFirst('#', ''))) ||
          (v.folder != null && (fnames[v.folder] ?? '').contains(q)));
    }
    final list = out.toList();
    final sort = ref.read(notesSettingsProvider).sort;
    int cmp(NoteView a, NoteView b) => switch (sort) {
      NoteSort.created => b.note.createdAt.compareTo(a.note.createdAt),
      NoteSort.title => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
      NoteSort.date => b.note.date.compareTo(a.note.date),
      _ => b.updated.compareTo(a.updated),
    };
    if (_place == NotePlace.reminders) {
      list.sort((a, b) => a.reminder!.compareTo(b.reminder!));
    } else {
      list.sort((a, b) => a.pinned != b.pinned && _place != NotePlace.pinned ? (a.pinned ? -1 : 1) : cmp(a, b));
    }
    return list;
  }

  List<Widget> _content(BuildContext context, List<NoteView> all, List<NoteFolder> folders) {
    final searching = _query.length >= 2;
    if (_place == NotePlace.home && !searching) return _overview(context, all, folders);
    if (_place == NotePlace.folders && !searching) return [_foldersPage(context, all, folders)];
    if (_place == NotePlace.notebooks && !searching) return [_notebooksPage(context, all)];
    if (_place == NotePlace.templates) return [_templatesPage(context)];
    if (_place == NotePlace.tags && !searching) return [_tagsPage(context, all)];
    if (_place == NotePlace.map && !searching) return [_mapPage(context, all)];
    final notes = _notesFor(all, folders);
    final place = searching && _place == NotePlace.home ? NotePlace.all : _place;
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        sliver: SliverToBoxAdapter(child: _listToolbar(context, place, notes)),
      ),
      if (_place == NotePlace.personal) SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        sliver: SliverToBoxAdapter(child: _personalPicker(context)),
      ),
      if (_place.startsWith('folder:')) SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        sliver: SliverToBoxAdapter(child: _subfolders(context, all, folders, _place.substring(7))),
      ),
      if (_place == NotePlace.trash && notes.isNotEmpty) SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        sliver: SliverToBoxAdapter(
          child: Text(
            tr(context, 'Notes here are deleted for good after ${ref.watch(notesSettingsProvider).trashDays} days.',
                'Las notas se borran definitivamente tras ${ref.watch(notesSettingsProvider).trashDays} días.'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ),
      if (_selected.isNotEmpty) SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        sliver: SliverToBoxAdapter(child: _bulkBar(context, notes)),
      ),
      if (notes.isEmpty)
        SliverPadding(
          padding: const EdgeInsets.all(24),
          sliver: SliverToBoxAdapter(
            child: Text(
              searching ? tr(context, 'No notes match.', 'Ninguna nota coincide.') : tr(context, 'Nothing here yet.', 'Aún no hay nada.'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        )
      else
        ..._library(context, notes, ref.watch(notesSettingsProvider).layoutFor(place)),
    ];
  }

  Future<void> _create(BuildContext context, {NoteTemplate? template, Map<String, Object?> meta = const {}}) async {
    final place = _place;
    final extra = <String, Object?>{
      ...meta,
      if (place.startsWith('folder:') && !(ref.read(noteFoldersProvider).where((f) => f.id == place.substring(7)).firstOrNull?.isSmart ?? true))
        NoteField.folder: place.substring(7),
      if (place.startsWith('notebook:')) NoteField.notebook: place.substring(9),
      if (place == NotePlace.pinned) NoteField.pinned: true,
      if (place == NotePlace.favorites) NoteField.favorite: true,
      if (place.startsWith('tag:')) NoteField.tags: [place.substring(4)],
    };
    await PrismSheet.showFullScreen(
      context: context,
      builder: (ctx, scroll) => NoteSheet(
        scrollController: scroll,
        initialTitle: template?.title,
        initialBody: template?.fill(DateTime.now()),
        onSaved: (n) async {
          final tags = inlineTags(n.body);
          final m = {...extra, if (tags.isNotEmpty) NoteField.tags: {...((extra[NoteField.tags] as List?) ?? const []), ...tags}.toList()};
          if (m.isNotEmpty) await ref.read(noteActionsProvider).setMeta(n.id, m);
          if (ctx.mounted) Navigator.of(ctx).pop();
        },
      ),
    );
  }
}

class _CreateButton extends StatelessWidget {
  const _CreateButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: tr(context, 'Create note', 'Crear nota'),
      child: Material(
        color: cs.primary,
        borderRadius: BorderRadius.circular(28),
        child: InkWell(
          borderRadius: BorderRadius.circular(28),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(PhosphorIcons.pencilSimpleLine(), color: cs.onPrimary, size: 20),
              const SizedBox(width: 8),
              ExcludeSemantics(
                child: Text(tr(context, 'Create note', 'Crear nota'),
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(color: cs.onPrimary, fontWeight: FontWeight.w700)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Sidebar extends ConsumerWidget {
  const _Sidebar({required this.place, required this.onGo});
  final String place;
  final ValueChanged<String> onGo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final all = ref.watch(noteViewsProvider);
    final folders = ref.watch(noteFoldersProvider);
    final books = ref.watch(noteNotebooksProvider);
    final counts = _placeCounts(all);
    Widget item(String id, IconData icon, String label, {int? count, int depth = 0}) {
      final sel = place == id;
      return Padding(
        padding: EdgeInsets.only(left: 8.0 + depth * 14, right: 8, bottom: 2),
        child: Material(
          color: sel ? cs.primaryContainer : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => onGo(id),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              child: Row(children: [
                Icon(icon, size: 18, color: sel ? cs.onPrimaryContainer : cs.onSurfaceVariant),
                const SizedBox(width: 10),
                Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium)),
                if (count != null && count > 0) Text('$count', style: theme.textTheme.labelSmall),
              ]),
            ),
          ),
        ),
      );
    }

    List<Widget> tree(String? parent, int depth) => [
      for (final f in folders.where((f) => f.parent == parent)) ...[
        item(NotePlace.folder(f.id), f.isSmart ? PhosphorIcons.funnel() : iconFor(f.icon, fallback: PhosphorIcons.folder()), f.name, depth: depth),
        if (depth < 4) ...tree(f.id, depth + 1),
      ],
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 24),
      children: [
        item(NotePlace.home, notePlaceIcon(NotePlace.home), notePlaceLabel(context, NotePlace.home)),
        for (final p in NotePlace.nav)
          if (p != NotePlace.folders && p != NotePlace.notebooks) item(p, notePlaceIcon(p), notePlaceLabel(context, p), count: counts[p]),
        const SizedBox(height: 10),
        item(NotePlace.folders, notePlaceIcon(NotePlace.folders), notePlaceLabel(context, NotePlace.folders)),
        ...tree(null, 1),
        item(NotePlace.notebooks, notePlaceIcon(NotePlace.notebooks), notePlaceLabel(context, NotePlace.notebooks)),
        for (final b in books) item(NotePlace.notebook(b.id), iconFor(b.icon, fallback: PhosphorIcons.notebook()), b.name, depth: 1),
        item(NotePlace.tags, notePlaceIcon(NotePlace.tags), notePlaceLabel(context, NotePlace.tags)),
        if (ref.watch(notesSettingsProvider).showMap) item(NotePlace.map, notePlaceIcon(NotePlace.map), notePlaceLabel(context, NotePlace.map)),
      ],
    );
  }
}

Map<String, int> _placeCounts(List<NoteView> all) {
  var a = 0, pin = 0, fav = 0, rem = 0, arc = 0, tr = 0, sh = 0, pe = 0, rec = 0;
  final now = DateTime.now();
  for (final v in all) {
    if (v.inTrash) {
      tr++;
      continue;
    }
    if (v.archived) {
      arc++;
      continue;
    }
    a++;
    if (v.pinned) pin++;
    if (v.favorite) fav++;
    if (v.reminder != null) rem++;
    if (v.shared) sh++;
    if (v.personalFor != null) pe++;
    if (now.difference(v.updated).inDays <= 7) rec++;
  }
  return {
    NotePlace.all: a,
    NotePlace.pinned: pin,
    NotePlace.favorites: fav,
    NotePlace.reminders: rem,
    NotePlace.archive: arc,
    NotePlace.trash: tr,
    NotePlace.shared: sh,
    NotePlace.personal: pe,
    NotePlace.recent: rec,
  };
}

String relTime(BuildContext context, DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return tr(context, 'now', 'ahora');
  if (d.inMinutes < 60) return tr(context, '${d.inMinutes}m ago', 'hace ${d.inMinutes} min');
  if (d.inHours < 24) return tr(context, '${d.inHours}h ago', 'hace ${d.inHours} h');
  if (d.inDays < 7) return tr(context, '${d.inDays}d ago', 'hace ${d.inDays} d');
  return DateFormat.MMMd(context.dateLocale).format(t);
}
