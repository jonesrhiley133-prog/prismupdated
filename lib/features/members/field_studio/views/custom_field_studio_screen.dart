import 'dart:async';

import 'package:prism_plurality/shared/widgets/prism_spinner.dart';
import 'package:flutter/services.dart';

import 'package:prism_plurality/features/members/field_studio/providers/field_studio_controller.dart';
import 'package:prism_plurality/features/members/field_studio/widgets/alter_directory_panel.dart';
import 'package:prism_plurality/features/members/field_studio/widgets/fields_panel.dart';
import 'package:prism_plurality/features/members/field_studio/widgets/image_tray_panel.dart';
import 'package:prism_plurality/features/members/field_studio/widgets/review_changes_sheet.dart';
import 'package:prism_plurality/features/members/providers/custom_fields_providers.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Opens Custom Field Studio. Pass [memberIds] to preselect alters: one id
/// (from a profile's Quick Edit) opens the Single editor on that alter; several
/// (from a bulk selection) open the Multiple editor.
Future<void> openCustomFieldStudio(
  BuildContext context, {
  List<String> memberIds = const [],
}) => Navigator.of(context, rootNavigator: true).push<void>(
  MaterialPageRoute<void>(
    builder: (_) => CustomFieldStudioScreen(memberIds: memberIds),
  ),
);

enum _MobileTab { alters, fields, images }

/// A workspace for adding images and content to custom fields across one or
/// many alters, without opening each profile. It edits the existing custom
/// fields through the normal repository; nothing is written until Save.
class CustomFieldStudioScreen extends ConsumerStatefulWidget {
  const CustomFieldStudioScreen({super.key, this.memberIds = const []});

  final List<String> memberIds;

  @override
  ConsumerState<CustomFieldStudioScreen> createState() =>
      _CustomFieldStudioScreenState();
}

