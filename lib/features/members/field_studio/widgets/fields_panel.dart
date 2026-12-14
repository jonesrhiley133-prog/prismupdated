import 'package:flutter/services.dart';

import 'package:prism_plurality/domain/custom_fields/field_gallery_config.dart';
import 'package:prism_plurality/domain/models/custom_field.dart';
import 'package:prism_plurality/domain/models/custom_field_type_config.dart';
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/chat/providers/media_state_providers.dart';
import 'package:prism_plurality/features/chat/widgets/media/image_viewer.dart';
import 'package:prism_plurality/features/members/field_studio/providers/field_studio_controller.dart';
import 'package:prism_plurality/features/members/field_studio/providers/studio_fields.dart';
import 'package:prism_plurality/features/members/field_studio/services/field_image_refs.dart';
import 'package:prism_plurality/features/members/field_studio/services/studio_session.dart';
import 'package:prism_plurality/features/members/field_studio/widgets/assign_sheet.dart';
import 'package:prism_plurality/features/members/field_studio/widgets/gallery_settings_sheet.dart';
import 'package:prism_plurality/features/members/field_studio/widgets/image_tray_panel.dart';
import 'package:prism_plurality/features/members/field_studio/widgets/review_changes_sheet.dart';
import 'package:prism_plurality/features/members/field_studio/widgets/studio_common.dart';
import 'package:prism_plurality/features/members/field_studio/widgets/studio_templates.dart';
import 'package:prism_plurality/features/members/providers/bio_image_providers.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/custom_field_header_icon.dart';
import 'package:prism_plurality/shared/widgets/member_avatar.dart';

enum _FieldFilter { all, withImages, withoutImages, empty, pinned, recent }

/// Center panel: the selected alter(s)' custom fields in one compact,
/// searchable workspace — no scrolling through a whole profile.
class FieldsPanel extends ConsumerStatefulWidget {
  const FieldsPanel({super.key});

  @override
  ConsumerState<FieldsPanel> createState() => _FieldsPanelState();
}

class _FieldsPanelState extends ConsumerState<FieldsPanel> {
  final _scroll = ScrollController();
  final _keys = <String, GlobalKey>{};
  final _collapsedCategories = <String>{};
  String _query = '';
  _FieldFilter _filter = _FieldFilter.all;
  bool _imageFieldsOnly = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  GlobalKey _keyFor(String id) => _keys.putIfAbsent(id, GlobalKey.new);

