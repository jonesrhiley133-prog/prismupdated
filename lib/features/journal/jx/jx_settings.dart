// Journal & Dreams settings, the banner studio and the mood integration.
import 'dart:async';

import 'package:prism_plurality/domain/models/mood_entry.dart';
import 'package:prism_plurality/features/experiences/color_sheet.dart';
import 'package:prism_plurality/features/journal/jx/jx_data.dart';
import 'package:prism_plurality/features/journal/jx/jx_dream_editor.dart';
import 'package:prism_plurality/features/journal/jx/jx_editor.dart';
import 'package:prism_plurality/features/journal/jx/jx_library.dart';
import 'package:prism_plurality/features/journal/jx/jx_share.dart';
import 'package:prism_plurality/features/journal/jx/jx_widgets.dart';
import 'package:prism_plurality/features/links/models/record_ref.dart';
import 'package:prism_plurality/features/links/providers/link_providers.dart';
import 'package:prism_plurality/features/mood/providers/mood_providers.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

// ── Mood ─────────────────────────────────────────────────────────────────────

/// Mood check-ins near [at] (within two hours), newest first.
List<MoodEntry> jxNearbyMoods(List<MoodEntry> all, DateTime at, {String? memberId}) => [
  for (final m in all)
    if (m.recordedAt.difference(at).inMinutes.abs() <= 120 &&
        (memberId == null || m.memberId == null || m.memberId == memberId))
      m,
];

/// Links an entry to a mood check-in, or creates one from the entry's mood.
/// Never creates a second check-in when one is already linked.
Future<void> jxLinkMood(BuildContext context, WidgetRef ref, TrackerRecord record) async {
  final self = RecordRef(RecordRef.rec, record.id);
  final linked = ref
      .read(recordLinksProvider)
      .any((l) => (l.a == self && l.b.type == RecordRef.mood) || (l.b == self && l.a.type == RecordRef.mood));
  if (linked) {
    PrismToast.show(
      context,
      message: tr(context, 'Already linked to a mood check-in', 'Ya está vinculada a un registro de ánimo'),
    );
    return;
  }
  final at = record.occurredAt ?? record.createdAt;
  final near = jxNearbyMoods(ref.read(moodEntriesProvider).value ?? const [], at, memberId: record.memberId);
  final level = record.fields['mood'] is num ? (record.fields['mood'] as num).toInt().clamp(1, 5) : null;
  final pick = await PrismSheet.show<String>(
    context: context,
    title: tr(context, 'Mood check-in', 'Registro de ánimo'),
    subtitle: tr(
      context,
      'Link one you already logged, or create one.',
      'Vincula uno que ya registraste o crea uno.',
    ),
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final m in near)
          PrismListRow(
            leading: Text(
              ['😞', '🙁', '😐', '🙂', '😄'][(m.mood - 1).clamp(0, 4)],
              style: const TextStyle(fontSize: 22),
            ),
            title: Text(jxDateLabel(ctx, m.recordedAt)),
            subtitle: m.note == null ? null : Text(m.note!, maxLines: 1, overflow: TextOverflow.ellipsis),
            onTap: () => Navigator.of(ctx).pop(m.id),
          ),
        if (near.isEmpty)
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              tr(
                ctx,
                'No check-ins within two hours of this entry.',
                'No hay registros a menos de dos horas.',
              ),
            ),
          ),
        const SizedBox(height: 8),
        PrismButton(
          label: level == null
              ? tr(ctx, 'Create a neutral check-in', 'Crear un registro neutral')
              : tr(ctx, 'Create from this entry’s mood', 'Crear con el ánimo de esta entrada'),
          icon: Icons.add,
          tone: PrismButtonTone.filled,
          onPressed: () => Navigator.of(ctx).pop('__new'),
        ),
      ],
    ),
  );
  if (pick == null) return;
  var moodId = pick;
  if (pick == '__new') {
    final created = await ref
        .read(moodNotifierProvider.notifier)
        .create(
          mood: level ?? 3,
          intensity: 5,
          memberId: record.memberId,
          recordedAt: at,
          note: record.title.isEmpty ? null : record.title,
        );
    if (created == null) return;
    moodId = created.id;
  }
  await ref.read(linkActionsProvider).link(self, RecordRef(RecordRef.mood, moodId));
  if (context.mounted) {
    PrismToast.show(context, message: tr(context, 'Linked to mood', 'Vinculada al ánimo'), icon: Icons.link);
  }
}

// ── Banner studio ────────────────────────────────────────────────────────────

