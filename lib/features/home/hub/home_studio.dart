import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import 'package:prism_plurality/core/database/database_providers.dart';
import 'package:prism_plurality/core/services/files/prism_file_dialog_service.dart';
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/domain/preferences/dashboard_preferences.dart';
import 'package:prism_plurality/features/home/hub/home_data.dart';
import 'package:prism_plurality/features/home/hub/home_sections.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/utils/prism_image_picker.dart';
import 'package:prism_plurality/shared/widgets/member_avatar.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';

/// Opens Home Studio, editing the layout in effect now.
Future<void> showHomeStudio(BuildContext context, {String? owner}) => PrismSheet.showFullScreen(
  context: context,
  builder: (context, scroll) => HomeStudio(scrollController: scroll, initialOwner: owner),
);

String homePresetLabel(BuildContext context, String id) => switch (id) {
  HomePreset.minimal => tr(context, 'Minimal', 'Mínimo'),
  HomePreset.planner => tr(context, 'Daily Planner', 'Agenda diaria'),
  HomePreset.social => tr(context, 'System Social', 'Social del sistema'),
  HomePreset.journal => tr(context, 'Journal Focused', 'Centrado en diario'),
  HomePreset.productivity => tr(context, 'Productivity', 'Productividad'),
  HomePreset.cozy => tr(context, 'Cozy', 'Acogedor'),
  HomePreset.fronting => tr(context, 'Fronting Focused', 'Centrado en frente'),
  HomePreset.timeline => tr(context, 'Timeline', 'Cronología'),
  HomePreset.creative => tr(context, 'Creative', 'Creativo'),
  HomePreset.compact => tr(context, 'Compact', 'Compacto'),
  HomePreset.school => tr(context, 'School Focused', 'Centrado en escuela'),
  _ => tr(context, 'Fully Custom', 'Totalmente personalizado'),
};

IconData _presetIcon(String id) => switch (id) {
  HomePreset.minimal => PhosphorIcons.square(),
  HomePreset.planner => PhosphorIcons.calendarCheck(),
  HomePreset.social => PhosphorIcons.usersThree(),
  HomePreset.journal => PhosphorIcons.notebook(),
  HomePreset.productivity => PhosphorIcons.lightning(),
  HomePreset.cozy => PhosphorIcons.coffee(),
  HomePreset.fronting => PhosphorIcons.userFocus(),
  HomePreset.timeline => PhosphorIcons.clockCounterClockwise(),
  HomePreset.creative => PhosphorIcons.paintBrush(),
  HomePreset.compact => PhosphorIcons.rows(),
  HomePreset.school => PhosphorIcons.graduationCap(),
  _ => PhosphorIcons.slidersHorizontal(),
};

String _sizeLabel(BuildContext context, String s) => switch (s) {
  HomeSize.compact => tr(context, 'Small', 'Pequeño'),
  HomeSize.large => tr(context, 'Large', 'Grande'),
  _ => tr(context, 'Medium', 'Mediano'),
};

String _densityLabel(BuildContext context, String d) => switch (d) {
  HomeDensity.compact => tr(context, 'Tight', 'Ajustado'),
  HomeDensity.spacious => tr(context, 'Roomy', 'Amplio'),
  _ => tr(context, 'Balanced', 'Equilibrado'),
};

String _glanceLabel(BuildContext context, String id) => switch (id) {
  GlanceTile.sleep => tr(context, 'Sleep', 'Sueño'),
  GlanceTile.mood => tr(context, 'Mood', 'Ánimo'),
  GlanceTile.tasks => tr(context, 'Habits', 'Hábitos'),
  GlanceTile.cycle => tr(context, 'Cycle', 'Ciclo'),
  _ => tr(context, 'Events', 'Eventos'),
};

class HomeStudio extends ConsumerStatefulWidget {
  const HomeStudio({super.key, this.scrollController, this.initialOwner});
  final ScrollController? scrollController;
  final String? initialOwner;

  @override
  ConsumerState<HomeStudio> createState() => _HomeStudioState();
}

