// Journal editor, quick write and entry page.
import 'package:prism_plurality/shared/widgets/prism_reveal.dart';
import 'dart:async';
import 'dart:typed_data';

import 'package:prism_plurality/features/boards/providers/board_posts_providers.dart';
import 'package:prism_plurality/features/experiences/color_sheet.dart';
import 'package:prism_plurality/features/journal/jx/jx_data.dart';
import 'package:prism_plurality/features/journal/jx/jx_library.dart';
import 'package:prism_plurality/features/journal/jx/jx_widgets.dart';
import 'package:prism_plurality/features/journal/utils/journal_stats.dart';
import 'package:prism_plurality/features/links/models/record_ref.dart';
import 'package:prism_plurality/features/links/widgets/related_records.dart';
import 'package:prism_plurality/features/media_hub/media_data.dart';
import 'package:prism_plurality/features/media_hub/views/media_picker.dart';
import 'package:prism_plurality/features/scrapbook/scrap_draw.dart';
import 'package:prism_plurality/features/social/services/social_media.dart';
import 'package:prism_plurality/shared/fonts/prism_fonts.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/member_search_sheet.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/shared/widgets/prism_expandable_section.dart';

/// Fonts offered for entries and text spans (all from the app catalog).
const jxFonts = [
  'Lora',
  'Merriweather',
  'EB Garamond',
  'Playfair Display',
  'Inter',
  'Caveat',
  'Patrick Hand',
  'Indie Flower',
  'Dancing Script',
  'Special Elite',
  'Courier Prime',
  'JetBrains Mono',
];

void jxLoadFont(String? family) {
  if (family != null) unawaited(PrismFonts.ensureLoaded('g:$family'));
}

const _emojiPalette =
    '😀😊🥰😌😴🥲😢😭😤😡😱🤔🤗🙃😶‍🌫️🫠❤️🧡💛💚💙💜🖤🤍✨⭐🌙☀️🌈🌧️❄️🔥🌊🌸🌿🍂🍄🐾🦋🐱🐶☕🍰🎵🎨📚✏️💡🎉🏆🕯️🫂👥🧸🎁🗝️🪞🧩';

List<String> _emojiList() {
  final out = <String>[];
  final it = _emojiPalette.runes.iterator;
  final b = StringBuffer();
  while (it.moveNext()) {
    final c = String.fromCharCode(it.current);
    if (it.current == 0x200D || it.current == 0xFE0F || (it.current >= 0x1F3FB && it.current <= 0x1F3FF)) {
      b.write(c);
      continue;
    }
    if (b.isNotEmpty && !b.toString().endsWith('‍')) {
      out.add(b.toString());
      b.clear();
    }
    b.write(c);
  }
  if (b.isNotEmpty) out.add(b.toString());
  return out;
}

Future<String?> showJxEditor(
  BuildContext context, {
  TrackerRecord? editing,
  String? title,
  String? body,
  String? type,
  String? prompt,
  String? templateId,
  String? categoryId,
  String? collectionId,
  DateTime? date,
  int? mood,
  List<String> media = const [],
  bool focus = false,
}) => PrismSheet.showFullScreen<String>(
  context: context,
  builder: (ctx, scroll) => JxEditor(
    editing: editing,
    initialTitle: title,
    initialBody: body,
    initialType: type,
    prompt: prompt,
    templateId: templateId,
    categoryId: categoryId,
    collectionId: collectionId,
    date: date,
    mood: mood,
    media: media,
    focus: focus,
    scroll: scroll,
  ),
);

class JxEditor extends ConsumerStatefulWidget {
  const JxEditor({
    super.key,
    this.editing,
    this.initialTitle,
    this.initialBody,
    this.initialType,
    this.prompt,
    this.templateId,
    this.categoryId,
    this.collectionId,
    this.date,
    this.mood,
    this.media = const [],
    this.focus = false,
    this.scroll,
  });
  final TrackerRecord? editing;
  final String? initialTitle;
  final String? initialBody;
  final String? initialType;
  final String? prompt;
  final String? templateId;
  final String? categoryId;
  final String? collectionId;
  final DateTime? date;
  final int? mood;
  final List<String> media;
  final bool focus;
  final ScrollController? scroll;

  @override
  ConsumerState<JxEditor> createState() => _JxEditorState();
}

