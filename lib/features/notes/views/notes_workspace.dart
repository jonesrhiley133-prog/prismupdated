/// The Notes workspace: a sidebar of collections, notebooks and headmates,
/// a library of notes and the editor. On wide screens all three sit side by
/// side (each scrolls on its own; sidebar and library resize and collapse).
/// On phones they are separate views.
library;

import 'package:prism_plurality/shared/widgets/member_dropdown.dart';
import 'package:prism_plurality/shared/widgets/prism_reveal.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:prism_plurality/core/graphics/graphics_engine.dart';
import 'package:prism_plurality/core/router/app_routes.dart';
import 'package:prism_plurality/domain/models/note.dart';
import 'package:prism_plurality/features/media_hub/media_data.dart' show mediaHubActionsProvider, mediaEntryProvider;
import 'package:prism_plurality/features/media_hub/views/media_picker.dart' show showMediaPicker;
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/fronting_roles/roles_data.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/members/providers/notes_providers.dart';
import 'package:prism_plurality/features/notes/hub/notes_data.dart';
import 'package:prism_plurality/features/notes/hub/notes_templates.dart';
import 'package:prism_plurality/features/notes/providers/pending_note_selection_provider.dart';
import 'package:prism_plurality/features/notes/studio/block_editor.dart';
import 'package:prism_plurality/features/notes/studio/note_card_art.dart';
import 'package:prism_plurality/features/notes/studio/note_blocks.dart';
import 'package:prism_plurality/features/notes/studio/notes_io.dart';
import 'package:prism_plurality/features/notes/studio/notes_share.dart';
import 'package:prism_plurality/features/notes/studio/notes_studio_data.dart';
import 'package:prism_plurality/features/notes/studio/sketch_editor.dart';
import 'package:prism_plurality/features/notes/studio/studio_sheets.dart';
import 'package:prism_plurality/features/notes/studio/studio_widgets.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/fonts/font_browser.dart';
import 'package:prism_plurality/shared/fonts/prism_fonts.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/theme/app_colors.dart';
import 'package:prism_plurality/shared/widgets/blur_popup.dart';
import 'package:prism_plurality/shared/widgets/sliver_pinned_top_bar.dart';
import 'package:prism_plurality/shared/widgets/prism_color_picker_dialog.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/utils/prism_image_picker.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';

part 'notes_sidebar.dart';
part 'notes_library.dart';
part 'notes_manage.dart';
part 'notes_home.dart';
part 'notes_cards.dart';
part 'notes_customize.dart';

/// One note on its own page (`/notes/:id`).
class NotePage extends ConsumerWidget {
  const NotePage({super.key, required this.noteId});
  final String noteId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    body: SafeArea(
      bottom: false,
      child: NoteEditorPane(
        noteId: noteId,
        standalone: true,
        onOpenNote: (id) => context.push(AppRoutePaths.note(id)),
      ),
    ),
  );
}

/// The Notes workspace.
class NotesWorkspaceScreen extends ConsumerStatefulWidget {
  const NotesWorkspaceScreen({super.key, this.showBackButton = false, this.initialPlace, this.initialNote});
  final bool showBackButton;

  /// A collection id (see [NoteCollection]).
  final String? initialPlace;
  final String? initialNote;

  @override
  ConsumerState<NotesWorkspaceScreen> createState() => NotesWorkspaceState();
}

/// Which view a phone shows.
enum _Stage { sidebar, library, editor }

class NotesWorkspaceState extends ConsumerState<NotesWorkspaceScreen> {
  late String _place = widget.initialPlace ?? NoteCollection.all;
  late String? _open = widget.initialNote;
  late String _category = widget.initialPlace == null ? ref.read(studioSettingsProvider).defaultCategory : NoteCategory.ofPlace(widget.initialPlace!);
  DateTime? _holdUntil;
  bool _focusNew = false;
  NoteFilter _filter = const NoteFilter();
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  Timer? _debounce;
  final _selected = <String>{};
  bool _selecting = false;
  _Stage _stage = _Stage.library;
  double? _sidebarW;
  double? _libraryW;
  bool _overlaySidebar = false;