class _HomeStudioState extends ConsumerState<HomeStudio> {
  String? _owner;
  late HomeLayout _draft;
  bool _dirty = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _owner = widget.initialOwner ?? ref.read(homeLayoutOwnerProvider);
    _draft = _layoutFor(_owner);
  }

  HomeLayout _layoutFor(String? owner) {
    final s = ref.read(homeSettingsProvider);
    if (owner != null) {
      return s.alterLayouts[owner] ??
          s.systemDefault ??
          s.layout ??
          migrateLegacyLayout(ref.read(legacyDashboardIdsProvider));
    }
    return s.layout ?? migrateLegacyLayout(ref.read(legacyDashboardIdsProvider));
  }

  void _edit(HomeLayout l) => setState(() {
    _draft = l;
    _dirty = true;
  });

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await saveHomeLayout(ref, _draft, owner: _owner);
      if (_owner == null) {
        // Keep the older card list in step so the same cards show after a
        // downgrade or on a device that hasn't updated yet.
        final legacy = [
          for (final id in _draft.visible)
            if (DashboardWidgetId.all.contains(id)) id,
        ];
        await ref.read(appPreferenceRepositoryProvider).set(dashboardWidgetsPreference, legacy);
      }
      if (mounted) {
        setState(() => _dirty = false);
        PrismToast.success(context, message: tr(context, 'Home saved', 'Inicio guardado'));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _switchOwner(String? owner) async {
    if (_dirty) {
      final discard = await PrismDialog.confirm(
        context: context,
        title: tr(context, 'Discard changes?', '¿Descartar cambios?'),
        message: tr(context, 'This layout has unsaved changes.', 'Este diseño tiene cambios sin guardar.'),
        confirmLabel: tr(context, 'Discard', 'Descartar'),
        cancelLabel: tr(context, 'Keep editing', 'Seguir editando'),
      );
      if (!discard) return;
    }
    setState(() {
      _owner = owner;
      _draft = _layoutFor(owner);
      _dirty = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = ref.watch(homeSettingsProvider);
    final members = {
      for (final m in ref.watch(userVisibleMembersProvider).value ?? const <Member>[]) m.id: m,
    };
    final prefer = ref.watch(memberNamePreferDisplayProvider);
    String name(String id) => members[id]?.effectiveName(preferDisplayName: prefer) ?? '?';

    Widget section(String title, IconData icon, List<Widget> children, {String? help}) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: HubCard(
        title: title,
        icon: icon,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (help != null) ...[Text(help, style: theme.textTheme.bodySmall), const SizedBox(height: 8)],
            ...children,
          ],
        ),
      ),
    );

    return Column(
      children: [
        HubHeader(
          title: tr(context, 'Home Studio', 'Estudio de inicio'),
          subtitle: _owner == null
              ? tr(context, 'System layout', 'Diseño del sistema')
              : tr(context, 'Layout for ${name(_owner!)}', 'Diseño de ${name(_owner!)}'),
          onBack: () => Navigator.of(context).maybePop(),
          actions: [
            PrismButton(
              label: tr(context, 'Save', 'Guardar'),
              icon: PhosphorIcons.check(),
              tone: PrismButtonTone.filled,
              enabled: _dirty && !_saving,
              onPressed: _save,
            ),
          ],
        ),
        Expanded(
          child: ListView(
            controller: widget.scrollController,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              section(tr(context, 'Whose layout', 'De quién es el diseño'), PhosphorIcons.users(), [
                Wrap(spacing: 6, runSpacing: 6, children: [
                  PrismChip(label: tr(context, 'System', 'Sistema'), selected: _owner == null, onTap: () => _switchOwner(null)),
                  for (final id in s.alterLayouts.keys)
                    if (members.containsKey(id))
                      PrismChip(
                        label: name(id),
                        selected: _owner == id,
                        avatar: MemberAvatar(
                          avatarImageData: members[id]!.avatarImageData,
                          memberName: name(id),
                          emoji: members[id]!.emoji,
                          customColorEnabled: members[id]!.customColorEnabled,
                          customColorHex: members[id]!.customColorHex,
                          size: 18,
                        ),
                        onTap: () => _switchOwner(id),
                      ),
                  PrismChip(
                    label: tr(context, 'Alter layout', 'Diseño de alter'),
                    selected: false,
                    avatar: Icon(AppIcons.add, size: 16),
                    onTap: () => showHubActions(
                      context,
                      title: tr(context, 'Make a layout for…', 'Crear diseño para…'),
                      actions: [
                        for (final m in members.values)
                          if (!s.alterLayouts.containsKey(m.id))
                            HubAction(AppIcons.navMembers, name(m.id), () async {
                              await saveHomeLayout(ref, _layoutFor(m.id), owner: m.id);
                              if (mounted) await _switchOwner(m.id);
                            }),
                      ],
                    ),
                  ),
                ]),
                PrismSwitchRow(
                  title: tr(context, 'Follow the Primary fronter', 'Seguir al frente principal'),
                  subtitle: tr(context, 'Use their own layout while they are recorded as Primary.',
                      'Usa su propio diseño mientras figure como principal.'),
                  value: s.followFronter,
                  padding: EdgeInsets.zero,
                  onChanged: (b) => updateHomeSettings(ref, {'followFronter': b}),
                ),
                if (_owner != null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: PrismButton(
                      label: tr(context, 'Delete this alter layout', 'Eliminar este diseño'),
                      icon: AppIcons.delete,
                      tone: PrismButtonTone.destructive,
                      density: PrismControlDensity.compact,
                      onPressed: () async {
                        final ok = await PrismDialog.confirm(
                          context: context,
                          title: tr(context, 'Delete layout?', '¿Eliminar diseño?'),
                          message: tr(context, 'Home will use the system layout for ${name(_owner!)}.',
                              'Inicio usará el diseño del sistema para ${name(_owner!)}.'),
                          destructive: true,
                          confirmLabel: tr(context, 'Delete', 'Eliminar'),
                          cancelLabel: tr(context, 'Cancel', 'Cancelar'),
                        );
                        if (!ok) return;
                        final o = _owner!;
                        setState(() => _dirty = false);
                        await removeAlterLayout(ref, o);
                        if (mounted) await _switchOwner(null);
                      },
                    ),
                  ),
              ]),
              section(tr(context, 'Presets', 'Plantillas'), PhosphorIcons.squaresFour(), [
                LayoutBuilder(builder: (context, c) {
                  final cols = (c.maxWidth / 150).floor().clamp(2, 6);
                  final w = (c.maxWidth - (cols - 1) * 8) / cols;
                  return Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final p in HomePreset.all)
                      SizedBox(
                        width: w,
                        child: HubTile(
                          icon: _presetIcon(p),
                          label: homePresetLabel(context, p),
                          selected: _draft.preset == p,
                          onTap: () => _edit(presetLayout(p, current: _draft)),
                        ),
                      ),
                  ]);
                }),
              ], help: tr(context, 'A preset replaces the arrangement below. Nothing is saved until you tap Save.',
                  'Una plantilla reemplaza la disposición de abajo. No se guarda hasta pulsar Guardar.')),
              section(tr(context, 'Sections', 'Secciones'), PhosphorIcons.rows(), [
                ReorderableListView(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  buildDefaultDragHandles: false,
                  onReorder: (from, to) => _edit(_draft.moved(from, to > from ? to - 1 : to)),
                  children: [
                    for (final (i, id) in _draft.order.indexed)
                      _SectionRow(
                        key: ValueKey(id),
                        index: i,
                        title: homeSectionTitle(context, id, _draft),
                        visible: !_draft.hidden.contains(id),
                        size: _draft.sizeOf(id),
                        onToggle: () => _edit(_draft.toggled(id)),
                        onSize: (v) => _edit(_draft.copyWith(sizes: {..._draft.sizes, id: v}, clearPreset: true)),
                        onRename: () => _rename(id),
                      ),
                  ],
                ),
              ], help: tr(context, 'Drag to reorder. Switch off to hide. Tap the size to change it.',
                  'Arrastra para ordenar. Desactiva para ocultar. Toca el tamaño para cambiarlo.')),
              section(tr(context, 'Look', 'Aspecto'), PhosphorIcons.paintBrush(), [
                TrackerLabel(tr(context, 'Spacing', 'Espaciado')),
                Wrap(spacing: 6, children: [
                  for (final d in HomeDensity.values)
                    PrismChip(
                      label: _densityLabel(context, d),
                      selected: _draft.density == d,
                      onTap: () => _edit(_draft.copyWith(density: d, clearPreset: true)),
                    ),
                ]),
                TrackerLabel(tr(context, 'Currently fronting', 'Al frente ahora')),
                Wrap(spacing: 6, children: [
                  for (final f in FrontingStyle.values)
                    PrismChip(
                      label: frontingStyleLabel(context, f),
                      selected: _draft.frontingStyle == f,
                      onTap: () => _edit(_draft.copyWith(frontingStyle: f, clearPreset: true)),
                    ),
                ]),
              ]),
              section(tr(context, 'Welcome', 'Bienvenida'), PhosphorIcons.handWaving(), [
                PrismSwitchRow(
                  title: tr(context, 'Greeting', 'Saludo'),
                  subtitle: tr(context, 'Follows Prism\'s voice settings.', 'Sigue los ajustes de voz de Prism.'),
                  value: s.showGreeting,
                  padding: EdgeInsets.zero,
                  onChanged: (b) => updateHomeSettings(ref, {'showGreeting': b}),
                ),
                PrismSwitchRow(
                  title: tr(context, 'Date and time', 'Fecha y hora'),
                  value: s.showClock,
                  padding: EdgeInsets.zero,
                  onChanged: (b) => updateHomeSettings(ref, {'showClock': b}),
                ),
                PrismSwitchRow(
                  title: tr(context, 'Weather', 'Tiempo'),
                  subtitle: tr(context, 'Uses the weather from Appearance › Environment, when set.',
                      'Usa el tiempo de Apariencia › Entorno, si está configurado.'),
                  value: s.showWeather,
                  padding: EdgeInsets.zero,
                  onChanged: (b) => updateHomeSettings(ref, {'showWeather': b}),
                ),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  PrismButton(
                    label: s.banner == null ? tr(context, 'Add banner', 'Añadir cabecera') : tr(context, 'Change banner', 'Cambiar cabecera'),
                    icon: PhosphorIcons.image(),
                    density: PrismControlDensity.compact,
                    onPressed: () async {
                      final id = await PrismMedia.pickImage(ref, spec: PrismCropSpec.banner);
                      if (id != null) await updateHomeSettings(ref, {'banner': id});
                    },
                  ),
                  if (s.banner != null) ...[
                    PrismButton(
                      label: tr(context, 'Crop', 'Recortar'),
                      icon: PhosphorIcons.crop(),
                      density: PrismControlDensity.compact,
                      onPressed: () async {
                        final id = await PrismMedia.recropImage(ref, s.banner!, spec: PrismCropSpec.banner);
                        if (id != null) await updateHomeSettings(ref, {'banner': id});
                      },
                    ),
                    PrismButton(
                      label: tr(context, 'Remove', 'Quitar'),
                      icon: AppIcons.delete,
                      density: PrismControlDensity.compact,
                      onPressed: () => updateHomeSettings(ref, {'banner': null}),
                    ),
                  ],
                  PrismButton(
                    label: s.motto.isEmpty ? tr(context, 'Add motto', 'Añadir lema') : tr(context, 'Edit motto', 'Editar lema'),
                    icon: PhosphorIcons.quotes(),
                    density: PrismControlDensity.compact,
                    onPressed: () => editHomeMotto(context, ref),
                  ),
                ]),
              ]),
              _DockEditor(onSection: section),
              section(tr(context, 'Today at a glance', 'Hoy de un vistazo'), PhosphorIcons.sunHorizon(), [
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final g in GlanceTile.all)
                    PrismChip(
                      label: _glanceLabel(context, g),
                      selected: s.glance.contains(g),
                      onTap: () {
                        final next = [...s.glance];
                        next.contains(g) ? next.remove(g) : next.add(g);
                        updateHomeSettings(ref, {'glance': next});
                      },
                    ),
                ]),
              ], help: tr(context, 'Tiles only appear when their feature is on and something has been recorded.',
                  'Los recuadros solo aparecen si la función está activa y hay datos.')),
              section(tr(context, 'Activity', 'Actividad'), PhosphorIcons.clockCounterClockwise(), [
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final k in ActivityKind.all)
                    PrismChip(
                      label: activityKindLabel(context, k),
                      selected: s.activityKinds.contains(k),
                      avatar: Icon(activityKindIcon(k), size: 14),
                      onTap: () {
                        final next = {...s.activityKinds};
                        next.contains(k) ? next.remove(k) : next.add(k);
                        updateHomeSettings(ref, {'activityKinds': next.toList()});
                      },
                    ),
                ]),
                const SizedBox(height: 4),
                Text(
                  tr(context, 'Finance entries also need "Show in timeline" in Finance settings.',
                      'Las finanzas también necesitan "Mostrar en cronología" en sus ajustes.'),
                  style: theme.textTheme.bodySmall,
                ),
                PrismSwitchRow(
                  title: tr(context, 'Hide sensitive entries', 'Ocultar entradas sensibles'),
                  subtitle: tr(context, 'Private records stay off Home.', 'Los registros privados no aparecen en Inicio.'),
                  value: s.hideSensitive,
                  padding: EdgeInsets.zero,
                  onChanged: (b) => updateHomeSettings(ref, {'hideSensitive': b}),
                ),
              ]),
              section(tr(context, 'Save, share and restore', 'Guardar, compartir y restaurar'), PhosphorIcons.archive(), [
                Wrap(spacing: 8, runSpacing: 8, children: [
                  PrismButton(
                    label: tr(context, 'Make system default', 'Usar como predeterminado'),
                    icon: PhosphorIcons.pushPin(),
                    density: PrismControlDensity.compact,
                    onPressed: () async {
                      await updateHomeSettings(ref, {'systemDefault': _draft.toJson()});
                      if (context.mounted) {
                        PrismToast.success(context, message: tr(context, 'Saved as the system default', 'Guardado como predeterminado'));
                      }
                    },
                  ),
                  PrismButton(
                    label: tr(context, 'Restore default', 'Restaurar predeterminado'),
                    icon: PhosphorIcons.arrowCounterClockwise(),
                    density: PrismControlDensity.compact,
                    onPressed: () => _edit(s.systemDefault ?? migrateLegacyLayout(ref.read(legacyDashboardIdsProvider))),
                  ),
                  PrismButton(
                    label: tr(context, 'Export', 'Exportar'),
                    icon: PhosphorIcons.export(),
                    density: PrismControlDensity.compact,
                    onPressed: () => SharePlus.instance.share(ShareParams(
                      text: exportHomeLayout(_draft),
                      subject: tr(context, 'Prism Home layout', 'Diseño de inicio de Prism'),
                    )),
                  ),
                  PrismButton(
                    label: tr(context, 'Copy', 'Copiar'),
                    icon: PhosphorIcons.copy(),
                    density: PrismControlDensity.compact,
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: exportHomeLayout(_draft)));
                      if (context.mounted) PrismToast.success(context, message: tr(context, 'Copied', 'Copiado'));
                    },
                  ),
                  PrismButton(
                    label: tr(context, 'Import file', 'Importar archivo'),
                    icon: PhosphorIcons.fileArrowDown(),
                    density: PrismControlDensity.compact,
                    onPressed: _importFile,
                  ),
                  PrismButton(
                    label: tr(context, 'Paste', 'Pegar'),
                    icon: PhosphorIcons.clipboardText(),
                    density: PrismControlDensity.compact,
                    onPressed: () async {
                      final data = await Clipboard.getData(Clipboard.kTextPlain);
                      _applyImport(data?.text ?? '');
                    },
                  ),
                ]),
                const SizedBox(height: 6),
                Text(
                  tr(context, 'Layouts hold section order, sizes and titles only, never your records.',
                      'Los diseños solo guardan orden, tamaños y títulos, nunca tus registros.'),
                  style: theme.textTheme.bodySmall,
                ),
              ]),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _importFile() async {
    final f = await ref.read(prismFileDialogServiceProvider).pickFile(allowedExtensions: const ['json', 'txt']);
    if (f == null) return;
    _applyImport(utf8.decode(await f.readAsBytes(), allowMalformed: true));
  }

  void _applyImport(String text) {
    final l = importHomeLayout(text);
    if (l == null) {
      PrismToast.error(context, message: tr(context, 'That isn\'t a Prism Home layout.', 'Eso no es un diseño de inicio de Prism.'));
      return;
    }
    _edit(l);
    PrismToast.success(context, message: tr(context, 'Layout loaded. Tap Save to keep it.', 'Diseño cargado. Pulsa Guardar.'));
  }

  Future<void> _rename(String id) async {
    final c = TextEditingController(text: _draft.titles[id] ?? '');
    final ok = await PrismDialog.show<bool>(
      context: context,
      title: tr(context, 'Section title', 'Título de la sección'),
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PrismTextField(
            controller: c,
            labelText: tr(ctx, 'Title', 'Título'),
            hintText: homeSectionLabel(ctx, id),
            autofocus: true,
          ),
          const SizedBox(height: 12),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            PrismButton(label: tr(ctx, 'Cancel', 'Cancelar'), onPressed: () => Navigator.of(ctx).pop(false)),
            const SizedBox(width: 8),
            PrismButton(label: tr(ctx, 'Done', 'Hecho'), tone: PrismButtonTone.filled, onPressed: () => Navigator.of(ctx).pop(true)),
          ]),
        ],
      ),
    );
    if (ok == true) {
      final t = {..._draft.titles};
      c.text.trim().isEmpty ? t.remove(id) : t[id] = c.text.trim();
      _edit(_draft.copyWith(titles: t, clearPreset: true));
    }
    c.dispose();
  }
}

