// Dream editor, quick dream log and the dream page.
import 'dart:async';
import 'dart:typed_data';

import 'package:prism_plurality/features/journal/jx/jx_data.dart';
import 'package:prism_plurality/features/journal/jx/jx_entry.dart';
import 'package:prism_plurality/features/journal/jx/jx_library.dart';
import 'package:prism_plurality/features/journal/jx/jx_share.dart';
import 'package:prism_plurality/features/journal/jx/jx_widgets.dart';
import 'package:prism_plurality/features/links/models/record_ref.dart';
import 'package:prism_plurality/features/links/widgets/related_records.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/scrapbook/scrap_draw.dart';
import 'package:prism_plurality/features/sleep_log/providers/sleep_log_providers.dart';
import 'package:prism_plurality/features/social/services/social_media.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/markdown_format_bar.dart';
import 'package:prism_plurality/shared/widgets/member_search_sheet.dart';
import 'package:prism_plurality/shared/widgets/prism_expandable_section.dart';

/// Dream editor sections that can be hidden in settings.
const jxDreamSections = <JxOption>[
  JxOption('sleep', 'Sleep & waking', 'Sueño y despertar', '🛏️'),
  JxOption('scenes', 'Scenes', 'Escenas', '🎬'),
  JxOption('classes', 'Classification', 'Clasificación', '🏷️'),
  JxOption('chars', 'Characteristics', 'Características', '📊'),
  JxOption('sensory', 'Senses', 'Sentidos', '👁️'),
  JxOption('emotions', 'Emotions', 'Emociones', '💗'),
  JxOption('library', 'Symbols, people & places', 'Símbolos, personas y lugares', '🗝️'),
  JxOption('meaning', 'My notes on meaning', 'Mis notas sobre el significado', '💭'),
  JxOption('media', 'Media', 'Media', '🖼️'),
];

Future<String?> showJxDreamEditor(
  BuildContext context, {
  TrackerRecord? editing,
  DateTime? date,
  String? prompt,
  String? sleepId,
  List<String> media = const [],
  String? body,
}) => PrismSheet.showFullScreen<String>(
  context: context,
  builder: (ctx, scroll) => JxDreamEditor(
    editing: editing,
    date: date,
    prompt: prompt,
    sleepId: sleepId,
    media: media,
    body: body,
    scroll: scroll,
  ),
);

class JxDreamEditor extends ConsumerStatefulWidget {
  const JxDreamEditor({
    super.key,
    this.editing,
    this.date,
    this.prompt,
    this.sleepId,
    this.media = const [],
    this.body,
    this.scroll,
  });
  final TrackerRecord? editing;
  final DateTime? date;
  final String? prompt;
  final String? sleepId;
  final List<String> media;
  final String? body;
  final ScrollController? scroll;

  @override
  ConsumerState<JxDreamEditor> createState() => _JxDreamEditorState();
}

