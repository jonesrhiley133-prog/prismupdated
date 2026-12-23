/// The Notes editor: a block editor over the note's Markdown body with a
/// slash menu, inline formatting, drag-to-reorder blocks, per-note looks,
/// view modes, autosave with a visible status, drafts kept on the device,
/// conflict detection and undo/redo.
library;

import 'package:prism_plurality/shared/widgets/prism_reveal.dart';
import 'package:prism_plurality/shared/widgets/section_switcher.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/domain/models/note.dart';
import 'package:prism_plurality/features/fronting_roles/roles_data.dart';
import 'package:prism_plurality/features/links/models/record_ref.dart';
import 'package:prism_plurality/features/links/widgets/related_records.dart';
import 'package:prism_plurality/features/media_hub/media_data.dart';
import 'package:prism_plurality/features/media_hub/views/emoji_widgets.dart';
import 'package:prism_plurality/features/media_hub/views/media_item_screen.dart';
import 'package:prism_plurality/features/media_hub/views/media_picker.dart';
import 'package:prism_plurality/features/media_hub/views/media_widgets.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/members/providers/notes_providers.dart';
import 'package:prism_plurality/features/notes/hub/notes_data.dart';
import 'package:prism_plurality/features/notes/studio/note_blocks.dart';
import 'package:prism_plurality/features/notes/studio/notes_studio_data.dart';
import 'package:prism_plurality/features/notes/studio/notes_share.dart';
import 'package:prism_plurality/features/notes/studio/sketch_editor.dart';
import 'package:prism_plurality/features/notes/studio/studio_sheets.dart';
import 'package:prism_plurality/features/notes/studio/studio_widgets.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_markdown_text.dart';

part 'block_editor_blocks.dart';
part 'block_editor_commands.dart';
part 'block_editor_panel.dart';

enum SaveState { saved, pending, saving, failed, conflict, deleted }

/// Opens a note full screen (phones, or from elsewhere in Prism).
Future<void> openNoteEditor(BuildContext context, String noteId) => Navigator.of(context).push(
  MaterialPageRoute(builder: (_) => Scaffold(body: SafeArea(bottom: false, child: NoteEditorPane(noteId: noteId, standalone: true)))),
);

class NoteEditorPane extends ConsumerStatefulWidget {
  const NoteEditorPane({super.key, required this.noteId, this.onClose, this.onOpenNote, this.standalone = false, this.focusTitle = false});
  final String noteId;
  final VoidCallback? onClose;
  final ValueChanged<String>? onOpenNote;

  /// Shown on its own page (has a back button).
  final bool standalone;
  final bool focusTitle;

  @override
  ConsumerState<NoteEditorPane> createState() => NoteEditorPaneState();
}

class NoteEditorPaneState extends ConsumerState<NoteEditorPane> {
  Note? _base;
  List<NoteBlock> _blocks = [];
  final _title = TextEditingController();
  final _titleFocus = FocusNode();
  final _ctls = <String, TextEditingController>{};
  final _focus = <String, FocusNode>{};
  final _scroll = ScrollController();
  String? _activeId;
  bool _dirty = false;
  SaveState _state = SaveState.saved;
  DateTime? _savedAt;
  Timer? _saveTimer;
  Timer? _undoTimer;
  final _undo = <String>[];
  final _redo = <String>[];
  String _lastSnap = '';
  Note? _theirs;
  ({String title, String body, DateTime at})? _draft;
  String? _mode;
  bool _panel = false;
  String? _writingAs;
  bool _softBreak = false;
  late final StudioActions _studio;
  late final SharedPreferencesAsync _prefs;

  // Slash menu.
  String? _slashBlock;
  String _slashQuery = '';
  int _slashSel = 0;

  bool get _reading => _mode == NoteViewMode.reading;

  @override
  void initState() {
    super.initState();
    _studio = ref.read(studioActionsProvider);
    _prefs = SharedPreferencesAsync();
    _writingAs = ref.read(primaryFronterIdProvider);
    final v = ref.read(noteViewsProvider).where((x) => x.id == widget.noteId).firstOrNull;
    if (v != null) _load(v.note, initial: true);
    _title.addListener(_onTitle);
    if (widget.focusTitle) WidgetsBinding.instance.addPostFrameCallback((_) => _titleFocus.requestFocus());
  }