  @override
  void initState() {
    super.initState();
    if (_open != null) _stage = _Stage.editor;
    if (widget.initialPlace == null && !NoteCategory.browsers.contains(_category)) _place = NoteCategory.placeOf(_category);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  // ── Navigation ──

  /// Opens a collection. Its category pill lights up unless [keepCategory]
  /// (used when browsing tags, folders or headmates).
  void goPlace(String place, {bool keepCategory = false}) {
    setState(() {
      _place = place;
      if (!keepCategory) _category = NoteCategory.ofPlace(place);
      _selected.clear();
      _selecting = false;
      _overlaySidebar = false;
      if (_stage == _Stage.sidebar) _stage = _Stage.library;
    });
  }

  /// Switches the category pill. Browsing categories (tags, folders…) show
  /// their browser until something in them is opened.
  void setCategory(String c) => setState(() {
    _category = c;
    _place = NoteCategory.placeOf(c);
    _selected.clear();
    _selecting = false;
    if (_stage == _Stage.sidebar) _stage = _Stage.library;
  });

  /// Keeps the library's order still for a moment (after a checklist tick
  /// on a card), so cards don't jump around under "recently edited".
  void holdOrder() => _holdUntil = DateTime.now().add(const Duration(seconds: 4));
  bool get orderHeld => _holdUntil != null && DateTime.now().isBefore(_holdUntil!);

  /// A note's ⋮ menu.
  void noteMenu(NoteView v) => unawaited(noteActionsMenu(context, ref, v, onOpen: openNote, onAppearance: () => showAppearanceEditor(context, ref, [v])));

  /// Makes a note of one of the + button's kinds.
  Future<void> createKind(String kind) async {
    switch (kind) {
      case 'quick':
        await showQuickCapture(context, ref, onOpen: openNote);
      case 'photo':
        await showQuickCapture(context, ref, onOpen: openNote, kind: 'image');
      case 'audio':
        await showQuickCapture(context, ref, onOpen: openNote, kind: 'audio');
      case 'drawing':
        await showQuickCapture(context, ref, onOpen: openNote, kind: 'handwriting');
      case 'template':
        await newFromTemplate();
      case 'document':
        await _newDocumentNote();
      case 'shared':
        await newNote(shared: true);
      case 'standard':
        await newNote(type: ref.read(studioSettingsProvider).defaultType);
      default:
        await newNote(type: kind);
    }
  }

  Future<void> _newDocumentNote() async {
    String? src, name;
    if (kIsWeb) {
      final srcs = await showMediaPicker(context, ref, title: tr(context, 'Choose a document', 'Elige un documento'));
      if (srcs == null || srcs.isEmpty || !mounted) return;
      src = srcs.first;
      name = ref.read(mediaEntryProvider(srcs.first))?.name ?? tr(context, 'Document', 'Documento');
    } else {
      final res = await FilePicker.pickFiles();
      final f = res?.files.firstOrNull;
      if (f?.path == null || !mounted) return;
      src = await ref.read(mediaHubActionsProvider).importFile(f!.path!, originalName: f.name);
      name = f.name;
    }
    if (src == null || !mounted) return;
    final dot = name.lastIndexOf('.');
    await newNote(type: 'reference', title: dot > 0 ? name.substring(0, dot) : name, body: blocksToMarkdown([NoteBlock(type: BlockType.file, src: src, text: name), NoteBlock(type: BlockType.paragraph)]));
  }

  void openNote(String id, {bool fresh = false}) {
    setState(() {
      _open = id;
      _focusNew = fresh;
      _stage = _Stage.editor;
    });
  }

  void closeNote() => setState(() {
    _open = null;
    _stage = _Stage.library;
  });

  void setQuery(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 180), () {
      if (mounted) setState(() => _filter = _filter.copyWith(query: q));
    });
  }

  void setFilter(NoteFilter f) => setState(() => _filter = f);

  void toggleSelect(String id) => setState(() {
    _selected.contains(id) ? _selected.remove(id) : _selected.add(id);
    _selecting = _selected.isNotEmpty || _selecting;
  });

  void setSelecting(bool on) => setState(() {
    _selecting = on;
    if (!on) _selected.clear();
  });

  void selectAll(Iterable<String> ids) => setState(() {
    _selecting = true;
    _selected.addAll(ids);
  });

  // ── Creating ──

  /// Makes a note in the current place and opens it.
  Future<void> newNote({String type = 'standard', TemplatePick? template, bool inbox = false, String? body, String? title, bool shared = false}) async {
    final defaults = ref.read(studioSettingsProvider);
    final studio = ref.read(studioActionsProvider);
    final p = _place;
    final books = ref.read(noteNotebooksProvider);
    final folders = ref.read(noteFoldersProvider);
    String? notebook, folder, member;
    final tags = <String>[];
    if (p.startsWith('notebook:')) notebook = p.substring(9);
    if (p.startsWith('folder:')) {
      folder = p.substring(7);
      notebook = folders.where((f) => f.id == folder).firstOrNull?.notebook;
    }
    if (p.startsWith('member:') && p != NoteCollection.unassigned) member = p.substring(7);
    if (p.startsWith('tag:')) tags.add(p.substring(4));
    // New notes in the main view go to the default notebook, if one is set.
    if (notebook == null && folder == null && defaults.defaultNotebook != null && books.any((b) => b.id == defaults.defaultNotebook && !b.archived) && (p == NoteCollection.all || p == NoteCollection.recent)) {
      notebook = defaults.defaultNotebook;
    }
    final book = books.where((b) => b.id == notebook).firstOrNull;
    var heading = template?.title ?? title ?? '';
    var text = template?.body ?? body ?? noteTypeOf(type).starter;
    var t = template?.type ?? type;
    // A notebook's default template fills plain new notes.
    final tplId = book?.defaultTemplate ?? defaults.defaultTemplate;
    if (template == null && body == null && type == 'standard' && tplId != null) {
      final tpl = findTemplate(ref, tplId);
      if (tpl != null) {
        heading = '';
        text = tpl.body;
        t = tpl.type;
      }
    }
    final style = defaults.defaultFont == null ? null : NoteStyle(font: defaults.defaultFont).toJson();
    final id = await studio.create(
      title: heading,
      body: text,
      type: t,
      memberId: member,
      meta: {
        NoteField.notebook: ?notebook,
        NoteField.folder: ?folder,
        if (tags.isNotEmpty) NoteField.tags: tags,
        if (inbox || p == NoteCollection.quick || t == 'quick') NoteX.inbox: true,
        if (p == NoteCollection.pinned) NoteField.pinned: true,
        if (p == NoteCollection.favorites) NoteField.favorite: true,
        if (book?.collaborative ?? false || shared) NoteX.blockAuthors: true,
        if (shared) NoteField.shared: true,
        if (defaults.defaultLook != null && noteArtPreset(defaults.defaultLook) != null) CardLook.key: CardLook(preset: defaults.defaultLook).toJson(),
        if (defaults.defaultPaper != null) NoteField.paper: defaults.defaultPaper,
        if (style != null && style.isNotEmpty) NoteX.style: style,
      },
    );
    if (id != null && mounted) {
      if (p == NoteCollection.deleted || p == NoteCollection.archived || p == NoteCollection.templates) goPlace(NoteCollection.all);
      openNote(id, fresh: true);
    }
  }

  Future<void> newFromTemplate() async {
    final t = await showTemplateGallery(context, ref);
    if (t != null) await newNote(template: t);
  }

  // ── Layout ──

  @override
  Widget build(BuildContext context) {
    // Deep links from elsewhere in Prism.
    ref.listen(pendingNoteSelectionProvider, (_, id) {
      if (id == null) return;
      ref.read(pendingNoteSelectionProvider.notifier).clear();
      openNote(id);
    });
    final pending = ref.read(pendingNoteSelectionProvider);
    if (pending != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref.read(pendingNoteSelectionProvider.notifier).clear();
        openNote(pending);
      });
    }
    final settings = ref.watch(studioSettingsProvider);
    final width = MediaQuery.sizeOf(context).width;
    final cs = Theme.of(context).colorScheme;
    final three = width >= 1080;
    final two = width >= 720 && !three;

    final shortcuts = <ShortcutActivator, VoidCallback>{
      const SingleActivator(LogicalKeyboardKey.keyN, control: true, alt: true): () => unawaited(newNote()),
      const SingleActivator(LogicalKeyboardKey.keyN, control: true, shift: true): () => unawaited(showQuickCapture(context, ref, onOpen: openNote)),
      const SingleActivator(LogicalKeyboardKey.keyF, control: true, shift: true): () {
        if (!three && !two) setState(() => _stage = _Stage.library);
        _searchFocus.requestFocus();
      },
      const SingleActivator(LogicalKeyboardKey.backslash, control: true): () => _toggleSidebar(settings, three),
    };

    Widget sidebar() => NotesSidebar(state: this, place: _place);
    Widget library() => NotesLibrary(state: this, place: _place, category: _category, filter: _filter, selected: _selected, selecting: _selecting, openId: _open, compactHeader: !three && !two);
    Widget editor() => _open == null
        ? _EmptyEditor(onNew: () => unawaited(newNote()), onTemplate: () => unawaited(newFromTemplate()))
        : NoteEditorPane(
            key: ValueKey('editor-$_open'),
            noteId: _open!,
            focusTitle: _focusNew,
            onClose: closeNote,
            onOpenNote: openNote,
          );

    Widget body;
    if (three || two) {
      final sideW = _sidebarW ?? settings.sidebarWidth;
      final libW = _libraryW ?? settings.libraryWidth;
      final showSide = three && !settings.sidebarCollapsed;
      final showLib = !settings.libraryCollapsed || _open == null;
      body = Stack(children: [
        Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (showSide) ...[
            SizedBox(width: sideW, child: sidebar()),
            _Splitter(
              onDrag: (dx) => setState(() => _sidebarW = (sideW + dx).clamp(200, 420)),
              onEnd: () => unawaited(ref.read(studioActionsProvider).updateSettings({'sidebarW': _sidebarW})),
              tooltip: tr(context, 'Drag to resize the sidebar', 'Arrastra para cambiar el ancho'),
            ),
          ],
          if (showLib) ...[
            SizedBox(width: libW.clamp(260, width * 0.5), child: library()),
            _Splitter(
              onDrag: (dx) => setState(() => _libraryW = (libW + dx).clamp(260, 560)),
              onEnd: () => unawaited(ref.read(studioActionsProvider).updateSettings({'libraryW': _libraryW})),
              tooltip: tr(context, 'Drag to resize the note list', 'Arrastra para cambiar el ancho'),
            ),
          ],
          Expanded(child: editor()),
        ]),
        if (_overlaySidebar) ...[
          Positioned.fill(child: GestureDetector(onTap: () => setState(() => _overlaySidebar = false), child: ColoredBox(color: Colors.black.withValues(alpha: 0.25)))),
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: 300,
            child: Material(elevation: 6, color: cs.surface, child: sidebar()),
          ),
        ],
      ]);
    } else {
      body = switch (_stage) {
        _Stage.sidebar => sidebar(),
        _Stage.editor when _open != null => editor(),
        _ => library(),
      };
    }

    return PopScope(
      canPop: three || two ? !_overlaySidebar : _stage == _Stage.library,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_overlaySidebar) {
          setState(() => _overlaySidebar = false);
        } else if (_stage == _Stage.editor) {
          closeNote();
        } else if (_stage == _Stage.sidebar) {
          setState(() => _stage = _Stage.library);
        }
      },
      child: CallbackShortcuts(
        bindings: shortcuts,
        child: Focus(
          autofocus: true,
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: SafeArea(bottom: false, child: body),
          ),
        ),
      ),
    );
  }

  /// Shows or hides the sidebar (wide) or switches to it (phone).
  void showSidebar() {
    final width = MediaQuery.sizeOf(context).width;
    if (width >= 1080) {
      _toggleSidebar(ref.read(studioSettingsProvider), true);
    } else if (width >= 720) {
      setState(() => _overlaySidebar = !_overlaySidebar);
    } else {
      setState(() => _stage = _Stage.sidebar);
    }
  }

  void _toggleSidebar(StudioSettings s, bool three) {
    if (!three) {
      showSidebar();
      return;
    }
    unawaited(ref.read(studioActionsProvider).updateSettings({'sidebarHidden': !s.sidebarCollapsed}));
  }

  void toggleLibrary() {
    final s = ref.read(studioSettingsProvider);
    unawaited(ref.read(studioActionsProvider).updateSettings({'libraryHidden': !s.libraryCollapsed}));
  }

  bool get wide => MediaQuery.sizeOf(context).width >= 720;
}