class _SectionRow extends StatelessWidget {
  const _SectionRow({
    super.key,
    required this.index,
    required this.title,
    required this.visible,
    required this.size,
    required this.onToggle,
    required this.onSize,
    required this.onRename,
  });

  final int index;
  final String title;
  final bool visible;
  final String size;
  final VoidCallback onToggle;
  final ValueChanged<String> onSize;
  final VoidCallback onRename;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          ReorderableDragStartListener(
            index: index,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Icon(PhosphorIcons.dotsSixVertical(), color: cs.onSurfaceVariant, semanticLabel: tr(context, 'Drag to reorder', 'Arrastra para ordenar')),
            ),
          ),
          Expanded(
            child: InkWell(
              onTap: onRename,
              child: Text(
                title,
                style: theme.textTheme.bodyLarge?.copyWith(color: visible ? null : cs.onSurfaceVariant),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Semantics(
              button: true,
              label: tr(context, 'Size: ${_sizeLabel(context, size)}. Tap to change.', 'Tamaño: ${_sizeLabel(context, size)}. Toca para cambiar.'),
              child: HubPill(
                _sizeLabel(context, size),
                icon: PhosphorIcons.arrowsOutSimple(),
                onTap: () => onSize(HomeSize.values[(HomeSize.values.indexOf(size) + 1) % HomeSize.values.length]),
              ),
            ),
          ),
          Switch.adaptive(value: visible, onChanged: (_) => onToggle()),
        ],
      ),
    );
  }
}