  @override
  void didUpdateWidget(NoteEditorPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.noteId != widget.noteId) {
      _flush();
      _base = null;
      _draft = null;
      _theirs = null;
      _mode = null;
      _undo.clear();
      _redo.clear();
      final v = ref.read(noteViewsProvider).where((x) => x.id == widget.noteId).firstOrNull;
      if (v != null) _load(v.note, initial: true);
    }
  }

  @override
  void dispose() {
    _flush();
    _saveTimer?.cancel();
    _undoTimer?.cancel();
    _title.dispose();
    _titleFocus.dispose();
    _scroll.dispose();
    for (final c in _ctls.values) {
      c.dispose();
    }
    for (final f in _focus.values) {
      f.dispose();
    }
    super.dispose();
  }

  /// Saves right away without waiting for the timer (leaving the note).
  void _flush() {
    _saveTimer?.cancel();
    final base = _base;
    if (base == null || !_dirty || _state == SaveState.conflict || _state == SaveState.deleted) return;
    final md = blocksToMarkdown(_blocks);
    final title = _title.text.trim();
    _dirty = false;
    unawaited(_studio.saveText(base, title: title, body: md, editor: _writingAs).then((n) {
      if (n != null) unawaited(_clearDraft(base.id));
    }));
  }

  // ─────────────────────────── Loading ───────────────────────────

  void _load(Note n, {bool initial = false}) {
    _base = n;
    if (_title.text != n.title) _title.text = n.title;
    for (final c in _ctls.values) {
      c.dispose();
    }
    _ctls.clear();
    _blocks = parseBlocks(n.body);
    if (_blocks.isEmpty || !_blocks.last.isTextual || _blocks.last.text.isNotEmpty) _blocks.add(NoteBlock(type: BlockType.paragraph));
    _dirty = false;
    _state = SaveState.saved;
    _lastSnap = _snap();
    if (initial) unawaited(_checkDraft(n));
  }

  static String _draftKey(String id) => 'notes.draft.$id';

  /// Removing a draft must never fail a save.
  Future<void> _clearDraft(String id) async {
    try {
      await _prefs.remove(_draftKey(id));
    } catch (_) {}
  }

  Future<void> _checkDraft(Note n) async {
    try {
      final raw = await _prefs.getString(_draftKey(n.id));
      if (raw == null) return;
      final j = jsonDecode(raw) as Map;
      final at = DateTime.tryParse('${j['at']}');
      final body = '${j['b'] ?? ''}', title = '${j['t'] ?? ''}';
      if (at == null || (body.trim() == n.body.trim() && title.trim() == n.title.trim())) {
        await _clearDraft(n.id);
        return;
      }
      if (mounted && _base?.id == n.id) setState(() => _draft = (title: title, body: body, at: at));
    } catch (_) {}
  }

  Future<void> _writeDraft() async {
    final b = _base;
    if (b == null) return;
    try {
      await _prefs.setString(_draftKey(b.id), jsonEncode({'t': _title.text, 'b': blocksToMarkdown(_blocks), 'at': DateTime.now().toIso8601String()}));
    } catch (_) {}
  }

  String _snap() => jsonEncode([_title.text, blocksToMarkdown(_blocks)]);

  // ─────────────────────────── Saving ───────────────────────────

  void _onTitle() {
    if (_base == null || _title.text == _base!.title && !_dirty) return;
    _changed();
  }

  /// Something changed: mark dirty, schedule save and an undo point.
  void _changed({bool structural = false}) {
    if (!_dirty || _state != SaveState.pending) {
      _dirty = true;
      if (_state != SaveState.conflict) setState(() => _state = SaveState.pending);
    }
    _saveTimer?.cancel();
    final secs = ref.read(studioSettingsProvider).autosaveSeconds;
    _saveTimer = Timer(Duration(milliseconds: (secs * 1000).round()), _save);
    if (structural) {
      _pushUndo();
    } else {
      _undoTimer?.cancel();
      _undoTimer = Timer(const Duration(milliseconds: 700), _pushUndo);
    }
  }

  void _pushUndo() {
    final s = _snap();
    if (s == _lastSnap) return;
    _undo.add(_lastSnap);
    if (_undo.length > 200) _undo.removeAt(0);
    _redo.clear();
    _lastSnap = s;
  }

  Future<void> _save() async {
    final base = _base;
    if (base == null || !_dirty || _state == SaveState.conflict) return;
    final current = ref.read(noteViewsProvider).where((x) => x.id == base.id).firstOrNull?.note;
    if (current == null) {
      setState(() => _state = SaveState.deleted);
      await _writeDraft();
      return;
    }
    // Someone else (another pane, another device via sync) changed it.
    if (current.body != base.body || current.title != base.title) {
      await _writeDraft();
      setState(() {
        _theirs = current;
        _state = SaveState.conflict;
      });
      return;
    }
    await _writeDraft();
    if (!mounted) return;
    setState(() => _state = SaveState.saving);
    final title = _title.text.trim();
    final md = blocksToMarkdown(_blocks);
    try {
      final saved = await _studio.saveText(current, title: title, body: md, editor: _writingAs);
      if (saved == null) throw StateError('not saved');
      // Text typed while saving stays dirty.
      final stillDirty = _title.text.trim() != title || blocksToMarkdown(_blocks) != md;
      _base = saved;
      await _clearDraft(base.id);
      if (!mounted) return;
      setState(() {
        _dirty = stillDirty;
        _state = stillDirty ? SaveState.pending : SaveState.saved;
        _savedAt = DateTime.now();
      });
      if (stillDirty) _changed();
    } catch (_) {
      if (mounted) setState(() => _state = SaveState.failed);
    }
  }

  /// Another copy of the note arrived (sync or another pane).
  void _onExternal(Note? n) {
    final base = _base;
    if (n == null) {
      if (base != null && mounted) setState(() => _state = SaveState.deleted);
      return;
    }
    if (base == null) {
      setState(() => _load(n, initial: true));
      return;
    }
    if (n.body == base.body && n.title == base.title) {
      _base = n;
      return;
    }
    if (!_dirty) {
      setState(() => _load(n));
    } else {
      setState(() {
        _theirs = n;
        _state = SaveState.conflict;
      });
    }
  }

  Future<void> _resolve(String how) async {
    final theirs = _theirs;
    final base = _base;
    if (theirs == null || base == null) return;
    final mine = (title: _title.text.trim(), body: blocksToMarkdown(_blocks));
    final notes = ref.read(noteActionsProvider);
    switch (how) {
      case 'mine':
        await notes.snapshot(theirs, reason: 'conflict-theirs');
        _base = theirs;
        setState(() {
          _theirs = null;
          _state = SaveState.pending;
        });
        await _save();
      case 'theirs':
        await notes.snapshot(base.copyWith(title: mine.title, body: mine.body, modifiedAt: DateTime.now()), reason: 'conflict-mine');
        setState(() {
          _theirs = null;
          _load(theirs);
        });
        await _clearDraft(base.id);
      case 'both':
        final v = ref.read(noteViewsProvider).where((x) => x.id == base.id).firstOrNull;
        await _studio.create(
          title: '${mine.title.isEmpty ? tr(context, 'Untitled', 'Sin título') : mine.title} (${tr(context, 'my copy', 'mi copia')})',
          body: mine.body,
          type: v?.type ?? 'standard',
          memberId: base.memberId,
          meta: {NoteX.conflictOf: base.id, if (v?.notebook != null) NoteField.notebook: v!.notebook},
          useFronter: false,
        );
        setState(() {
          _theirs = null;
          _load(theirs);
        });
        await _clearDraft(base.id);
        if (mounted) PrismToast.success(context, message: tr(context, 'Your version was saved as a separate note.', 'Tu versión se guardó como otra nota.'));
    }
  }

  void undo() {
    if (_undo.isEmpty) return;
    _undoTimer?.cancel();
    _pushUndo();
    if (_undo.isEmpty) return;
    final prev = _undo.removeLast();
    _redo.add(_snap());
    _restoreSnap(prev);
  }

  void redo() {
    if (_redo.isEmpty) return;
    final next = _redo.removeLast();
    _undo.add(_snap());
    _restoreSnap(next);
  }

  void _restoreSnap(String s) {
    final j = jsonDecode(s) as List;
    setState(() {
      _title.removeListener(_onTitle);
      _title.text = j[0] as String;
      _title.addListener(_onTitle);
      for (final c in _ctls.values) {
        c.dispose();
      }
      _ctls.clear();
      _blocks = parseBlocks(j[1] as String);
      if (_blocks.isEmpty) _blocks.add(NoteBlock(type: BlockType.paragraph));
      _lastSnap = s;
    });
    _dirty = true;
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 600), _save);
    setState(() => _state = SaveState.pending);
  }

  // ─────────────────────────── Blocks ───────────────────────────

  TextEditingController _ctl(String key, String text, {bool code = false, String lang = ''}) {
    final c = _ctls[key];
    if (c != null) return c;
    final n = code ? CodeHighlightController(text: text, lang: lang) : InlineMarkdownController(text: text);
    _ctls[key] = n;
    return n;
  }

  FocusNode _node(String id) => _focus.putIfAbsent(id, () {
    final f = FocusNode(debugLabel: 'block-$id');
    f.addListener(() {
      if (f.hasFocus && _activeId != id && mounted) setState(() => _activeId = id);
      if (!f.hasFocus && _slashBlock == id) Future.microtask(() => mounted && !(f.hasFocus) ? setState(() => _slashBlock = null) : null);
    });
    return f;
  });

  int _indexOf(String id) => _blocks.indexWhere((b) => b.id == id);

  void _focusBlock(String id, {int? offset, bool end = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final f = _focus[id];
      final c = _ctls[id];
      f?.requestFocus();
      if (c != null) {
        final o = end ? c.text.length : (offset ?? 0).clamp(0, c.text.length);
        c.selection = TextSelection.collapsed(offset: o);
      }
    });
  }

  void insertBlock(int at, NoteBlock b, {bool focus = true}) {
    setState(() => _blocks.insert(at.clamp(0, _blocks.length), b));
    _stampAuthor(b);
    _changed(structural: true);
    if (focus && b.isTextual) _focusBlock(b.id, end: true);
  }

  void _removeBlock(String id) {
    final i = _indexOf(id);
    if (i < 0) return;
    setState(() {
      _blocks.removeAt(i);
      _ctls.remove(id)?.dispose();
      if (_blocks.isEmpty) _blocks.add(NoteBlock(type: BlockType.paragraph));
    });
    _changed(structural: true);
    final prev = i > 0 ? _blocks[i - 1] : _blocks.first;
    if (prev.isTextual) _focusBlock(prev.id, end: true);
  }

  void _stampAuthor(NoteBlock b) {
    if (_showAuthors && _writingAs != null) b.attrs['who'] = _writingAs!;
  }

  bool get _showAuthors {
    final v = ref.read(noteViewsProvider).where((x) => x.id == widget.noteId).firstOrNull;
    return v?.blockAuthors ?? ref.read(studioSettingsProvider).blockAuthorsDefault;
  }

  /// Handles a text change in a one-line text block: Enter splits, `/`
  /// opens the command menu.
  void _onBlockText(NoteBlock b, String value) {
    final c = _ctls[b.id]!;
    final old = b.text;
    if (!_softBreak && value.length == old.length + 1 && '\n'.allMatches(value).length > '\n'.allMatches(old).length) {
      final caret = c.selection.baseOffset;
      final i = caret > 0 && caret <= value.length && value[caret - 1] == '\n' ? caret - 1 : value.indexOf('\n');
      if (_slashBlock == b.id) {
        c.value = TextEditingValue(text: old, selection: TextSelection.collapsed(offset: old.length));
        _runSlash();
        return;
      }
      _split(b, value.substring(0, i), value.substring(i + 1));
      return;
    }
    _softBreak = false;
    b.text = value;
    if (b.attrs['who'] != _writingAs && _showAuthors) _stampAuthor(b);
    // Slash menu: the block is "/query".
    final slash = value.startsWith('/') && !value.contains('\n') && value.length <= 32;
    if (slash != (_slashBlock == b.id) || (slash && _slashQuery != value.substring(1))) {
      setState(() {
        _slashBlock = slash ? b.id : null;
        _slashQuery = slash ? value.substring(1) : '';
        _slashSel = 0;
      });
    }
    // Markdown shortcuts at the start of a paragraph.
    if (b.type == BlockType.paragraph) {
      final m = RegExp(r'^(#{1,6}|-|\*|1\.|\[\]|- \[ \]|>) $').firstMatch(value);
      if (m != null) {
        final k = m.group(1)!;
        setState(() {
          if (k.startsWith('#')) {
            b.type = BlockType.heading;
            b.level = k.length;
          } else if (k == '-' || k == '*') {
            b.type = BlockType.bullet;
          } else if (k == '1.') {
            b.type = BlockType.numbered;
          } else if (k == '>') {
            b.type = BlockType.quote;
          } else {
            b.type = BlockType.todo;
          }
          b.text = '';
          c.value = const TextEditingValue(text: '');
        });
      }
    }
    _changed();
  }

  void _split(NoteBlock b, String before, String after) {
    final i = _indexOf(b.id);
    final list = listBlockTypes.contains(b.type);
    if (list && before.trim().isEmpty && after.isEmpty) {
      // Enter on an empty list item ends the list (or steps out a level).
      setState(() {
        if (b.indent > 0) {
          b.indent--;
        } else {
          b.type = BlockType.paragraph;
        }
        b.text = '';
        _ctls[b.id]!.value = const TextEditingValue(text: '');
      });
      _changed(structural: true);
      return;
    }
    b.text = before;
    _ctls[b.id]!.value = TextEditingValue(text: before, selection: TextSelection.collapsed(offset: before.length));
    final next = NoteBlock(
      type: list ? b.type : BlockType.paragraph,
      indent: list ? b.indent : 0,
      text: after,
    );
    insertBlock(i + 1, next, focus: false);
    _focusBlock(next.id, offset: 0);
  }

  /// Backspace at the very start of a block.
  bool _backspaceAtStart(NoteBlock b) {
    final i = _indexOf(b.id);
    if (b.type != BlockType.paragraph) {
      setState(() {
        if (listBlockTypes.contains(b.type) && b.indent > 0) {
          b.indent--;
        } else {
          b.type = BlockType.paragraph;
        }
      });
      _changed(structural: true);
      return true;
    }
    if (i <= 0) return false;
    final prev = _blocks[i - 1];
    if (!prev.isTextual) {
      if (b.text.isEmpty) {
        _removeBlock(b.id);
        return true;
      }
      return false;
    }
    final join = prev.text.length;
    setState(() {
      prev.text = prev.text + b.text;
      _ctls[prev.id]?.text = prev.text;
      _blocks.removeAt(i);
      _ctls.remove(b.id)?.dispose();
    });
    _changed(structural: true);
    _focusBlock(prev.id, offset: join);
    return true;
  }

  KeyEventResult _onKey(NoteBlock b, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
    final c = _ctls[b.id];
    if (c == null) return KeyEventResult.ignored;
    final k = e.logicalKey;
    final shift = HardwareKeyboard.instance.isShiftPressed;
    final sel = c.selection;
    if (_slashBlock == b.id) {
      final n = _slashItems().length;
      if (k == LogicalKeyboardKey.arrowDown) {
        setState(() => _slashSel = n == 0 ? 0 : (_slashSel + 1) % n);
        return KeyEventResult.handled;
      }
      if (k == LogicalKeyboardKey.arrowUp) {
        setState(() => _slashSel = n == 0 ? 0 : (_slashSel - 1 + n) % n);
        return KeyEventResult.handled;
      }
      if (k == LogicalKeyboardKey.escape) {
        setState(() => _slashBlock = null);
        return KeyEventResult.handled;
      }
      if (k == LogicalKeyboardKey.enter) {
        _runSlash();
        return KeyEventResult.handled;
      }
    }
    if (k == LogicalKeyboardKey.enter && shift) {
      // Soft line break inside the block.
      _softBreak = true;
      final t = c.text;
      final o = sel.baseOffset.clamp(0, t.length);
      c.value = TextEditingValue(text: '${t.substring(0, o)}\n${t.substring(sel.extentOffset.clamp(o, t.length))}', selection: TextSelection.collapsed(offset: o + 1));
      _onBlockText(b, c.text);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.tab && listBlockTypes.contains(b.type)) {
      setState(() => b.indent = (b.indent + (shift ? -1 : 1)).clamp(0, 6));
      _changed(structural: true);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.backspace && sel.isCollapsed && sel.baseOffset == 0) {
      return _backspaceAtStart(b) ? KeyEventResult.handled : KeyEventResult.ignored;
    }
    final i = _indexOf(b.id);
    if (k == LogicalKeyboardKey.arrowUp && sel.isCollapsed && !c.text.substring(0, sel.baseOffset.clamp(0, c.text.length)).contains('\n')) {
      for (var j = i - 1; j >= 0; j--) {
        if (_blocks[j].isTextual) {
          _focusBlock(_blocks[j].id, end: true);
          return KeyEventResult.handled;
        }
      }
      _titleFocus.requestFocus();
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.arrowDown && sel.isCollapsed && !c.text.substring(sel.baseOffset.clamp(0, c.text.length)).contains('\n')) {
      for (var j = i + 1; j < _blocks.length; j++) {
        if (_blocks[j].isTextual) {
          _focusBlock(_blocks[j].id, offset: 0);
          return KeyEventResult.handled;
        }
      }
    }
    return KeyEventResult.ignored;
  }

  /// The active text controller (for toolbar formatting).
  TextEditingController? get _activeCtl => _activeId == null ? null : _ctls[_activeId];
  NoteBlock? get _activeBlock => _activeId == null ? null : _blocks.where((b) => b.id == _activeId).firstOrNull;

  void wrapSelection(String open, String close) {
    final c = _activeCtl;
    final b = _activeBlock;
    if (c == null || b == null) return;
    final s = c.selection;
    final r = toggleWrap(c.text, s.isValid ? s.start : c.text.length, s.isValid ? s.end : c.text.length, open, close);
    c.value = TextEditingValue(text: r.text, selection: TextSelection(baseOffset: r.start, extentOffset: r.end));
    _setBlockText(b, r.text);
    _focus[b.id]?.requestFocus();
  }

  void insertText(String text) {
    final c = _activeCtl;
    final b = _activeBlock;
    if (c == null || b == null) {
      final last = _blocks.lastWhere((x) => x.isTextual, orElse: () => _blocks.last);
      if (last.isTextual) {
        last.text = '${last.text}${last.text.isEmpty ? '' : ' '}$text';
        _ctls[last.id]?.text = last.text;
        setState(() {});
        _changed();
      } else {
        insertBlock(_blocks.length, NoteBlock(type: BlockType.paragraph, text: text));
      }
      return;
    }
    final s = c.selection;
    final start = s.isValid ? s.start : c.text.length;
    final end = s.isValid ? s.end : c.text.length;
    final t = c.text.replaceRange(start, end, text);
    c.value = TextEditingValue(text: t, selection: TextSelection.collapsed(offset: start + text.length));
    _setBlockText(b, t);
    _focus[b.id]?.requestFocus();
  }

  void _setBlockText(NoteBlock b, String t) {
    if (b.type == BlockType.callout || b.type == BlockType.toggle || b.isTextual || b.type == BlockType.code || b.type == BlockType.math) {
      b.text = t;
    }
    _changed();
  }

  void setBlockType(NoteBlock b, BlockType t, {int level = 1}) {
    setState(() {
      if (b.isTextual && (t == BlockType.paragraph || t == BlockType.heading || listBlockTypes.contains(t) || t == BlockType.quote)) {
        b.type = t;
        b.level = level;
      } else if (t == BlockType.callout || t == BlockType.toggle || t == BlockType.code) {
        b.type = t;
        if (t == BlockType.toggle && b.title.isEmpty) b.title = tr(context, 'Details', 'Detalles');
        _ctls.remove(b.id)?.dispose();
      }
    });
    _changed(structural: true);
  }

  /// Scrolls to the block at [index] and puts the caret in it.
  void jumpToBlock(int index) {
    if (index < 0 || index >= _blocks.length) return;
    if (_scroll.hasClients) {
      final pos = _scroll.position;
      final target = (pos.maxScrollExtent * index / _blocks.length.clamp(1, 1 << 30)).clamp(0.0, pos.maxScrollExtent);
      if (MediaQuery.of(context).disableAnimations) {
        _scroll.jumpTo(target);
      } else {
        unawaited(_scroll.animateTo(target, duration: const Duration(milliseconds: 250), curve: Curves.easeOut));
      }
    }
    final b = _blocks[index];
    if (b.isTextual && !_reading) _focusBlock(b.id, end: true);
  }

  void moveBlock(int from, int to) {
    if (from == to) return;
    setState(() {
      final b = _blocks.removeAt(from);
      _blocks.insert(to > from ? to - 1 : to, b);
    });
    _changed(structural: true);
  }

  // ─────────────────────────── Build ───────────────────────────

  /// Native spell check when the person keeps it on and the platform has a
  /// spell check service; otherwise the field runs without one.
  SpellCheckConfiguration get _spellCheck {
    final on = ref.read(studioSettingsProvider).spellcheck;
    if (!on || kIsWeb || !WidgetsBinding.instance.platformDispatcher.nativeSpellCheckServiceDefined) {
      return const SpellCheckConfiguration.disabled();
    }
    return const SpellCheckConfiguration();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(noteViewsProvider.select((all) => all.where((x) => x.id == widget.noteId).firstOrNull?.note), (_, n) => _onExternal(n));
    final v = ref.watch(noteViewsProvider.select((all) => all.where((x) => x.id == widget.noteId).firstOrNull));
    final cs = Theme.of(context).colorScheme;
    if (v == null || _base == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(PhosphorIcons.notepad(), size: 40, color: cs.outline),
            const SizedBox(height: 10),
            Text(v == null && ref.watch(allNotesProvider).hasValue ? tr(context, 'This note no longer exists.', 'Esta nota ya no existe.') : tr(context, 'Opening…', 'Abriendo…')),
            if (widget.standalone) ...[
              const SizedBox(height: 12),
              PrismButton(label: tr(context, 'Back', 'Volver'), onPressed: () => Navigator.of(context).maybePop()),
            ],
          ]),
        ),
      );
    }
    _mode ??= v.viewMode;
    final style = v.style;
    final colors = paperColorsFor(context, style, noteColor: v.color);
    final members = watchMembers(ref);
    final wide = MediaQuery.sizeOf(context).width >= 1100;
    final focusMode = _mode == NoteViewMode.focus || _mode == NoteViewMode.fullscreen;
    final split = _mode == NoteViewMode.split && MediaQuery.sizeOf(context).width >= 900;

    final page = _page(context, v, style, colors, members);
    final body = split
        ? Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: page),
            VerticalDivider(width: 1, color: cs.outlineVariant),
            Expanded(child: _ReadingCopy(state: this, view: v, style: style, colors: colors, members: members)),
          ])
        : page;

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyZ, control: true): undo,
        const SingleActivator(LogicalKeyboardKey.keyZ, meta: true): undo,
        const SingleActivator(LogicalKeyboardKey.keyY, control: true): redo,
        const SingleActivator(LogicalKeyboardKey.keyZ, control: true, shift: true): redo,
        const SingleActivator(LogicalKeyboardKey.keyZ, meta: true, shift: true): redo,
        const SingleActivator(LogicalKeyboardKey.keyB, control: true): () => wrapSelection('**', '**'),
        const SingleActivator(LogicalKeyboardKey.keyB, meta: true): () => wrapSelection('**', '**'),
        const SingleActivator(LogicalKeyboardKey.keyI, control: true): () => wrapSelection('*', '*'),
        const SingleActivator(LogicalKeyboardKey.keyI, meta: true): () => wrapSelection('*', '*'),
        const SingleActivator(LogicalKeyboardKey.keyU, control: true): () => wrapSelection('<u>', '</u>'),
        const SingleActivator(LogicalKeyboardKey.keyU, meta: true): () => wrapSelection('<u>', '</u>'),
        const SingleActivator(LogicalKeyboardKey.keyS, control: true): _saveNow,
        const SingleActivator(LogicalKeyboardKey.keyS, meta: true): _saveNow,
        const SingleActivator(LogicalKeyboardKey.keyE, control: true, shift: true): () => setMode(_reading ? NoteViewMode.standard : NoteViewMode.reading),
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (_mode == NoteViewMode.fullscreen || _mode == NoteViewMode.focus) setMode(NoteViewMode.standard);
        },
      },
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (!focusMode) _TopBar(state: this, view: v),
        if (focusMode)
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                _StatusText(state: _state, savedAt: _savedAt),
                PrismIconButton(icon: PhosphorIcons.cornersIn(), tooltip: tr(context, 'Leave focus mode', 'Salir del modo enfoque'), onPressed: () => setMode(NoteViewMode.standard)),
              ]),
            ),
          ),
        if (_state == SaveState.conflict) _ConflictBar(onResolve: _resolve),
        if (_state == SaveState.deleted)
          _Banner(
            icon: PhosphorIcons.warning(),
            text: tr(context, 'This note was deleted elsewhere. Your text is kept as a draft on this device.', 'Esta nota se eliminó en otro lugar. Tu texto se guarda como borrador en este dispositivo.'),
            actions: [
              PrismButton(label: tr(context, 'Save as new note', 'Guardar como nota nueva'), density: PrismControlDensity.compact, onPressed: () async {
                final id = await _studio.create(title: _title.text.trim(), body: blocksToMarkdown(_blocks), useFronter: false, memberId: _base?.memberId);
                if (id != null) widget.onOpenNote?.call(id);
              }),
            ],
          ),
        if (_draft != null) _DraftBar(state: this),
        if (_state == SaveState.failed)
          _Banner(
            icon: PhosphorIcons.cloudSlash(),
            text: tr(context, 'Couldn\'t save. Your text is safe on this device; we\'ll keep trying.', 'No se pudo guardar. Tu texto está a salvo en este dispositivo; seguiremos intentándolo.'),
            actions: [PrismButton(label: tr(context, 'Try again', 'Reintentar'), density: PrismControlDensity.compact, onPressed: _saveNow)],
          ),
        // On phones the formatting bar appears once you start writing.
        if (!focusMode && !_reading && (MediaQuery.sizeOf(context).width >= 600 || _activeId != null)) _Toolbar(state: this),
        Expanded(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: body),
            if (_panel && wide && !focusMode) ...[
              VerticalDivider(width: 1, color: cs.outlineVariant),
              SizedBox(width: 300, child: NoteSidePanel(state: this, view: v)),
            ],
          ]),
        ),
      ]),
    );
  }

  void _saveNow() {
    _saveTimer?.cancel();
    if (_state == SaveState.failed) _state = SaveState.pending;
    _dirty = true;
    unawaited(_save());
  }

  void setMode(String m) {
    setState(() => _mode = m);
    unawaited(ref.read(noteActionsProvider).setMeta(widget.noteId, {NoteX.view: m == NoteViewMode.standard ? null : m}));
  }

  void togglePanel() {
    final wide = MediaQuery.sizeOf(context).width >= 1100;
    if (wide) {
      setState(() => _panel = !_panel);
    } else {
      final v = ref.read(noteViewsProvider).where((x) => x.id == widget.noteId).firstOrNull;
      if (v == null) return;
      unawaited(PrismSheet.showFullScreen(context: context, builder: (ctx, scroll) => NoteSidePanel(state: this, view: v, scroll: scroll)));
    }
  }

  Widget _page(BuildContext context, NoteView v, NoteStyle style, PaperColors colors, Map<String, Member> members) {
    final theme = Theme.of(context);
    final compact = _mode == NoteViewMode.compact;
    final wideMode = _mode == NoteViewMode.wide || _mode == NoteViewMode.fullscreen;
    final maxW = wideMode ? (style.maxWidth == double.infinity ? double.infinity : style.maxWidth + 260) : style.maxWidth;
    final base = noteFontStyle(style.font, theme.textTheme.bodyLarge!.copyWith(fontSize: compact ? style.size - 2 : style.size, height: compact ? 1.3 : style.lineHeight, color: colors.ink));
    final look = NoteLook(colors: colors, style: style, base: base, members: members, paraGap: compact ? 2 : style.paragraph / 2, showAuthors: v.blockAuthors ?? ref.watch(studioSettingsProvider).blockAuthorsDefault);
    final margin = compact ? 12.0 : style.margin;
    final pattern = v.paper;
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    return LayoutBuilder(builder: (context, c) {
      final pad = c.maxWidth < 600 ? margin.clamp(8.0, 24.0) : margin;
      return ColoredBox(
        color: colors.paper,
        child: CustomPaint(
          painter: PaperPainter(pattern: pattern, texture: style.texture, line: colors.line, step: (base.fontSize ?? 16) * (base.height ?? 1.5)),
          child: Stack(children: [
            if (style.background != null)
              Positioned.fill(child: Opacity(opacity: 0.12, child: NoteMedia(src: style.background!, fit: BoxFit.cover))),
            Scrollbar(
              controller: _scroll,
              child: CustomScrollView(
                controller: _scroll,
                slivers: [
                  if (v.cover != null && !compact)
                    SliverToBoxAdapter(
                      child: SizedBox(height: c.maxWidth < 600 ? 140 : 200, child: NoteMedia(src: v.cover!, fit: BoxFit.cover)),
                    ),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(pad, compact ? 10 : 22, pad, 6),
                    sliver: SliverToBoxAdapter(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: maxW),
                          child: _Header(state: this, view: v, look: look),
                        ),
                      ),
                    ),
                  ),
                  if (_reading)
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(pad, 0, pad, 120),
                      sliver: SliverList.builder(
                        itemCount: _blocks.length,
                        itemBuilder: (context, i) => Center(
                          child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxW), child: ReadBlock(block: _blocks[i], look: look, state: this, index: i)),
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(pad, 0, pad, 160),
                      sliver: SliverReorderableList(
                        itemCount: _blocks.length,
                        onReorderItem: (o, n) => moveBlock(o, n > o ? n + 1 : n),
                        proxyDecorator: (child, _, _) => Material(color: Colors.transparent, elevation: reduceMotion ? 0 : 2, child: child),
                        itemBuilder: (context, i) {
                          final b = _blocks[i];
                          return Center(
                            key: ValueKey(b.id),
                            child: ConstrainedBox(
                              constraints: BoxConstraints(maxWidth: maxW),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                                EditBlock(block: b, index: i, look: look, state: this),
                                if (_slashBlock == b.id) _SlashMenu(state: this),
                              ]),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          ]),
        ),
      );
    });
  }
}