class JxBannerStudio extends ConsumerStatefulWidget {
  const JxBannerStudio({super.key, required this.tab, this.memberId});
  final String tab;
  final String? memberId;
  @override
  ConsumerState<JxBannerStudio> createState() => _JxBannerStudioState();
}

class _JxBannerStudioState extends ConsumerState<JxBannerStudio> {
  late Map<String, dynamic> _b;
  late final TextEditingController _title, _subtitle, _stickers;

  @override
  void initState() {
    super.initState();
    final rec = ref.read(jxSettingsRecordProvider);
    _b = Map.of(JxSettings(rec, memberId: widget.memberId).banner(widget.tab).f);
    _title = TextEditingController(text: _b['title'] as String? ?? '');
    _subtitle = TextEditingController(text: _b['subtitle'] as String? ?? '');
    _stickers = TextEditingController(text: (_b['stickers'] as List?)?.join(' ') ?? '');
  }

  @override
  void dispose() {
    _title.dispose();
    _subtitle.dispose();
    _stickers.dispose();
    super.dispose();
  }

  void _set(String k, Object? v) => setState(() => v == null ? _b.remove(k) : _b[k] = v);

  Future<void> _save() async {
    _set('title', _title.text.trim().isEmpty ? null : _title.text.trim());
    _set('subtitle', _subtitle.text.trim().isEmpty ? null : _subtitle.text.trim());
    final st = _stickers.text.split(RegExp(r'\s+')).where((x) => x.isNotEmpty).toList();
    _set('stickers', st.isEmpty ? null : st);
    await ref.read(jxActionsProvider).saveSettings({
      'banner.${widget.tab}': _b.isEmpty ? null : _b,
    }, memberId: widget.memberId);
    if (mounted) {
      PrismToast.show(context, message: tr(context, 'Banner saved', 'Banner guardado'), icon: Icons.check);
    }
  }