class _DockEditor extends ConsumerWidget {
  const _DockEditor({required this.onSection});
  final Widget Function(String, IconData, List<Widget>, {String? help}) onSection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final s = ref.watch(homeSettingsProvider);
    final ids = homeDockIds(ref);
    final unused = [for (final id in HomeAction.builtIns) if (!ids.contains(id)) id];
    void save(List<String> next) => updateHomeSettings(ref, {'dock': next});
    return onSection(tr(context, 'Quick actions', 'Acciones rápidas'), PhosphorIcons.lightning(), [
      ReorderableListView(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        buildDefaultDragHandles: false,
        onReorder: (from, to) {
          final next = [...ids];
          final id = next.removeAt(from);
          next.insert(to > from ? to - 1 : to, id);
          save(next);
        },
        children: [
          for (final (i, id) in ids.indexed)
            Row(
              key: ValueKey('dock-$id'),
              children: [
                ReorderableDragStartListener(
                  index: i,
                  child: Padding(padding: const EdgeInsets.all(8), child: Icon(PhosphorIcons.dotsSixVertical())),
                ),
                Icon(homeActionMeta(context, id).$1, size: 20),
                const SizedBox(width: 10),
                Expanded(child: Text(homeActionMeta(context, id).$2, style: theme.textTheme.bodyLarge)),
                IconButton(
                  tooltip: tr(context, 'Remove', 'Quitar'),
                  icon: Icon(PhosphorIcons.minusCircle()),
                  onPressed: () => save([...ids]..remove(id)),
                ),
              ],
            ),
        ],
      ),
      if (unused.isNotEmpty) ...[
        TrackerLabel(tr(context, 'Add', 'Añadir')),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final id in unused)
            PrismChip(
              label: homeActionMeta(context, id).$2,
              selected: false,
              avatar: Icon(homeActionMeta(context, id).$1, size: 14),
              onTap: () => save([...ids, id]),
            ),
        ]),
      ],
      TrackerLabel(tr(context, 'Custom shortcuts', 'Accesos personalizados')),
      for (final sc in s.shortcuts)
        Row(children: [
          Icon(iconFor(sc.icon), size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text(sc.label, style: theme.textTheme.bodyLarge)),
          IconButton(
            tooltip: tr(context, 'Edit', 'Editar'),
            icon: Icon(AppIcons.edit),
            onPressed: () => _editShortcut(context, ref, sc),
          ),
          IconButton(
            tooltip: tr(context, 'Remove', 'Quitar'),
            icon: Icon(PhosphorIcons.minusCircle()),
            onPressed: () => updateHomeSettings(ref, {
              'shortcuts': [for (final x in s.shortcuts) if (x.id != sc.id) x.toJson()],
            }),
          ),
        ]),
      HubDashedButton(
        label: tr(context, 'New shortcut', 'Nuevo acceso'),
        icon: AppIcons.add,
        onTap: () => _editShortcut(context, ref, null),
      ),
      Align(
        alignment: Alignment.centerLeft,
        child: PrismButton(
          label: tr(context, 'Reset actions', 'Restablecer acciones'),
          icon: PhosphorIcons.arrowCounterClockwise(),
          density: PrismControlDensity.compact,
          onPressed: () => save(HomeAction.defaults),
        ),
      ),
    ], help: tr(context, 'Long-press any tile on Home to come back here.', 'Mantén pulsado un recuadro en Inicio para volver aquí.'));
  }
}