class _CustomFieldStudioScreenState
    extends ConsumerState<CustomFieldStudioScreen> {
  _MobileTab _tab = _MobileTab.fields;
  bool _trayExpanded = false;
  bool _allowPop = false;

  @override
  void initState() {
    super.initState();
    if (widget.memberIds.isEmpty) _tab = _MobileTab.alters;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(fieldStudioControllerProvider.notifier)
          .initialize(memberIds: widget.memberIds);
    });
  }

  int _pendingCount(FieldStudioState state) {
    final fields = ref.read(customFieldsProvider).value ?? const [];
    final s = ref.read(fieldStudioControllerProvider.notifier).summary(fields);
    return s.modifiedFields +
        s.createdFields.length +
        s.formattingChanges.length;
  }

  Future<void> _save() async {
    await saveWithReview(context, ref);
  }

  /// Guards closing: unsaved edits and images still waiting in the tray are
  /// never thrown away silently.
  Future<void> _requestClose() async {
    final state = ref.read(fieldStudioControllerProvider);
    final pending = _pendingCount(state);
    final unassigned = state.unassignedTray.length;
    if (pending == 0 && unassigned == 0) {
      _close();
      return;
    }
    final nav = Navigator.of(context, rootNavigator: true);
    final choice = await PrismDialog.show<String>(
      context: context,
      title: pending > 0
          ? tr(context, 'Unsaved changes', 'Cambios sin guardar')
          : tr(context, 'Unassigned images', 'Imágenes sin asignar'),
      message: [
        if (pending > 0)
          tr(
            context,
            '$pending change(s) have not been saved.',
            '$pending cambio(s) sin guardar.',
          ),
        if (unassigned > 0)
          tr(
            context,
            '$unassigned imported image(s) are not assigned to any field and '
                'will be dropped.',
            '$unassigned imagen(es) importadas no están asignadas y se descartarán.',
          ),
      ].join('\n\n'),
      builder: (_) => const SizedBox.shrink(),
      actions: [
        PrismButton(
          label: tr(context, 'Discard', 'Descartar'),
          tone: PrismButtonTone.destructive,
          onPressed: () => nav.pop('discard'),
        ),
        if (unassigned > 0 && pending == 0)
          PrismButton(
            label: tr(context, 'Review images', 'Revisar imágenes'),
            tone: PrismButtonTone.outlined,
            onPressed: () => nav.pop('images'),
          ),
        if (pending > 0)
          PrismButton(
            label: tr(context, 'Review & save', 'Revisar y guardar'),
            tone: PrismButtonTone.filled,
            onPressed: () => nav.pop('save'),
          )
        else
          PrismButton(
            label: tr(context, 'Keep editing', 'Seguir editando'),
            tone: PrismButtonTone.filled,
            onPressed: () => nav.pop(null),
          ),
      ],
    );
    if (!mounted) return;
    switch (choice) {
      case 'discard':
        _close();
      case 'save':
        final saved = await showReviewSheet(context);
        if (saved && mounted) await _requestClose();
      case 'images':
        ref.read(fieldStudioControllerProvider.notifier).selectUnassignedTray();
        setState(() {
          _tab = _MobileTab.images;
          _trayExpanded = true;
        });
    }
  }

  void _close() {
    setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(fieldStudioControllerProvider);
    final controller = ref.read(fieldStudioControllerProvider.notifier);
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 1100;
    final isTablet = !isDesktop && width >= 700;
    final isMac = Theme.of(context).platform == TargetPlatform.macOS;

    SingleActivator key(LogicalKeyboardKey k, {bool shift = false}) =>
        SingleActivator(k, control: !isMac, meta: isMac, shift: shift);

    final body = switch ((isDesktop, isTablet)) {
      (true, _) => _desktop(context),
      (_, true) => _tablet(context),
      _ => _mobile(context),
    };

    return PopScope(
      canPop: _allowPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_requestClose());
      },
      child: CallbackShortcuts(
        bindings: {
          key(LogicalKeyboardKey.keyZ): controller.undo,
          key(LogicalKeyboardKey.keyZ, shift: true): controller.redo,
          key(LogicalKeyboardKey.keyY): controller.redo,
          key(LogicalKeyboardKey.keyS): () => unawaited(_save()),
          key(LogicalKeyboardKey.keyV): () =>
              unawaited(pasteIntoTray(context, ref)),
          key(LogicalKeyboardKey.keyA, shift: true): controller.selectAllTray,
          const SingleActivator(LogicalKeyboardKey.escape):
              controller.clearTraySelection,
        },
        child: Focus(
          autofocus: true,
          child: PrismPageScaffold(
            bodyPadding: EdgeInsets.zero,
            safeAreaBottom: false,
            topBar: PrismTopBar(
              // The full name collides with the close button on phones.
              title: MediaQuery.sizeOf(context).width < 600
                  ? tr(context, 'Field Studio', 'Estudio')
                  : tr(context, 'Custom Field Studio', 'Estudio de campos'),
              leading: PrismTopBarAction(
                icon: AppIcons.close,
                tooltip: tr(context, 'Close', 'Cerrar'),
                onPressed: () => unawaited(_requestClose()),
              ),
              actions: [
                if (!state.originalsLoaded)
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: SizedBox.square(
                      dimension: 16,
                      child: PrismSpinner(color: Theme.of(context).colorScheme.primary, size: 16),
                    ),
                  ),
              ],
            ),
            body: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: PrismSegmentedControl<StudioMode>(
                      segments: [
                        PrismSegment(
                          value: StudioMode.single,
                          label: tr(context, 'Single alter', 'Un alter'),
                        ),
                        PrismSegment(
                          value: StudioMode.multiple,
                          label: tr(
                            context,
                            'Multiple alters',
                            'Varios alters',
                          ),
                          badgeCount: state.mode == StudioMode.multiple
                              ? state.selectedMemberIds.length
                              : null,
                        ),
                      ],
                      selected: state.mode,
                      onChanged: controller.setMode,
                    ),
                  ),
                ),
                Expanded(child: body),
                _ActionBar(onSave: _save, pending: _pendingCount(state)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _desktop(BuildContext context) {
    final divider = VerticalDivider(
      width: 1,
      color: Theme.of(context).colorScheme.outlineVariant,
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(width: 300, child: AlterDirectoryPanel()),
        divider,
        const Expanded(child: FieldsPanel()),
        divider,
        const SizedBox(width: 340, child: ImageTrayPanel()),
      ],
    );
  }

  Widget _tablet(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(width: 280, child: AlterDirectoryPanel()),
              VerticalDivider(
                width: 1,
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
              const Expanded(child: FieldsPanel()),
            ],
          ),
        ),
        _BottomTray(
          expanded: _trayExpanded,
          onToggle: () => setState(() => _trayExpanded = !_trayExpanded),
        ),
      ],
    );
  }

  Widget _mobile(BuildContext context) {
    final state = ref.watch(fieldStudioControllerProvider);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
          child: PrismSegmentedControl<_MobileTab>(
            segments: [
              PrismSegment(
                value: _MobileTab.alters,
                label: tr(context, 'Alters', 'Alters'),
                badgeCount: state.mode == StudioMode.multiple
                    ? state.selectedMemberIds.length
                    : null,
              ),
              PrismSegment(
                value: _MobileTab.fields,
                label: tr(context, 'Fields', 'Campos'),
              ),
              PrismSegment(
                value: _MobileTab.images,
                label: tr(context, 'Images', 'Imágenes'),
                badgeCount: state.tray.length,
              ),
            ],
            selected: _tab,
            onChanged: (t) => setState(() => _tab = t),
          ),
        ),
        Expanded(
          // IndexedStack keeps each tab's scroll, search and filters intact
          // while switching; selections live in the controller.
          child: IndexedStack(
            index: _tab.index,
            children: [
              AlterDirectoryPanel(
                onPicked: () => setState(() => _tab = _MobileTab.fields),
              ),
              const FieldsPanel(),
              const ImageTrayPanel(),
            ],
          ),
        ),
        if (_tab != _MobileTab.images)
          _BottomTray(
            expanded: _trayExpanded,
            onToggle: () => setState(() => _trayExpanded = !_trayExpanded),
          ),
      ],
    );
  }
}