class _JxDreamEditorState extends ConsumerState<JxDreamEditor> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  final _bodyFocus = FocusNode();
  final _themes = TextEditingController();
  final _words = TextEditingController();
  final _meaning = TextEditingController();
  final _cw = TextEditingController();
  final _sensory = <String, TextEditingController>{};
  late final JxActions _actions;
  late final JxSettings _s;

  late DateTime _at;
  DateTime? _awake;
  String? _sleepId, _recall, _cover;
  bool _nap = false, _orderU = false, _private = false, _fav = false;
  List<String> _authors = [], _appearing = [], _media = [];
  Set<String> _classes = {}, _symbols = {}, _people = {}, _places = {}, _recurring = {}, _collections = {};
  Map<String, int> _chars = {};
  Map<String, Set<String>> _emo = {};
  List<JxScene> _scenes = [];
  final _sceneCtrls = <String, (TextEditingController, TextEditingController)>{};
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
    for (final o in jxSensory) {
      _sensory[o.id] = TextEditingController();
    }
    final d = widget.editing == null ? null : JxDream(widget.editing!);
    if (d != null) {
      _title.text = d.title;
      _body.text = d.body;
      _at = d.at;
      _awake = d.awakeAt;
      _sleepId = d.sleepId;
      _recall = d.recall;
      _nap = d.nap;
      _authors = d.authors.toList();
      _appearing = d.appearing.toList();
      _classes = d.classes.toSet();
      _chars = Map.of(d.chars);
      d.sensory.forEach((k, v) => (_sensory[k] ??= TextEditingController()).text = v);
      _emo = d.emotionPhases.map((k, v) => MapEntry(k, v.toSet()));
      _scenes = d.scenes.toList();
      _orderU = d.orderUncertain;
      _symbols = d.symbolRefs.toSet();
      _words.text = d.symbolWords.join(', ');
      _people = d.personRefs.toSet();
      _places = d.placeRefs.toSet();
      _recurring = d.recurringRefs.toSet();
      _collections = d.collections.toSet();
      _themes.text = d.themes.join(', ');
      _meaning.text = d.interpretation ?? '';
      _cw.text = d.cw ?? '';
      _private = d.isPrivate;
      _fav = d.favorite;
      _media = d.media.toList();
      _cover = d.f['cover'] as String?;
      if (d.draft) _draft = widget.editing;
    } else {
      final now = DateTime.now();
      _at = widget.date ?? now;
      _awake = widget.date == null ? now : null;
      _sleepId = widget.sleepId;
      _media = widget.media.toList();
      _private = _s.defaultPrivate;
      final me = currentFronterId(ref);
      if (me != null) _authors = [me];
      _body.text = widget.body ?? (widget.prompt == null ? '' : '> ${widget.prompt}\n\n');
      if (_sleepId == null) {
        // Suggest last night's session; the user can change or clear it.
        final nights = ref.read(sleepNightsProvider).value ?? const [];
        final recent = nights.where((n) => now.difference(n.end ?? now).inHours < 14).firstOrNull;
        _sleepId = recent?.session.id;
      }
    }
    for (final s in _scenes) {
      _sceneCtrls[s.id] = (TextEditingController(text: s.title), TextEditingController(text: s.text));
    }
    _title.addListener(_changed);
    _body.addListener(_changed);
  }

  void _changed() {
    _dirty = true;
    if (!_s.autosave || (!_isNew && !_editingDraft)) return;
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 2), _autosave);
  }

  bool get _empty =>
      _title.text.trim().isEmpty &&
      _body.text.trim().isEmpty &&
      _scenes.isEmpty &&
      _classes.isEmpty &&
      _media.isEmpty;

  List<JxScene> get _scenesNow => [
    for (final s in _scenes)
      s.copyWith(title: _sceneCtrls[s.id]?.$1.text.trim(), text: _sceneCtrls[s.id]?.$2.text.trim()),
  ];

  Map<String, Object?> _fields() {
    List<String>? l(Iterable<String> x) => x.isEmpty ? null : x.toList();
    List<String> split(TextEditingController c) =>
        c.text.split(',').map((x) => x.trim()).where((x) => x.isNotEmpty).toList();
    final sensory = {
      for (final e in _sensory.entries)
        if (e.value.text.trim().isNotEmpty) e.key: e.value.text.trim(),
    };
    final emo = {
      for (final e in _emo.entries)
        if (e.value.isNotEmpty) e.key: e.value.toList(),
    };
    final scenes = _scenesNow;
    return {
      'v': jxSchemaVersion,
      'awakeAt': _awake?.toUtc().toIso8601String(),
      'sleepId': _sleepId,
      'nap': _nap ? true : null,
      'recall': _recall,
      'authors': _authors.length > 1 ? _authors : null,
      'members': l(_appearing),
      'classes': l(_classes),
      // Keep the older field readable by anything that still looks at it.
      'types': l(
        _classes.where(
          (c) => const {'vivid', 'lucid', 'nightmare', 'recurring', 'fragment', 'shared', 'calm'}.contains(c),
        ),
      ),
      'chars': _chars.isEmpty ? null : _chars,
      'lucidity': _chars['lucidity'],
      'sensory': sensory.isEmpty ? null : sensory,
      'emo': emo.isEmpty ? null : emo,
      'emotions': l(_emo['during'] ?? const {}),
      'scenes': scenes.isEmpty ? null : [for (final s in scenes) s.toJson()],
      'orderU': _orderU ? true : null,
      'symRefs': l(_symbols),
      'symbols': l(split(_words)),
      'personRefs': l(_people),
      'placeRefs': l(_places),
      'recurRefs': l(_recurring),
      'collections': l(_collections),
      'themes': l(split(_themes)),
      'interpretation': _meaning.text.trim().isEmpty ? null : _meaning.text.trim(),
      'cw': _cw.text.trim().isEmpty ? null : _cw.text.trim(),
      'fav': _fav ? true : null,
      'media': l(_media),
      'cover': _cover,
    };
  }

  TrackerRecord _apply(TrackerRecord base, {required bool draft}) => base
      .copyWith(
        title: _title.text,
        body: _body.text,
        occurredAt: _at,
        memberId: _authors.firstOrNull,
        isPrivate: _private,
      )
      .withFields({..._fields(), 'draft': draft ? true : null});

  Future<void> _autosave() async {
    if (_empty || _saving) return;
    if (_draft == null) {
      _draft = await _actions.createDream(
        title: _title.text,
        body: _body.text,
        at: _at,
        authors: _authors,
        isPrivate: _private,
        fields: {..._fields(), 'draft': true},
      );
    } else {
      _draft = _apply(_draft!, draft: true);
      await _actions.save(_draft!);
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_empty) {
      PrismToast.show(
        context,
        message: tr(
          context,
          'Add a few words, a scene or a classification first',
          'Añade unas palabras, una escena o una clasificación',
        ),
      );
      return;
    }
    if (_s.nightmareCw && _classes.contains('nightmare') && _cw.text.trim().isEmpty) {
      final add = await PrismDialog.confirm(
        context: context,
        title: tr(context, 'Add a content warning?', '¿Añadir una advertencia?'),
        message: tr(
          context,
          'This dream is marked as a nightmare. A warning hides the details until someone chooses to read them.',
          'Este sueño está marcado como pesadilla. Una advertencia oculta los detalles hasta que alguien decida leerlos.',
        ),
        confirmLabel: tr(context, 'Add warning', 'Añadir advertencia'),
        cancelLabel: tr(context, 'No thanks', 'No, gracias'),
      );
      if (!mounted) return;
      if (add) _cw.text = tr(context, 'Nightmare', 'Pesadilla');
    }
    _saving = true;
    _timer?.cancel();
    String id;
    final original = widget.editing;
    if (original != null && !_editingDraft) {
      await _actions.save(_apply(original, draft: false));
      id = original.id;
    } else if (_draft != null) {
      await _actions.save(_apply(_draft!, draft: false));
      id = _draft!.id;
    } else {
      id = (await _actions.createDream(
        title: _title.text,
        body: _body.text,
        at: _at,
        authors: _authors,
        isPrivate: _private,
        fields: _fields(),
      )).id;
    }
    _dirty = false;
    if (mounted) Navigator.of(context).pop(id);
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (_dirty && !_saving && _s.autosave && (_isNew || _editingDraft) && !_empty) unawaited(_autosave());
    for (final c in [_title, _body, _themes, _words, _meaning, _cw, ..._sensory.values]) {
      c.dispose();
    }
    for (final (a, b) in _sceneCtrls.values) {
      a.dispose();
      b.dispose();
    }
    _bodyFocus.dispose();
    super.dispose();
  }

  Widget _section(String id, String title, List<Widget> children, {bool open = false, String? subtitle}) {
    if (_s.hiddenDreamSections.contains(id)) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: PrismSurface(
        padding: EdgeInsets.zero,
        child: PrismExpandableSection(
          title: Text(title),
          subtitle: subtitle == null ? null : Text(subtitle),
          initiallyExpanded: open,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
            ),
          ],
        ),
      ),
    );
  }

  Widget _label(String s) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 10, 0, 6),
    child: Text(s, style: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
  );

  Future<void> _pickTime({required bool awake}) async {
    final base = awake ? (_awake ?? DateTime.now()) : _at;
    final d = await showPrismDatePicker(
      context: context,
      initialDate: base,
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (d == null || !mounted) return;
    final t = await showPrismTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(base));
    final v = DateTime(d.year, d.month, d.day, t?.hour ?? base.hour, t?.minute ?? base.minute);
    setState(() => awake ? _awake = v : _at = v);
  }

  Future<void> _pickMembers({required bool appearing}) async {
    final members = ref.read(activeMembersProvider).value ?? const [];
    final picked = await MemberSearchSheet.showMulti(
      context,
      members: members,
      termPlural: appearing
          ? tr(context, 'headmates who appeared', 'integrantes que aparecieron')
          : tr(context, 'authors', 'autores'),
      initialSelected: (appearing ? _appearing : _authors).toSet(),
      allowEmptySelection: true,
    );
    if (picked != null) setState(() => appearing ? _appearing = picked.toList() : _authors = picked.toList());
  }

  void _addScene() {
    final id = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    _sceneCtrls[id] = (TextEditingController(), TextEditingController());
    setState(() => _scenes = [..._scenesNow, JxScene(id: id)]);
  }

  void _moveScene(int i, int d) {
    final list = _scenesNow;
    final j = i + d;
    if (j < 0 || j >= list.length) return;
    final x = list.removeAt(i);
    list.insert(j, x);
    setState(() => _scenes = list);
  }

  @override
  Widget build(BuildContext context) {
    final es = jxEs(context);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final members = ref.watch(jxMembersProvider);
    final classes = ref.watch(jxDreamClassesProvider).where((c) => !_s.hiddenClasses.contains(c.id)).toList();
    final places = ref.watch(jxItemsProvider(JxKind.dreamPlace));
    final nights = ref.watch(sleepNightsProvider).value ?? const [];
    final nearNights = nights.where((n) => (n.start.difference(_at).inHours).abs() < 36).take(6).toList();
    return Column(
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
                  _isNew || _editingDraft
                      ? tr(context, 'Log a dream', 'Registrar sueño')
                      : tr(context, 'Edit dream', 'Editar sueño'),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              PrismIconButton(
                icon: _fav ? Icons.star : Icons.star_border,
                tooltip: tr(context, 'Favorite', 'Favorito'),
                onPressed: () => setState(() => _fav = !_fav),
              ),
              PrismButton(
                label: tr(context, 'Save', 'Guardar'),
                tone: PrismButtonTone.filled,
                onPressed: _save,
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            controller: widget.scroll,
            padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + MediaQuery.viewInsetsOf(context).bottom),
            children: [
              TextField(
                controller: _title,
                textCapitalization: TextCapitalization.sentences,
                style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
                decoration: InputDecoration.collapsed(
                  hintText: tr(context, 'Dream title (optional)', 'Título del sueño (opcional)'),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  PrismButton(
                    label: jxDateLabel(context, _at),
                    icon: Icons.nightlight_outlined,
                    onPressed: () => _pickTime(awake: false),
                  ),
                  for (final r in jxRecallLevels)
                    PrismChip(
                      label: '${r.emoji} ${r.label(es)}',
                      selected: _recall == r.id,
                      onTap: () => setState(() => _recall = _recall == r.id ? null : r.id),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              PrismSurface(
                padding: EdgeInsets.zero,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ClipRRect(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                      child: MarkdownFormatBar(controller: _body, focusNode: _bodyFocus),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: TextField(
                        controller: _body,
                        focusNode: _bodyFocus,
                        autofocus: _isNew,
                        minLines: 6,
                        maxLines: null,
                        textCapitalization: TextCapitalization.sentences,
                        style: theme.textTheme.bodyLarge?.copyWith(height: 1.55),
                        decoration: InputDecoration.collapsed(
                          hintText: tr(
                            context,
                            'What happened? Fragments and feelings are enough.',
                            '¿Qué pasó? Basta con fragmentos y sensaciones.',
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _section('sleep', tr(context, 'Sleep & waking', 'Sueño y despertar'), [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    PrismButton(
                      label: _awake == null
                          ? tr(context, 'Woke up at…', 'Desperté a las…')
                          : '${tr(context, 'Woke', 'Desperté')} ${jxDateLabel(context, _awake!)}',
                      icon: Icons.wb_twilight,
                      onPressed: () => _pickTime(awake: true),
                    ),
                    PrismChip(
                      label: '😴 ${tr(context, 'Nap', 'Siesta')}',
                      selected: _nap,
                      onTap: () => setState(() => _nap = !_nap),
                    ),
                  ],
                ),
                _label(tr(context, 'Sleep session', 'Sesión de sueño')),
                if (nearNights.isEmpty)
                  Text(
                    tr(
                      context,
                      'No sleep sessions logged near this date.',
                      'No hay sesiones de sueño cerca de esta fecha.',
                    ),
                    style: theme.textTheme.bodySmall,
                  )
                else
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      PrismChip(
                        label: tr(context, 'None', 'Ninguna'),
                        selected: _sleepId == null,
                        onTap: () => setState(() => _sleepId = null),
                      ),
                      for (final n in nearNights)
                        PrismChip(
                          label: '🛏️ ${jxDateLabel(context, n.start)}',
                          selected: _sleepId == n.session.id,
                          onTap: () => setState(() => _sleepId = n.session.id),
                        ),
                    ],
                  ),
                _label(tr(context, 'Recorded by', 'Registrado por')),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final id in _authors)
                      PrismChip(
                        label: jxMemberName(members, id, es),
                        selected: true,
                        onTap: () => setState(() => _authors.remove(id)),
                      ),
                    PrismChip(
                      label: tr(context, 'Choose…', 'Elegir…'),
                      selected: false,
                      onTap: () => _pickMembers(appearing: false),
                    ),
                  ],
                ),
                _label(tr(context, 'Headmates who appeared', 'Integrantes que aparecieron')),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final id in _appearing)
                      PrismChip(
                        label: jxMemberName(members, id, es),
                        selected: true,
                        onTap: () => setState(() => _appearing.remove(id)),
                      ),
                    PrismChip(
                      label: tr(context, 'Choose…', 'Elegir…'),
                      selected: false,
                      onTap: () => _pickMembers(appearing: true),
                    ),
                  ],
                ),
              ], open: _isNew),
              _section(
                'scenes',
                tr(context, 'Scenes', 'Escenas'),
                [
                  PrismSwitchRow(
                    title: tr(context, 'Order is uncertain', 'El orden es incierto'),
                    subtitle: tr(
                      context,
                      'Scenes are kept but not treated as a sequence.',
                      'Se guardan sin tratarlas como secuencia.',
                    ),
                    value: _orderU,
                    onChanged: (v) => setState(() => _orderU = v),
                    padding: EdgeInsets.zero,
                  ),
                  for (final (i, sc) in _scenes.indexed)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: PrismSurface(
                        padding: const EdgeInsets.fromLTRB(12, 6, 4, 10),
                        tone: PrismSurfaceTone.strong,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Text(_orderU ? '•' : '${i + 1}.', style: theme.textTheme.titleSmall),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextField(
                                    controller: _sceneCtrls[sc.id]!.$1,
                                    style: theme.textTheme.titleSmall,
                                    decoration: InputDecoration.collapsed(
                                      hintText: tr(context, 'Scene title', 'Título de la escena'),
                                    ),
                                  ),
                                ),
                                PrismIconButton(
                                  icon: Icons.arrow_upward,
                                  size: 32,
                                  iconSize: 18,
                                  tooltip: tr(context, 'Move up', 'Subir'),
                                  enabled: i > 0,
                                  onPressed: () => _moveScene(i, -1),
                                ),
                                PrismIconButton(
                                  icon: Icons.arrow_downward,
                                  size: 32,
                                  iconSize: 18,
                                  tooltip: tr(context, 'Move down', 'Bajar'),
                                  enabled: i < _scenes.length - 1,
                                  onPressed: () => _moveScene(i, 1),
                                ),
                                PrismIconButton(
                                  icon: Icons.close,
                                  size: 32,
                                  iconSize: 18,
                                  tooltip: tr(context, 'Remove scene', 'Quitar escena'),
                                  onPressed: () => setState(() => _scenes = _scenesNow..removeAt(i)),
                                ),
                              ],
                            ),
                            TextField(
                              controller: _sceneCtrls[sc.id]!.$2,
                              maxLines: null,
                              minLines: 2,
                              decoration: InputDecoration.collapsed(
                                hintText: tr(context, 'What happened here', 'Qué pasó aquí'),
                              ),
                            ),
                            if (places.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  for (final p in places)
                                    PrismChip(
                                      label: '${p.emoji ?? '📍'} ${p.name}',
                                      selected: sc.place == p.id,
                                      onTap: () {
                                        final list = _scenesNow;
                                        list[i] = list[i].copyWith(place: p.id, clearPlace: sc.place == p.id);
                                        setState(() => _scenes = list);
                                      },
                                    ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: PrismButton(
                      label: tr(context, 'Add scene', 'Añadir escena'),
                      icon: Icons.add,
                      onPressed: _addScene,
                    ),
                  ),
                ],
                subtitle: _scenes.isEmpty
                    ? null
                    : tr(context, '${_scenes.length} scenes', '${_scenes.length} escenas'),
              ),
              _section('classes', tr(context, 'Classification', 'Clasificación'), [
                JxOptionChips(
                  options: classes,
                  selected: _classes,
                  onChanged: (v) => setState(() => _classes = v),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: PrismButton(
                    label: tr(context, 'Custom classification', 'Clasificación propia'),
                    icon: Icons.add,
                    onPressed: () async {
                      final id = await jxQuickItem(
                        context,
                        ref,
                        JxKind.dreamClass,
                        tr(context, 'New classification', 'Nueva clasificación'),
                      );
                      if (id != null) setState(() => _classes.add(id));
                    },
                  ),
                ),
              ], open: _isNew),
              _section('chars', tr(context, 'Characteristics', 'Características'), [
                for (final c in jxDreamCharacteristics)
                  if (!_s.hiddenChars.contains(c.id)) ...[
                    _label('${c.emoji} ${_s.charLabels[c.id] ?? c.label(es)}'),
                    JxScale(
                      value: _chars[c.id],
                      max: _s.charMax,
                      onChanged: (v) => setState(() => v == null ? _chars.remove(c.id) : _chars[c.id] = v),
                    ),
                  ],
              ]),
              _section('sensory', tr(context, 'Senses', 'Sentidos'), [
                for (final o in jxSensory)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: PrismTextField(controller: _sensory[o.id], labelText: '${o.emoji} ${o.label(es)}'),
                  ),
              ]),
              _section('emotions', tr(context, 'Emotions', 'Emociones'), [
                for (final ph in jxEmotionPhases) ...[
                  _label('${ph.emoji} ${ph.label(es)}'),
                  JxOptionChips(
                    options: jxDreamEmotions,
                    selected: _emo[ph.id] ?? const {},
                    onChanged: (v) => setState(() => _emo[ph.id] = v),
                  ),
                ],
              ]),
              _section('library', tr(context, 'Symbols, people & places', 'Símbolos, personas y lugares'), [
                _LibraryChips(
                  kind: JxKind.dreamSymbol,
                  label: tr(context, 'Symbols', 'Símbolos'),
                  selected: _symbols,
                  onChanged: (v) => setState(() => _symbols = v),
                ),
                PrismTextField(
                  controller: _words,
                  labelText: tr(context, 'Other symbols (words, commas)', 'Otros símbolos (palabras, comas)'),
                ),
                _LibraryChips(
                  kind: JxKind.dreamPerson,
                  label: tr(context, 'Dream people', 'Personas del sueño'),
                  selected: _people,
                  onChanged: (v) => setState(() => _people = v),
                ),
                _LibraryChips(
                  kind: JxKind.dreamPlace,
                  label: tr(context, 'Dream places', 'Lugares del sueño'),
                  selected: _places,
                  onChanged: (v) => setState(() => _places = v),
                ),
                _LibraryChips(
                  kind: JxKind.dreamRecurring,
                  label: tr(context, 'Recurring dreams', 'Sueños recurrentes'),
                  selected: _recurring,
                  onChanged: (v) => setState(() => _recurring = v),
                ),
                _LibraryChips(
                  kind: JxKind.dreamCollection,
                  label: tr(context, 'Collections', 'Colecciones'),
                  selected: _collections,
                  onChanged: (v) => setState(() => _collections = v),
                ),
                const SizedBox(height: 8),
                PrismTextField(
                  controller: _themes,
                  labelText: tr(context, 'Themes (commas)', 'Temas (comas)'),
                ),
                const SizedBox(height: 6),
                Text(
                  tr(
                    context,
                    'Dream people never become headmates, and dream places are separate from real Locations.',
                    'Las personas del sueño nunca se convierten en integrantes y los lugares del sueño son distintos de Lugares reales.',
                  ),
                  style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant),
                ),
              ]),
              _section('meaning', tr(context, 'My notes on meaning', 'Mis notas sobre el significado'), [
                PrismTextField(
                  controller: _meaning,
                  minLines: 3,
                  maxLines: 8,
                  hintText: tr(
                    context,
                    'Only your own thoughts — Prism never interprets dreams.',
                    'Solo tus ideas: Prism nunca interpreta sueños.',
                  ),
                ),
                const SizedBox(height: 8),
                PrismTextField(
                  controller: _cw,
                  labelText: tr(context, 'Content warning (optional)', 'Advertencia de contenido (opcional)'),
                ),
                PrismSwitchRow(
                  title: tr(context, 'Private', 'Privado'),
                  value: _private,
                  onChanged: (v) => setState(() => _private = v),
                  padding: EdgeInsets.zero,
                ),
              ]),
              _section('media', tr(context, 'Media', 'Media'), [
                MediaAttachRow(ids: _media, onChanged: (v) => setState(() => _media = v)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    PrismButton(
                      label: tr(context, 'Draw', 'Dibujar'),
                      icon: Icons.brush_outlined,
                      onPressed: () async {
                        final png = await ScrapDrawingPad.show(context);
                        if (png == null) return;
                        final id = await ref.read(socialMediaStoreProvider).addImage(Uint8List.fromList(png));
                        if (id != null) setState(() => _media = [..._media, id]);
                      },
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
                  ],
                ),
              ]),
              if (widget.editing != null)
                RelatedRecordsSection(self: RecordRef(RecordRef.rec, widget.editing!.id)),
            ],
          ),
        ),
      ],
    );
  }
}