  Widget _slider(String label, String key, double value, double min, double max) => Row(
    children: [
      SizedBox(width: 110, child: Text(label, style: Theme.of(context).textTheme.bodySmall)),
      Expanded(
        child: Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          onChanged: (v) => _set(key, double.parse(v.toStringAsFixed(2))),
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final banner = JxBanner(_b);
    final night = widget.tab == 'dreams';
    final t = Theme.of(context).textTheme;
    final colors = banner.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          night
              ? tr(context, 'Dreams banner', 'Banner de sueños')
              : tr(context, 'Journal banner', 'Banner del diario'),
          style: t.titleLarge,
        ),
        Text(
          widget.memberId == null
              ? tr(context, 'Applies to the whole system.', 'Se aplica a todo el sistema.')
              : tr(context, 'Only for this headmate.', 'Solo para este integrante.'),
          style: t.bodySmall,
        ),
        const SizedBox(height: 12),
        JxBannerView(
          banner: JxBanner({..._b, 'hidden': null, 'title': _title.text, 'subtitle': _subtitle.text}),
          night: night,
          title: _title.text.isEmpty
              ? (night ? tr(context, 'Dream Journal', 'Diario de sueños') : tr(context, 'Journal', 'Diario'))
              : _title.text,
          subtitle: _subtitle.text.isEmpty ? tr(context, 'Your subtitle', 'Tu subtítulo') : _subtitle.text,
        ),
        const SizedBox(height: 12),
        PrismSwitchRow(
          title: tr(context, 'Show banner', 'Mostrar banner'),
          value: banner.visible,
          onChanged: (v) => _set('hidden', v ? null : true),
        ),
        PrismTextField(
          controller: _title,
          labelText: tr(context, 'Title', 'Título'),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        PrismTextField(
          controller: _subtitle,
          labelText: tr(context, 'Subtitle', 'Subtítulo'),
          onChanged: (_) => setState(() {}),
        ),
        JxSectionTitle(tr(context, 'Presets', 'Plantillas')),
        SizedBox(
          height: 74,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              _PresetSwatch(
                label: tr(context, 'Theme', 'Tema'),
                colors: [
                  Theme.of(context).colorScheme.primaryContainer,
                  Theme.of(context).colorScheme.secondaryContainer,
                ],
                selected: banner.preset == null && colors.isEmpty,
                onTap: () => setState(
                  () => _b
                    ..remove('preset')
                    ..remove('colors'),
                ),
              ),
              for (final p in jxBannerPresets)
                _PresetSwatch(
                  label: p.name,
                  colors: p.colors.map(Color.new).toList(),
                  selected: banner.preset == p.id && colors.isEmpty,
                  onTap: () => setState(
                    () => _b
                      ..['preset'] = p.id
                      ..remove('colors'),
                  ),
                ),
            ],
          ),
        ),
        JxSectionTitle(tr(context, 'Colours', 'Colores')),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final (i, c) in colors.indexed)
              GestureDetector(
                onTap: () async {
                  final picked = await showPrismColorPicker(context: context, initial: Color(c));
                  if (picked != null) _set('colors', [...colors]..[i] = picked.toARGB32());
                },
                onLongPress: () => _set('colors', colors.length == 1 ? null : ([...colors]..removeAt(i))),
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: Color(c),
                    shape: BoxShape.circle,
                    border: Border.all(color: Theme.of(context).colorScheme.outline),
                  ),
                ),
              ),
            if (colors.length < 4)
              PrismButton(
                label: tr(context, 'Add colour', 'Añadir color'),
                icon: Icons.palette_outlined,
                density: PrismControlDensity.compact,
                onPressed: () async {
                  final picked = await showPrismColorPicker(
                    context: context,
                    initial: Theme.of(context).colorScheme.primary,
                  );
                  if (picked != null) _set('colors', [...colors, picked.toARGB32()]);
                },
              ),
            PrismChip(
              label: tr(context, 'Gradient', 'Degradado'),
              selected: banner.gradient,
              onTap: () => _set('gradient', banner.gradient ? false : null),
            ),
            PrismButton(
              label: banner.textColor == null
                  ? tr(context, 'Text colour', 'Color del texto')
                  : tr(context, 'Reset text colour', 'Restablecer texto'),
              icon: Icons.format_color_text,
              density: PrismControlDensity.compact,
              onPressed: () async {
                if (banner.textColor != null) return _set('textColor', null);
                final picked = await showPrismColorPicker(
                  context: context,
                  initial: Theme.of(context).colorScheme.onPrimaryContainer,
                );
                if (picked != null) _set('textColor', picked.toARGB32());
              },
            ),
          ],
        ),
        if (colors.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              tr(
                context,
                'Tap a colour to change it, long-press to remove.',
                'Toca un color para cambiarlo; mantén para quitarlo.',
              ),
              style: t.labelSmall,
            ),
          ),
        JxSectionTitle(tr(context, 'Text', 'Texto')),
        PrismSegmentedControl<String>(
          segments: [
            PrismSegment(value: 'start', label: tr(context, 'Left', 'Izquierda')),
            PrismSegment(value: 'center', label: tr(context, 'Centre', 'Centro')),
            PrismSegment(value: 'end', label: tr(context, 'Right', 'Derecha')),
          ],
          selected: banner.align,
          onChanged: (v) => _set('align', v == 'start' ? null : v),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            PrismChip(
              label: tr(context, 'Default font', 'Fuente predeterminada'),
              selected: banner.font == null,
              onTap: () => _set('font', null),
            ),
            for (final fam in jxFonts)
              PrismChip(
                label: fam,
                selected: banner.font == fam,
                onTap: () {
                  jxLoadFont(fam);
                  _set('font', fam);
                },
              ),
          ],
        ),
        JxSectionTitle(tr(context, 'Stickers', 'Stickers')),
        PrismTextField(
          controller: _stickers,
          hintText: '🌙 ✨ ⭐',
          labelText: tr(context, 'Emoji stickers (spaces)', 'Stickers emoji (espacios)'),
        ),
        PrismSwitchRow(
          title: tr(context, 'Show stickers', 'Mostrar stickers'),
          value: banner.showStickers,
          onChanged: (v) => _set('noStickers', v ? null : true),
        ),
        JxSectionTitle(tr(context, 'Image', 'Imagen')),
        Wrap(
          spacing: 8,
          children: [
            PrismButton(
              label: banner.image == null
                  ? tr(context, 'Choose image', 'Elegir imagen')
                  : tr(context, 'Change image', 'Cambiar imagen'),
              icon: Icons.image_outlined,
              onPressed: () async {
                final id = await PrismMedia.pickImage(ref);
                if (id != null) _set('image', id);
              },
            ),
            if (banner.image != null)
              PrismButton(
                label: tr(context, 'Remove', 'Quitar'),
                icon: Icons.close,
                onPressed: () => _set('image', null),
              ),
          ],
        ),
        if (banner.image != null) ...[
          _slider(tr(context, 'Position', 'Posición'), 'imageY', banner.imageY, -1, 1),
          _slider(tr(context, 'Opacity', 'Opacidad'), 'imageOpacity', banner.imageOpacity, 0.1, 1),
          _slider(tr(context, 'Darken', 'Oscurecer'), 'overlay', banner.overlay, 0, 0.8),
        ],
        JxSectionTitle(tr(context, 'Shape', 'Forma')),
        _slider(tr(context, 'Height', 'Altura'), 'height', banner.height, 90, 260),
        _slider(tr(context, 'Corners', 'Esquinas'), 'radius', banner.radius, 0, 40),
        PrismSwitchRow(
          title: tr(context, 'Border', 'Borde'),
          value: banner.border,
          onChanged: (v) => _set('border', v ? true : null),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            PrismButton(
              label: tr(context, 'Reset', 'Restablecer'),
              icon: Icons.restart_alt,
              onPressed: () {
                _title.clear();
                _subtitle.clear();
                _stickers.clear();
                setState(() => _b = {});
              },
            ),
            const Spacer(),
            PrismButton(
              label: tr(context, 'Save banner', 'Guardar banner'),
              icon: Icons.check,
              tone: PrismButtonTone.filled,
              onPressed: _save,
            ),
          ],
        ),
      ],
    );
  }
}

