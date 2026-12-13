import 'package:prism_plurality/shared/widgets/section_switcher.dart';
import 'package:collection/collection.dart';
import 'package:go_router/go_router.dart';

import 'package:prism_plurality/core/router/app_routes.dart';
import 'package:prism_plurality/domain/models/mood_entry.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/media_hub/views/media_widgets.dart' show mediaAskText;
import 'package:prism_plurality/features/members/groups_hub/group_sheets.dart' show pickMembers;
import 'package:prism_plurality/features/mood/center/mood_center_data.dart';
import 'package:prism_plurality/features/mood/center/mood_center_widgets.dart';
import 'package:prism_plurality/features/mood/data/emotion_library.dart';
import 'package:prism_plurality/features/mood/providers/emotion_providers.dart';
import 'package:prism_plurality/features/mood/widgets/emotion_picker.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_datetime_pills.dart';
import 'package:prism_plurality/shared/widgets/prism_glass_icon_button.dart';
import 'package:prism_plurality/shared/widgets/unsaved_changes_guard.dart';

/// Opens the Mood Center check-in. Every section is optional.
Future<void> showMoodCheckIn(
  BuildContext context, {
  MoodEntry? editing,
  String? emotion,
  String? memberId,
  DateTime? at,
  int? level,
  LogSection? focus,
}) {
  return PrismSheet.showFullScreen(
    context: context,
    builder: (context, scroll) => MoodCheckInSheet(
      editing: editing,
      emotion: emotion,
      memberId: memberId,
      at: at,
      level: level,
      focus: focus,
      scrollController: scroll,
    ),
  );
}

const _favTab = '__fav';
const _recentTab = '__recent';

class MoodCheckInSheet extends ConsumerStatefulWidget {
  const MoodCheckInSheet({
    super.key,
    this.editing,
    this.emotion,
    this.memberId,
    this.at,
    this.level,
    this.focus,
    this.embedded = false,
    this.scrollController,
  });
  final MoodEntry? editing;
  final String? emotion;
  final String? memberId;
  final DateTime? at;

  /// A face-row level to start with.
  final int? level;

  /// A section to show expanded and scroll to.
  final LogSection? focus;

  /// Shown inline (the Log Mood tab) instead of as a sheet: no top bar,
  /// and saving clears the form instead of closing.
  final bool embedded;
  final ScrollController? scrollController;

  @override
  ConsumerState<MoodCheckInSheet> createState() => _MoodCheckInSheetState();
}

class _MoodCheckInSheetState extends ConsumerState<MoodCheckInSheet> {
  late MoodDraft _d;
  late final String _start;
  late final TextEditingController _note;
  final Map<String, TextEditingController> _answerText = {};
  LogMode? _mode;
  String _tab = 'positive';
  bool _saving = false;
  bool _whoTouched = false;
  String? _autoFronter;