/// Look values passed down to blocks.
class NoteLook {
  const NoteLook({required this.colors, required this.style, required this.base, required this.members, required this.paraGap, required this.showAuthors});
  final PaperColors colors;
  final NoteStyle style;
  final TextStyle base;
  final Map<String, Member> members;
  final double paraGap;
  final bool showAuthors;

  TextStyle heading(int level) {
    final size = (base.fontSize ?? 16) * switch (level) { 1 => 1.9, 2 => 1.55, 3 => 1.3, 4 => 1.15, 5 => 1.05, _ => 0.95 };
    var s = base.copyWith(fontSize: size, fontWeight: level <= 2 ? FontWeight.w700 : FontWeight.w600, height: 1.25);
    switch (style.headings) {
      case 'serif':
        s = s.copyWith(fontFamily: 'serif', fontFamilyFallback: const ['Georgia', 'Times New Roman']);
      case 'accent':
        s = s.copyWith(color: colors.accent);
      case 'caps':
        s = s.copyWith(letterSpacing: 1.2, fontSize: size * 0.85);
      case 'underlined':
        s = s.copyWith(decoration: TextDecoration.underline, decorationColor: colors.accent.withValues(alpha: 0.6), decorationThickness: 2);
    }
    if (level == 6) s = s.copyWith(color: colors.ink.withValues(alpha: 0.7));
    return s;
  }
}

