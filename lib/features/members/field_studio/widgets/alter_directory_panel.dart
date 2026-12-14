import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/members/field_studio/providers/field_studio_controller.dart';
import 'package:prism_plurality/features/members/providers/member_groups_providers.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/subsystems/hub/subsystem_data.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/utils/haptics.dart';
import 'package:prism_plurality/shared/widgets/member_avatar.dart';

/// Left panel: searchable alter directory with group / subsystem filters,
/// recently edited alters, and single- or multi-selection depending on mode.
class AlterDirectoryPanel extends ConsumerStatefulWidget {
  const AlterDirectoryPanel({super.key, this.onPicked});

  /// Called after an alter is focused in Single mode (mobile switches tabs).
  final VoidCallback? onPicked;

  @override
  ConsumerState<AlterDirectoryPanel> createState() =>
      _AlterDirectoryPanelState();
}

/// A directory filter: everyone, a member group, or a subsystem.
sealed class _Scope {
  const _Scope();
}

class _AllScope extends _Scope {
  const _AllScope();
}

class _GroupScope extends _Scope {
  const _GroupScope(this.id, this.name);
  final String id;
  final String name;
}

class _SubsystemScope extends _Scope {
  const _SubsystemScope(this.id, this.name);
  final String id;
  final String name;
}

class _AlterDirectoryPanelState extends ConsumerState<AlterDirectoryPanel> {
  String _query = '';
  _Scope _scope = const _AllScope();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = ref.watch(fieldStudioControllerProvider);
    final controller = ref.read(fieldStudioControllerProvider.notifier);
    final members = ref.watch(userVisibleMemberListProvider).value ?? const [];
    final preferDisplay = ref.watch(memberNamePreferDisplayProvider);
    final groups = ref.watch(allGroupsProvider).value ?? const [];
    final subsystems = ref.watch(subsystemsProvider);
    final memberships = ref.watch(subMembershipsProvider);

    Set<String>? scopeIds;
    switch (_scope) {
      case _GroupScope(:final id):
        scopeIds = ref.watch(transitiveGroupMemberIdsProvider(id));
      case _SubsystemScope(:final id):
        scopeIds = {
          for (final m in memberships)
            if (m.subsystemId == id) m.memberId,
        };
      case _AllScope():
        scopeIds = null;
    }