/// Collapsible tray strip so images can be picked and assigned (or dragged
/// onto fields) without leaving the Fields view.
class _BottomTray extends ConsumerWidget {
  const _BottomTray({required this.expanded, required this.onToggle});

  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final state = ref.watch(fieldStudioControllerProvider);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: lookFillOf(context, theme.colorScheme.surfaceContainerLow),
        border: Border(
          top: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                children: [
                  Icon(
                    expanded ? AppIcons.expandMore : AppIcons.expandLess,
                    size: 18,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    tr(
                      context,
                      'Image tray · ${state.tray.length} (${state.selectedTrayIds.length} selected)',
                      'Bandeja · ${state.tray.length} (${state.selectedTrayIds.length} sel.)',
                    ),
                    style: theme.textTheme.labelLarge,
                  ),
                ],
              ),
            ),
          ),
          if (expanded) const ImageTrayPanel(compact: true),
        ],
      ),
    );
  }
}

/// Persistent Undo / Redo / Review / Save bar. Sits above the system
/// navigation area (SafeArea) so it never covers Android/iOS controls.
class _ActionBar extends ConsumerWidget {
  const _ActionBar({required this.onSave, required this.pending});

  final Future<void> Function() onSave;
  final int pending;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final state = ref.watch(fieldStudioControllerProvider);
    final controller = ref.read(fieldStudioControllerProvider.notifier);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          top: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            children: [
              PrismTopBarAction(
                icon: PhosphorIcons.arrowCounterClockwise(),
                tooltip: tr(context, 'Undo', 'Deshacer'),
                onPressed: state.canUndo ? controller.undo : () {},
                tint: state.canUndo ? null : theme.disabledColor,
              ),
              PrismTopBarAction(
                icon: PhosphorIcons.arrowClockwise(),
                tooltip: tr(context, 'Redo', 'Rehacer'),
                onPressed: state.canRedo ? controller.redo : () {},
                tint: state.canRedo ? null : theme.disabledColor,
              ),
              const Spacer(),
              PrismButton(
                label: tr(context, 'Preview changes', 'Ver cambios'),
                icon: AppIcons.preview,
                density: PrismControlDensity.compact,
                enabled: pending > 0,
                onPressed: () => showReviewSheet(context),
              ),
              const SizedBox(width: 8),
              PrismButton(
                label: pending > 0
                    ? tr(context, 'Save ($pending)', 'Guardar ($pending)')
                    : tr(context, 'Save', 'Guardar'),
                icon: AppIcons.check,
                tone: PrismButtonTone.filled,
                density: PrismControlDensity.compact,
                isLoading: state.saving,
                enabled: pending > 0 && !state.saving,
                onPressed: onSave,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