/// Code with simple syntax colouring.
class CodeHighlightController extends TextEditingController {
  CodeHighlightController({super.text, this.lang = ''});
  String lang;
  Color keyword = Colors.purple, string = Colors.green, comment = Colors.grey, number = Colors.orange, type = Colors.teal;

  @override
  TextSpan buildTextSpan({required BuildContext context, TextStyle? style, required bool withComposing}) {
    final base = style ?? const TextStyle();
    return TextSpan(style: base, children: [
      for (final (t, k) in highlightCode(text, lang))
        TextSpan(
          text: t,
          style: switch (k) {
            CodeTok.keyword => base.copyWith(color: keyword, fontWeight: FontWeight.w600),
            CodeTok.string => base.copyWith(color: string),
            CodeTok.comment => base.copyWith(color: comment, fontStyle: FontStyle.italic),
            CodeTok.number => base.copyWith(color: number),
            CodeTok.type => base.copyWith(color: type),
            _ => base,
          },
        ),
    ]);
  }
}

/// Media from any Prism source: the media library (`file:`, `att:`…),
/// Prism images, recorded audio, videos, or an older note's library tag.
class NoteMedia extends ConsumerWidget {
  const NoteMedia({super.key, required this.src, this.fit = BoxFit.contain, this.height});
  final String src;
  final BoxFit fit;
  final double? height;

  static final _uuid = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (src.startsWith('video:') || src.startsWith('audio:') || _uuid.hasMatch(src)) {
      return PrismMediaView(id: src, fit: fit, height: height);
    }
    if (src.contains(':')) {
      final e = ref.watch(mediaEntryProvider(src));
      if (e != null) {
        return LayoutBuilder(builder: (context, c) => MediaThumb(entry: e, size: c.maxWidth.isFinite ? c.maxWidth : 600, fit: fit, radius: 0, showType: false));
      }
      return _missing(context);
    }
    // An image tag from the older note editor.
    return PrismMarkdownText(data: '![]($src)');
  }

  Widget _missing(BuildContext context) => Container(
    height: 80,
    alignment: Alignment.center,
    color: lookFillOf(context, Theme.of(context).colorScheme.surfaceContainerHighest),
    child: Text(tr(context, 'File not on this device', 'Archivo no disponible en este dispositivo'), style: Theme.of(context).textTheme.bodySmall),
  );
}
