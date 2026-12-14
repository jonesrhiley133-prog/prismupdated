import 'package:prism_plurality/features/members/field_studio/providers/field_studio_controller.dart';
import 'package:prism_plurality/features/members/field_studio/providers/studio_fields.dart';
import 'package:prism_plurality/features/members/field_studio/services/studio_session.dart';
import 'package:prism_plurality/features/members/field_studio/widgets/studio_common.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/custom_field_header_icon.dart';

/// Asks before an assignment replaces the images a field already holds.
/// Returns true only on explicit confirmation.
Future<bool> confirmReplaceImages(
  BuildContext context, {
  required int fields,
  required int alters,
}) => PrismDialog.confirm(
  context: context,
  title: tr(context, 'Replace existing images?', '¿Reemplazar imágenes?'),
  message: tr(
    context,
    'Images already in $fields field(s) on $alters alter(s) will be removed '
        'from those fields. Their text stays, and the images stay in the '
        'library and on every other profile. You can still undo or review '
        'before saving.',
    'Las imágenes de $fields campo(s) en $alters alter(s) se quitarán de esos '
        'campos. El texto se mantiene y las imágenes siguen en la biblioteca y '
        'en los demás perfiles. Aún puedes deshacer o revisar antes de guardar.',
  ),
  confirmLabel: tr(context, 'Replace', 'Reemplazar'),
  cancelLabel: tr(context, 'Cancel', 'Cancelar'),
  destructive: true,
);

/// Sheet for sending the selected tray images to one or more fields on one or
/// more alters.
Future<void> showAssignSheet(
  BuildContext context,
  List<TrayImage> images, {
  String? initialFieldId,
}) {
  if (images.isEmpty) return Future.value();
  return PrismSheet.showFullScreen<void>(
    context: context,
    builder: (context, controller) => _AssignSheet(
      images: images,
      initialFieldId: initialFieldId,
      scrollController: controller,
    ),
  );
}

class _AssignSheet extends ConsumerStatefulWidget {
  const _AssignSheet({
    required this.images,
    required this.scrollController,
    this.initialFieldId,
  });

  final List<TrayImage> images;
  final ScrollController scrollController;
  final String? initialFieldId;

  @override
  ConsumerState<_AssignSheet> createState() => _AssignSheetState();
}

enum _AlterTarget { current, missingOnly, filledOnly }

class _AssignSheetState extends ConsumerState<_AssignSheet> {
  late final Set<String> _fieldIds = {?widget.initialFieldId};
  AssignMode _mode = AssignMode.append;
  _AlterTarget _target = _AlterTarget.current;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = ref.watch(fieldStudioControllerProvider);
    final fields = ref
        .watch(studioFieldsProvider)
        .where((e) => e.supportsImages)
        .toList();
    final names = ref.watch(memberNameMapProvider);
    final targets = state.targetMemberIds;
    final q = _query.trim().toLowerCase();
    final visibleFields = q.isEmpty
        ? fields
        : fields.where((e) => e.field.name.toLowerCase().contains(q)).toList();

    List<String> membersFor(String fieldId) => switch (_target) {
      _AlterTarget.current => targets,
      _AlterTarget.missingOnly => [
        for (final m in targets)
          if (state.valueFor(FieldSlot(m, fieldId)).trim().isEmpty) m,
      ],
      _AlterTarget.filledOnly => [
        for (final m in targets)
          if (state.valueFor(FieldSlot(m, fieldId)).trim().isNotEmpty) m,
      ],
    };