class _PresetSwatch extends StatelessWidget {
  const _PresetSwatch({
    required this.label,
    required this.colors,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final List<Color> colors;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: GestureDetector(
          onTap: onTap,
          child: SizedBox(
            width: 76,
            child: Column(
              children: [
                Container(
                  height: 48,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    gradient: LinearGradient(
                      colors: colors.length > 1 ? colors : [colors.first, colors.first],
                    ),
                    border: Border.all(
                      color: selected ? cs.primary : cs.outlineVariant,
                      width: selected ? 2.5 : 1,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Settings ─────────────────────────────────────────────────────────────────

class JxSettingsPage extends ConsumerStatefulWidget {
  const JxSettingsPage({super.key, required this.goPage, this.dreams = false});
  final void Function(String) goPage;
  final bool dreams;
  @override
  ConsumerState<JxSettingsPage> createState() => _JxSettingsPageState();
}

class _JxSettingsPageState extends ConsumerState<JxSettingsPage> {
  /// Null edits system-wide settings; otherwise this headmate's overrides.
  String? _scope;
  final _placeholders = TextEditingController();
  final _fields = TextEditingController();
  bool _loaded = false;

  @override
  void dispose() {
    _placeholders.dispose();
    _fields.dispose();
    super.dispose();
  }

  Future<void> _put(String k, Object? v, {bool systemOnly = false}) =>
      ref.read(jxActionsProvider).saveSettings({k: v}, memberId: systemOnly ? null : _scope);

  Widget _group(String title, List<Widget> children) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: PrismSurface(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          ...children,
        ],
      ),
    ),
  );

  Widget _hideChips(List<JxOption> options, Set<String> hidden, String key) {
    final es = jxEs(context);
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final o in options)
          PrismChip(
            label: '${o.emoji} ${o.label(es)}',
            selected: !hidden.contains(o.id),
            onTap: () {
              final next = {...hidden};
              next.contains(o.id) ? next.remove(o.id) : next.add(o.id);
              _put(key, next.isEmpty ? null : next.toList());
            },
          ),
      ],
    );
  }

  Widget _label(String s) => Padding(
    padding: const EdgeInsets.only(top: 10, bottom: 6),
    child: Text(s, style: Theme.of(context).textTheme.labelLarge),
  );

  Widget _customManager(String kind, String addLabel) {
    final items = ref.watch(jxItemsProvider(kind));
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final i in items)
          PrismChip(
            label: '${i.emoji ?? '🔖'} ${i.name}${i.archived ? ' (${tr(context, 'hidden', 'oculto')})' : ''}',
            selected: !i.archived,
            onTap: () async {
              final v = await PrismSheet.show<String>(
                context: context,
                title: i.name,
                builder: (ctx) => Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PrismListRow(
                      title: Text(
                        i.archived ? tr(ctx, 'Show again', 'Mostrar de nuevo') : tr(ctx, 'Hide', 'Ocultar'),
                      ),
                      onTap: () => Navigator.of(ctx).pop('toggle'),
                    ),
                    PrismListRow(
                      title: Text(tr(ctx, 'Delete', 'Eliminar')),
                      destructive: true,
                      onTap: () => Navigator.of(ctx).pop('delete'),
                    ),
                  ],
                ),
              );
              final a = ref.read(jxActionsProvider);
              if (v == 'toggle') await a.save(i.r.withFields({'archived': i.archived ? null : true}));
              if (v == 'delete') await a.deleteItem(kind, i.id);
            },
          ),
        PrismChip(
          label: '+ $addLabel',
          selected: false,
          onTap: () => jxQuickItem(context, ref, kind, addLabel),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final rec = ref.watch(jxSettingsRecordProvider);
    final s = JxSettings(rec, memberId: _scope);
    final system = JxSettings(rec);
    final es = jxEs(context);
    final t = Theme.of(context).textTheme;
    final fronter = currentFronterId(ref);
    final members = ref.watch(jxMembersProvider);
    if (!_loaded) {
      _loaded = true;
      _placeholders.text = s.placeholders.join('\n');
      _fields.text = system.customFields.join('\n');
    }
    final types = ref.watch(jxTypesProvider);
    final appearance = _group(tr(context, 'Look & layout', 'Aspecto y diseño'), [
      PrismListRow(
        leading: const Icon(Icons.wallpaper_outlined),
        title: Text(tr(context, 'Journal banner', 'Banner del diario')),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => _openBanner('journal'),
      ),
      PrismListRow(
        leading: const Icon(Icons.nightlight_outlined),
        title: Text(tr(context, 'Dreams banner', 'Banner de sueños')),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => _openBanner('dreams'),
      ),
      PrismSelect<String>(
        labelText: tr(context, 'Entry layout', 'Diseño de entradas'),
        value: s.layout.name,
        items: [for (final l in JxLayout.values) PrismSelectItem(value: l.name, label: l.label(es))],
        onChanged: (v) => _put('layout', v),
      ),
      const SizedBox(height: 8),
      PrismSelect<String>(
        labelText: tr(context, 'Sort entries by', 'Ordenar entradas por'),
        value: s.sort.name,
        items: [for (final o in JxSort.values) PrismSelectItem(value: o.name, label: o.label(es))],
        onChanged: (v) => _put('sort', v),
      ),
      PrismSwitchRow(
        title: tr(context, 'Compact quick actions', 'Acciones rápidas compactas'),
        value: s.compactActions,
        onChanged: (v) => _put('compactActions', v ? true : null),
      ),
      PrismSwitchRow(
        title: tr(context, 'Quick Write box', 'Cuadro de escritura rápida'),
        value: s.showQuickWrite,
        onChanged: (v) => _put('noQuickWrite', v ? null : true),
      ),
      PrismSwitchRow(
        title: tr(context, 'On This Day', 'En este día'),
        value: s.showOnThisDay,
        onChanged: (v) => _put('noOnThisDay', v ? null : true),
      ),
      PrismSwitchRow(
        title: tr(context, 'Headmate filter pills', 'Filtro por integrante'),
        value: s.showPills,
        onChanged: (v) => _put('noPills', v ? null : true),
      ),
      PrismSwitchRow(
        title: tr(context, 'Start with stats collapsed', 'Empezar con datos plegados'),
        value: s.statsCollapsed,
        onChanged: (v) => _put('statsOpen', v ? null : true),
      ),
    ]);
    final writing = _group(tr(context, 'Writing', 'Escritura'), [
      PrismSelect<String>(
        labelText: tr(context, 'Default entry type', 'Tipo de entrada predeterminado'),
        value: types.any((x) => x.id == s.defaultType) ? s.defaultType : 'journal',
        items: [for (final x in types) PrismSelectItem(value: x.id, label: '${x.emoji} ${x.label(es)}')],
        onChanged: (v) => _put('defaultType', v),
      ),
      _label(tr(context, 'Who is the author by default', 'Autoría predeterminada')),
      PrismSegmentedControl<String>(
        segments: [
          PrismSegment(value: 'fronter', label: tr(context, 'Fronter', 'Al frente')),
          PrismSegment(value: 'manual', label: tr(context, 'Choose', 'Elegir')),
          PrismSegment(value: 'anon', label: tr(context, 'Anonymous', 'Anónimo')),
        ],
        selected: s.authorMode,
        onChanged: (v) => _put('authorMode', v == 'fronter' ? null : v),
      ),
      PrismSwitchRow(
        title: tr(context, 'New entries are private', 'Entradas nuevas privadas'),
        value: s.defaultPrivate,
        onChanged: (v) => _put('defaultPrivate', v ? true : null),
      ),
      PrismSwitchRow(
        title: tr(context, 'Autosave drafts', 'Guardar borradores automáticamente'),
        value: s.autosave,
        onChanged: (v) => _put('noAutosave', v ? null : true),
      ),
      PrismSwitchRow(
        title: tr(context, 'Show word count', 'Mostrar número de palabras'),
        value: s.wordCount,
        onChanged: (v) => _put('noWordCount', v ? null : true),
      ),
      _label(tr(context, 'Text size in the editor', 'Tamaño del texto en el editor')),
      Slider(
        value: s.editorScale,
        min: 0.8,
        max: 1.6,
        divisions: 8,
        label: '${(s.editorScale * 100).round()}%',
        onChanged: (v) => _put('editorScale', v == 1 ? null : v),
      ),
      _label(tr(context, 'Editor font', 'Fuente del editor')),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          PrismChip(
            label: tr(context, 'App font', 'Fuente de la app'),
            selected: s.editorFont == null,
            onTap: () => _put('editorFont', null),
          ),
          for (final f in jxFonts)
            PrismChip(
              label: f,
              selected: s.editorFont == f,
              onTap: () {
                jxLoadFont(f);
                _put('editorFont', f);
              },
            ),
        ],
      ),
      const SizedBox(height: 8),
      PrismSelect<int>(
        labelText: tr(context, 'Versions kept per entry', 'Versiones guardadas por entrada'),
        value: const [5, 10, 20, 50, 100].contains(s.versionsKept) ? s.versionsKept : 20,
        items: [
          for (final n in const [5, 10, 20, 50, 100]) PrismSelectItem(value: n, label: '$n'),
        ],
        onChanged: (v) => _put('versions', v),
      ),
      _label(tr(context, 'Quick Write placeholders (one per line)', 'Textos de ejemplo (uno por línea)')),
      PrismTextField(controller: _placeholders, minLines: 3, maxLines: 8),
      Align(
        alignment: Alignment.centerRight,
        child: PrismButton(
          label: tr(context, 'Save placeholders', 'Guardar textos'),
          density: PrismControlDensity.compact,
          onPressed: () {
            final l = _placeholders.text.split('\n').map((x) => x.trim()).where((x) => x.isNotEmpty).toList();
            _put('placeholders', l.isEmpty ? null : l);
            PrismToast.show(context, message: tr(context, 'Saved', 'Guardado'));
          },
        ),
      ),
      _label(tr(context, 'Details shown in the editor', 'Detalles visibles en el editor')),
      _hideChips(jxMetaFields, s.hiddenMeta, 'hideMeta'),
      _label(tr(context, 'Custom entry types', 'Tipos de entrada propios')),
      _customManager(JxKind.type, tr(context, 'New type', 'Nuevo tipo')),
      _label(
        tr(
          context,
          'Custom fields (one per line, system-wide)',
          'Campos propios (uno por línea, todo el sistema)',
        ),
      ),
      PrismTextField(controller: _fields, minLines: 2, maxLines: 6),
      Align(
        alignment: Alignment.centerRight,
        child: PrismButton(
          label: tr(context, 'Save fields', 'Guardar campos'),
          density: PrismControlDensity.compact,
          onPressed: () {
            final l = _fields.text.split('\n').map((x) => x.trim()).where((x) => x.isNotEmpty).toList();
            _put('customFields', l.isEmpty ? null : l, systemOnly: true);
            PrismToast.show(context, message: tr(context, 'Saved', 'Guardado'));
          },
        ),
      ),
    ]);
    final dreams = _group(tr(context, 'Dreams', 'Sueños'), [
      PrismSwitchRow(
        title: tr(context, 'Low-brightness mode', 'Modo de poco brillo'),
        subtitle: tr(context, 'Dims the Dreams tab.', 'Atenúa la pestaña de sueños.'),
        value: s.lowLight,
        onChanged: (v) => _put('lowLight', v ? true : null),
      ),
      PrismSwitchRow(
        title: tr(context, 'Dim automatically at night', 'Atenuar por la noche'),
        subtitle: tr(context, 'From 9 pm to 7 am.', 'De 21:00 a 7:00.'),
        value: s.autoLowLight,
        onChanged: (v) => _put('autoLowLight', v ? true : null),
      ),
      PrismSwitchRow(
        title: tr(context, 'Start with dream stats collapsed', 'Empezar con datos plegados'),
        value: s.dreamStatsCollapsed,
        onChanged: (v) => _put('dreamStatsOpen', v ? null : true),
      ),
      PrismSwitchRow(
        title: tr(context, 'Suggest connections', 'Sugerir conexiones'),
        subtitle: tr(
          context,
          'Only suggestions — nothing is linked unless you approve.',
          'Solo sugerencias; nada se vincula sin tu aprobación.',
        ),
        value: s.suggestConnections,
        onChanged: (v) => _put('noSuggest', v ? null : true),
      ),
      PrismSwitchRow(
        title: tr(context, 'Offer a content warning for nightmares', 'Ofrecer advertencia para pesadillas'),
        value: s.nightmareCw,
        onChanged: (v) => _put('nightmareCw', v ? null : false),
      ),
      _label(tr(context, 'Editor sections', 'Secciones del editor')),
      _hideChips(jxDreamSections, s.hiddenDreamSections, 'hideDream'),
      _label(tr(context, 'Characteristic scale', 'Escala de características')),
      PrismSegmentedControl<int>(
        segments: [
          for (final n in const [3, 5, 7, 10]) PrismSegment(value: n, label: '1–$n'),
        ],
        selected: const [3, 5, 7, 10].contains(s.charMax) ? s.charMax : 5,
        onChanged: (v) => _put('charMax', v == 5 ? null : v),
      ),
      _label(
        tr(
          context,
          'Characteristics shown (long-press to rename)',
          'Características visibles (mantén para renombrar)',
        ),
      ),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final c in jxDreamCharacteristics)
            GestureDetector(
              onLongPress: () => _renameChar(c, s),
              child: PrismChip(
                label: '${c.emoji} ${s.charLabels[c.id] ?? c.label(es)}',
                selected: !s.hiddenChars.contains(c.id),
                onTap: () {
                  final next = {...s.hiddenChars};
                  next.contains(c.id) ? next.remove(c.id) : next.add(c.id);
                  _put('hideChars', next.isEmpty ? null : next.toList());
                },
              ),
            ),
        ],
      ),
      _label(tr(context, 'Classifications shown', 'Clasificaciones visibles')),
      _hideChips(jxDreamClasses, s.hiddenClasses, 'hideClasses'),
      _label(tr(context, 'Custom classifications', 'Clasificaciones propias')),
      _customManager(JxKind.dreamClass, tr(context, 'New classification', 'Nueva clasificación')),
    ]);
    final prompts = _group(tr(context, 'Prompts', 'Consignas'), [
      PrismSwitchRow(
        title: tr(context, 'Daily prompt', 'Consigna diaria'),
        value: s.dailyPrompt,
        onChanged: (v) => _put('noDailyPrompt', v ? null : true),
      ),
      _label(tr(context, 'Categories shown', 'Categorías visibles')),
      _hideChips(jxPromptCategories, s.hiddenPromptCats, 'hidePromptCats'),
      _label(tr(context, 'Depth', 'Profundidad')),
      PrismSegmentedControl<int>(
        segments: [
          PrismSegment(value: 0, label: tr(context, 'Any', 'Todas')),
          PrismSegment(value: 1, label: tr(context, 'Light', 'Ligera')),
          PrismSegment(value: 2, label: tr(context, 'Medium', 'Media')),
          PrismSegment(value: 3, label: tr(context, 'Deep', 'Profunda')),
        ],
        selected: s.promptDepth ?? 0,
        onChanged: (v) => _put('promptDepth', v == 0 ? null : v),
      ),
      if (s.hiddenPrompts.isNotEmpty)
        Align(
          alignment: Alignment.centerLeft,
          child: PrismButton(
            label: tr(
              context,
              'Show ${s.hiddenPrompts.length} hidden prompts again',
              'Mostrar ${s.hiddenPrompts.length} consignas ocultas',
            ),
            density: PrismControlDensity.compact,
            onPressed: () => _put('hidePrompts', null),
          ),
        ),
    ]);
    final privacy = _group(tr(context, 'Privacy', 'Privacidad'), [
      PrismSwitchRow(
        title: tr(context, 'Require unlock to open the journal', 'Pedir desbloqueo para abrir el diario'),
        subtitle: tr(
          context,
          'Uses your app PIN or biometrics. Entries are not encrypted by this setting.',
          'Usa tu PIN o biometría. Este ajuste no cifra las entradas.',
        ),
        value: system.lock,
        onChanged: (v) => _put('lock', v ? true : null, systemOnly: true),
      ),
      PrismSwitchRow(
        title: tr(context, 'Hide previews in lists', 'Ocultar vistas previas'),
        value: s.hidePreviews,
        onChanged: (v) => _put('hidePreviews', v ? true : null),
      ),
      PrismSwitchRow(
        title: tr(context, 'Hide previews of private entries', 'Ocultar vistas previas privadas'),
        value: s.blurPrivate,
        onChanged: (v) => _put('blurPrivate', v ? null : false),
      ),
      PrismSwitchRow(
        title: tr(context, 'Resurface memories', 'Recordar entradas pasadas'),
        subtitle: tr(
          context,
          'On This Day and reminders of older entries.',
          'En este día y recordatorios de entradas antiguas.',
        ),
        value: s.resurfacing,
        onChanged: (v) => _put('noResurface', v ? null : true),
      ),
      PrismSelect<int>(
        labelText: tr(context, 'Keep Recently Deleted for', 'Conservar eliminadas durante'),
        value: const [7, 14, 30, 60, 90, 365].contains(system.trashDays) ? system.trashDays : 30,
        items: [
          for (final n in const [7, 14, 30, 60, 90, 365])
            PrismSelectItem(value: n, label: tr(context, '$n days', '$n días')),
        ],
        onChanged: (v) => _put('trashDays', v, systemOnly: true),
      ),
      const SizedBox(height: 6),
      Text(
        tr(
          context,
          'Nothing in your journal is ever published or shared automatically.',
          'Nada de tu diario se publica ni se comparte automáticamente.',
        ),
        style: t.labelSmall,
      ),
    ]);
    final data = _group(tr(context, 'Data', 'Datos'), [
      PrismListRow(
        leading: const Icon(Icons.import_export),
        title: Text(tr(context, 'Import & export', 'Importar y exportar')),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => widget.goPage('io'),
      ),
      PrismListRow(
        leading: const Icon(Icons.file_open_outlined),
        title: Text(tr(context, 'Import a file', 'Importar un archivo')),
        onTap: () => jxImport(context, ref),
      ),
      PrismListRow(
        leading: const Icon(Icons.delete_outline),
        title: Text(tr(context, 'Recently deleted', 'Eliminadas recientemente')),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => widget.goPage('deleted'),
      ),
      PrismListRow(
        leading: const Icon(Icons.description_outlined),
        title: Text(tr(context, 'Templates', 'Plantillas')),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => widget.goPage('templates'),
      ),
    ]);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(tr(context, 'Settings', 'Ajustes'), style: t.titleLarge),
        const SizedBox(height: 8),
        if (fronter != null) ...[
          PrismSegmentedControl<String>(
            segments: [
              PrismSegment(value: '', label: tr(context, 'Whole system', 'Todo el sistema')),
              PrismSegment(
                value: fronter,
                label: tr(
                  context,
                  'Just ${jxMemberName(members, fronter, es)}',
                  'Solo ${jxMemberName(members, fronter, es)}',
                ),
              ),
            ],
            selected: _scope ?? '',
            onChanged: (v) => setState(() {
              _scope = v.isEmpty ? null : v;
              _loaded = false;
            }),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 6, 4, 10),
            child: Text(
              _scope == null
                  ? tr(
                      context,
                      'Changes apply to everyone unless a headmate has their own setting.',
                      'Los cambios se aplican a todos salvo ajustes propios.',
                    )
                  : tr(
                      context,
                      'Changes apply only while this headmate is fronting.',
                      'Los cambios solo se aplican cuando este integrante está al frente.',
                    ),
              style: t.labelSmall,
            ),
          ),
        ],
        if (widget.dreams) ...[dreams, appearance] else ...[appearance, writing],
        if (widget.dreams) writing else dreams,
        prompts,
        privacy,
        data,
        if (_scope != null && (rec?.fields['per'] is Map) && ((rec!.fields['per'] as Map)[_scope] is Map))
          PrismButton(
            label: tr(
              context,
              'Clear this headmate’s overrides',
              'Quitar ajustes propios de este integrante',
            ),
            icon: Icons.restart_alt,
            onPressed: () async {
              final per = Map<String, dynamic>.from(rec.fields['per'] as Map)..remove(_scope);
              await ref.read(jxActionsProvider).saveSettings({'per': per.isEmpty ? null : per});
              setState(() => _loaded = false);
            },
          ),
      ],
    );
  }

  Future<void> _openBanner(String tab) => PrismSheet.showFullScreen<void>(
    context: context,
    builder: (ctx, scroll) => ListView(
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [JxBannerStudio(tab: tab, memberId: _scope)],
    ),
  );

  Future<void> _renameChar(JxOption c, JxSettings s) async {
    final ctrl = TextEditingController(text: s.charLabels[c.id] ?? '');
    final ok = await PrismDialog.show<bool>(
      context: context,
      title: tr(context, 'Rename “${c.label(jxEs(context))}”', 'Renombrar “${c.label(jxEs(context))}”'),
      builder: (ctx) => PrismTextField(controller: ctrl, autofocus: true, hintText: c.label(jxEs(ctx))),
      actions: [
        Builder(
          builder: (ctx) => PrismButton(
            label: tr(ctx, 'Cancel', 'Cancelar'),
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
        ),
        Builder(
          builder: (ctx) => PrismButton(
            label: tr(ctx, 'Save', 'Guardar'),
            tone: PrismButtonTone.filled,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ),
      ],
    );
    if (ok == true) {
      final labels = {...s.charLabels};
      ctrl.text.trim().isEmpty ? labels.remove(c.id) : labels[c.id] = ctrl.text.trim();
      unawaited(_put('charLabels', labels.isEmpty ? null : labels));
    }
    ctrl.dispose();
  }
}