    final q = _query.trim().toLowerCase();
    final visible = [
      for (final m in members)
        if ((scopeIds == null || scopeIds.contains(m.id)) &&
            (q.isEmpty ||
                m.name.toLowerCase().contains(q) ||
                (m.displayName?.toLowerCase().contains(q) ?? false) ||
                (m.pronouns?.toLowerCase().contains(q) ?? false)))
          m,
    ];
    final byId = {for (final m in members) m.id: m};
    final recent = [
      for (final id in state.recentMemberIds)
        if (byId[id] != null) byId[id]!,
    ];
    final multi = state.mode == StudioMode.multiple;
    final selected = state.selectedMemberIds.toSet();
    final pendingByMember = <String, int>{};
    for (final slot in state.edits.values.keys) {
      if (state.isDirty(slot)) {
        pendingByMember[slot.memberId] =
            (pendingByMember[slot.memberId] ?? 0) + 1;
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
          child: PrismTextField(
            hintText: tr(context, 'Search alters', 'Buscar alters'),
            prefixIcon: Icon(AppIcons.search, size: 18),
            isDense: true,
            onChanged: (v) => setState(() => _query = v),
          ),
        ),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              _scopeChip(
                context,
                const _AllScope(),
                tr(context, 'All', 'Todos'),
              ),
              for (final g in groups)
                _scopeChip(context, _GroupScope(g.id, g.name), g.name),
              for (final s in subsystems)
                _scopeChip(
                  context,
                  _SubsystemScope(s.id, s.title),
                  '◇ ${s.title.isEmpty ? tr(context, 'Subsystem', 'Subsistema') : s.title}',
                ),
            ],
          ),
        ),
        if (multi)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  tr(
                    context,
                    '${selected.length} selected',
                    '${selected.length} seleccionados',
                  ),
                  style: theme.textTheme.labelMedium,
                ),
                PrismButton(
                  label: _scope is _AllScope
                      ? tr(context, 'Select all', 'Seleccionar todo')
                      : tr(context, 'Select these', 'Seleccionar estos'),
                  density: PrismControlDensity.compact,
                  onPressed: () =>
                      controller.selectMembers(visible.map((m) => m.id)),
                ),
                if (selected.isNotEmpty)
                  PrismButton(
                    label: tr(context, 'Clear', 'Limpiar'),
                    density: PrismControlDensity.compact,
                    onPressed: controller.clearMemberSelection,
                  ),
              ],
            ),
          ),
        Expanded(
          child: CustomScrollView(
            slivers: [
              if (recent.isNotEmpty && q.isEmpty && _scope is _AllScope) ...[
                _header(
                  context,
                  tr(context, 'Recently edited', 'Editados recientemente'),
                ),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 72,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      itemCount: recent.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 10),
                      itemBuilder: (context, index) {
                        final m = recent[index];
                        final name = m.effectiveName(
                          preferDisplayName: preferDisplay,
                        );
                        return InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => _tap(m.id),
                          child: SizedBox(
                            width: 56,
                            child: Column(
                              children: [
                                _avatar(m, name, 40),
                                const SizedBox(height: 4),
                                Text(
                                  name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelSmall,
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
              _header(context, switch (_scope) {
                _AllScope() => tr(context, 'Alters', 'Alters'),
                _GroupScope(:final name) => name,
                _SubsystemScope(:final name) => name,
              }),
              if (visible.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      tr(context, 'No alters match.', 'Ningún alter coincide.'),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              // Virtualized: only visible rows are built, so systems with
              // hundreds of alters stay smooth.
              SliverList.builder(
                itemCount: visible.length,
                itemBuilder: (context, index) {
                  final m = visible[index];
                  final name = m.effectiveName(
                    preferDisplayName: preferDisplay,
                  );
                  final isSelected = multi
                      ? selected.contains(m.id)
                      : state.focusedMemberId == m.id;
                  final pending = pendingByMember[m.id] ?? 0;
                  return PrismListRow(
                    dense: true,
                    selected: isSelected,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    leading: _avatar(m, name, 34),
                    title: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: m.pronouns == null || m.pronouns!.isEmpty
                        ? null
                        : Text(m.pronouns!, maxLines: 1),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (pending > 0)
                          Tooltip(
                            message: tr(
                              context,
                              '$pending unsaved change(s)',
                              '$pending cambio(s) sin guardar',
                            ),
                            child: Icon(
                              AppIcons.pendingOutlined,
                              size: 16,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        if (multi)
                          Checkbox(
                            value: isSelected,
                            onChanged: (_) => controller.toggleMember(m.id),
                          ),
                      ],
                    ),
                    onTap: () => _tap(m.id),
                    // Long-press: jump to this alter in Single mode from Multiple.
                    onLongPress: () {
                      Haptics.selection();
                      if (multi) {
                        controller.focusMember(m.id);
                        controller.setMode(StudioMode.single);
                        controller.focusMember(m.id);
                      } else {
                        controller.setMode(StudioMode.multiple);
                        controller.selectMembers([m.id]);
                      }
                    },
                  );
                },
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 24)),
            ],
          ),
        ),
      ],
    );
  }

  void _tap(String memberId) {
    final controller = ref.read(fieldStudioControllerProvider.notifier);
    controller.tapMember(memberId);
    if (ref.read(fieldStudioControllerProvider).mode == StudioMode.single) {
      widget.onPicked?.call();
    }
  }

  Widget _scopeChip(BuildContext context, _Scope scope, String label) {
    final active = switch ((scope, _scope)) {
      (_AllScope(), _AllScope()) => true,
      (_GroupScope(id: final a), _GroupScope(id: final b)) => a == b,
      (_SubsystemScope(id: final a), _SubsystemScope(id: final b)) => a == b,
      _ => false,
    };
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: PrismChip(
        label: label,
        selected: active,
        labelMaxLines: 1,
        onTap: () => setState(() => _scope = scope),
      ),
    );
  }

  Widget _header(BuildContext context, String text) {
    final theme = Theme.of(context);
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Text(
          text,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _avatar(Member m, String name, double size) => MemberAvatar(
    memberId: m.id,
    avatarImageData: m.avatarImageData,
    memberName: name,
    emoji: m.emoji,
    customColorEnabled: m.customColorEnabled,
    customColorHex: m.customColorHex,
    size: size,
    deferAvatarLookup: true,
  );
}
