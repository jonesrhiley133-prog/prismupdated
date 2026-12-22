import 'package:flutter/material.dart';
import 'package:prism_plurality/shared/l10n/tr.dart';
import 'package:prism_plurality/shared/widgets/member_dropdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/fronting_roles/roles_data.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/trackers/widgets/tracker_widgets.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';

/// The member fronting right now, used to attribute new entries.
/// Prefers the Primary fronter when fronting statuses are in use.
String? currentFronterId(WidgetRef ref) {
  try {
    final primary = ref.read(primaryFronterIdProvider);
    if (primary != null) return primary;
  } catch (_) {}
  return ref.read(currentFronterProvider).value?.id;
}

String memberLabel(Member m, {bool preferDisplayName = false}) {
  final e = m.emoji.trim();
  final n = m.effectiveName(preferDisplayName: preferDisplayName);
  return e.isEmpty || e == '❔' ? n : '$e $n';
}

/// Chips to choose which alter something belongs to, or the whole system.
/// Hidden when the system has no members yet.
class TrackerMemberPicker extends ConsumerWidget {
  const TrackerMemberPicker({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.noneLabel,
  });

  final String label;
  final String? value;
  final ValueChanged<String?> onChanged;
  final String? noneLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final members =
        ref.watch(userVisibleMembersProvider).value ?? const <Member>[];
    if (members.isEmpty) return const SizedBox.shrink();
    final fronterId = ref.watch(currentFronterProvider).value?.id;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TrackerLabel(label),
        MemberDropdown.single(
          value: value,
          onChanged: onChanged,
          members: members,
          noneLabel: noneLabel ?? context.l10n.trackerWholeSystem,
          notes: {if (fronterId != null) fronterId: tr(context, 'Fronting now', 'Al frente ahora')},
        ),
      ],
    );
  }
}

/// Horizontal filter chips: everyone, or one member's entries.
class TrackerMemberFilter extends ConsumerWidget {
  const TrackerMemberFilter({
    super.key,
    required this.value,
    required this.onChanged,
    this.onlyIds,
  });

  final String? value;
  final ValueChanged<String?> onChanged;

  /// Limit chips to members who have entries.
  final Set<String>? onlyIds;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final members = [
      for (final m in ref.watch(allMembersProvider).value ?? const <Member>[])
        if (onlyIds == null || onlyIds!.contains(m.id)) m,
    ];
    if (members.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: MemberDropdown.single(
          value: value,
          onChanged: onChanged,
          members: members,
          noneLabel: context.l10n.trackerEveryone,
          compact: true,
        ),
      ),
    );
  }
}

/// Member name for an id, if known.
String? memberNameFor(WidgetRef ref, String? id) {
  if (id == null) return null;
  for (final m in ref.watch(allMembersProvider).value ?? const <Member>[]) {
    if (m.id == id) return memberLabel(m);
  }
  return null;
}