    final totalSlots = _fieldIds.fold<int>(
      0,
      (sum, id) => sum + membersFor(id).length,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PrismSheetTopBar(
          title: tr(
            context,
            'Assign ${widget.images.length} image(s)',
            'Asignar ${widget.images.length} imagen(es)',
          ),
        ),
        SizedBox(
          height: 64,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: widget.images.length,
            separatorBuilder: (_, _) => const SizedBox(width: 6),
            itemBuilder: (_, i) => SizedBox.square(
              dimension: 56,
              child: TrayThumb(image: widget.images[i], radius: 8),
            ),
          ),
        ),
        Expanded(
          child: ListView(
            controller: widget.scrollController,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            children: [
              Text(
                targets.isEmpty
                    ? tr(
                        context,
                        'Select an alter first (Alters panel).',
                        'Primero selecciona un alter (panel Alters).',
                      )
                    : tr(
                        context,
                        'For: ${targets.map((id) => names[id] ?? '?').take(6).join(', ')}'
                            '${targets.length > 6 ? ' +${targets.length - 6}' : ''}',
                        'Para: ${targets.map((id) => names[id] ?? '?').take(6).join(', ')}'
                            '${targets.length > 6 ? ' +${targets.length - 6}' : ''}',
                      ),
                style: theme.textTheme.bodyMedium,
              ),
              if (targets.length > 1) ...[
                const SizedBox(height: 8),
                PrismSegmentedControl<_AlterTarget>(
                  segments: [
                    PrismSegment(
                      value: _AlterTarget.current,
                      label: tr(context, 'All selected', 'Todos'),
                    ),
                    PrismSegment(
                      value: _AlterTarget.missingOnly,
                      label: tr(context, 'Only empty', 'Solo vacíos'),
                    ),
                    PrismSegment(
                      value: _AlterTarget.filledOnly,
                      label: tr(context, 'Only filled', 'Solo con contenido'),
                    ),
                  ],
                  selected: _target,
                  onChanged: (v) => setState(() => _target = v),
                ),
              ],
              const SizedBox(height: 12),
              PrismSegmentedControl<AssignMode>(
                segments: [
                  PrismSegment(
                    value: AssignMode.append,
                    label: tr(context, 'Append', 'Añadir'),
                  ),
                  PrismSegment(
                    value: AssignMode.replace,
                    label: tr(context, 'Replace images', 'Reemplazar'),
                  ),
                ],
                selected: _mode,
                onChanged: (v) => setState(() => _mode = v),
              ),
              const SizedBox(height: 12),
              PrismTextField(
                hintText: tr(context, 'Search fields', 'Buscar campos'),
                prefixIcon: Icon(AppIcons.search, size: 18),
                isDense: true,
                onChanged: (v) => setState(() => _query = v),
              ),
              const SizedBox(height: 8),
              if (fields.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    tr(
                      context,
                      'No long-text fields yet. Create one from the Fields panel.',
                      'Aún no hay campos de texto largo. Crea uno en el panel Campos.',
                    ),
                  ),
                ),
              for (final e in visibleFields)
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: _fieldIds.contains(e.field.id),
                  onChanged: (v) => setState(() {
                    if (v == true) {
                      _fieldIds.add(e.field.id);
                    } else {
                      _fieldIds.remove(e.field.id);
                    }
                  }),
                  title: CustomFieldHeaderLabel(field: e.field),
                  subtitle: e.category == null && !e.isPending
                      ? null
                      : Text(
                          e.isPending
                              ? tr(context, 'New field', 'Campo nuevo')
                              : e.category!.name,
                        ),
                ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: PrismButton(
              label: tr(
                context,
                'Assign to $totalSlots field value(s)',
                'Asignar a $totalSlots valor(es)',
              ),
              tone: PrismButtonTone.filled,
              expanded: true,
              enabled: totalSlots > 0,
              onPressed: () => _apply(membersFor),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _apply(List<String> Function(String fieldId) membersFor) async {
    final controller = ref.read(fieldStudioControllerProvider.notifier);
    if (_mode == AssignMode.replace) {
      final alters = {for (final id in _fieldIds) ...membersFor(id)}.length;
      final ok = await confirmReplaceImages(
        context,
        fields: _fieldIds.length,
        alters: alters,
      );
      if (!ok || !mounted) return;
    }
    for (final fieldId in _fieldIds) {
      controller.assign(
        images: widget.images,
        fieldId: fieldId,
        memberIds: membersFor(fieldId),
        mode: _mode,
      );
    }
    if (mounted) Navigator.of(context).pop();
  }
}
