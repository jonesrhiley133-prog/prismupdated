import 'package:prism_plurality/domain/custom_fields/field_gallery_config.dart';
import 'package:prism_plurality/domain/custom_fields/registry.dart';
import 'package:prism_plurality/domain/models/custom_field.dart';
import 'package:prism_plurality/domain/models/custom_field_value.dart';
import 'package:prism_plurality/features/members/field_studio/providers/field_studio_controller.dart';
import 'package:prism_plurality/features/members/field_studio/providers/studio_fields.dart';
import 'package:prism_plurality/features/members/field_studio/services/field_image_refs.dart';
import 'package:prism_plurality/features/members/field_studio/services/studio_session.dart';
import 'package:prism_plurality/features/members/field_studio/widgets/studio_common.dart';
import 'package:prism_plurality/features/members/providers/custom_fields_providers.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/members/widgets/custom_field_renderers.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/custom_field_header_icon.dart';

/// Shows everything that will change and lets the user revert individual
/// changes before saving. Returns true when the user saved successfully.
Future<bool> showReviewSheet(BuildContext context) async {
  final saved = await PrismSheet.showFullScreen<bool>(
    context: context,
    builder: (context, controller) =>
        _ReviewSheet(scrollController: controller),
  );
  return saved ?? false;
}

/// Saves after showing the review, or straight away when nothing in the
/// session discards existing content. Returns true when saved.
Future<bool> saveWithReview(BuildContext context, WidgetRef ref) async {
  final fields = ref.read(customFieldsProvider).value ?? const [];
  final summary = ref
      .read(fieldStudioControllerProvider.notifier)
      .summary(fields);
  if (summary.isEmpty) {
    PrismToast.show(
      context,
      message: tr(context, 'Nothing to save', 'Nada que guardar'),
    );
    return false;
  }
  // Bulk edits always get the review first, so the user sees counts (and any
  // replacements) before anything is written.
  return showReviewSheet(context);
}

class _ReviewSheet extends ConsumerWidget {
  const _ReviewSheet({required this.scrollController});

  final ScrollController scrollController;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final state = ref.watch(fieldStudioControllerProvider);
    final controller = ref.read(fieldStudioControllerProvider.notifier);
    final rawFields = ref.watch(customFieldsProvider).value ?? const [];
    final entries = ref.watch(studioFieldsProvider);
    final fieldById = {for (final e in entries) e.field.id: e.field};
    final names = ref.watch(memberNameMapProvider);
    final summary = controller.summary(rawFields);

    final byMember = <String, List<SlotChange>>{};
    for (final c in summary.changes) {
      (byMember[c.slot.memberId] ??= []).add(c);
    }
    final destructive = summary.destructiveChanges;
    final unassigned = state.unassignedTray.length;