/// Chips for a dream library kind with an inline "new" option.
class _LibraryChips extends ConsumerWidget {
  const _LibraryChips({
    required this.kind,
    required this.label,
    required this.selected,
    required this.onChanged,
  });
  final String kind;
  final String label;
  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(jxItemsProvider(kind)).where((i) => !i.archived).toList();
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final i in items)
                PrismChip(
                  label: '${i.emoji ?? jxKindEmoji(kind)} ${i.name}',
                  selected: selected.contains(i.id),
                  onTap: () => onChanged(
                    selected.contains(i.id) ? ({...selected}..remove(i.id)) : {...selected, i.id},
                  ),
                ),
              PrismChip(
                label: '+ ${tr(context, 'New', 'Nuevo')}',
                selected: false,
                onTap: () async {
                  final id = await jxQuickItem(context, ref, kind, label);
                  if (id != null) onChanged({...selected, id});
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

String jxKindEmoji(String kind) => switch (kind) {
  JxKind.dreamSymbol => '🗝️',
  JxKind.dreamPerson => '👤',
  JxKind.dreamPlace => '📍',
  JxKind.dreamRecurring => '🔁',
  JxKind.dreamCollection => '📚',
  JxKind.dreamClass => '✳️',
  _ => '•',
};

/// Asks for a name and creates a library record. Returns its id.
Future<String?> jxQuickItem(BuildContext context, WidgetRef ref, String kind, String title) async {
  final name = TextEditingController();
  final emoji = TextEditingController(text: jxKindEmoji(kind));
  final ok = await PrismDialog.show<bool>(
    context: context,
    title: title,
    builder: (ctx) => Row(
      children: [
        SizedBox(
          width: 64,
          child: PrismTextField(controller: emoji, textAlign: TextAlign.center),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: PrismTextField(controller: name, autofocus: true, hintText: tr(ctx, 'Name', 'Nombre')),
        ),
      ],
    ),
    actions: [
      Builder(
        builder: (ctx) =>
            PrismButton(label: tr(ctx, 'Cancel', 'Cancelar'), onPressed: () => Navigator.of(ctx).pop(false)),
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
  String? id;
  final n = name.text.trim();
  if (ok == true && n.isNotEmpty) {
    final existing = ref
        .read(jxItemsProvider(kind))
        .where((i) => i.name.toLowerCase() == n.toLowerCase())
        .firstOrNull;
    id =
        existing?.id ??
        (await ref
                .read(jxActionsProvider)
                .createItem(kind, n, fields: {'emoji': emoji.text.trim().isEmpty ? null : emoji.text.trim()}))
            .id;
  }
  name.dispose();
  emoji.dispose();
  return id;
}

// ── Quick dream log ──────────────────────────────────────────────────────────

Future<void> showJxQuickDream(BuildContext context, WidgetRef ref, {bool fragment = false}) async {
  final text = TextEditingController();
  var recall = fragment ? 'fragment' : null;
  var classes = <String>{if (fragment) 'fragment'};
  var emotions = <String>{};
  final ok = await PrismSheet.show<bool>(
    context: context,
    title: fragment
        ? tr(context, 'Dream fragment', 'Fragmento de sueño')
        : tr(context, 'Quick dream log', 'Registro rápido'),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final es = jxEs(ctx);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PrismTextField(
              controller: text,
              autofocus: true,
              minLines: 3,
              maxLines: 8,
              hintText: fragment
                  ? tr(ctx, 'An image, a word, a feeling…', 'Una imagen, una palabra, una sensación…')
                  : tr(ctx, 'What do you remember?', '¿Qué recuerdas?'),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final r in jxRecallLevels)
                  PrismChip(
                    label: '${r.emoji} ${r.label(es)}',
                    selected: recall == r.id,
                    onTap: () => set(() => recall = r.id),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            JxOptionChips(
              options: jxDreamClasses.take(8).toList(),
              selected: classes,
              onChanged: (v) => set(() => classes = v),
            ),
            const SizedBox(height: 10),
            JxOptionChips(
              options: jxDreamEmotions.take(10).toList(),
              selected: emotions,
              onChanged: (v) => set(() => emotions = v),
            ),
            const SizedBox(height: 12),
            PrismButton(
              label: tr(ctx, 'Save', 'Guardar'),
              tone: PrismButtonTone.filled,
              onPressed: () => Navigator.of(ctx).pop(true),
            ),
          ],
        );
      },
    ),
  );
  if (ok == true && (text.text.trim().isNotEmpty || classes.isNotEmpty)) {
    final me = currentFronterId(ref);
    final nights = ref.read(sleepNightsProvider).value ?? const [];
    final now = DateTime.now();
    final night = nights.where((n) => now.difference(n.end ?? now).inHours < 14).firstOrNull;
    await ref
        .read(jxActionsProvider)
        .createDream(
          body: text.text,
          authors: [?me],
          isPrivate: ref.read(jxSettingsProvider).defaultPrivate,
          fields: {
            'recall': recall,
            'classes': classes.isEmpty ? null : classes.toList(),
            'emo': emotions.isEmpty ? null : {'during': emotions.toList()},
            'awakeAt': now.toUtc().toIso8601String(),
            'sleepId': night?.session.id,
          },
        );
    if (context.mounted) {
      PrismToast.show(
        context,
        message: tr(context, 'Dream saved', 'Sueño guardado'),
        icon: Icons.nightlight_outlined,
      );
    }
  }
  text.dispose();
}

// ── Dream page ───────────────────────────────────────────────────────────────

Future<void> showJxDream(BuildContext context, String id) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => JxDreamPage(id: id, scroll: scroll),
);

/// Dreams that share at least two symbols, people, places or recurring
/// profiles with [d] and aren't connected yet. Only suggestions — nothing
/// is linked until the user says so.
List<(JxDream, int)> jxDreamSuggestions(JxDream d, List<JxDream> all) {
  final mine = {
    ...d.symbolRefs,
    ...d.personRefs,
    ...d.placeRefs,
    ...d.recurringRefs,
    ...d.symbolWords.map((w) => 'w:${w.toLowerCase()}'),
  };
  if (mine.isEmpty) return const [];
  final out = <(JxDream, int)>[];
  for (final o in all) {
    if (o.id == d.id || d.connections.contains(o.id)) continue;
    final theirs = {
      ...o.symbolRefs,
      ...o.personRefs,
      ...o.placeRefs,
      ...o.recurringRefs,
      ...o.symbolWords.map((w) => 'w:${w.toLowerCase()}'),
    };
    final n = mine.intersection(theirs).length;
    if (n >= 2) out.add((o, n));
  }
  out.sort((a, b) => b.$2.compareTo(a.$2));
  return out.take(5).toList();
}

class JxDreamPage extends ConsumerStatefulWidget {
  const JxDreamPage({super.key, required this.id, this.scroll});
  final String id;
  final ScrollController? scroll;
  @override
  ConsumerState<JxDreamPage> createState() => _JxDreamPageState();
}

class _JxDreamPageState extends ConsumerState<JxDreamPage> {
  bool _cwShown = false;
  final _dismissed = <String>{};

  @override
  Widget build(BuildContext context) {
    final es = jxEs(context);
    final theme = Theme.of(context);
    final t = theme.textTheme;
    final cs = theme.colorScheme;
    final all = ref.watch(jxAllDreamsProvider);
    final d = all.where((x) => x.id == widget.id).firstOrNull;
    if (d == null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: EmptyState(
          icon: const Icon(Icons.nightlight_outlined),
          title: tr(context, 'This dream no longer exists', 'Este sueño ya no existe'),
          subtitle: '',
        ),
      );
    }
    final s = ref.watch(jxSettingsProvider);
    final a = ref.read(jxActionsProvider);
    final members = ref.watch(jxMembersProvider);
    Map<String, JxItem> lib(String k) => {for (final i in ref.watch(jxItemsProvider(k))) i.id: i};
    final symbols = lib(JxKind.dreamSymbol),
        people = lib(JxKind.dreamPerson),
        places = lib(JxKind.dreamPlace);
    final recurring = lib(JxKind.dreamRecurring), cols = lib(JxKind.dreamCollection);
    final classes = {for (final c in ref.watch(jxDreamClassesProvider)) c.id: c};
    final reflections = [
      for (final r in ref.watch(jxReflectionsProvider))
        if (r.links.contains(d.id)) r,
    ]..sort((a, b) => a.at.compareTo(b.at));
    final connected = [
      for (final id in d.connections) ?all.where((x) => x.id == id && !x.deleted).firstOrNull,
    ];
    final suggestions = s.suggestConnections
        ? jxDreamSuggestions(
            d,
            ref.watch(jxDreamsProvider),
          ).where((x) => !_dismissed.contains(x.$1.id)).toList()
        : const <(JxDream, int)>[];
    final hide = d.cw != null && !_cwShown;
    Widget chips(String title, Iterable<String> labels) {
      final l = labels.toList();
      if (l.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: t.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [for (final x in l) PrismChip(label: x, selected: false, onTap: () {})],
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
          child: Row(
            children: [
              PrismIconButton(
                icon: Icons.close,
                tooltip: tr(context, 'Close', 'Cerrar'),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
              const Spacer(),
              PrismIconButton(
                icon: d.favorite ? Icons.star : Icons.star_border,
                tooltip: tr(context, 'Favorite', 'Favorito'),
                onPressed: () => a.setFlags(d.r, {'fav': d.favorite ? null : true}),
              ),
              PrismIconButton(
                icon: Icons.edit_outlined,
                tooltip: tr(context, 'Edit', 'Editar'),
                onPressed: () => showJxDreamEditor(context, editing: d.r),
              ),
              PrismPopupMenu<String>(
                icon: Icons.more_vert,
                items: [
                  PrismMenuItem(
                    value: 'reflect',
                    label: tr(context, 'Add reflection', 'Añadir reflexión'),
                    icon: Icons.self_improvement,
                  ),
                  PrismMenuItem(
                    value: 'connect',
                    label: tr(context, 'Connect to a dream…', 'Conectar con un sueño…'),
                    icon: Icons.link,
                  ),
                  PrismMenuItem(
                    value: 'dup',
                    label: tr(context, 'Duplicate', 'Duplicar'),
                    icon: Icons.copy_outlined,
                  ),
                  PrismMenuItem(
                    value: 'share',
                    label: tr(context, 'Export / share…', 'Exportar / compartir…'),
                    icon: Icons.ios_share,
                  ),
                  PrismMenuItem(
                    value: 'private',
                    label: d.isPrivate
                        ? tr(context, 'Make not private', 'Quitar privado')
                        : tr(context, 'Make private', 'Hacer privado'),
                    icon: Icons.lock_outline,
                  ),
                  PrismMenuItem(
                    value: 'archive',
                    label: d.archived
                        ? tr(context, 'Unarchive', 'Desarchivar')
                        : tr(context, 'Archive', 'Archivar'),
                    icon: Icons.archive_outlined,
                  ),
                  PrismMenuItem(
                    value: 'delete',
                    label: tr(context, 'Move to Recently Deleted', 'Mover a Eliminados'),
                    icon: Icons.delete_outline,
                    destructive: true,
                  ),
                ],
                onSelected: (v) async {
                  switch (v) {
                    case 'reflect':
                      await jxAddReflection(context, ref, kind: 'dream', links: [d.id]);
                    case 'connect':
                      final pick = await _pickDream(context, d);
                      if (pick != null) await a.connectDreams(d, pick);
                    case 'dup':
                      await a.duplicate(d.r);
                    case 'share':
                      if (context.mounted) await jxShareEntries(context, ref, const [], dreams: [d]);
                    case 'private':
                      await a.setPrivate(d.r, !d.isPrivate);
                    case 'archive':
                      await a.archive(d.r, !d.archived);
                    case 'delete':
                      await a.trash(d.r);
                      if (context.mounted) unawaited(Navigator.of(context).maybePop());
                  }
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            controller: widget.scroll,
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              if (d.cover != null && !hide)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: SizedBox(height: 190, child: PrismMediaView(id: d.cover!)),
                  ),
                ),
              Text(d.displayTitle(es), style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(
                [
                  jxDateLabel(context, d.at),
                  if (d.nap) tr(context, 'nap', 'siesta'),
                  if (d.recall != null) jxLabel(jxRecallLevels, d.recall!, es),
                  if (d.authors.isNotEmpty) d.authors.map((x) => jxMemberName(members, x, es)).join(', '),
                ].join(' · '),
                style: t.labelMedium?.copyWith(color: cs.onSurfaceVariant),
              ),
              if (d.classes.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final c in d.classes)
                      PrismChip(
                        label: '${classes[c]?.emoji ?? '✳️'} ${classes[c]?.label(es) ?? c}',
                        selected: true,
                        onTap: () {},
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              if (hide)
                PrismSurface(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Text('⚠️ ${d.cw}', textAlign: TextAlign.center, style: t.titleSmall),
                      const SizedBox(height: 8),
                      PrismButton(
                        label: tr(context, 'Show dream', 'Mostrar sueño'),
                        onPressed: () => setState(() => _cwShown = true),
                      ),
                    ],
                  ),
                )
              else ...[
                if (d.body.isNotEmpty) JxRichBody(body: d.body),
                if (d.scenes.isNotEmpty) ...[
                  JxSectionTitle(
                    d.orderUncertain
                        ? tr(context, 'Scenes (order uncertain)', 'Escenas (orden incierto)')
                        : tr(context, 'Scenes', 'Escenas'),
                  ),
                  for (final (i, sc) in d.scenes.indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: PrismSurface(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${d.orderUncertain ? '•' : '${i + 1}.'} ${sc.title.isEmpty ? tr(context, 'Scene', 'Escena') : sc.title}',
                              style: t.titleSmall,
                            ),
                            if (sc.place != null && places[sc.place] != null)
                              Text(
                                '${places[sc.place]!.emoji ?? '📍'} ${places[sc.place]!.name}',
                                style: t.labelSmall?.copyWith(color: cs.primary),
                              ),
                            if (sc.text.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(sc.text, style: t.bodyMedium),
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
                if (d.media.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final m in d.media)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: SizedBox(
                            width: m.startsWith('audio:') ? 260 : 140,
                            height: m.startsWith('audio:') ? null : 140,
                            child: PrismMediaView(id: m),
                          ),
                        ),
                    ],
                  ),
                ],
                for (final ph in jxEmotionPhases)
                  chips('${ph.emoji} ${ph.label(es)}', [
                    for (final e in d.emotionPhases[ph.id] ?? const <String>[])
                      '${jxDreamEmotions.where((x) => x.id == e).firstOrNull?.emoji ?? ''} ${jxLabel(jxDreamEmotions, e, es)}',
                  ]),
                if (d.chars.isNotEmpty)
                  chips(tr(context, 'Characteristics', 'Características'), [
                    for (final e in d.chars.entries)
                      '${s.charLabels[e.key] ?? jxLabel(jxDreamCharacteristics, e.key, es)} ${e.value}/${s.charMax}',
                  ]),
                chips(tr(context, 'Senses', 'Sentidos'), [
                  for (final e in d.sensory.entries)
                    '${jxSensory.where((x) => x.id == e.key).firstOrNull?.emoji ?? ''} ${e.value}',
                ]),
                chips(tr(context, 'Symbols', 'Símbolos'), [
                  for (final id in d.symbolRefs)
                    if (symbols[id] != null) '${symbols[id]!.emoji ?? '🗝️'} ${symbols[id]!.name}',
                  ...d.symbolWords,
                ]),
                chips(tr(context, 'People', 'Personas'), [
                  for (final id in d.personRefs)
                    if (people[id] != null) '${people[id]!.emoji ?? '👤'} ${people[id]!.name}',
                ]),
                chips(tr(context, 'Headmates who appeared', 'Integrantes que aparecieron'), [
                  for (final id in d.appearing) jxMemberName(members, id, es),
                ]),
                chips(tr(context, 'Places', 'Lugares'), [
                  for (final id in d.placeRefs)
                    if (places[id] != null) '${places[id]!.emoji ?? '📍'} ${places[id]!.name}',
                ]),
                chips(tr(context, 'Recurring', 'Recurrente'), [
                  for (final id in d.recurringRefs)
                    if (recurring[id] != null) '🔁 ${recurring[id]!.name}',
                ]),
                chips(tr(context, 'Themes', 'Temas'), d.themes),
                chips(tr(context, 'Collections', 'Colecciones'), [
                  for (final id in d.collections)
                    if (cols[id] != null) '${cols[id]!.emoji ?? '📚'} ${cols[id]!.name}',
                ]),
                if (d.interpretation != null) ...[
                  JxSectionTitle(tr(context, 'My notes on meaning', 'Mis notas sobre el significado')),
                  Text(d.interpretation!, style: t.bodyMedium),
                ],
                if (d.legacyReflection != null) ...[
                  JxSectionTitle(tr(context, 'Earlier reflection', 'Reflexión anterior')),
                  Text(d.legacyReflection!, style: t.bodyMedium),
                ],
              ],
              JxSectionTitle(
                tr(context, 'Reflections', 'Reflexiones'),
                trailing: PrismButton(
                  label: tr(context, 'Add', 'Añadir'),
                  icon: Icons.add,
                  density: PrismControlDensity.compact,
                  onPressed: () => jxAddReflection(context, ref, kind: 'dream', links: [d.id]),
                ),
              ),
              for (final r in reflections) JxReflectionCard(reflection: r),
              if (connected.isNotEmpty || suggestions.isNotEmpty)
                JxSectionTitle(tr(context, 'Connected dreams', 'Sueños conectados')),
              for (final c in connected)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: PrismSurface(
                    padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
                    onTap: () => showJxDream(context, c.id),
                    child: Row(
                      children: [
                        const Text('🔗'),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text('${c.displayTitle(es)} · ${jxDateLabel(context, c.at, time: false)}'),
                        ),
                        PrismIconButton(
                          icon: Icons.link_off,
                          size: 34,
                          iconSize: 18,
                          tooltip: tr(context, 'Disconnect', 'Desconectar'),
                          onPressed: () => a.disconnectDreams(d, c),
                        ),
                      ],
                    ),
                  ),
                ),
              for (final (o, n) in suggestions)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: PrismSurface(
                    padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
                    child: Row(
                      children: [
                        const Text('💡'),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            tr(
                              context,
                              '${o.displayTitle(es)} shares $n things. Connect?',
                              '${o.displayTitle(es)} comparte $n cosas. ¿Conectar?',
                            ),
                            style: t.bodySmall,
                          ),
                        ),
                        PrismButton(
                          label: tr(context, 'Connect', 'Conectar'),
                          density: PrismControlDensity.compact,
                          onPressed: () => a.connectDreams(d, o),
                        ),
                        PrismIconButton(
                          icon: Icons.close,
                          size: 34,
                          iconSize: 18,
                          tooltip: tr(context, 'Not now', 'Ahora no'),
                          onPressed: () => setState(() => _dismissed.add(o.id)),
                        ),
                      ],
                    ),
                  ),
                ),
              RelatedRecordsSection(self: RecordRef(RecordRef.rec, d.id)),
            ],
          ),
        ),
      ],
    );
  }

  Future<JxDream?> _pickDream(BuildContext context, JxDream self) {
    final list = ref
        .read(jxDreamsProvider)
        .where((x) => x.id != self.id && !self.connections.contains(x.id))
        .take(60)
        .toList();
    return PrismSheet.show<JxDream>(
      context: context,
      title: tr(context, 'Connect to…', 'Conectar con…'),
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final x in list)
            PrismListRow(
              title: Text(x.displayTitle(jxEs(ctx))),
              subtitle: Text(jxDateLabel(ctx, x.at, time: false)),
              onTap: () => Navigator.of(ctx).pop(x),
            ),
        ],
      ),
    );
  }
}