  bool get _editing => widget.editing != null;
  final _focusKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    if (e != null) {
      _d = MoodDraft.fromEntry(e, ref.read(moodMetaProvider)[e.id]);
      _whoTouched = true;
    } else {
      final settings = ref.read(moodSettingsProvider);
      final fronter =
          widget.memberId ?? (settings.autoFronter ? ref.read(currentFronterProvider).value?.id : null);
      _autoFronter = widget.memberId == null ? fronter : null;
      _d = MoodDraft(
        emotions: [?widget.emotion],
        members: [?fronter],
        attribution: fronter == null ? MoodAttribution.unattributed : MoodAttribution.individual,
        level: widget.level,
        at: widget.at ?? DateTime.now(),
      );
      _whoTouched = widget.memberId != null;
    }
    _note = TextEditingController(text: _d.note ?? '');
    _start = _sig();
    final favs = ref.read(favoriteEmotionsProvider).value ?? const [];
    if (favs.isNotEmpty) _tab = _favTab;
    if (widget.emotion != null) {
      _tab = moodGroupOf(widget.emotion!).key;
    }
    if (widget.focus != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final c = _focusKey.currentContext;
        if (c != null && c.mounted) {
          Scrollable.ensureVisible(c, duration: const Duration(milliseconds: 300), alignment: 0.05);
        }
      });
    }
  }

  @override
  void dispose() {
    _note.dispose();
    for (final c in _answerText.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _sig() => [
    _d.emotions.join(','),
    _d.primary.join(','),
    _d.scales.entries.map((e) => '${e.key.name}${e.value}').join(','),
    _d.duration,
    _d.trend,
    _d.needs.join(','),
    _d.influences.join(','),
    _d.members.join(','),
    _d.attribution,
    _d.isPrivate,
    _d.answers.toString(),
    _d.at?.millisecondsSinceEpoch,
  ].join('|');

  bool get _dirty => _sig() != _start || _note.text != (widget.editing?.note ?? '');

  void _set(MoodDraft Function(MoodDraft d) f) => setState(() => _d = f(_d));

  MoodDraft _copy({
    List<String>? emotions,
    List<String>? primary,
    Object? level = _keep,
    Map<MoodScale, int>? scales,
    Object? duration = _keep,
    Object? trend = _keep,
    List<String>? needs,
    List<String>? influences,
    List<String>? members,
    MoodAttribution? attribution,
    bool? isPrivate,
    Map<String, Object?>? answers,
    DateTime? at,
  }) => MoodDraft(
    emotions: emotions ?? _d.emotions,
    primary: primary ?? _d.primary,
    overall: _d.overall,
    level: level == _keep ? _d.level : level as int?,
    scales: scales ?? _d.scales,
    duration: duration == _keep ? _d.duration : duration as MoodDuration?,
    trend: trend == _keep ? _d.trend : trend as MoodTrend?,
    needs: needs ?? _d.needs,
    influences: influences ?? _d.influences,
    members: members ?? _d.members,
    attribution: attribution ?? _d.attribution,
    isPrivate: isPrivate ?? _d.isPrivate,
    note: _d.note,
    answers: answers ?? _d.answers,
    bodySensations: _d.bodySensations,
    at: at ?? _d.at,
  );

  // ── Feelings ──
  Map<String, int?> get _selected => {
    for (final raw in _d.emotions) parseEmotionEntry(raw).$1: parseEmotionEntry(raw).$2,
  };

  void _toggleEmotion(String key) {
    final sel = _selected;
    if (sel.containsKey(key)) {
      sel.remove(key);
    } else {
      sel[key] = null;
    }
    _set(
      (_) => _copy(
        emotions: [for (final e in sel.entries) encodeEmotionEntry(e.key, e.value)],
        primary: _d.primary.where(sel.containsKey).toList(),
      ),
    );
  }

  void _setIntensity(String key, int? v) {
    final sel = _selected..[key] = v;
    _set((_) => _copy(emotions: [for (final e in sel.entries) encodeEmotionEntry(e.key, e.value)]));
  }

  void _togglePrimary(String key) {
    final p = [..._d.primary];
    if (!p.remove(key)) p.insert(0, key);
    _set((_) => _copy(primary: p));
  }

  Future<void> _moreEmotions() async {
    var sel = _selected;
    await PrismSheet.showFullScreen(
      context: context,
      builder: (ctx, scroll) => StatefulBuilder(
        builder: (ctx, setLocal) => Column(
          children: [
            PrismSheetTopBar(
              title: tr(ctx, 'All emotions', 'Todas las emociones'),
              trailing: PrismIconButton(
                icon: Icons.check,
                tooltip: tr(ctx, 'Done', 'Listo'),
                onPressed: () => Navigator.of(ctx).pop(),
              ),
            ),
            Expanded(
              child: ListView(
                controller: scroll,
                padding: const EdgeInsets.all(16),
                children: [EmotionPicker(selected: sel, onChanged: (v) => setLocal(() => sel = v))],
              ),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    _set(
      (_) =>
          _copy(emotions: encodeEmotionSelection(sel), primary: _d.primary.where(sel.containsKey).toList()),
    );
  }

  // ── Who ──
  Future<void> _pickWho() async {
    final picked = await pickMembers(
      context,
      title: tr(context, 'Who is this about?', '¿De quién es?'),
      initial: _d.members.toSet(),
    );
    if (picked == null || !mounted) return;
    _whoTouched = true;
    _set(
      (_) => _copy(
        members: picked.toList(),
        attribution: picked.isEmpty
            ? MoodAttribution.unattributed
            : (_d.attribution == MoodAttribution.unattributed ? MoodAttribution.individual : _d.attribution),
      ),
    );
  }

  Future<void> _addInfluence(String category) async {
    final label = await mediaAskText(
      context,
      title: tr(context, 'Add an influence', 'Añadir una influencia'),
      hint: tr(context, 'e.g. Band practice', 'p. ej. Ensayo'),
    );
    if (label == null || label.trim().isEmpty || !mounted) return;
    final r = await ref.read(moodCenterActionsProvider).addInfluence(label, category);
    if (!mounted) return;
    _set((_) => _copy(influences: [..._d.influences, 'c:${r.id}']));
  }

  Future<void> _save() async {
    if (_saving) return;
    final d = MoodDraft(
      emotions: _d.emotions,
      primary: _d.primary,
      overall: _d.overall,
      level: _d.level,
      scales: _d.scales,
      duration: _d.duration,
      trend: _d.trend,
      needs: _d.needs,
      influences: _d.influences,
      members: _d.members,
      attribution: _d.attribution,
      isPrivate: _d.isPrivate,
      note: _note.text,
      answers: {
        ..._d.answers,
        for (final e in _answerText.entries)
          if (e.value.text.trim().isNotEmpty) e.key: e.value.text.trim(),
      },
      bodySensations: _d.bodySensations,
      at: _d.at,
    );
    if (d.isEmpty) {
      PrismToast.show(
        context,
        message: tr(
          context,
          'Pick a feeling or fill in any section first.',
          'Elige un sentimiento o rellena alguna sección.',
        ),
      );
      return;
    }
    setState(() => _saving = true);
    String? id;
    try {
      id = await ref.read(moodCenterActionsProvider).save(d, existing: widget.editing);
    } catch (e) {
      debugPrint('[Mood] save failed: $e');
    }
    if (!mounted) return;
    setState(() => _saving = false);
    if (id == null) {
      PrismToast.error(context, message: tr(context, 'Couldn’t save that check-in.', 'No se pudo guardar.'));
      return;
    }
    if (widget.embedded) {
      PrismToast.show(context, message: tr(context, 'Check-in saved', 'Registro guardado'));
      _note.clear();
      for (final c in _answerText.values) {
        c.clear();
      }
      setState(() {
        _d = MoodDraft(members: _d.members, attribution: _d.attribution, at: DateTime.now());
      });
      return;
    }
    Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final ok = await PrismDialog.confirm(
      context: context,
      title: tr(context, 'Delete this check-in?', '¿Borrar este registro?'),
      message: tr(
        context,
        'It will be removed from every Mood page.',
        'Se quitará de todas las páginas de Ánimo.',
      ),
      confirmLabel: tr(context, 'Delete', 'Borrar'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    await ref.read(moodCenterActionsProvider).delete(widget.editing!);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final es = moodEs(context);
    final settings = ref.watch(moodSettingsProvider).forMember(_d.members.firstOrNull);
    final mode = _mode ?? settings.mode;
    final sections = [
      ...MoodSettings({...settings.f, 'mode': mode.name}).sections,
    ];
    final f = widget.focus;
    if (f != null && !sections.contains(f) && _mode == null) {
      sections.add(f);
    }
    final body = <Widget>[
      Text(
        tr(
          context,
          'Every part is optional. Fill in as much or as little as feels right.',
          'Todo es opcional. Rellena lo que te parezca bien.',
        ),
        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
      ),
      const SizedBox(height: 10),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final m in LogMode.values)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: MoodPill(
                  label: es ? m.es : m.en,
                  selected: m == mode,
                  onTap: () => setState(() => _mode = m),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      for (final s in sections)
        KeyedSubtree(
          key: s == f ? _focusKey : ValueKey(s),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _section(s, settings)),
        ),
      _privacyCard(),
      if (!sections.contains(LogSection.note)) _whenRow(),
      if (_editing) ...[
        const SizedBox(height: 12),
        PrismButton(
          label: tr(context, 'Delete check-in', 'Borrar registro'),
          icon: AppIcons.deleteOutline,
          tone: PrismButtonTone.destructive,
          onPressed: _delete,
        ),
      ],
    ];
    if (widget.embedded) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...body,
          const SizedBox(height: 4),
          PrismButton(
            label: tr(context, 'Save check-in', 'Guardar registro'),
            icon: AppIcons.check,
            tone: PrismButtonTone.filled,
            expanded: true,
            isLoading: _saving,
            onPressed: _save,
          ),
        ],
      );
    }

    return ListenableBuilder(
      listenable: _note,
      builder: (context, _) => UnsavedChangesGuard<void>(
        hasUnsavedChanges: _dirty && !_saving,
        child: SafeArea(
          child: Column(
            children: [
              PrismSheetTopBar(
                title: _editing
                    ? tr(context, 'Edit check-in', 'Editar registro')
                    : tr(context, 'Check in', 'Registrar'),
                trailing: PrismGlassIconButton(
                  icon: AppIcons.check,
                  tooltip: tr(context, 'Save', 'Guardar'),
                  size: PrismTokens.topBarActionSize,
                  tint: theme.colorScheme.primary,
                  accentIcon: true,
                  onPressed: _saving ? null : _save,
                ),
              ),
              Expanded(
                child: ListView(
                  controller: widget.scrollController,
                  padding: EdgeInsets.fromLTRB(16, 4, 16, MediaQuery.of(context).viewInsets.bottom + 32),
                  children: body,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: PrismButton(
                  label: _editing
                      ? tr(context, 'Save changes', 'Guardar cambios')
                      : tr(context, 'Save check-in', 'Guardar registro'),
                  icon: AppIcons.check,
                  tone: PrismButtonTone.filled,
                  expanded: true,
                  isLoading: _saving,
                  onPressed: _save,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _whenRow() => Padding(
    padding: const EdgeInsets.only(top: 4, bottom: 8),
    child: PrismDateTimePills(
      label: tr(context, 'When', 'Cuándo'),
      dateTime: _d.at ?? DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      onChanged: (v) => _set((_) => _copy(at: v)),
    ),
  );

  List<Widget> _section(LogSection s, MoodSettings settings) {
    final es = moodEs(context);
    final title = es ? s.es : s.en;
    switch (s) {
      case LogSection.feelings:
        return [MoodCard(title: title, child: _feelings())];
      case LogSection.scales:
        return [
          MoodCard(
            title: title,
            child: Column(
              children: [
                for (final sc in const [MoodScale.intensity, MoodScale.energy, MoodScale.stress]) _scale(sc),
              ],
            ),
          ),
        ];
      case LogSection.more:
        return [
          MoodCard(
            title: title,
            subtitle: tr(context, 'Skip any that don’t fit right now.', 'Salta las que no encajen ahora.'),
            child: Column(children: [for (final sc in MoodScale.values.skip(3)) _scale(sc)]),
          ),
        ];
      case LogSection.duration:
        return [MoodCard(title: title, child: _durationTrend())];
      case LogSection.influences:
        return [
          MoodCard(
            title: title,
            subtitle: tr(
              context,
              'Things that were going on. This doesn’t say they caused anything.',
              'Lo que estaba pasando. No dice que lo causara.',
            ),
            child: _influences(),
          ),
        ];
      case LogSection.needs:
        return [MoodCard(title: title, child: _needs())];
      case LogSection.who:
        return [MoodCard(title: title, child: _who())];
      case LogSection.body:
        return [MoodCard(title: title, child: _body())];
      case LogSection.questions:
        final qs = ref.watch(moodQuestionsProvider);
        if (qs.isEmpty) return const [];
        return [MoodCard(title: title, child: _questions(qs))];
      case LogSection.note:
        return [
          MoodCard(
            title: title,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PrismTextField(
                  controller: _note,
                  hintText: tr(context, 'Write as much or as little as you like', 'Escribe lo que quieras'),
                  maxLines: 5,
                  minLines: 2,
                ),
                const SizedBox(height: 12),
                _whenRow(),
              ],
            ),
          ),
        ];
    }
  }

  Widget _scale(MoodScale s) {
    final es = moodEs(context);
    return MoodScaleInput(
      label: es ? s.es : s.en,
      low: s.lowEn,
      high: s.highEn,
      value: _d.scales[s],
      style: ref.watch(moodSettingsProvider).forMember(_d.members.firstOrNull).scaleStyle,
      onChanged: (v) {
        final next = {..._d.scales};
        if (v == null) {
          next.remove(s);
        } else {
          next[s] = v;
        }
        _set((_) => _copy(scales: next));
      },
    );
  }

  Widget _feelings() {
    final theme = Theme.of(context);
    final es = moodEs(context);
    final favs = ref.watch(favoriteEmotionsProvider).value ?? const [];
    final recent = ref.watch(recentEmotionsProvider);
    final custom = ref.watch(customMoodsProvider);
    final groups = ref.watch(customMoodGroupsProvider);
    final settings = ref.watch(moodSettingsProvider);
    final who = _d.members.toSet();
    final mine = custom.where((c) => c.memberId == null || who.contains(c.memberId)).toList();
    final sel = _selected;
    final keys = switch (_tab) {
      _favTab => favs,
      _recentTab => recent.take(16).toList(),
      _ => [
        ...moodGroupByKey(_tab)!.keys,
        for (final c in mine)
          if (moodGroupOf(c.key, customGroups: groups).key == _tab) c.key,
      ],
    };
    final tabs = <(String, String, String)>[
      if (favs.isNotEmpty) (_favTab, '⭐', es ? 'Favoritos' : 'Favourites'),
      if (recent.isNotEmpty) (_recentTab, '🕘', es ? 'Recientes' : 'Recent'),
      for (final g in moodGroups) (g.key, g.emoji, settings.groupLabel(g, es)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MoodFaceRow(
          selected: _d.level,
          onTap: (v) => _set((_) => _copy(level: _d.level == v ? null : v)),
        ),
        const SizedBox(height: 14),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (k, e, l) in tabs)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: PrismChip(
                    label: '$e  $l',
                    selected: _tab == k,
                    selectedColor: moodGroupByKey(k) == null ? null : settings.groupColor(moodGroupByKey(k)!),
                    onTap: () => setState(() => _tab = k),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ...switchIn(_tab, [
        if (keys.isEmpty)
          Text(tr(context, 'Nothing here yet.', 'Nada todavía.'), style: theme.textTheme.bodySmall)
        else
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final k in keys)
                PrismChip(
                  avatar: MoodGlyph(k, size: 18),
                  label: emotionLabel(k),
                  selected: sel.containsKey(k),
                  selectedColor: watchMoodColor(ref, k),
                  onTap: () => _toggleEmotion(k),
                ),
            ],
          ),
        ]),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: PrismButton(
            label: tr(context, 'More emotions…', 'Más emociones…'),
            icon: Icons.search,
            density: PrismControlDensity.compact,
            onPressed: _moreEmotions,
          ),
        ),
        if (sel.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(
            tr(
              context,
              'Star the main feeling. Each one can have its own intensity.',
              'Marca el sentimiento principal. Cada uno puede tener su intensidad.',
            ),
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 6),
          for (final e in sel.entries)
            Row(
              children: [
                MoodGlyph(e.key, size: 24),
                const SizedBox(width: 8),
                SizedBox(
                  width: 96,
                  child: Text(
                    emotionLabel(e.key),
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
                Expanded(
                  child: Slider(
                    value: (e.value ?? 0).toDouble(),
                    max: 10,
                    divisions: 10,
                    activeColor: watchMoodColor(ref, e.key),
                    label: e.value == null ? '–' : '${e.value}',
                    onChanged: (v) => _setIntensity(e.key, v == 0 ? null : v.round()),
                  ),
                ),
                PrismIconButton(
                  icon: _d.primary.contains(e.key) ? Icons.star_rounded : Icons.star_outline_rounded,
                  color: _d.primary.contains(e.key) ? const Color(0xFFF2B33D) : null,
                  size: 34,
                  tooltip: tr(context, 'Main feeling', 'Principal'),
                  onPressed: () => _togglePrimary(e.key),
                ),
              ],
            ),
        ],
      ],
    );
  }

  Widget _durationTrend() {
    final theme = Theme.of(context);
    final es = moodEs(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr(context, 'How long has it been like this?', '¿Cuánto tiempo lleva así?'),
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final d in MoodDuration.values)
              PrismChip(
                label: es ? d.es : d.en,
                selected: _d.duration == d,
                onTap: () => _set((_) => _copy(duration: _d.duration == d ? null : d)),
              ),
          ],
        ),
        const SizedBox(height: 14),
        Text(tr(context, 'Which way is it going?', '¿Hacia dónde va?'), style: theme.textTheme.bodyMedium),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final t in MoodTrend.values)
              PrismChip(
                avatar: Icon(t.icon, size: 16),
                label: es ? t.es : t.en,
                selected: _d.trend == t,
                onTap: () => _set((_) => _copy(trend: _d.trend == t ? null : t)),
              ),
          ],
        ),
      ],
    );
  }

  Widget _influences() {
    final theme = Theme.of(context);
    final es = moodEs(context);
    final all = ref.watch(moodInfluencesProvider(es));
    final on = _d.influences.toSet();
    void toggle(String id) {
      final next = [..._d.influences];
      if (!next.remove(id)) next.add(id);
      if (id == unknownInfluence) {
        next.removeWhere((x) => x != unknownInfluence);
      } else {
        next.remove(unknownInfluence);
      }
      _set((_) => _copy(influences: next));
    }

    final cats = <(String, String)>[
      for (final (k, en, sp, _) in influenceCategories) (k, es ? sp : en),
      for (final c in {
        for (final i in all)
          if (i.custom && !influenceCategories.any((x) => x.$1 == i.category)) i.category,
      })
        (c, c == 'custom' ? (es ? 'Tuyas' : 'Your own') : c),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (cat, label) in cats) ...[
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final i in all.where((i) => i.category == cat))
                PrismChip(label: i.label, selected: on.contains(i.id), onTap: () => toggle(i.id)),
              PrismChip(
                avatar: const Icon(Icons.add, size: 16),
                label: es ? 'Añadir' : 'Add',
                selected: false,
                onTap: () => _addInfluence(cat),
              ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        Align(
          alignment: Alignment.centerLeft,
          child: PrismChip(
            avatar: const Text('🤷'),
            label: es ? 'No lo sé' : 'I don’t know',
            selected: on.contains(unknownInfluence),
            onTap: () => toggle(unknownInfluence),
          ),
        ),
      ],
    );
  }

  Widget _needs() {
    final es = moodEs(context);
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final (id, emoji, en, sp) in moodNeeds)
          PrismChip(
            avatar: Text(emoji),
            label: es ? sp : en,
            selected: _d.needs.contains(id),
            onTap: () {
              final next = [..._d.needs];
              if (!next.remove(id)) next.add(id);
              _set((_) => _copy(needs: next));
            },
          ),
      ],
    );
  }

  Widget _who() {
    final theme = Theme.of(context);
    final es = moodEs(context);
    final attr = _d.attribution;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PrismSegmentedControl<MoodAttribution>(
          segments: [
            PrismSegment(value: MoodAttribution.individual, label: es ? 'Individual' : 'Individual'),
            PrismSegment(value: MoodAttribution.collective, label: es ? 'Colectivo' : 'Collective'),
            PrismSegment(value: MoodAttribution.unattributed, label: es ? 'Sin atribuir' : 'Unattributed'),
          ],
          selected: attr,
          onChanged: (a) {
            _whoTouched = true;
            _set((_) => _copy(attribution: a));
          },
        ),
        const SizedBox(height: 8),
        Text(switch (attr) {
          MoodAttribution.individual => tr(
            context,
            'Felt by the headmates below. Pick more than one if several feel it.',
            'Lo sienten los headmates de abajo. Elige varios si hace falta.',
          ),
          MoodAttribution.collective => tr(
            context,
            'Shared by the system as a whole, or by everyone listed.',
            'Compartido por el sistema entero o por quienes aparecen.',
          ),
          MoodAttribution.unattributed => tr(
            context,
            'Not sure who, or rather not say. That’s fine.',
            'No se sabe quién, o prefieres no decirlo. Está bien.',
          ),
        }, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        if (attr != MoodAttribution.unattributed) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final m in _d.members) MoodMemberTag(m, size: 24),
              PrismButton(
                label: _d.members.isEmpty
                    ? tr(context, 'Choose headmates', 'Elegir headmates')
                    : tr(context, 'Change', 'Cambiar'),
                icon: Icons.person_add_alt,
                density: PrismControlDensity.compact,
                onPressed: _pickWho,
              ),
            ],
          ),
        ],
        if (!_whoTouched && _autoFronter != null) ...[
          const SizedBox(height: 8),
          Text(
            tr(
              context,
              'Filled in from who’s fronting. Change it if it’s someone else. Logging a mood never records a switch.',
              'Rellenado con quien está al frente. Cámbialo si es otra persona. Registrar un ánimo nunca registra un cambio.',
            ),
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ],
    );
  }

  Widget _body() {
    final theme = Theme.of(context);
    final n = _d.bodySensations.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _scale(MoodScale.physical),
        PrismListRow(
          padding: EdgeInsets.zero,
          leading: Icon(AppIcons.navHealth, color: theme.colorScheme.primary),
          title: Text(
            n > 0
                ? tr(context, '$n body sensations', '$n sensaciones')
                : tr(context, 'Open the body map', 'Abrir el mapa corporal'),
          ),
          subtitle: Text(
            tr(
              context,
              'Where you feel it is recorded in Health › Body Map.',
              'Dónde lo sientes se registra en Salud › Mapa corporal.',
            ),
          ),
          showChevron: true,
          onTap: () {
            final id = widget.editing?.id;
            // Read the router before closing: this sheet's context is gone
            // once it pops. Inline (Log Mood tab) there is no sheet to close.
            final router = GoRouter.of(context);
            if (!widget.embedded) Navigator.of(context).pop();
            router.go(
              n > 0 && id != null
                  ? AppRoutePaths.healthMoodSensations(id)
                  : '${AppRoutePaths.health}?tab=map',
            );
          },
        ),
      ],
    );
  }

  Widget _questions(List<TrackerRecord> qs) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final q in qs)
          if (q.str('type') == 'scale')
            MoodScaleInput(
              label: q.title,
              low: q.str('low') ?? '',
              high: q.str('high') ?? '',
              value: (_d.answers[q.id] as num?)?.toInt(),
              onChanged: (v) {
                final next = {..._d.answers};
                if (v == null) {
                  next.remove(q.id);
                } else {
                  next[q.id] = v;
                }
                _set((_) => _copy(answers: next));
              },
            )
          else
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(q.title, style: theme.textTheme.bodyMedium),
                  const SizedBox(height: 6),
                  PrismTextField(
                    controller: _answerText.putIfAbsent(
                      q.id,
                      () => TextEditingController(text: '${_d.answers[q.id] ?? ''}'),
                    ),
                    minLines: 1,
                    maxLines: 3,
                  ),
                ],
              ),
            ),
      ],
    );
  }

  Widget _privacyCard() {
    final theme = Theme.of(context);
    return MoodCard(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PrismSwitchRow(
            icon: Icons.lock_outline,
            title: tr(context, 'Keep this private', 'Mantener privado'),
            value: _d.isPrivate,
            onChanged: (v) => _set((_) => _copy(isPrivate: v)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              tr(
                context,
                'Private check-ins stay hidden on Mood pages until someone taps “Show private”, and are left out of exports unless you include them. Reminders never show what you logged. They are not encrypted separately: anyone who can open Prism on this device can reveal them.',
                'Los registros privados quedan ocultos en las páginas de Ánimo hasta que alguien toca «Mostrar privados», y no se exportan salvo que los incluyas. Los recordatorios nunca muestran lo que registraste. No se cifran aparte: quien pueda abrir Prism en este dispositivo puede verlos.',
              ),
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}

const _keep = Object();