class _JxEditorState extends ConsumerState<JxEditor> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  final _undo = UndoHistoryController();
  final _bodyFocus = FocusNode();
  final _location = TextEditingController();
  final _people = TextEditingController();
  final _tags = TextEditingController();
  final _cw = TextEditingController();
  late final JxActions _actions;
  late final JxSettings _s;

  late DateTime _at;
  List<String> _authors = [];
  bool _anon = false;
  String _type = 'journal';
  int? _mood, _intensity, _energy;
  String? _weather;
  Set<String> _activities = {}, _sensations = {}, _wellbeing = {}, _collections = {}, _fronting = {};
  Map<String, String> _custom = {};
  bool _private = false, _locked = false, _favorite = false;
  String? _cover, _font, _category, _prompt;
  int? _color;
  List<String> _attached = [];
  bool _focusMode = false, _preview = false;
  TrackerRecord? _draft;
  Timer? _timer;
  bool _dirty = false, _saving = false;

  bool get _isNew => widget.editing == null;
  bool get _editingDraft => widget.editing?.flag('draft') ?? false;

  @override
  void initState() {
    super.initState();
    _actions = ref.read(jxActionsProvider);
    _s = ref.read(jxSettingsProvider);
    _focusMode = widget.focus;
    final e = widget.editing == null ? null : JxEntry(widget.editing!);
    if (e != null) {
      _title.text = e.title;
      _body.text = e.body;
      _at = e.at;
      _authors = e.authors.toList();
      _anon = e.anonymous;
      _type = e.type;
      _mood = e.mood;
      _intensity = e.intensity;
      _energy = e.energy;
      _weather = e.weather;
      _location.text = e.location ?? '';
      _activities = e.activities.toSet();
      _people.text = e.people.join(', ');
      _fronting = e.fronting.toSet();
      _sensations = e.sensations.toSet();
      _wellbeing = e.wellbeing.toSet();
      _tags.text = e.tags.join(', ');
      _collections = e.collections.toSet();
      _custom = Map.of(e.custom);
      _cw.text = e.cw ?? '';
      _private = e.isPrivate;
      _locked = e.locked;
      _favorite = e.favorite;
      _cover = e.cover;
      _attached = e.attached.toList();
      _font = e.f['font'] as String?;
      _category = e.category;
      _prompt = e.prompt;
      _color = e.color;
      if (e.draft) _draft = widget.editing;
    } else {
      _at = widget.date ?? DateTime.now();
      _type = widget.initialType ?? _s.defaultType;
      _mood = widget.mood;
      _private = _s.defaultPrivate;
      _category = widget.categoryId;
      _prompt = widget.prompt;
      _attached = widget.media.toList();
      if (widget.collectionId != null) _collections = {widget.collectionId!};
      _font = _s.editorFont;
      final me = currentFronterId(ref);
      switch (_s.authorMode) {
        case 'anon':
          _anon = true;
        case 'manual':
          break;
        default:
          if (me != null) _authors = [me];
      }
      try {
        _fronting = ref.read(currentFronterMemberIdsProvider).toSet();
      } catch (_) {}
      _title.text = widget.initialTitle ?? '';
      var body = widget.initialBody ?? '';
      if (widget.templateId != null) {
        final t = ref.read(jxTemplatesProvider).where((x) => x.id == widget.templateId).firstOrNull;
        if (t != null) {
          body = body.isEmpty ? t.body : '$body\n\n${t.body}';
          if (widget.initialType == null) _type = t.type;
          if (_title.text.isEmpty) _title.text = t.name;
        }
      }
      if (_prompt != null && body.isEmpty) body = '> $_prompt\n\n';
      _body.text = body;
    }
    jxLoadFont(_font);
    _title.addListener(_changed);
    _body.addListener(_changed);
  }

  void _changed() {
    _dirty = true;
    if (!_s.autosave || (!_isNew && !_editingDraft)) return;
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 2), _autosave);
  }

  bool get _empty => _title.text.trim().isEmpty && _body.text.trim().isEmpty && _attached.isEmpty;

  Map<String, Object?> _fields() {
    List<String>? l(Iterable<String> x) => x.isEmpty ? null : x.toList();
    String? t(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    final people = _people.text.split(',').map((x) => x.trim()).where((x) => x.isNotEmpty);
    return {
      'v': jxSchemaVersion,
      'type': _type,
      'authors': _anon || _authors.length < 2 ? null : _authors,
      'anon': _anon ? true : null,
      JournalField.mood: _mood,
      'intensity': _intensity,
      'energy': _energy,
      'weather': _weather,
      'location': t(_location),
      'activities': l(_activities),
      'people': l(people),
      'fronting': l(_fronting),
      'sensations': l(_sensations),
      'wellbeing': l(_wellbeing),
      'collections': l(_collections),
      'custom': _custom.isEmpty ? null : _custom,
      'cw': t(_cw),
      'locked': _locked ? true : null,
      'fav': _favorite ? true : null,
      'cover': _cover,
      'media': l(_attached),
      'font': _font,
      JournalField.category: _category,
      JournalField.prompt: _prompt,
      JournalField.color: _color,
    };
  }

  List<String> get _tagList =>
      _tags.text.split(RegExp(r'[,#]')).map((x) => x.trim()).where((x) => x.isNotEmpty).toList();

  TrackerRecord _apply(TrackerRecord base, {required bool draft}) => base
      .copyWith(
        title: _title.text,
        body: _body.text,
        occurredAt: _at,
        memberId: _anon ? null : _authors.firstOrNull,
        tags: _tagList,
        isPrivate: _private,
      )
      .withFields({..._fields(), 'draft': draft ? true : null});

  Future<void> _autosave() async {
    if (_empty || _saving) return;
    final d = _draft;
    if (d == null) {
      _draft = await _actions.createEntry(
        title: _title.text,
        body: _body.text,
        at: _at,
        authors: _authors,
        anonymous: _anon,
        tags: _tagList,
        isPrivate: _private,
        fields: {..._fields(), 'draft': true},
      );
    } else {
      final next = _apply(d, draft: true);
      _draft = next;
      await _actions.save(next);
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_empty) {
      PrismToast.show(context, message: tr(context, 'Write something first', 'Escribe algo primero'));
      return;
    }
    _saving = true;
    _timer?.cancel();
    String id;
    final original = widget.editing;
    if (original != null && !_editingDraft) {
      await _actions.saveEntry(original, _apply(original, draft: false), keep: _s.versionsKept);
      id = original.id;
    } else if (_draft != null) {
      await _actions.save(_apply(_draft!, draft: false));
      id = _draft!.id;
    } else {
      final r = await _actions.createEntry(
        title: _title.text,
        body: _body.text,
        at: _at,
        authors: _authors,
        anonymous: _anon,
        tags: _tagList,
        isPrivate: _private,
        fields: _fields(),
      );
      id = r.id;
    }
    _dirty = false;
    if (mounted) Navigator.of(context).pop(id);
  }

  @override
  void dispose() {
    _timer?.cancel();
    // Keep unsaved words of a new entry as a draft.
    if (_dirty && !_saving && _s.autosave && (_isNew || _editingDraft) && !_empty) {
      unawaited(_autosave());
    }
    _title.dispose();
    _body.dispose();
    _undo.dispose();
    _bodyFocus.dispose();
    _location.dispose();
    _people.dispose();
    _tags.dispose();
    _cw.dispose();
    super.dispose();
  }

  // ── Text editing helpers ──────────────────────────────────────────────────

  TextSelection get _sel {
    final s = _body.selection;
    return s.isValid ? s : TextSelection.collapsed(offset: _body.text.length);
  }

  void _wrap(String left, [String? right]) {
    final r = right ?? left;
    final text = _body.text;
    final sel = _sel;
    final inner = sel.textInside(text);
    _body.value = TextEditingValue(
      text: sel.textBefore(text) + left + inner + r + sel.textAfter(text),
      selection: inner.isEmpty
          ? TextSelection.collapsed(offset: sel.start + left.length)
          : TextSelection(
              baseOffset: sel.start + left.length,
              extentOffset: sel.start + left.length + inner.length,
            ),
    );
    _bodyFocus.requestFocus();
  }

  void _linePrefix(String prefix, {bool numbered = false, bool remove = false}) {
    final text = _body.text;
    final sel = _sel;
    final start = text.lastIndexOf('\n', sel.start == 0 ? 0 : sel.start - 1) + 1;
    var end = text.indexOf('\n', sel.end);
    if (end < 0) end = text.length;
    final lines = text.substring(start, end).split('\n');
    final pattern = numbered ? RegExp(r'^\d+\.\s') : RegExp('^${RegExp.escape(prefix)}');
    final all = remove || lines.every(pattern.hasMatch);
    final out = [
      for (final (i, l) in lines.indexed)
        all ? l.replaceFirst(pattern, '') : '${numbered ? '${i + 1}. ' : prefix}$l',
    ].join('\n');
    _body.value = TextEditingValue(
      text: text.replaceRange(start, end, out),
      selection: TextSelection.collapsed(offset: start + out.length),
    );
    _bodyFocus.requestFocus();
  }

  void _insert(String block, {bool asBlock = true}) {
    final text = _body.text;
    final sel = _sel;
    final before = sel.textBefore(text);
    final lead = !asBlock || before.isEmpty || before.endsWith('\n') ? '' : '\n';
    final insert = asBlock ? '$lead$block\n' : block;
    _body.value = TextEditingValue(
      text: before + insert + sel.textAfter(text),
      selection: TextSelection.collapsed(offset: before.length + insert.length),
    );
    _bodyFocus.requestFocus();
  }

  Future<void> _insertMedia(List<String> ids) async {
    for (final id in ids) {
      _insert(jxMediaTag(id));
    }
  }

  Future<void> _pickColor() async {
    final cs = Theme.of(context).colorScheme;
    final options = [
      ('primary', tr(context, 'Accent', 'Acento'), cs.primary),
      ('secondary', tr(context, 'Secondary', 'Secundario'), cs.secondary),
      ('tertiary', tr(context, 'Tertiary', 'Terciario'), cs.tertiary),
      ('error', tr(context, 'Alert', 'Alerta'), cs.error),
      ('muted', tr(context, 'Muted', 'Atenuado'), cs.onSurfaceVariant),
    ];
    final key = await PrismSheet.show<String>(
      context: context,
      title: tr(context, 'Text colour', 'Color del texto'),
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (k, label, c) in options)
            PrismListRow(
              leading: CircleAvatar(radius: 10, backgroundColor: c),
              title: Text(label),
              onTap: () => Navigator.of(ctx).pop(k),
            ),
          PrismListRow(
            leading: const Icon(Icons.palette_outlined),
            title: Text(tr(ctx, 'Custom colour…', 'Color personalizado…')),
            onTap: () async {
              final picked = await showPrismColorPicker(context: ctx, initial: cs.primary);
              if (picked != null && ctx.mounted) {
                Navigator.of(ctx).pop('#${(picked.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}');
              }
            },
          ),
        ],
      ),
    );
    if (key != null) _wrap('{color:$key}', '{/color}');
  }

  Future<void> _pickFont({bool span = true}) async {
    final f = await PrismSheet.show<String>(
      context: context,
      title: span
          ? tr(context, 'Font for selection', 'Fuente de la selección')
          : tr(context, 'Entry font', 'Fuente de la entrada'),
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!span)
            PrismListRow(
              title: Text(tr(ctx, 'App default', 'Predeterminada')),
              onTap: () => Navigator.of(ctx).pop(''),
            ),
          for (final fam in jxFonts)
            PrismListRow(
              title: Text(fam, style: TextStyle(fontFamily: fam, fontSize: 18)),
              onTap: () => Navigator.of(ctx).pop(fam),
            ),
        ],
      ),
    );
    if (f == null) return;
    if (span) {
      if (f.isEmpty) return;
      jxLoadFont(f);
      _wrap('{font:$f}', '{/font}');
    } else {
      jxLoadFont(f.isEmpty ? null : f);
      setState(() => _font = f.isEmpty ? null : f);
    }
  }

  Future<void> _insertLink() async {
    final label = TextEditingController(text: _sel.textInside(_body.text));
    final url = TextEditingController();
    final ok = await PrismDialog.show<bool>(
      context: context,
      title: tr(context, 'Insert link', 'Insertar enlace'),
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PrismTextField(controller: label, labelText: tr(ctx, 'Text', 'Texto')),
          const SizedBox(height: 8),
          PrismTextField(controller: url, labelText: 'URL', keyboardType: TextInputType.url),
        ],
      ),
      actions: [
        Builder(
          builder: (ctx) => PrismButton(
            label: tr(ctx, 'Cancel', 'Cancelar'),
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
        ),
        Builder(
          builder: (ctx) => PrismButton(
            label: tr(ctx, 'Insert', 'Insertar'),
            tone: PrismButtonTone.filled,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ),
      ],
    );
    final u = url.text.trim();
    if (ok == true && u.isNotEmpty) {
      final href = u.contains('://') ? u : 'https://$u';
      final text = _body.text;
      final sel = _sel;
      final link = '[${label.text.trim().isEmpty ? u : label.text.trim()}]($href)';
      _body.value = TextEditingValue(
        text: sel.textBefore(text) + link + sel.textAfter(text),
        selection: TextSelection.collapsed(offset: sel.start + link.length),
      );
    }
    label.dispose();
    url.dispose();
  }

  Future<void> _mention() async {
    final members = ref.read(activeMembersProvider).value ?? const [];
    final picked = await MemberSearchSheet.showMulti(
      context,
      members: members,
      termPlural: tr(context, 'headmates', 'integrantes'),
    );
    if (picked == null) return;
    _insert(picked.map((id) => '@[$id]').join(' '), asBlock: false);
  }

  Future<void> _emoji() async {
    final e = await PrismSheet.show<String>(
      context: context,
      title: tr(context, 'Emoji & stickers', 'Emojis y stickers'),
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              for (final x in _emojiList())
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => Navigator.of(ctx).pop(x),
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: Text(x, style: const TextStyle(fontSize: 26)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          PrismButton(
            label: tr(ctx, 'Sticker from library', 'Sticker de la biblioteca'),
            icon: Icons.emoji_emotions_outlined,
            onPressed: () => Navigator.of(ctx).pop('__sticker'),
          ),
        ],
      ),
    );
    if (e == null || !mounted) return;
    if (e == '__sticker') {
      final ids = await showMediaPicker(context, ref, groups: {MediaGroup.stickers, MediaGroup.emojis});
      if (ids != null) await _insertMedia(ids);
    } else {
      _insert(e, asBlock: false);
    }
  }

  Future<void> _addMedia(String kind) async {
    switch (kind) {
      case 'image':
        final ids = await PrismMedia.pickImages(ref);
        await _insertMedia(ids);
      case 'camera':
        final id = await PrismMedia.pickImage(ref, camera: true);
        if (id != null) await _insertMedia([id]);
      case 'video':
        final id = await PrismMedia.pickVideo(ref);
        if (id != null) await _insertMedia([id]);
      case 'audio':
        if (!mounted) return;
        final id = await PrismMedia.recordAudio(context);
        if (id != null) await _insertMedia([id]);
      case 'audioFile':
        final id = await PrismMedia.pickAudio();
        if (id != null) await _insertMedia([id]);
      case 'library':
        if (!mounted) return;
        final ids = await showMediaPicker(context, ref, multiple: true);
        if (ids != null) await _insertMedia(ids);
      case 'collage':
        final ids = await PrismMedia.pickImages(ref);
        if (ids.length > 1) {
          _insert(
            '| ${ids.map((_) => ' ').join(' | ')} |\n|${ids.map((_) => ' --- ').join('|')}|\n| ${ids.map(jxMediaTag).join(' | ')} |',
          );
        } else {
          await _insertMedia(ids);
        }
      case 'draw':
        if (!mounted) return;
        final png = await ScrapDrawingPad.show(context);
        if (png == null) return;
        final id = await ref.read(socialMediaStoreProvider).addImage(Uint8List.fromList(png));
        if (id != null) await _insertMedia([id]);
    }
  }

  Future<void> _mediaMenu() async {
    final k = await PrismSheet.show<String>(
      context: context,
      title: tr(context, 'Add to entry', 'Añadir a la entrada'),
      builder: (ctx) {
        Widget row(String k, IconData i, String en, String es) => PrismListRow(
          leading: Icon(i),
          title: Text(tr(ctx, en, es)),
          onTap: () => Navigator.of(ctx).pop(k),
        );
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            row('image', Icons.image_outlined, 'Photos & GIFs', 'Fotos y GIFs'),
            row('camera', Icons.photo_camera_outlined, 'Camera', 'Cámara'),
            row('video', Icons.videocam_outlined, 'Video', 'Video'),
            row('audio', Icons.mic_none, 'Record voice', 'Grabar voz'),
            row('audioFile', Icons.audio_file_outlined, 'Audio file', 'Archivo de audio'),
            row('draw', Icons.brush_outlined, 'Drawing', 'Dibujo'),
            row('collage', Icons.dashboard_outlined, 'Collage', 'Collage'),
            row(
              'library',
              Icons.perm_media_outlined,
              'From media library (files too)',
              'De la biblioteca (también archivos)',
            ),
          ],
        );
      },
    );
    if (k != null) await _addMedia(k);
  }

  Future<void> _headingMenu() async {
    final h = await PrismSheet.show<String>(
      context: context,
      title: tr(context, 'Heading', 'Título'),
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (p, s) in [('# ', 24.0), ('## ', 20.0), ('### ', 17.0)])
            PrismListRow(
              title: Text(
                '${tr(ctx, 'Heading', 'Título')} ${p.trim().length}',
                style: TextStyle(fontSize: s, fontWeight: FontWeight.w700),
              ),
              onTap: () => Navigator.of(ctx).pop(p),
            ),
          PrismListRow(
            title: Text(tr(ctx, 'Small text', 'Texto pequeño')),
            onTap: () => Navigator.of(ctx).pop('-# '),
          ),
          PrismListRow(
            title: Text(tr(ctx, 'Larger text', 'Texto grande')),
            onTap: () => Navigator.of(ctx).pop('lg'),
          ),
          PrismListRow(
            title: Text(tr(ctx, 'Huge text', 'Texto enorme')),
            onTap: () => Navigator.of(ctx).pop('xl'),
          ),
          PrismListRow(
            title: Text(tr(ctx, 'Smaller text', 'Texto menor')),
            onTap: () => Navigator.of(ctx).pop('sm'),
          ),
        ],
      ),
    );
    if (h == null) return;
    if (h.length == 2 && !h.contains('#')) {
      _wrap('{size:$h}', '{/size}');
    } else {
      _linePrefix(h);
    }
  }

  Future<void> _blockMenu() async {
    final k = await PrismSheet.show<String>(
      context: context,
      title: tr(context, 'Insert block', 'Insertar bloque'),
      builder: (ctx) {
        Widget row(String k, IconData i, String en, String es) => PrismListRow(
          leading: Icon(i),
          title: Text(tr(ctx, en, es)),
          onTap: () => Navigator.of(ctx).pop(k),
        );
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            row('table', Icons.table_chart_outlined, 'Table', 'Tabla'),
            row('collapse', Icons.unfold_more, 'Collapsible section', 'Sección plegable'),
            row('spoiler', Icons.visibility_off_outlined, 'Spoiler', 'Spoiler'),
            row('center', Icons.format_align_center, 'Centre text', 'Centrar texto'),
            row('right', Icons.format_align_right, 'Align right', 'Alinear a la derecha'),
            row('divider', Icons.horizontal_rule, 'Divider', 'Separador'),
            row('code', Icons.code, 'Code', 'Código'),
          ],
        );
      },
    );
    if (!mounted) return;
    switch (k) {
      case 'table':
        _insert('| Column | Column |\n| --- | --- |\n|  |  |\n|  |  |');
      case 'collapse':
        _insert(':::collapse ${tr(context, 'Details', 'Detalles')}\n${_sel.textInside(_body.text)}\n:::');
      case 'spoiler':
        _wrap('||');
      case 'center' || 'right':
        _insert(':::$k\n${_sel.textInside(_body.text)}\n:::');
      case 'divider':
        _insert('\n---');
      case 'code':
        _wrap('`');
    }
  }

  // ── UI ────────────────────────────────────────────────────────────────────

  Widget _toolbar() {
    final cs = Theme.of(context).colorScheme;
    Widget b(IconData i, String en, String es, VoidCallback f) =>
        PrismIconButton(icon: i, tooltip: tr(context, en, es), size: 40, iconSize: 20, onPressed: f);
    return Material(
      color: lookFillOf(context, cs.surfaceContainerHigh),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: ValueListenableBuilder<UndoHistoryValue>(
          valueListenable: _undo,
          builder: (context, u, _) => Row(
            children: [
              PrismIconButton(
                icon: Icons.undo,
                tooltip: tr(context, 'Undo', 'Deshacer'),
                size: 40,
                iconSize: 20,
                enabled: u.canUndo,
                onPressed: _undo.undo,
              ),
              PrismIconButton(
                icon: Icons.redo,
                tooltip: tr(context, 'Redo', 'Rehacer'),
                size: 40,
                iconSize: 20,
                enabled: u.canRedo,
                onPressed: _undo.redo,
              ),
              b(Icons.add_photo_alternate_outlined, 'Add media', 'Añadir media', _mediaMenu),
              b(Icons.title, 'Heading & size', 'Título y tamaño', _headingMenu),
              b(Icons.format_bold, 'Bold', 'Negrita', () => _wrap('**')),
              b(Icons.format_italic, 'Italic', 'Cursiva', () => _wrap('_')),
              b(Icons.format_underline, 'Underline', 'Subrayado', () => _wrap('++')),
              b(Icons.format_strikethrough, 'Strikethrough', 'Tachado', () => _wrap('~~')),
              b(Icons.border_color_outlined, 'Highlight', 'Resaltar', () => _wrap('==')),
              b(Icons.format_color_text, 'Text colour', 'Color del texto', _pickColor),
              b(Icons.font_download_outlined, 'Font', 'Fuente', _pickFont),
              b(Icons.format_list_bulleted, 'Bulleted list', 'Lista', () => _linePrefix('- ')),
              b(
                Icons.format_list_numbered,
                'Numbered list',
                'Lista numerada',
                () => _linePrefix('', numbered: true),
              ),
              b(Icons.checklist, 'Checklist', 'Lista de tareas', () => _linePrefix('- [ ] ')),
              b(Icons.format_quote, 'Quote', 'Cita', () => _linePrefix('> ')),
              b(Icons.format_indent_increase, 'Indent', 'Sangría', () => _linePrefix(' ')),
              b(
                Icons.format_indent_decrease,
                'Outdent',
                'Quitar sangría',
                () => _linePrefix(' ', remove: true),
              ),
              b(
                Icons.view_agenda_outlined,
                'Blocks: table, collapsible, spoiler, align',
                'Bloques: tabla, plegable, spoiler, alinear',
                _blockMenu,
              ),
              b(Icons.link, 'Link', 'Enlace', _insertLink),
              b(Icons.alternate_email, 'Mention a headmate', 'Mencionar integrante', _mention),
              b(Icons.emoji_emotions_outlined, 'Emoji & stickers', 'Emojis y stickers', _emoji),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickDate() async {
    final d = await showPrismDatePicker(
      context: context,
      initialDate: _at,
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (d == null || !mounted) return;
    final t = await showPrismTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_at));
    setState(() => _at = DateTime(d.year, d.month, d.day, t?.hour ?? _at.hour, t?.minute ?? _at.minute));
    _dirty = true;
  }

  Future<void> _pickAuthors() async {
    final members = ref.read(activeMembersProvider).value ?? const [];
    final picked = await MemberSearchSheet.showMulti(
      context,
      members: members,
      termPlural: tr(context, 'authors', 'autores'),
      initialSelected: _authors.toSet(),
      allowEmptySelection: true,
    );
    if (picked != null) {
      setState(() {
        _authors = picked.toList();
        _anon = false;
      });
    }
  }

  Future<void> _pickFronting() async {
    final members = ref.read(activeMembersProvider).value ?? const [];
    final picked = await MemberSearchSheet.showMulti(
      context,
      members: members,
      termPlural: tr(context, 'fronting', 'al frente'),
      initialSelected: _fronting,
      allowEmptySelection: true,
    );
    if (picked != null) setState(() => _fronting = picked);
  }

  Future<void> _addCustomField() async {
    final name = TextEditingController();
    final value = TextEditingController();
    final known = _s.customFields;
    final ok = await PrismDialog.show<bool>(
      context: context,
      title: tr(context, 'Custom field', 'Campo personalizado'),
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (known.isNotEmpty)
            Wrap(
              spacing: 6,
              children: [
                for (final k in known) PrismChip(label: k, selected: false, onTap: () => name.text = k),
              ],
            ),
          PrismTextField(controller: name, labelText: tr(ctx, 'Field', 'Campo')),
          const SizedBox(height: 8),
          PrismTextField(controller: value, labelText: tr(ctx, 'Value', 'Valor')),
        ],
      ),
      actions: [
        Builder(
          builder: (ctx) => PrismButton(
            label: tr(ctx, 'Cancel', 'Cancelar'),
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
        ),
        Builder(
          builder: (ctx) => PrismButton(
            label: tr(ctx, 'Add', 'Añadir'),
            tone: PrismButtonTone.filled,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ),
      ],
    );
    final k = name.text.trim();
    if (ok == true && k.isNotEmpty) {
      setState(() => _custom[k] = value.text.trim());
      if (!known.contains(k)) {
        await _actions.saveSettings({
          'customFields': [...known, k],
        });
      }
    }
    name.dispose();
    value.dispose();
  }

  Widget _meta(String id, String label, Widget child) {
    if (_s.hiddenMeta.contains(id)) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          child,
        ],
      ),
    );
  }

  Widget _details() {
    final es = jxEs(context);
    final members = ref.watch(jxMembersProvider);
    final cols = ref.watch(jxItemsProvider(JxKind.collection));
    final types = ref.watch(jxTypesProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _meta(
          'authors',
          tr(context, 'Authors', 'Autores'),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (!_anon)
                for (final id in _authors)
                  PrismChip(
                    label: jxMemberName(members, id, es),
                    selected: true,
                    avatar: members[id] == null ? null : JxMemberDot(member: members[id]!, size: 20),
                    onTap: () => setState(() => _authors.remove(id)),
                  ),
              PrismChip(label: tr(context, 'Choose…', 'Elegir…'), selected: false, onTap: _pickAuthors),
              PrismChip(
                label: tr(context, 'Current fronter', 'Al frente ahora'),
                selected: false,
                onTap: () {
                  final me = currentFronterId(ref);
                  if (me != null) {
                    setState(() {
                      _anon = false;
                      if (!_authors.contains(me)) _authors.add(me);
                    });
                  }
                },
              ),
              PrismChip(
                label: tr(context, 'Anonymous', 'Anónimo'),
                selected: _anon,
                onTap: () => setState(() => _anon = !_anon),
              ),
            ],
          ),
        ),
        _meta(
          'date',
          tr(context, 'Date & time', 'Fecha y hora'),
          Align(
            alignment: Alignment.centerLeft,
            child: PrismButton(label: jxDateLabel(context, _at), icon: Icons.event, onPressed: _pickDate),
          ),
        ),
        _meta(
          'type',
          tr(context, 'Entry type', 'Tipo de entrada'),
          PrismSelect<String>(
            value: types.any((t) => t.id == _type) ? _type : 'journal',
            items: [for (final t in types) PrismSelectItem(value: t.id, label: '${t.emoji} ${t.label(es)}')],
            onChanged: (v) => setState(() => _type = v ?? 'journal'),
          ),
        ),
        _meta(
          'mood',
          tr(context, 'Mood', 'Ánimo'),
          JxMoodPicker(value: _mood, onChanged: (v) => setState(() => _mood = v)),
        ),
        _meta(
          'intensity',
          tr(context, 'Intensity', 'Intensidad'),
          JxScale(value: _intensity, onChanged: (v) => setState(() => _intensity = v)),
        ),
        _meta(
          'energy',
          tr(context, 'Energy', 'Energía'),
          JxScale(value: _energy, onChanged: (v) => setState(() => _energy = v)),
        ),
        _meta(
          'weather',
          tr(context, 'Weather', 'Clima'),
          JxOptionChips(
            options: jxWeather,
            multi: false,
            selected: {?_weather},
            onChanged: (s) => setState(() => _weather = s.firstOrNull),
          ),
        ),
        _meta(
          'location',
          tr(context, 'Location', 'Lugar'),
          PrismTextField(controller: _location, hintText: tr(context, 'Where were you?', '¿Dónde estabas?')),
        ),
        _meta(
          'activities',
          tr(context, 'Activities', 'Actividades'),
          JxOptionChips(
            options: jxActivities,
            selected: _activities,
            onChanged: (s) => setState(() => _activities = s),
          ),
        ),
        _meta(
          'people',
          tr(context, 'People', 'Personas'),
          PrismTextField(
            controller: _people,
            hintText: tr(context, 'Names, separated by commas', 'Nombres separados por comas'),
          ),
        ),
        _meta(
          'fronting',
          tr(context, 'Fronting while writing', 'Al frente al escribir'),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final id in _fronting)
                PrismChip(
                  label: jxMemberName(members, id, es),
                  selected: true,
                  onTap: () => setState(() => _fronting = {..._fronting}..remove(id)),
                ),
              PrismChip(label: tr(context, 'Edit…', 'Editar…'), selected: false, onTap: _pickFronting),
            ],
          ),
        ),
        _meta(
          'sensations',
          tr(context, 'Body & sensations', 'Cuerpo y sensaciones'),
          JxOptionChips(
            options: jxSensations,
            selected: _sensations,
            onChanged: (s) => setState(() => _sensations = s),
          ),
        ),
        _meta(
          'wellbeing',
          tr(context, 'Wellbeing', 'Bienestar'),
          JxOptionChips(
            options: jxWellbeing,
            selected: _wellbeing,
            onChanged: (s) => setState(() => _wellbeing = s),
          ),
        ),
        _meta(
          'tags',
          tr(context, 'Tags', 'Etiquetas'),
          PrismTextField(
            controller: _tags,
            hintText: tr(context, 'calm, family, school', 'calma, familia, escuela'),
          ),
        ),
        if (cols.isNotEmpty)
          _meta(
            'collections',
            tr(context, 'Collections', 'Colecciones'),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final c in cols)
                  PrismChip(
                    label: '${c.emoji ?? '📁'} ${c.name}',
                    selected: _collections.contains(c.id),
                    onTap: () => setState(
                      () => _collections.contains(c.id) ? _collections.remove(c.id) : _collections.add(c.id),
                    ),
                  ),
              ],
            ),
          ),
        _meta(
          'custom',
          tr(context, 'Custom fields', 'Campos personalizados'),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final e in _custom.entries)
                PrismChip(
                  label: '${e.key}: ${e.value}',
                  selected: true,
                  onTap: () => setState(() => _custom.remove(e.key)),
                ),
              PrismChip(
                label: tr(context, 'Add field', 'Añadir campo'),
                selected: false,
                onTap: _addCustomField,
              ),
            ],
          ),
        ),
        _meta(
          'cw',
          tr(context, 'Content warning', 'Advertencia de contenido'),
          PrismTextField(
            controller: _cw,
            hintText: tr(context, 'Optional — hides the preview', 'Opcional: oculta la vista previa'),
          ),
        ),
        _meta(
          'privacy',
          tr(context, 'Privacy', 'Privacidad'),
          Column(
            children: [
              PrismSwitchRow(
                title: tr(context, 'Private', 'Privada'),
                subtitle: tr(
                  context,
                  'Hidden from previews, On This Day and exports unless chosen',
                  'Oculta en vistas previas, “Un día como hoy” y exportaciones salvo que la elijas',
                ),
                value: _private,
                onChanged: (v) => setState(() => _private = v),
              ),
              PrismSwitchRow(
                title: tr(context, 'Ask to unlock before opening', 'Pedir desbloqueo al abrir'),
                subtitle: tr(
                  context,
                  'Uses the device lock. Not encrypted.',
                  'Usa el bloqueo del dispositivo. No está cifrada.',
                ),
                value: _locked,
                onChanged: (v) => setState(() => _locked = v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Text(
          tr(context, 'Appearance', 'Apariencia'),
          style: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            PrismButton(
              label: _font ?? tr(context, 'Entry font', 'Fuente'),
              icon: Icons.font_download_outlined,
              onPressed: () => _pickFont(span: false),
            ),
            PrismButton(
              label: _cover == null
                  ? tr(context, 'Cover image', 'Portada')
                  : tr(context, 'Change cover', 'Cambiar portada'),
              icon: Icons.image_outlined,
              onPressed: () async {
                final id = await PrismMedia.pickImage(ref);
                if (id != null) setState(() => _cover = id);
              },
            ),
            if (_cover != null)
              PrismButton(
                label: tr(context, 'Remove cover', 'Quitar portada'),
                onPressed: () => setState(() => _cover = null),
              ),
            PrismButton(
              label: tr(context, 'Card colour', 'Color de tarjeta'),
              icon: Icons.palette_outlined,
              onPressed: () async {
                final c = await showPrismColorPicker(
                  context: context,
                  initial: _color == null ? Theme.of(context).colorScheme.primary : Color(_color!),
                );
                if (c != null) setState(() => _color = c.toARGB32());
              },
            ),
            if (_color != null)
              PrismButton(
                label: tr(context, 'Clear colour', 'Quitar color'),
                onPressed: () => setState(() => _color = null),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          tr(context, 'Attachments', 'Adjuntos'),
          style: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        MediaAttachRow(ids: _attached, onChanged: (v) => setState(() => _attached = v)),
        if (widget.editing != null) RelatedRecordsSection(self: RecordRef(RecordRef.rec, widget.editing!.id)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final words = jxWordCount('${_title.text} ${jxPlain(_body.text)}');
    final bodyStyle = theme.textTheme.bodyLarge?.copyWith(
      height: 1.6,
      fontFamily: _font,
      fontSize: (theme.textTheme.bodyLarge?.fontSize ?? 16) * _s.editorScale,
    );
    return PopScope(
      canPop: true,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
            child: Row(
              children: [
                PrismIconButton(
                  icon: Icons.close,
                  tooltip: tr(context, 'Close (keeps a draft)', 'Cerrar (guarda borrador)'),
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
                Expanded(
                  child: Text(
                    widget.editing == null || _editingDraft
                        ? tr(context, 'New entry', 'Nueva entrada')
                        : tr(context, 'Edit entry', 'Editar entrada'),
                    style: theme.textTheme.titleMedium,
                    textAlign: TextAlign.center,
                  ),
                ),
                PrismIconButton(
                  icon: _preview ? Icons.edit_outlined : Icons.visibility_outlined,
                  tooltip: _preview
                      ? tr(context, 'Write', 'Escribir')
                      : tr(context, 'Preview', 'Vista previa'),
                  onPressed: () => setState(() => _preview = !_preview),
                ),
                PrismIconButton(
                  icon: _focusMode ? Icons.fullscreen_exit : Icons.fullscreen,
                  tooltip: tr(context, 'Distraction-free', 'Sin distracciones'),
                  onPressed: () => setState(() => _focusMode = !_focusMode),
                ),
                PrismIconButton(
                  icon: _favorite ? Icons.star : Icons.star_border,
                  tooltip: tr(context, 'Favorite', 'Favorita'),
                  onPressed: () => setState(() => _favorite = !_favorite),
                ),
                const SizedBox(width: 4),
                PrismButton(
                  label: tr(context, 'Save', 'Guardar'),
                  tone: PrismButtonTone.filled,
                  onPressed: _save,
                ),
              ],
            ),
          ),
          if (!_preview) _toolbar(),
          Expanded(
            child: ListView(
              controller: widget.scroll,
              padding: EdgeInsets.fromLTRB(20, 12, 20, 24 + MediaQuery.viewInsetsOf(context).bottom),
              children: [
                if (_cover != null && !_focusMode)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: SizedBox(height: 160, child: PrismMediaView(id: _cover!)),
                    ),
                  ),
                if (_prompt != null && !_focusMode)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: PrismSurface(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          Icon(Icons.lightbulb_outline, color: cs.primary),
                          const SizedBox(width: 8),
                          Expanded(child: Text(_prompt!, style: theme.textTheme.bodyMedium)),
                          PrismIconButton(
                            icon: Icons.close,
                            size: 32,
                            tooltip: tr(context, 'Remove prompt', 'Quitar consigna'),
                            onPressed: () => setState(() => _prompt = null),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (!_s.hiddenMeta.contains('title'))
                  TextField(
                    controller: _title,
                    textCapitalization: TextCapitalization.sentences,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontFamily: _font,
                    ),
                    decoration: InputDecoration.collapsed(
                      hintText: tr(context, 'Title (optional)', 'Título (opcional)'),
                    ),
                  ),
                const SizedBox(height: 12),
                if (_preview)
                  JxRichBody(body: _body.text, scale: _s.editorScale, font: _font)
                else
                  TextField(
                    controller: _body,
                    focusNode: _bodyFocus,
                    undoController: _undo,
                    autofocus: widget.editing == null,
                    maxLines: null,
                    minLines: _focusMode ? 18 : 10,
                    keyboardType: TextInputType.multiline,
                    textCapitalization: TextCapitalization.sentences,
                    style: bodyStyle,
                    decoration: InputDecoration.collapsed(hintText: _s.placeholders.first),
                  ),
                if (_s.wordCount)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      tr(context, '$words words', '$words palabras'),
                      style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant),
                    ),
                  ),
                if (!_focusMode) ...[
                  const SizedBox(height: 16),
                  PrismSurface(
                    padding: EdgeInsets.zero,
                    child: PrismExpandableSection(
                      title: Text(tr(context, 'Details', 'Detalles')),
                      subtitle: Text(
                        tr(
                          context,
                          'Authors, mood, tags, privacy and more — all optional',
                          'Autores, ánimo, etiquetas, privacidad y más — todo opcional',
                        ),
                      ),
                      initiallyExpanded: widget.editing != null,
                      children: [
                        Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), child: _details()),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Quick write ──────────────────────────────────────────────────────────────

class JxQuickWrite extends ConsumerStatefulWidget {
  const JxQuickWrite({super.key});

  @override
  ConsumerState<JxQuickWrite> createState() => _JxQuickWriteState();
}

class _JxQuickWriteState extends ConsumerState<JxQuickWrite> {
  final _text = TextEditingController();
  final _title = TextEditingController();
  bool _showTitle = false, _showMood = false, _anon = false;
  int? _mood;
  List<String> _media = [];
  List<String>? _authors;
  Timer? _timer;
  late final JxActions _actions;
  int _placeholder = 0;

  @override
  void initState() {
    super.initState();
    _actions = ref.read(jxActionsProvider);
    final draft = ref.read(jxDraftsProvider).where((d) => d.f['quick'] == true).firstOrNull;
    if (draft != null) {
      _text.text = draft.body;
      _title.text = draft.title;
      _showTitle = draft.title.isNotEmpty;
      _mood = draft.mood;
      _media = draft.attached.toList();
    }
    _placeholder = DateTime.now().day;
    _text.addListener(_schedule);
    _title.addListener(_schedule);
  }

  void _schedule() {
    setState(() {});
    if (!ref.read(jxSettingsProvider).autosave) return;
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 2), _saveDraft);
  }

  TrackerRecord? get _draft => ref.read(jxDraftsProvider).where((d) => d.f['quick'] == true).firstOrNull?.r;

  Future<void> _saveDraft() async {
    final d = _draft;
    if (_text.text.trim().isEmpty && _title.text.trim().isEmpty && _media.isEmpty) {
      if (d != null) await _actions.purge(d.id);
      return;
    }
    final fields = {
      'draft': true,
      'quick': true,
      'type': 'quick',
      JournalField.mood: _mood,
      'media': _media.isEmpty ? null : _media,
    };
    if (d == null) {
      await _actions.createEntry(title: _title.text, body: _text.text, fields: fields);
    } else {
      await _actions.save(d.copyWith(title: _title.text, body: _text.text).withFields(fields));
    }
  }

  List<String> _resolveAuthors() {
    if (_anon) return const [];
    if (_authors != null) return _authors!;
    final s = ref.read(jxSettingsProvider);
    if (s.authorMode != 'fronter') return const [];
    final me = currentFronterId(ref);
    return [?me];
  }

  Future<void> _post() async {
    if (_text.text.trim().isEmpty && _media.isEmpty) return;
    _timer?.cancel();
    final d = _draft;
    final s = ref.read(jxSettingsProvider);
    final authors = _resolveAuthors();
    List<String> fronting = const [];
    try {
      fronting = ref.read(currentFronterMemberIdsProvider);
    } catch (_) {}
    final fields = <String, Object?>{
      'draft': null,
      'quick': null,
      'type': 'quick',
      JournalField.mood: _mood,
      'media': _media.isEmpty ? null : _media,
      'fronting': fronting.isEmpty ? null : fronting,
      'anon': _anon ? true : null,
      'authors': authors.length > 1 ? authors : null,
    };
    if (d != null) {
      await _actions.save(
        d
            .copyWith(
              title: _title.text,
              body: _text.text,
              occurredAt: DateTime.now(),
              memberId: authors.firstOrNull,
              isPrivate: s.defaultPrivate,
            )
            .withFields(fields),
      );
    } else {
      await _actions.createEntry(
        title: _title.text,
        body: _text.text,
        authors: authors,
        anonymous: _anon,
        isPrivate: s.defaultPrivate,
        fields: fields,
      );
    }
    _text.clear();
    _title.clear();
    setState(() {
      _mood = null;
      _media = [];
      _placeholder++;
    });
    if (mounted) {
      PrismToast.show(
        context,
        message: tr(context, 'Saved to your journal', 'Guardado en tu diario'),
        icon: Icons.check,
      );
    }
  }

  Future<void> _expand() async {
    _timer?.cancel();
    final d = _draft;
    final text = _text.text, title = _title.text, media = _media, mood = _mood;
    if (d != null) await _actions.purge(d.id);
    _text.clear();
    _title.clear();
    setState(() {
      _media = [];
      _mood = null;
    });
    if (!mounted) return;
    await showJxEditor(context, body: text, title: title, media: media, mood: mood, type: 'quick');
  }

  Future<void> _chooseAuthor() async {
    final members = ref.read(activeMembersProvider).value ?? const [];
    final picked = await MemberSearchSheet.showMulti(
      context,
      members: members,
      termPlural: tr(context, 'authors', 'autores'),
      initialSelected: (_authors ?? _resolveAuthors()).toSet(),
      allowEmptySelection: true,
      specialRows: const [],
    );
    if (picked != null) {
      setState(() {
        _authors = picked.toList();
        _anon = false;
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _text.dispose();
    _title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(jxSettingsProvider);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final placeholders = s.placeholders;
    final authors = _authors ?? _resolveAuthors();
    final has = _text.text.trim().isNotEmpty || _media.isNotEmpty;
    return PrismSurface(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                button: true,
                label: tr(context, 'Choose author', 'Elegir autor'),
                child: InkWell(
                  onTap: _chooseAuthor,
                  onLongPress: () => setState(() => _anon = !_anon),
                  customBorder: const CircleBorder(),
                  child: JxAuthors(ids: authors, anonymous: _anon, size: 36),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  children: [
                    PrismReveal(open: _showTitle, child: TextField(
                        controller: _title,
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                        decoration: InputDecoration.collapsed(hintText: tr(context, 'Title', 'Título')),
                      )),
                    PrismReveal(open: _showTitle, child: const SizedBox(height: 6)),
                    TextField(
                      controller: _text,
                      minLines: 2,
                      maxLines: 8,
                      textCapitalization: TextCapitalization.sentences,
                      style: theme.textTheme.bodyLarge,
                      decoration: InputDecoration.collapsed(
                        hintText: placeholders[_placeholder % placeholders.length],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (_media.isNotEmpty) ...[
            const SizedBox(height: 8),
            MediaAttachRow(ids: _media, onChanged: (v) => setState(() => _media = v)),
          ],
          PrismReveal(open: _showMood, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            const SizedBox(height: 8),
            JxMoodPicker(value: _mood, onChanged: (v) => setState(() => _mood = v)),
          ])),
          const SizedBox(height: 6),
          Row(
            children: [
              PrismIconButton(
                icon: Icons.title,
                size: 36,
                iconSize: 20,
                color: _showTitle ? cs.primary : null,
                tooltip: tr(context, 'Add title', 'Añadir título'),
                onPressed: () => setState(() => _showTitle = !_showTitle),
              ),
              PrismIconButton(
                icon: Icons.mood,
                size: 36,
                iconSize: 20,
                color: _showMood || _mood != null ? cs.primary : null,
                tooltip: tr(context, 'Mood', 'Ánimo'),
                onPressed: () => setState(() => _showMood = !_showMood),
              ),
              PrismIconButton(
                icon: Icons.image_outlined,
                size: 36,
                iconSize: 20,
                tooltip: tr(context, 'Add photo', 'Añadir foto'),
                onPressed: () async {
                  final ids = await PrismMedia.pickImages(ref);
                  if (ids.isNotEmpty) setState(() => _media = [..._media, ...ids]);
                },
              ),
              PrismIconButton(
                icon: Icons.mic_none,
                size: 36,
                iconSize: 20,
                tooltip: tr(context, 'Voice note', 'Nota de voz'),
                onPressed: () async {
                  final id = await PrismMedia.recordAudio(context);
                  if (id != null) setState(() => _media = [..._media, id]);
                },
              ),
              PrismIconButton(
                icon: Icons.open_in_full,
                size: 36,
                iconSize: 20,
                tooltip: tr(context, 'Open full editor', 'Abrir editor completo'),
                onPressed: _expand,
              ),
              const Spacer(),
              PrismButton(
                label: tr(context, 'Save', 'Guardar'),
                tone: PrismButtonTone.filled,
                enabled: has,
                onPressed: _post,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