  Future<void> _jumpTo(String fieldId) async {
    setState(() {
      _query = '';
      _filter = _FieldFilter.all;
    });
    await WidgetsBinding.instance.endOfFrame;
    final ctx = _keyFor(fieldId).currentContext;
    if (ctx != null && ctx.mounted) {
      await Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 250),
        alignment: 0.05,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = ref.watch(fieldStudioControllerProvider);
    final entries = ref.watch(studioFieldsProvider);
    final members = ref.watch(userVisibleMemberListProvider).value ?? const [];
    final byId = {for (final m in members) m.id: m};
    final targets = [
      for (final id in state.targetMemberIds)
        if (byId[id] != null) byId[id]!,
    ];

    if (targets.isEmpty) {
      return EmptyState(
        icon: Icon(AppIcons.personOutline),
        title: state.mode == StudioMode.single
            ? tr(context, 'Pick an alter', 'Elige un alter')
            : tr(context, 'Select alters', 'Selecciona alters'),
        subtitle: tr(
          context,
          'Choose who to edit from the Alters list.',
          'Elige a quién editar en la lista de alters.',
        ),
      );
    }

    String valueOf(String memberId, String fieldId) =>
        state.valueFor(FieldSlot(memberId, fieldId));

    bool matches(StudioFieldEntry e) {
      if (_imageFieldsOnly && !e.supportsImages) return false;
      final values = [for (final m in targets) valueOf(m.id, e.field.id)];
      final q = _query.trim().toLowerCase();
      if (q.isNotEmpty) {
        // Searches field names and the content of every selected profile.
        final hit =
            e.field.name.toLowerCase().contains(q) ||
            values.any((v) => v.toLowerCase().contains(q));
        if (!hit) return false;
      }
      return switch (_filter) {
        _FieldFilter.all => true,
        _FieldFilter.withImages => values.any(
          (v) => parseImageRefs(v).isNotEmpty,
        ),
        _FieldFilter.withoutImages =>
          e.supportsImages && values.every((v) => parseImageRefs(v).isEmpty),
        _FieldFilter.empty => values.any((v) => v.trim().isEmpty),
        _FieldFilter.pinned => state.pinnedFieldIds.contains(e.field.id),
        _FieldFilter.recent => state.recentFieldIds.contains(e.field.id),
      };
    }

    final visible = entries.where(matches).toList();
    // Pinned fields float to the top, keeping their relative order.
    visible.sort((a, b) {
      final pa = state.pinnedFieldIds.contains(a.field.id) ? 0 : 1;
      final pb = state.pinnedFieldIds.contains(b.field.id) ? 0 : 1;
      return pa.compareTo(pb);
    });
    if (_filter == _FieldFilter.recent) {
      visible.sort(
        (a, b) => state.recentFieldIds
            .indexOf(a.field.id)
            .compareTo(state.recentFieldIds.indexOf(b.field.id)),
      );
    }

    final rows = <Widget>[];
    String? lastCategory;
    for (final e in visible) {
      final pinned = state.pinnedFieldIds.contains(e.field.id);
      final category = pinned ? null : e.category;
      if (category != null && category.id != lastCategory) {
        rows.add(_categoryHeader(context, category));
      }
      lastCategory = category?.id;
      if (category != null && _collapsedCategories.contains(category.id)) {
        continue;
      }
      rows.add(
        KeyedSubtree(
          key: _keyFor(e.field.id),
          child: state.mode == StudioMode.single
              ? _SingleFieldCard(entry: e, member: targets.first)
              : _MultiFieldCard(entry: e, members: targets),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Header(members: targets, mode: state.mode),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
          child: Row(
            children: [
              Expanded(
                child: PrismTextField(
                  hintText: state.mode == StudioMode.single
                      ? tr(context, 'Search fields', 'Buscar campos')
                      : tr(
                          context,
                          'Search fields & selected profiles',
                          'Buscar en campos y perfiles',
                        ),
                  prefixIcon: Icon(AppIcons.search, size: 18),
                  isDense: true,
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              PrismPopupMenu<String>(
                icon: AppIcons.listView,
                tooltip: tr(context, 'Jump to field', 'Ir a un campo'),
                width: 260,
                items: [
                  for (final e in entries)
                    PrismMenuItem(
                      value: e.field.id,
                      icon: e.supportsImages
                          ? AppIcons.imageOutlined
                          : AppIcons.notes,
                      label: e.category == null
                          ? e.field.name
                          : '${e.category!.name} › ${e.field.name}',
                    ),
                ],
                onSelected: _jumpTo,
              ),
              _NewFieldButton(onCreated: _jumpTo),
            ],
          ),
        ),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              for (final f in _FieldFilter.values)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: PrismChip(
                    label: switch (f) {
                      _FieldFilter.all => tr(context, 'All', 'Todos'),
                      _FieldFilter.withImages => tr(
                        context,
                        'With images',
                        'Con imágenes',
                      ),
                      _FieldFilter.withoutImages => tr(
                        context,
                        'Without images',
                        'Sin imágenes',
                      ),
                      _FieldFilter.empty => tr(context, 'Empty', 'Vacíos'),
                      _FieldFilter.pinned => tr(context, 'Pinned', 'Fijados'),
                      _FieldFilter.recent => tr(
                        context,
                        'Recently edited',
                        'Recientes',
                      ),
                    },
                    selected: _filter == f,
                    labelMaxLines: 1,
                    onTap: () => setState(() => _filter = f),
                  ),
                ),
              PrismChip(
                label: tr(context, 'Image fields only', 'Solo con imágenes'),
                selected: _imageFieldsOnly,
                labelMaxLines: 1,
                variant: PrismChipVariant.inline,
                onTap: () =>
                    setState(() => _imageFieldsOnly = !_imageFieldsOnly),
              ),
            ],
          ),
        ),
        Expanded(
          child: rows.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      entries.isEmpty
                          ? tr(
                              context,
                              'No custom fields yet. Create one with + above.',
                              'Aún no hay campos. Crea uno con + arriba.',
                            )
                          : tr(
                              context,
                              'No fields match.',
                              'Ningún campo coincide.',
                            ),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                )
              // Columns of cards with variable height; a plain ListView keeps
              // ensureVisible() reliable for the field directory jump.
              : ListView(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                  children: rows,
                ),
        ),
      ],
    );
  }

  Widget _categoryHeader(BuildContext context, CustomField category) {
    final theme = Theme.of(context);
    final collapsed = _collapsedCategories.contains(category.id);
    return InkWell(
      onTap: () => setState(() {
        if (!_collapsedCategories.remove(category.id)) {
          _collapsedCategories.add(category.id);
        }
      }),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
        child: Row(
          children: [
            Icon(
              collapsed ? AppIcons.chevronRight : AppIcons.expandMore,
              size: 18,
            ),
            const SizedBox(width: 4),
            Expanded(
              child: CustomFieldHeaderLabel(
                field: category,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header({required this.members, required this.mode});

  final List<Member> members;
  final StudioMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final preferDisplay = ref.watch(memberNamePreferDisplayProvider);
    final first = members.first;
    final title = mode == StudioMode.single
        ? first.effectiveName(preferDisplayName: preferDisplay)
        : tr(
            context,
            '${members.length} alters selected',
            '${members.length} alters seleccionados',
          );
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 8, 4),
      child: Row(
        children: [
          if (mode == StudioMode.single)
            MemberAvatar(
              memberId: first.id,
              avatarImageData: first.avatarImageData,
              memberName: title,
              emoji: first.emoji,
              customColorEnabled: first.customColorEnabled,
              customColorHex: first.customColorHex,
              size: 36,
              deferAvatarLookup: true,
            )
          else
            SizedBox(
              width: 36 + 14.0 * (members.length.clamp(1, 4) - 1),
              height: 36,
              child: Stack(
                children: [
                  for (var i = 0; i < members.length && i < 4; i++)
                    Positioned(
                      left: 14.0 * i,
                      child: MemberAvatar(
                        memberId: members[i].id,
                        avatarImageData: members[i].avatarImageData,
                        emoji: members[i].emoji,
                        customColorEnabled: members[i].customColorEnabled,
                        customColorHex: members[i].customColorHex,
                        size: 36,
                        showBorder: true,
                        deferAvatarLookup: true,
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: theme.textTheme.titleMedium,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (mode == StudioMode.single)
            PrismButton(
              label: tr(context, 'Preview', 'Vista previa'),
              icon: AppIcons.preview,
              density: PrismControlDensity.compact,
              onPressed: () => showAlterPreview(context, first.id),
            ),
        ],
      ),
    );
  }
}

class _NewFieldButton extends ConsumerWidget {
  const _NewFieldButton({required this.onCreated});

  final ValueChanged<String> onCreated;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PrismTopBarAction(
      icon: AppIcons.add,
      tooltip: tr(context, 'New field', 'Campo nuevo'),
      onPressed: () async {
        final id = await showNewFieldSheet(context, ref);
        if (id != null) onCreated(id);
      },
    );
  }
}

// ── Shared card pieces ──────────────────────────────────────────────────────

/// Accepts tray images dropped onto a field and highlights while hovering.
class _DropZone extends ConsumerWidget {
  const _DropZone({
    required this.fieldId,
    required this.memberIds,
    required this.enabled,
    required this.child,
  });

  final String fieldId;
  final List<String> memberIds;
  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!enabled) return child;
    final scheme = Theme.of(context).colorScheme;
    return DragTarget<StudioImageDrag>(
      onWillAcceptWithDetails: (_) => memberIds.isNotEmpty,
      onAcceptWithDetails: (details) {
        final state = ref.read(fieldStudioControllerProvider);
        final ids = details.data.trayIds.toSet();
        ref
            .read(fieldStudioControllerProvider.notifier)
            .assign(
              images: [
                for (final t in state.tray)
                  if (ids.contains(t.id)) t,
              ],
              fieldId: fieldId,
              memberIds: memberIds,
            );
      },
      builder: (context, candidate, _) => AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(PrismTokens.radiusMedium + 2),
          border: Border.all(
            color: candidate.isNotEmpty ? scheme.primary : Colors.transparent,
            width: 2,
          ),
        ),
        child: child,
      ),
    );
  }
}

enum _CardAction {
  editText,
  gallery,
  copyLayout,
  toggleTitle,
  pin,
  copyToAlters,
  copyToField,
  duplicate,
  copyClipboard,
  pasteClipboard,
  saveTemplate,
  revert,
  discardNew,
}

Future<void> _handleCardAction(
  BuildContext context,
  WidgetRef ref,
  _CardAction action,
  StudioFieldEntry entry,
  List<String> memberIds,
) async {
  final controller = ref.read(fieldStudioControllerProvider.notifier);
  final state = ref.read(fieldStudioControllerProvider);
  final field = entry.field;
  final firstSlot = FieldSlot(memberIds.first, field.id);
  switch (action) {
    case _CardAction.editText:
      if (memberIds.length == 1) {
        final text = await promptStudioText(
          context,
          title: field.name,
          initial: state.valueFor(firstSlot),
          maxLines: 12,
          hint: tr(context, 'Markdown supported', 'Admite Markdown'),
        );
        if (text != null) controller.setText(firstSlot, text);
      } else {
        final text = await promptStudioText(
          context,
          title: tr(
            context,
            'Text for ${memberIds.length} alters',
            'Texto para ${memberIds.length} alters',
          ),
          maxLines: 8,
          hint: tr(
            context,
            'Replaces the text on every selected alter. Each alter keeps its own images.',
            'Reemplaza el texto en cada alter seleccionado. Cada uno conserva sus imágenes.',
          ),
        );
        if (text != null) controller.setTextAcross(field.id, memberIds, text);
      }
    case _CardAction.gallery:
      if (!context.mounted) return;
      await showGallerySettingsSheet(
        context,
        field,
        previewMarkdown: [
          for (final m in memberIds) state.valueFor(FieldSlot(m, field.id)),
          // Fall back to tray images so empty fields can still be previewed.
          for (final t in state.tray.take(6)) buildImageToken(tag: t.tag),
        ].join('\n\n'),
      );
    case _CardAction.copyLayout:
      final fields = ref
          .read(studioFieldsProvider)
          .where((e) => e.supportsImages && e.field.id != field.id)
          .toList();
      final targets = await _pickFields(
        context,
        fields,
        title: tr(context, 'Copy layout to…', 'Copiar diseño a…'),
        multi: true,
      );
      if (targets.isNotEmpty) {
        controller.applyGalleryTo(targets, galleryConfigOf(field));
        if (context.mounted) {
          PrismToast.show(
            context,
            message: tr(
              context,
              'Layout copied to ${targets.length} field(s). Images were not copied.',
              'Diseño copiado a ${targets.length} campo(s). No se copiaron imágenes.',
            ),
          );
        }
      }
    case _CardAction.toggleTitle:
      final hidden = switch (field.typeConfig) {
        final LongTextConfig c => c.hideTitleOnProfile,
        final TextConfig c => c.hideTitleOnProfile,
        _ => false,
      };
      controller.setHideTitle(field.id, !hidden);
    case _CardAction.pin:
      controller.togglePinnedField(field.id);
    case _CardAction.copyToAlters:
      final members =
          ref.read(userVisibleMemberListProvider).value ?? const <Member>[];
      final picked = await _pickAlters(
        context,
        ref,
        members.where((m) => m.id != memberIds.first).toList(),
      );
      if (picked.isEmpty || !context.mounted) return;
      final hasContent = picked.any(
        (m) => state.valueFor(FieldSlot(m, field.id)).trim().isNotEmpty,
      );
      var mode = AssignMode.append;
      if (hasContent) {
        final replace = await PrismDialog.confirm(
          context: context,
          title: tr(
            context,
            'Some already have content',
            'Algunos ya tienen contenido',
          ),
          message: tr(
            context,
            'Add after their existing content (keeps everything), or replace it?',
            '¿Añadir después de su contenido (se conserva todo) o reemplazarlo?',
          ),
          confirmLabel: tr(context, 'Replace', 'Reemplazar'),
          cancelLabel: tr(context, 'Add after', 'Añadir después'),
          destructive: true,
        );
        if (replace) mode = AssignMode.replace;
      }
      controller.copyFieldContent(
        from: firstSlot,
        toMemberIds: picked,
        mode: mode,
      );
    case _CardAction.copyToField:
      final fields = ref
          .read(studioFieldsProvider)
          .where((e) => e.isTextual && e.field.id != field.id)
          .toList();
      final target = await _pickFields(
        context,
        fields,
        title: tr(context, 'Copy content into…', 'Copiar contenido a…'),
      );
      if (target.isNotEmpty) {
        controller.copyContentToField(
          fromFieldId: field.id,
          toFieldId: target.first,
          memberIds: memberIds,
        );
      }
    case _CardAction.duplicate:
      final name = await promptStudioText(
        context,
        title: tr(context, 'Duplicate field', 'Duplicar campo'),
        initial: tr(context, '${field.name} (copy)', '${field.name} (copia)'),
      );
      if (name == null || name.trim().isEmpty) return;
      final newId = controller.createField(
        name: name,
        gallery: galleryConfigOf(field),
      );
      controller.copyContentToField(
        fromFieldId: field.id,
        toFieldId: newId,
        memberIds: memberIds,
      );
    case _CardAction.copyClipboard:
      await Clipboard.setData(ClipboardData(text: state.valueFor(firstSlot)));
      if (context.mounted) {
        PrismToast.show(context, message: tr(context, 'Copied', 'Copiado'));
      }
    case _CardAction.pasteClipboard:
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = data?.text?.trim() ?? '';
      if (text.isEmpty) return;
      for (final m in memberIds) {
        final slot = FieldSlot(m, field.id);
        final current = ref.read(fieldStudioControllerProvider).valueFor(slot);
        controller.setText(
          slot,
          current.trim().isEmpty ? text : '${current.trimRight()}\n\n$text',
        );
      }
    case _CardAction.saveTemplate:
      final name = await promptStudioText(
        context,
        title: tr(context, 'Save as template', 'Guardar como plantilla'),
        initial: field.name,
      );
      if (name == null || name.trim().isEmpty) return;
      await saveCustomTemplate(
        StudioFieldTemplate(
          name: name.trim(),
          emoji: switch (field.typeConfig) {
            final LongTextConfig c => c.headerIcon?.emoji ?? '🖼️',
            _ => '🖼️',
          },
          description: '',
          gallery: galleryConfigOf(field),
          custom: true,
        ),
      );
      if (context.mounted) {
        PrismToast.show(
          context,
          message: tr(context, 'Template saved', 'Plantilla guardada'),
        );
      }
    case _CardAction.revert:
      for (final m in memberIds) {
        controller.revertSlot(FieldSlot(m, field.id));
      }
      controller.revertFormatting(field.id);
    case _CardAction.discardNew:
      controller.discardNewField(field.id);
  }
}

List<PrismMenuItem<_CardAction>> _cardMenuItems(
  BuildContext context,
  StudioFieldEntry entry, {
  required bool pinned,
  required bool multi,
}) {
  final textual = entry.isTextual;
  final hidden = switch (entry.field.typeConfig) {
    final LongTextConfig c => c.hideTitleOnProfile,
    final TextConfig c => c.hideTitleOnProfile,
    _ => false,
  };
  return [
    if (textual)
      PrismMenuItem(
        value: _CardAction.editText,
        label: multi
            ? tr(context, 'Edit text for all selected', 'Editar texto de todos')
            : tr(context, 'Edit text', 'Editar texto'),
        icon: AppIcons.editOutlined,
      ),
    if (entry.supportsImages) ...[
      PrismMenuItem(
        value: _CardAction.gallery,
        label: tr(context, 'Gallery layout…', 'Diseño de galería…'),
        icon: AppIcons.gridView,
      ),
      PrismMenuItem(
        value: _CardAction.copyLayout,
        label: tr(
          context,
          'Copy layout to other fields',
          'Copiar diseño a otros campos',
        ),
        icon: AppIcons.paletteOutlined,
      ),
    ],
    if (textual && !entry.isPending)
      PrismMenuItem(
        value: _CardAction.toggleTitle,
        label: hidden
            ? tr(
                context,
                'Show title on profile',
                'Mostrar título en el perfil',
              )
            : tr(
                context,
                'Hide title on profile',
                'Ocultar título en el perfil',
              ),
        icon: hidden
            ? AppIcons.visibilityOutlined
            : AppIcons.visibilityOffOutlined,
      ),
    PrismMenuItem(
      value: _CardAction.pin,
      label: pinned
          ? tr(context, 'Unpin', 'Desfijar')
          : tr(context, 'Pin to top', 'Fijar arriba'),
      icon: AppIcons.pinOutlined,
    ),
    if (textual) ...[
      if (!multi)
        PrismMenuItem(
          value: _CardAction.copyToAlters,
          label: tr(context, 'Copy to other alters…', 'Copiar a otros alters…'),
          icon: AppIcons.peopleOutline,
        ),
      PrismMenuItem(
        value: _CardAction.copyToField,
        label: tr(
          context,
          'Copy content into another field…',
          'Copiar contenido a otro campo…',
        ),
        icon: AppIcons.swapHoriz,
      ),
      PrismMenuItem(
        value: _CardAction.duplicate,
        label: tr(context, 'Duplicate field', 'Duplicar campo'),
        icon: AppIcons.copyAll,
      ),
      if (!multi)
        PrismMenuItem(
          value: _CardAction.copyClipboard,
          label: tr(context, 'Copy content', 'Copiar contenido'),
          icon: AppIcons.copy,
        ),
      PrismMenuItem(
        value: _CardAction.pasteClipboard,
        label: tr(
          context,
          'Paste content (append)',
          'Pegar contenido (añadir)',
        ),
        icon: AppIcons.paste,
      ),
    ],
    if (entry.supportsImages)
      PrismMenuItem(
        value: _CardAction.saveTemplate,
        label: tr(context, 'Save as template', 'Guardar como plantilla'),
        icon: AppIcons.inventoryOutlined,
      ),
    PrismMenuItem(
      value: _CardAction.revert,
      label: tr(context, 'Revert unsaved changes', 'Revertir cambios'),
      icon: AppIcons.restartAlt,
    ),
    if (entry.isPending)
      PrismMenuItem(
        value: _CardAction.discardNew,
        label: tr(context, 'Discard new field', 'Descartar campo nuevo'),
        icon: AppIcons.deleteOutline,
      ),
  ];
}

class _CardHeader extends ConsumerWidget {
  const _CardHeader({
    required this.entry,
    required this.memberIds,
    required this.imageCount,
    required this.dirty,
    required this.expanded,
    required this.onToggle,
  });

  final StudioFieldEntry entry;
  final List<String> memberIds;
  final int imageCount;
  final bool dirty;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final pinned = ref.watch(
      fieldStudioControllerProvider.select(
        (s) => s.pinnedFieldIds.contains(entry.field.id),
      ),
    );
    final gallery = galleryConfigOf(entry.field);
    final hidden = switch (entry.field.typeConfig) {
      final LongTextConfig c => c.hideTitleOnProfile,
      final TextConfig c => c.hideTitleOnProfile,
      _ => false,
    };
    return InkWell(
      onTap: onToggle,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 0, 6),
        child: Row(
          children: [
            Icon(
              expanded ? AppIcons.expandLess : AppIcons.expandMore,
              size: 18,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: CustomFieldHeaderLabel(
                      field: entry.field,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                  const SizedBox(width: 6),
                  if (entry.supportsImages)
                    Tooltip(
                      message: tr(
                        context,
                        '$imageCount image(s)',
                        '$imageCount imagen(es)',
                      ),
                      child: StudioCountBadge(count: imageCount),
                    ),
                  if (pinned) ...[
                    const SizedBox(width: 4),
                    Icon(
                      AppIcons.pin,
                      size: 14,
                      color: theme.colorScheme.primary,
                    ),
                  ],
                  if (hidden) ...[
                    const SizedBox(width: 4),
                    Tooltip(
                      message: tr(
                        context,
                        'Title hidden on profile',
                        'Título oculto',
                      ),
                      child: Icon(
                        AppIcons.visibilityOffOutlined,
                        size: 14,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  if (gallery.isGallery) ...[
                    const SizedBox(width: 4),
                    Tooltip(
                      message: galleryStyleLabel(context, gallery.style),
                      child: Icon(
                        AppIcons.gridView,
                        size: 14,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  if (entry.isPending || dirty) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary.withValues(
                          alpha: 0.14,
                        ),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        entry.isPending
                            ? tr(context, 'New', 'Nuevo')
                            : tr(context, 'Edited', 'Editado'),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            PrismPopupMenu<_CardAction>(
              icon: AppIcons.moreVert,
              tooltip: tr(context, 'Field options', 'Opciones del campo'),
              width: 280,
              items: _cardMenuItems(
                context,
                entry,
                pinned: pinned,
                multi: memberIds.length > 1,
              ),
              onSelected: (a) =>
                  _handleCardAction(context, ref, a, entry, memberIds),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Add selected (n)" + Quick add buttons shared by both card kinds.
class _AddImagesRow extends ConsumerWidget {
  const _AddImagesRow({required this.fieldId, required this.memberIds});

  final String fieldId;
  final List<String> memberIds;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(
      fieldStudioControllerProvider.select((s) => s.selectedTray),
    );
    final controller = ref.read(fieldStudioControllerProvider.notifier);
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        PrismButton(
          label: selected.isEmpty
              ? tr(context, 'Add selected', 'Añadir seleccionadas')
              : tr(
                  context,
                  'Add selected (${selected.length})',
                  'Añadir (${selected.length})',
                ),
          icon: AppIcons.add,
          tone: selected.isEmpty
              ? PrismButtonTone.subtle
              : PrismButtonTone.filled,
          density: PrismControlDensity.compact,
          enabled: selected.isNotEmpty,
          onPressed: () => controller.assign(
            images: selected,
            fieldId: fieldId,
            memberIds: memberIds,
          ),
        ),
        if (selected.isNotEmpty)
          PrismButton(
            label: tr(context, 'More options…', 'Más opciones…'),
            density: PrismControlDensity.compact,
            onPressed: () =>
                showAssignSheet(context, selected, initialFieldId: fieldId),
          ),
        // Quick add: import straight into this field without visiting the tray.
        StudioImportMenu(
          icon: AppIcons.addAPhotoOutlined,
          onImported: (ids) {
            final tray = ref.read(fieldStudioControllerProvider).tray;
            controller.assign(
              images: [
                for (final t in tray)
                  if (ids.contains(t.id)) t,
              ],
              fieldId: fieldId,
              memberIds: memberIds,
            );
          },
        ),
      ],
    );
  }
}

// ── Single alter card ───────────────────────────────────────────────────────

class _SingleFieldCard extends ConsumerStatefulWidget {
  const _SingleFieldCard({required this.entry, required this.member});

  final StudioFieldEntry entry;
  final Member member;

  @override
  ConsumerState<_SingleFieldCard> createState() => _SingleFieldCardState();
}

class _SingleFieldCardState extends ConsumerState<_SingleFieldCard> {
  bool _expanded = true;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entry = widget.entry;
    final slot = FieldSlot(widget.member.id, entry.field.id);
    final value = ref.watch(
      fieldStudioControllerProvider.select((s) => s.valueFor(slot)),
    );
    final dirty = ref.watch(
      fieldStudioControllerProvider.select((s) => s.isDirty(slot)),
    );
    final refs = parseImageRefs(value);
    final text = stripImageRefs(value).trim();

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: _DropZone(
        fieldId: entry.field.id,
        memberIds: [widget.member.id],
        enabled: entry.supportsImages,
        child: PrismSurface(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _CardHeader(
                entry: entry,
                memberIds: [widget.member.id],
                imageCount: refs.length,
                dirty: dirty,
                expanded: _expanded,
                onToggle: () => setState(() => _expanded = !_expanded),
              ),
              if (_expanded)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!entry.isTextual)
                        Text(
                          value.isEmpty
                              ? tr(context, '— empty —', '— vacío —')
                              : value,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        )
                      else
                        InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: () => _handleCardAction(
                            context,
                            ref,
                            _CardAction.editText,
                            entry,
                            [widget.member.id],
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Text(
                              text.isEmpty
                                  ? tr(context, 'Add text…', 'Añadir texto…')
                                  : text,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: text.isEmpty
                                    ? theme.colorScheme.onSurfaceVariant
                                    : null,
                              ),
                            ),
                          ),
                        ),
                      if (!entry.isTextual)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            tr(
                              context,
                              'This field type is edited on the profile.',
                              'Este tipo de campo se edita en el perfil.',
                            ),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      if (entry.supportsImages) ...[
                        if (refs.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          _ImageStrip(slot: slot, refs: refs),
                        ],
                        const SizedBox(height: 8),
                        _AddImagesRow(
                          fieldId: entry.field.id,
                          memberIds: [widget.member.id],
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The images already in a field: drag to reorder, tap for actions.
class _ImageStrip extends ConsumerWidget {
  const _ImageStrip({required this.slot, required this.refs});

  final FieldSlot slot;
  final List<FieldImageRef> refs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(fieldStudioControllerProvider.notifier);
    return SizedBox(
      height: 72,
      child: ReorderableListView.builder(
        scrollDirection: Axis.horizontal,
        buildDefaultDragHandles: false,
        itemCount: refs.length,
        onReorderItem: (from, to) => controller.reorderImage(slot, from, to),
        itemBuilder: (context, i) {
          final r = refs[i];
          return Padding(
            key: ValueKey('${r.tag}#$i'),
            padding: const EdgeInsets.only(right: 6),
            child: ReorderableDelayedDragStartListener(
              index: i,
              child: _RefThumbMenu(slot: slot, index: i, imageRef: r),
            ),
          );
        },
      ),
    );
  }
}

enum _RefAction { view, caption, moveTo, copyTo, moveFirst, remove }

class _RefThumbMenu extends ConsumerWidget {
  const _RefThumbMenu({
    required this.slot,
    required this.index,
    required this.imageRef,
  });

  final FieldSlot slot;
  final int index;
  final FieldImageRef imageRef;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(fieldStudioControllerProvider.notifier);
    final items = <PrismMenuItem<_RefAction>>[
      PrismMenuItem(
        value: _RefAction.view,
        label: tr(context, 'View fullscreen', 'Ver en pantalla completa'),
        icon: AppIcons.visibilityOutlined,
      ),
      PrismMenuItem(
        value: _RefAction.caption,
        label: tr(context, 'Caption / alt text', 'Leyenda / texto alt'),
        icon: AppIcons.textFields,
      ),
      if (index > 0)
        PrismMenuItem(
          value: _RefAction.moveFirst,
          label: tr(context, 'Move to front', 'Mover al principio'),
          icon: AppIcons.arrowBack,
        ),
      PrismMenuItem(
        value: _RefAction.moveTo,
        label: tr(context, 'Move to another field…', 'Mover a otro campo…'),
        icon: AppIcons.swapHoriz,
      ),
      PrismMenuItem(
        value: _RefAction.copyTo,
        label: tr(context, 'Copy to another field…', 'Copiar a otro campo…'),
        icon: AppIcons.copy,
      ),
      PrismMenuItem(
        value: _RefAction.remove,
        label: tr(context, 'Remove from this field', 'Quitar de este campo'),
        icon: AppIcons.removeCircleOutline,
      ),
    ];
    Future<void> onSelected(_RefAction action) async {
      switch (action) {
        case _RefAction.view:
          await _view(context, ref);
        case _RefAction.caption:
          final alt = await promptStudioText(
            context,
            title: tr(context, 'Caption / alt text', 'Leyenda / texto alt'),
            initial: imageRef.alt,
          );
          if (alt != null) controller.setImageCaption(slot, index, alt);
        case _RefAction.moveFirst:
          controller.reorderImage(slot, index, 0);
        case _RefAction.moveTo:
        case _RefAction.copyTo:
          final fields = ref
              .read(studioFieldsProvider)
              .where((e) => e.supportsImages && e.field.id != slot.fieldId)
              .toList();
          final picked = await _pickFields(
            context,
            fields,
            title: action == _RefAction.moveTo
                ? tr(context, 'Move to…', 'Mover a…')
                : tr(context, 'Copy to…', 'Copiar a…'),
            multi: action == _RefAction.copyTo,
          );
          if (picked.isEmpty) return;
          if (action == _RefAction.moveTo) {
            controller.moveImages(
              tags: [imageRef.tag],
              fromFieldId: slot.fieldId,
              toFieldId: picked.first,
              memberIds: [slot.memberId],
            );
          } else {
            for (final fieldId in picked) {
              controller.assign(
                images: [
                  TrayImage(
                    id: '',
                    tag: imageRef.tag,
                    label: imageRef.tag,
                    alt: imageRef.alt,
                  ),
                ],
                fieldId: fieldId,
                memberIds: [slot.memberId],
              );
            }
          }
        case _RefAction.remove:
          // Only the reference is removed; the image stays in the library
          // and on every other profile that uses it.
          controller.removeImageAt(slot, index);
      }
    }

    return Tooltip(
      message: imageRef.alt.isEmpty ? imageRef.tag : imageRef.alt,
      child: GestureDetector(
        onTap: () async {
          final action = await PrismSheet.show<_RefAction>(
            context: context,
            title: imageRef.alt.isEmpty ? imageRef.tag : imageRef.alt,
            builder: (ctx) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final item in items)
                  PrismListRow(
                    dense: true,
                    leading: Icon(item.icon, size: 20),
                    title: Text(item.label),
                    onTap: () => Navigator.of(ctx).pop(item.value),
                  ),
              ],
            ),
          );
          if (action != null && context.mounted) await onSelected(action);
        },
        child: StudioTagThumb(tag: imageRef.tag, size: 64),
      ),
    );
  }

  Future<void> _view(BuildContext context, WidgetRef ref) async {
    final state = ref.read(fieldStudioControllerProvider);
    var bytes = trayBytesFor(state, imageRef.tag);
    if (bytes == null) {
      final library = ref.read(imageLibraryProvider).value ?? const [];
      for (final a in library) {
        if (a.tag == imageRef.tag) {
          bytes = await ref.read(
            mediaFileProvider((
              mediaId: a.mediaId,
              encryptionKeyB64: a.encryptionKeyB64,
              ciphertextHash: a.contentHash,
              plaintextHash: a.plaintextHash,
            )).future,
          );
          break;
        }
      }
    }
    if (bytes == null || !context.mounted) return;
    ImageViewer.show(
      context,
      imageBytes: bytes,
      caption: imageRef.alt.isEmpty ? null : imageRef.alt,
    );
  }
}

// ── Multiple alter card ─────────────────────────────────────────────────────

class _MultiFieldCard extends ConsumerStatefulWidget {
  const _MultiFieldCard({required this.entry, required this.members});

  final StudioFieldEntry entry;
  final List<Member> members;

  @override
  ConsumerState<_MultiFieldCard> createState() => _MultiFieldCardState();
}

class _MultiFieldCardState extends ConsumerState<_MultiFieldCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = ref.watch(fieldStudioControllerProvider);
    final controller = ref.read(fieldStudioControllerProvider.notifier);
    final preferDisplay = ref.watch(memberNamePreferDisplayProvider);
    final entry = widget.entry;
    final ids = [for (final m in widget.members) m.id];
    final values = {
      for (final m in widget.members)
        m.id: state.valueFor(FieldSlot(m.id, entry.field.id)),
    };
    final filled = [
      for (final m in widget.members)
        if (values[m.id]!.trim().isNotEmpty) m,
    ];
    final missing = [
      for (final m in widget.members)
        if (values[m.id]!.trim().isEmpty) m,
    ];
    final totalImages = values.values.fold<int>(
      0,
      (sum, v) => sum + parseImageRefs(v).length,
    );
    final dirty = ids.any((id) => state.isDirty(FieldSlot(id, entry.field.id)));

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: _DropZone(
        fieldId: entry.field.id,
        memberIds: ids,
        enabled: entry.supportsImages,
        child: PrismSurface(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _CardHeader(
                entry: entry,
                memberIds: ids,
                imageCount: totalImages,
                dirty: dirty,
                expanded: _expanded,
                onToggle: () => setState(() => _expanded = !_expanded),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Which alters already have this field filled in.
                    Text(
                      tr(
                        context,
                        'Filled on ${filled.length} of ${widget.members.length}',
                        'Con contenido en ${filled.length} de ${widget.members.length}',
                      ),
                      style: theme.textTheme.labelMedium,
                    ),
                    if (missing.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        tr(
                          context,
                          'Empty for: ${missing.map((m) => m.effectiveName(preferDisplayName: preferDisplay)).take(8).join(', ')}'
                              '${missing.length > 8 ? ' +${missing.length - 8}' : ''}',
                          'Vacío para: ${missing.map((m) => m.effectiveName(preferDisplayName: preferDisplay)).take(8).join(', ')}'
                              '${missing.length > 8 ? ' +${missing.length - 8}' : ''}',
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    if (entry.supportsImages) ...[
                      const SizedBox(height: 8),
                      _AddImagesRow(fieldId: entry.field.id, memberIds: ids),
                      if (missing.isNotEmpty &&
                          filled.isNotEmpty &&
                          state.selectedTray.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: PrismButton(
                            label: tr(
                              context,
                              'Add only to the ${missing.length} empty alter(s)',
                              'Añadir solo a los ${missing.length} vacíos',
                            ),
                            density: PrismControlDensity.compact,
                            onPressed: () => controller.assign(
                              images: state.selectedTray,
                              fieldId: entry.field.id,
                              memberIds: [for (final m in missing) m.id],
                            ),
                          ),
                        ),
                    ],
                    if (_expanded) ...[
                      const SizedBox(height: 8),
                      for (final m in widget.members)
                        _MemberValueRow(
                          member: m,
                          slot: FieldSlot(m.id, entry.field.id),
                          showImages: entry.supportsImages,
                          name: m.effectiveName(
                            preferDisplayName: preferDisplay,
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MemberValueRow extends ConsumerWidget {
  const _MemberValueRow({
    required this.member,
    required this.slot,
    required this.showImages,
    required this.name,
  });

  final Member member;
  final FieldSlot slot;
  final bool showImages;
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final value = ref.watch(
      fieldStudioControllerProvider.select((s) => s.valueFor(slot)),
    );
    final refs = parseImageRefs(value);
    final text = stripImageRefs(value).trim();
    final controller = ref.read(fieldStudioControllerProvider.notifier);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(6),
            // Open this alter in the Single editor without losing selection.
            onTap: () {
              controller.setMode(StudioMode.single);
              controller.focusMember(member.id);
            },
            child: Row(
              children: [
                MemberAvatar(
                  memberId: member.id,
                  avatarImageData: member.avatarImageData,
                  memberName: name,
                  emoji: member.emoji,
                  customColorEnabled: member.customColorEnabled,
                  customColorHex: member.customColorHex,
                  size: 24,
                  deferAvatarLookup: true,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    text.isEmpty && refs.isEmpty
                        ? '$name · ${tr(context, 'empty', 'vacío')}'
                        : '$name${text.isEmpty ? '' : ' · $text'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                if (showImages) StudioCountBadge(count: refs.length),
              ],
            ),
          ),
          if (showImages && refs.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 32, top: 4),
              child: _ImageStrip(slot: slot, refs: refs),
            ),
        ],
      ),
    );
  }
}

// ── Pickers ────────────────────────────────────────────────────────────────

Future<List<String>> _pickFields(
  BuildContext context,
  List<StudioFieldEntry> fields, {
  required String title,
  bool multi = false,
}) async {
  if (fields.isEmpty) {
    PrismToast.show(
      context,
      message: tr(context, 'No other fields available', 'No hay otros campos'),
    );
    return const [];
  }
  final picked = <String>{};
  final result = await PrismDialog.show<List<String>>(
    context: context,
    title: title,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 420),
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final e in fields)
              multi
                  ? CheckboxListTile(
                      dense: true,
                      value: picked.contains(e.field.id),
                      title: CustomFieldHeaderLabel(field: e.field),
                      onChanged: (v) => setState(() {
                        if (v == true) {
                          picked.add(e.field.id);
                        } else {
                          picked.remove(e.field.id);
                        }
                      }),
                    )
                  : PrismListRow(
                      dense: true,
                      title: CustomFieldHeaderLabel(field: e.field),
                      onTap: () => Navigator.of(
                        ctx,
                        rootNavigator: true,
                      ).pop([e.field.id]),
                    ),
          ],
        ),
      ),
    ),
    actions: multi
        ? [
            Builder(
              builder: (ctx) => PrismButton(
                label: tr(context, 'Apply', 'Aplicar'),
                tone: PrismButtonTone.filled,
                onPressed: () =>
                    Navigator.of(ctx, rootNavigator: true).pop(picked.toList()),
              ),
            ),
          ]
        : null,
  );
  return result ?? const [];
}

Future<List<String>> _pickAlters(
  BuildContext context,
  WidgetRef ref,
  List<Member> members,
) async {
  final preferDisplay = ref.read(memberNamePreferDisplayProvider);
  final picked = <String>{};
  final result = await PrismDialog.show<List<String>>(
    context: context,
    title: tr(context, 'Copy to…', 'Copiar a…'),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 420),
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final m in members)
              CheckboxListTile(
                dense: true,
                value: picked.contains(m.id),
                title: Text(m.effectiveName(preferDisplayName: preferDisplay)),
                onChanged: (v) => setState(() {
                  if (v == true) {
                    picked.add(m.id);
                  } else {
                    picked.remove(m.id);
                  }
                }),
              ),
          ],
        ),
      ),
    ),
    actions: [
      Builder(
        builder: (ctx) => PrismButton(
          label: tr(context, 'Copy', 'Copiar'),
          tone: PrismButtonTone.filled,
          onPressed: () =>
              Navigator.of(ctx, rootNavigator: true).pop(picked.toList()),
        ),
      ),
    ],
  );
  return result ?? const [];
}