    Widget line(IconData icon, String text, {Color? color}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Icon(
            icon,
            size: 18,
            color: color ?? theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodyMedium?.copyWith(color: color),
            ),
          ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PrismSheetTopBar(
          title: tr(context, 'Review changes', 'Revisar cambios'),
        ),
        Expanded(
          child: ListView(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              PrismSurface(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    line(
                      AppIcons.peopleOutline,
                      tr(
                        context,
                        '${summary.affectedAlters} alter(s) affected',
                        '${summary.affectedAlters} alter(s) afectados',
                      ),
                    ),
                    line(
                      AppIcons.editOutlined,
                      tr(
                        context,
                        '${summary.modifiedFields} field value(s) changed'
                            '${summary.newlyFilledFields > 0 ? ' (${summary.newlyFilledFields} newly filled)' : ''}',
                        '${summary.modifiedFields} valor(es) cambiados'
                            '${summary.newlyFilledFields > 0 ? ' (${summary.newlyFilledFields} nuevos)' : ''}',
                      ),
                    ),
                    line(
                      AppIcons.add,
                      tr(
                        context,
                        '${summary.createdFields.length} new field(s)',
                        '${summary.createdFields.length} campo(s) nuevo(s)',
                      ),
                    ),
                    line(
                      AppIcons.imageOutlined,
                      tr(
                        context,
                        '${summary.assignedImages} image assignment(s)',
                        '${summary.assignedImages} asignación(es) de imagen',
                      ),
                    ),
                    if (summary.formattingChanges.isNotEmpty)
                      line(
                        AppIcons.gridView,
                        tr(
                          context,
                          'Layout / title visibility changed on ${summary.formattingChanges.length} field(s)',
                          'Diseño o visibilidad cambiados en ${summary.formattingChanges.length} campo(s)',
                        ),
                      ),
                    if (summary.removedImages > 0 || destructive.isNotEmpty)
                      line(
                        AppIcons.warningAmberRounded,
                        tr(
                          context,
                          '${summary.removedImages} image(s) removed from fields · '
                              '${destructive.length} replacement(s)/deletion(s)',
                          '${summary.removedImages} imagen(es) quitadas · '
                              '${destructive.length} reemplazo(s)/borrado(s)',
                        ),
                        color: theme.colorScheme.error,
                      ),
                    if (unassigned > 0)
                      line(
                        AppIcons.pendingOutlined,
                        tr(
                          context,
                          '$unassigned tray image(s) not assigned — they will stay in the tray',
                          '$unassigned imagen(es) sin asignar: quedarán en la bandeja',
                        ),
                      ),
                    line(
                      AppIcons.privacyTipOutlined,
                      tr(
                        context,
                        'Privacy and sharing settings are not changed.',
                        'La privacidad y el uso compartido no cambian.',
                      ),
                    ),
                  ],
                ),
              ),
              if (destructive.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  tr(
                    context,
                    'Removes existing content',
                    'Quita contenido existente',
                  ),
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
                for (final c in destructive)
                  _ChangeRow(
                    change: c,
                    field: fieldById[c.slot.fieldId],
                    memberName: names[c.slot.memberId] ?? '?',
                  ),
              ],
              for (final f in summary.createdFields) ...[
                if (f == summary.createdFields.first) ...[
                  const SizedBox(height: 16),
                  Text(
                    tr(context, 'New fields', 'Campos nuevos'),
                    style: theme.textTheme.titleSmall,
                  ),
                ],
                PrismListRow(
                  dense: true,
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  leading: Text(f.emoji ?? '🖼️'),
                  title: Text(f.name),
                  trailing: IconButton(
                    tooltip: tr(context, 'Discard', 'Descartar'),
                    icon: Icon(AppIcons.close, size: 18),
                    onPressed: () => controller.discardNewField(f.id),
                  ),
                ),
              ],
              for (final memberId in byMember.keys) ...[
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        names[memberId] ?? '?',
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                    PrismButton(
                      label: tr(context, 'Preview profile', 'Ver perfil'),
                      icon: AppIcons.preview,
                      density: PrismControlDensity.compact,
                      onPressed: () => showAlterPreview(context, memberId),
                    ),
                  ],
                ),
                for (final c in byMember[memberId]!)
                  _ChangeRow(
                    change: c,
                    field: fieldById[c.slot.fieldId],
                    memberName: names[memberId] ?? '?',
                  ),
              ],
              for (final id in summary.formattingChanges)
                if (fieldById[id] != null)
                  PrismListRow(
                    dense: true,
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    leading: Icon(AppIcons.gridView, size: 18),
                    title: CustomFieldHeaderLabel(field: fieldById[id]!),
                    subtitle: Text(
                      tr(context, 'Layout: ', 'Diseño: ') +
                          galleryStyleName(
                            context,
                            galleryConfigOf(fieldById[id]!).style,
                          ),
                    ),
                    trailing: IconButton(
                      tooltip: tr(context, 'Revert', 'Revertir'),
                      icon: Icon(AppIcons.restartAlt, size: 18),
                      onPressed: () => controller.revertFormatting(id),
                    ),
                  ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: PrismButton(
                    label: tr(context, 'Keep editing', 'Seguir editando'),
                    tone: PrismButtonTone.outlined,
                    onPressed: () => Navigator.of(context).pop(false),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: PrismButton(
                    label: tr(context, 'Save changes', 'Guardar cambios'),
                    tone: PrismButtonTone.filled,
                    isLoading: state.saving,
                    enabled: !summary.isEmpty && !state.saving,
                    onPressed: () async {
                      final result = await controller.save();
                      if (!context.mounted) return;
                      if (result.failedImageTags.isNotEmpty) {
                        PrismToast.error(
                          context,
                          message: tr(
                            context,
                            '${result.failedImageTags.length} image(s) could not be saved and were left out. They are still in the tray.',
                            '${result.failedImageTags.length} imagen(es) no se pudieron guardar y se omitieron. Siguen en la bandeja.',
                          ),
                        );
                      } else if (result.errors.isNotEmpty) {
                        PrismToast.error(
                          context,
                          message: tr(
                            context,
                            'Some changes failed: ${result.errors.first}',
                            'Algunos cambios fallaron: ${result.errors.first}',
                          ),
                        );
                      } else {
                        PrismToast.show(
                          context,
                          message: tr(
                            context,
                            'Saved ${result.writtenValues} field value(s)',
                            'Guardados ${result.writtenValues} valor(es)',
                          ),
                        );
                      }
                      Navigator.of(context).pop(result.ok);
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

String galleryStyleName(BuildContext context, FieldGalleryStyle s) =>
    s == FieldGalleryStyle.inline ? tr(context, 'Inline', 'En línea') : s.name;

class _ChangeRow extends ConsumerWidget {
  const _ChangeRow({
    required this.change,
    required this.field,
    required this.memberName,
  });

  final SlotChange change;
  final CustomField? field;
  final String memberName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final parts = <String>[
      if (change.isNewlyFilled) tr(context, 'new', 'nuevo'),
      if (change.imagesAdded > 0)
        tr(
          context,
          '+${change.imagesAdded} image(s)',
          '+${change.imagesAdded} imagen(es)',
        ),
      if (change.imagesRemoved > 0)
        tr(
          context,
          '−${change.imagesRemoved} image(s)',
          '−${change.imagesRemoved} imagen(es)',
        ),
      if (change.textChanged) tr(context, 'text edited', 'texto editado'),
      if (change.isCleared) tr(context, 'cleared', 'vaciado'),
    ];
    final addedTags = imageTagsIn(
      change.after,
    ).where((t) => !imageTagsIn(change.before).contains(t)).take(6).toList();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (field != null)
                  CustomFieldHeaderLabel(
                    field: field!,
                    style: theme.textTheme.bodyMedium,
                  )
                else
                  Text(change.slot.fieldId, style: theme.textTheme.bodyMedium),
                Text(
                  '$memberName · ${parts.join(' · ')}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: change.isDestructive
                        ? theme.colorScheme.error
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (addedTags.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Wrap(
                      spacing: 4,
                      children: [
                        for (final t in addedTags)
                          StudioTagThumb(tag: t, size: 32, radius: 6),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: tr(context, 'Revert this change', 'Revertir este cambio'),
            icon: Icon(AppIcons.restartAlt, size: 18),
            onPressed: () => ref
                .read(fieldStudioControllerProvider.notifier)
                .revertSlot(change.slot),
          ),
        ],
      ),
    );
  }
}

/// Renders [memberId]'s custom fields as their profile will show them after
/// saving (pending values, layouts and unsaved tray images included).
Future<void> showAlterPreview(BuildContext context, String memberId) =>
    PrismSheet.showFullScreen<void>(
      context: context,
      builder: (context, controller) =>
          _AlterPreview(memberId: memberId, scrollController: controller),
    );

class _AlterPreview extends ConsumerWidget {
  const _AlterPreview({required this.memberId, required this.scrollController});

  final String memberId;
  final ScrollController scrollController;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final state = ref.watch(fieldStudioControllerProvider);
    final entries = ref.watch(studioFieldsProvider);
    final name = ref.watch(memberNameMapProvider)[memberId] ?? '';
    final shown = [
      for (final e in entries)
        if (state.valueFor(FieldSlot(memberId, e.field.id)).trim().isNotEmpty)
          e,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PrismSheetTopBar(
          title: tr(context, 'Preview · $name', 'Vista previa · $name'),
        ),
        Expanded(
          child: shown.isEmpty
              ? Center(
                  child: Text(
                    tr(
                      context,
                      'No custom fields filled in.',
                      'Sin campos con contenido.',
                    ),
                  ),
                )
              : ListView.separated(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  itemCount: shown.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 16),
                  itemBuilder: (context, i) {
                    final e = shown[i];
                    final slot = FieldSlot(memberId, e.field.id);
                    final value = state.valueFor(slot);
                    final dirty = state.isDirty(slot) || e.isPending;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: CustomFieldHeaderLabel(
                                field: e.field,
                                style: theme.textTheme.labelLarge?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                            if (dirty)
                              Text(
                                tr(context, 'unsaved', 'sin guardar'),
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        _renderValue(context, e.field, value, state),
                      ],
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _renderValue(
    BuildContext context,
    CustomField field,
    String value,
    FieldStudioState state,
  ) {
    if (fieldSupportsImages(field)) {
      final gallery = galleryConfigOf(field);
      // Inline layout: show text and images in place. Unsaved tray images are
      // not in the library yet, so render them via the gallery path.
      final hasUnsaved = imageTagsIn(
        value,
      ).any((t) => trayBytesFor(state, t) != null);
      if (gallery.isGallery || hasUnsaved) {
        return buildLongTextWithGallery(
          gallery.isGallery
              ? field
              : field.copyWith(
                  typeConfig: longTextConfigWithGallery(
                    field,
                    const FieldGalleryConfig(
                      style: FieldGalleryStyle.fullWidth,
                      textPosition: FieldGalleryTextPosition.above,
                    ),
                  ),
                ),
          value,
          bytesOverride: (tag) => trayBytesFor(state, tag),
        );
      }
    }
    final def = customFieldTypeRegistry.lookupById(
      field.fieldTypeId ??
          customFieldTypeRegistry.lookupByLegacyInt(field.fieldType.index)?.id,
    );
    final renderer = rendererFor(def);
    if (renderer == null) return Text(value);
    return renderer.displayBuilder(
      context,
      field,
      CustomFieldValue(
        id: '',
        customFieldId: field.id,
        memberId: memberId,
        value: value,
      ),
    );
  }
}