/// A built-in or saved template by id (`builtin:<id>` or a record id).
({String body, String type})? findTemplate(WidgetRef ref, String id) {
  final now = DateTime.now();
  if (id.startsWith('builtin:')) {
    final t = noteTemplates.where((x) => x.id == id.substring(8)).firstOrNull;
    return t == null ? null : (body: t.fill(now), type: t.type);
  }
  final r = ref.read(customNoteTemplatesProvider).where((x) => x.id == id).firstOrNull;
  if (r == null) return null;
  return (body: (r.body ?? '').replaceAll('{date}', DateFormat('yyyy-MM-dd').format(now)), type: r.str(NoteX.type) ?? 'standard');
}

/// A drag handle between panes.
class _Splitter extends StatelessWidget {
  const _Splitter({required this.onDrag, required this.onEnd, required this.tooltip});
  final ValueChanged<double> onDrag;
  final VoidCallback onEnd;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Semantics(
      label: tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.resizeColumn,
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragUpdate: (d) => onDrag(d.delta.dx),
          onHorizontalDragEnd: (_) => onEnd(),
          child: SizedBox(width: 7, child: Center(child: Container(width: 1, color: cs.outlineVariant))),
        ),
      ),
    );
  }
}

class _EmptyEditor extends StatelessWidget {
  const _EmptyEditor({required this.onNew, required this.onTemplate});
  final VoidCallback onNew;
  final VoidCallback onTemplate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(PhosphorIcons.notePencil(), size: 44, color: theme.colorScheme.outline),
          const SizedBox(height: 12),
          Text(tr(context, 'Pick a note, or start a new one.', 'Elige una nota o empieza una nueva.'), style: theme.textTheme.titleMedium, textAlign: TextAlign.center),
          const SizedBox(height: 4),
          Text(tr(context, 'Ctrl+Alt+N new note · Ctrl+Shift+N quick capture · Ctrl+\\ sidebar', 'Ctrl+Alt+N nota nueva · Ctrl+Mayús+N captura rápida · Ctrl+\\ barra lateral'), style: theme.textTheme.bodySmall, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
            PrismButton(label: tr(context, 'New note', 'Nota nueva'), icon: PhosphorIcons.plus(), tone: PrismButtonTone.filled, onPressed: onNew),
            PrismButton(label: tr(context, 'From a template', 'Desde una plantilla'), icon: PhosphorIcons.squaresFour(), onPressed: onTemplate),
          ]),
        ]),
      ),
    );
  }
}