String _targetLabel(BuildContext context, String t) => switch (t) {
  'members' => tr(context, 'Headmates', 'Integrantes'),
  'notes' => tr(context, 'Notes', 'Notas'),
  'journal' => tr(context, 'Journal', 'Diario'),
  'mood' => tr(context, 'Mood', 'Ánimo'),
  'calendar' => tr(context, 'Calendar', 'Calendario'),
  'sleep' => tr(context, 'Sleep', 'Sueño'),
  'cycle' => tr(context, 'Cycle', 'Ciclo'),
  'finance' => tr(context, 'Finances', 'Finanzas'),
  'school' => tr(context, 'School', 'Escuela'),
  'polls' => tr(context, 'Polls', 'Encuestas'),
  'music' => tr(context, 'Music', 'Música'),
  'insights' => tr(context, 'Insights', 'Análisis'),
  'timeline' => tr(context, 'System timeline', 'Cronología'),
  'contacts' => tr(context, 'Contacts', 'Contactos'),
  'statuses' => tr(context, 'Statuses', 'Estados'),
  _ => tr(context, 'Settings', 'Ajustes'),
};

Future<void> _editShortcut(BuildContext context, WidgetRef ref, HomeShortcut? editing) async {
  final c = TextEditingController(text: editing?.label ?? '');
  var icon = editing?.icon ?? 'star';
  var target = editing?.target ?? homeShortcutTargets.keys.first;
  final ok = await PrismSheet.show<bool>(
    context: context,
    title: editing == null ? tr(context, 'New shortcut', 'Nuevo acceso') : tr(context, 'Edit shortcut', 'Editar acceso'),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PrismTextField(controller: c, labelText: tr(ctx, 'Label', 'Etiqueta')),
            TrackerLabel(tr(ctx, 'Opens', 'Abre')),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final t in homeShortcutTargets.keys)
                PrismChip(label: _targetLabel(ctx, t), selected: target == t, onTap: () => set(() => target = t)),
            ]),
            TrackerLabel(tr(ctx, 'Icon', 'Icono')),
            IconChoiceGrid(value: icon, onChanged: (v) => set(() => icon = v)),
            const SizedBox(height: 12),
            PrismButton(
              label: tr(ctx, 'Save', 'Guardar'),
              tone: PrismButtonTone.filled,
              onPressed: () => Navigator.of(ctx).pop(true),
            ),
          ],
        ),
      ),
    ),
  );
  if (ok == true) {
    final label = c.text.trim().isEmpty ? _targetLabel(context, target) : c.text.trim();
    final sc = HomeShortcut(
      id: editing?.id ?? 'sc${DateTime.now().microsecondsSinceEpoch}',
      label: label,
      icon: icon,
      target: target,
    );
    final list = ref.read(homeSettingsProvider).shortcuts;
    await updateHomeSettings(ref, {
      'shortcuts': [
        for (final x in list) x.id == sc.id ? sc.toJson() : x.toJson(),
        if (!list.any((x) => x.id == sc.id)) sc.toJson(),
      ],
    });
  }
  c.dispose();
}
