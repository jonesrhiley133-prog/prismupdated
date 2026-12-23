import 'package:prism_plurality/shared/theme/look_theme.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/settings/providers/terminology_provider.dart';
import 'package:prism_plurality/shared/l10n/tr.dart';
import 'package:prism_plurality/shared/theme/app_icons.dart';
import 'package:prism_plurality/shared/theme/prism_shapes.dart';
import 'package:prism_plurality/shared/widgets/blur_popup.dart';
import 'package:prism_plurality/shared/widgets/member_avatar.dart';
import 'package:prism_plurality/shared/widgets/prism_button.dart';
import 'package:prism_plurality/shared/widgets/prism_list_row.dart';
import 'package:prism_plurality/shared/widgets/prism_text_field.dart';

/// An extra row at the top of a [MemberDropdown] that isn't a member, such
/// as "Unknown" or "Whole system". Its [id] goes into the selection like a
/// member id. An [exclusive] option clears everything else when chosen, and
/// is cleared when a member is chosen.
class MemberDropdownOption {
  const MemberDropdownOption({required this.id, required this.label, this.icon, this.exclusive = true});
  final String id;
  final String label;
  final IconData? icon;
  final bool exclusive;
}

/// Pick one or several headmates from a dropdown with search, instead of a
/// wall of chips. The closed field shows who's chosen; tapping it opens a
/// compact, scrollable, searchable list anchored to the field.
class MemberDropdown extends ConsumerStatefulWidget {
  /// Several headmates. [noneLabel] is what the field says when nobody is
  /// chosen (for example "Everyone").
  const MemberDropdown.multi({
    super.key,
    required Set<String> selected,
    required ValueChanged<Set<String>> onChanged,
    this.members,
    this.exclude = const {},
    this.label,
    this.hint,
    this.noneLabel,
    this.options = const [],
    this.notes = const {},
    this.compact = false,
    this.emptyText,
    this.enabled = true,
  }) : multi = true,
       _selected = selected,
       _onMulti = onChanged,
       _onSingle = null;

  /// One headmate. With [noneLabel], a first row chooses nobody (null).
  MemberDropdown.single({
    super.key,
    required String? value,
    required ValueChanged<String?> onChanged,
    this.members,
    this.exclude = const {},
    this.label,
    this.hint,
    this.noneLabel,
    this.options = const [],
    this.notes = const {},
    this.compact = false,
    this.emptyText,
    this.enabled = true,
  }) : multi = false,
       _selected = {?value},
       _onMulti = null,
       _onSingle = onChanged;

  final bool multi;
  final Set<String> _selected;
  final ValueChanged<Set<String>>? _onMulti;
  final ValueChanged<String?>? _onSingle;

  /// Who can be chosen. Defaults to every visible, active headmate.
  final List<Member>? members;
  final Set<String> exclude;

  /// Small caption above the field.
  final String? label;

  /// Field text when nothing is chosen and there's no [noneLabel].
  final String? hint;
  final String? noneLabel;
  final List<MemberDropdownOption> options;

  /// A short note under a member's name in the list, by id (for example
  /// "Fronting now").
  final Map<String, String> notes;

  /// A small pill-shaped field for filter bars.
  final bool compact;

  /// Shown instead of the field when there's nobody to choose.
  final String? emptyText;
  final bool enabled;

  @override
  ConsumerState<MemberDropdown> createState() => _MemberDropdownState();
}

class _MemberDropdownState extends ConsumerState<MemberDropdown> {
  final _popup = GlobalKey<BlurPopupAnchorState>();

  List<Member> _members(bool prefer) {
    final src = widget.members ?? [for (final m in ref.watch(userVisibleMembersProvider).value ?? const <Member>[]) if (m.isActive) m];
    final list = [for (final m in src) if (!widget.exclude.contains(m.id)) m];
    if (widget.members == null) {
      list.sort((a, b) => a.effectiveName(preferDisplayName: prefer).toLowerCase().compareTo(b.effectiveName(preferDisplayName: prefer).toLowerCase()));
    }
    return list;
  }

  void _emit(Set<String> next) {
    if (widget.multi) {
      widget._onMulti!(next);
    } else {
      widget._onSingle!(next.isEmpty ? null : next.first);
    }
  }

  @override
  Widget build(BuildContext context) {
    final prefer = ref.watch(memberNamePreferDisplayProvider);
    final terms = watchTerminology(context, ref);
    final members = _members(prefer);
    final theme = Theme.of(context);
    if (members.isEmpty && widget.options.isEmpty) {
      return Text(
        widget.emptyText ?? tr(context, 'No ${terms.plural.toLowerCase()} to choose yet.', 'Aún no hay ${terms.plural.toLowerCase()} para elegir.'),
        style: theme.textTheme.bodySmall,
      );
    }
    final hint = widget.hint ?? (widget.multi ? tr(context, 'Choose ${terms.plural.toLowerCase()}', 'Elegir ${terms.plural.toLowerCase()}') : tr(context, 'Choose a ${terms.singular.toLowerCase()}', 'Elegir ${terms.singular.toLowerCase()}'));
    final field = _Field(
      members: members,
      options: widget.options,
      selected: widget._selected,
      prefer: prefer,
      placeholder: widget.noneLabel ?? hint,
      placeholderIsValue: widget.noneLabel != null,
      compact: widget.compact,
      enabled: widget.enabled,
      semanticLabel: widget.label ?? hint,
      onTap: widget.enabled ? () => _popup.currentState?.show() : null,
    );
    final rows = members.length + widget.options.length + (!widget.multi && widget.noneLabel != null ? 1 : 0);
    final search = members.length > 7;
    final height = math.min(380.0, (search ? 60.0 : 0) + rows * 52.0 + (widget.multi ? 60 : 0) + 8);
    return LayoutBuilder(
      builder: (context, c) {
        final width = math.max(260.0, c.hasBoundedWidth && c.maxWidth.isFinite ? c.maxWidth : 300.0);
        final anchor = BlurPopupAnchor(
          key: _popup,
          trigger: BlurPopupTrigger.manual,
          width: math.min(width, 420),
          maxHeight: height + 8,
          itemCount: 1,
          semanticLabel: widget.label ?? hint,
          itemBuilder: (context, _, close) => _Menu(
            height: height,
            members: members,
            options: widget.options,
            initial: widget._selected,
            multi: widget.multi,
            noneLabel: widget.multi ? null : widget.noneLabel,
            notes: widget.notes,
            prefer: prefer,
            search: search,
            onChanged: _emit,
            close: close,
          ),
          child: field,
        );
        if (widget.label == null) return anchor;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ExcludeSemantics(child: Text(widget.label!, style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant))),
            const SizedBox(height: 6),
            anchor,
          ],
        );
      },
    );
  }
}

Widget _avatar(Member m, bool prefer, double size) => MemberAvatar(
  memberId: m.id,
  avatarImageData: m.avatarImageData,
  memberName: m.effectiveName(preferDisplayName: prefer),
  emoji: m.emoji,
  customColorEnabled: m.customColorEnabled,
  customColorHex: m.customColorHex,
  size: size,
  deferAvatarLookup: true,
);

class _Field extends StatelessWidget {
  const _Field({
    required this.members,
    required this.options,
    required this.selected,
    required this.prefer,
    required this.placeholder,
    required this.placeholderIsValue,
    required this.compact,
    required this.enabled,
    required this.semanticLabel,
    required this.onTap,
  });

  final List<Member> members;
  final List<MemberDropdownOption> options;
  final Set<String> selected;
  final bool prefer;
  final String placeholder;
  final bool placeholderIsValue;
  final bool compact;
  final bool enabled;
  final String semanticLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final chosen = [for (final m in members) if (selected.contains(m.id)) m];
    final chosenOptions = [for (final o in options) if (selected.contains(o.id)) o];
    final names = [for (final o in chosenOptions) o.label, for (final m in chosen) m.effectiveName(preferDisplayName: prefer)];
    final empty = names.isEmpty;
    final text = empty
        ? placeholder
        : names.length <= 3
        ? names.join(', ')
        : '${names.take(2).join(', ')} +${names.length - 2}';
    final textStyle = (compact ? theme.textTheme.bodyMedium : theme.textTheme.bodyLarge)?.copyWith(
      color: !enabled
          ? theme.disabledColor
          : empty && !placeholderIsValue
          ? cs.onSurfaceVariant.withValues(alpha: 0.75)
          : cs.onSurface,
      fontWeight: compact && !empty ? FontWeight.w600 : null,
    );
    final avatarSize = compact ? 20.0 : 26.0;
    final shown = chosen.take(3).toList();
    final leading = shown.isEmpty
        ? (chosenOptions.isNotEmpty && chosenOptions.first.icon != null
              ? Icon(chosenOptions.first.icon, size: avatarSize * 0.8, color: cs.onSurfaceVariant)
              : Icon(AppIcons.peopleOutline, size: avatarSize * 0.8, color: cs.onSurfaceVariant))
        : SizedBox(
            width: avatarSize + (shown.length - 1) * avatarSize * 0.55,
            height: avatarSize,
            child: Stack(
              children: [
                for (var i = 0; i < shown.length; i++) Positioned(left: i * avatarSize * 0.55, child: _avatar(shown[i], prefer, avatarSize)),
              ],
            ),
          );
    final row = Row(
      mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
      children: [
        leading,
        SizedBox(width: compact ? 6 : 10),
        Flexible(
          fit: compact ? FlexFit.loose : FlexFit.tight,
          child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: textStyle),
        ),
        const SizedBox(width: 6),
        Icon(AppIcons.expandMore, size: compact ? 16 : 18, color: enabled ? cs.onSurfaceVariant : theme.disabledColor),
      ],
    );
    final inputTheme = theme.inputDecorationTheme;
    final border = inputTheme.border;
    final radius = border is OutlineInputBorder ? border.borderRadius : prismCorners(context, 999);
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: '$semanticLabel: $text',
      child: ExcludeSemantics(
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            child: compact
                ? Ink(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: inputTheme.fillColor ?? lookFillOf(context, cs.surfaceContainerHighest.withValues(alpha: 0.6), element: 'input'),
                      borderRadius: radius,
                      border: Border.all(color: empty ? cs.outline.withValues(alpha: 0.28) : cs.primary.withValues(alpha: 0.5)),
                    ),
                    child: row,
                  )
                : InputDecorator(
                    isEmpty: false,
                    decoration: InputDecoration(enabled: enabled, contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12)),
                    child: row,
                  ),
          ),
        ),
      ),
    );
  }
}

class _Menu extends StatefulWidget {
  const _Menu({
    required this.height,
    required this.members,
    required this.options,
    required this.initial,
    required this.multi,
    required this.noneLabel,
    required this.notes,
    required this.prefer,
    required this.search,
    required this.onChanged,
    required this.close,
  });

  final double height;
  final List<Member> members;
  final List<MemberDropdownOption> options;
  final Set<String> initial;
  final bool multi;
  final String? noneLabel;
  final Map<String, String> notes;
  final bool prefer;
  final bool search;
  final ValueChanged<Set<String>> onChanged;
  final VoidCallback close;

  @override
  State<_Menu> createState() => _MenuState();
}

class _MenuState extends State<_Menu> {
  late Set<String> _sel = {...widget.initial};
  String _q = '';

  void _tap(String id, {bool exclusive = false}) {
    if (!widget.multi) {
      widget.close();
      widget.onChanged({id});
      return;
    }
    final exclusiveIds = {for (final o in widget.options) if (o.exclusive) o.id};
    final next = {..._sel};
    if (next.contains(id)) {
      next.remove(id);
    } else {
      if (exclusive) next.clear();
      next.removeAll(exclusiveIds);
      next.add(id);
    }
    setState(() => _sel = next);
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final q = _q.trim().toLowerCase();
    bool hit(Member m) =>
        q.isEmpty || m.effectiveName(preferDisplayName: widget.prefer).toLowerCase().contains(q) || m.name.toLowerCase().contains(q) || (m.pronouns ?? '').toLowerCase().contains(q);
    final shown = [for (final m in widget.members) if (hit(m)) m];
    final options = q.isEmpty ? widget.options : [for (final o in widget.options) if (o.label.toLowerCase().contains(q)) o];

    Widget check(bool on) => widget.multi
        ? Icon(on ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded, size: 20, color: on ? cs.primary : cs.onSurfaceVariant)
        : (on ? Icon(AppIcons.check, size: 18, color: cs.primary) : const SizedBox(width: 18));

    Widget row({required Widget leading, required String title, String? subtitle, required bool on, required VoidCallback onTap}) => PrismListRow(
      dense: true,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      leading: leading,
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: on ? TextStyle(color: cs.primary, fontWeight: FontWeight.w600) : null),
      subtitle: subtitle == null || subtitle.isEmpty ? null : Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: check(on),
      selected: on,
      onTap: onTap,
    );

    return SizedBox(
      height: widget.height,
      child: Column(
        children: [
          if (widget.search)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 4),
              child: PrismTextField(
                hintText: tr(context, 'Search', 'Buscar'),
                prefixIcon: Icon(AppIcons.search, size: 18),
                isDense: true,
                textInputAction: TextInputAction.search,
                onChanged: (v) => setState(() => _q = v),
              ),
            ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                if (widget.noneLabel != null && q.isEmpty)
                  row(
                    leading: Icon(AppIcons.peopleOutline, size: 22, color: cs.onSurfaceVariant),
                    title: widget.noneLabel!,
                    on: _sel.isEmpty,
                    onTap: () {
                      widget.close();
                      widget.onChanged(const {});
                    },
                  ),
                for (final o in options)
                  row(
                    leading: Icon(o.icon ?? Icons.help_outline_rounded, size: 22, color: cs.onSurfaceVariant),
                    title: o.label,
                    on: _sel.contains(o.id),
                    onTap: () => _tap(o.id, exclusive: o.exclusive),
                  ),
                for (final m in shown)
                  row(
                    leading: _avatar(m, widget.prefer, 30),
                    title: m.effectiveName(preferDisplayName: widget.prefer),
                    subtitle: widget.notes[m.id] ?? m.pronouns,
                    on: _sel.contains(m.id),
                    onTap: () => _tap(m.id),
                  ),
                if (shown.isEmpty && options.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(tr(context, 'No matches', 'Sin resultados'), textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
                  ),
              ],
            ),
          ),
          if (widget.multi)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
              child: Row(
                children: [
                  Text(
                    _sel.isEmpty ? tr(context, 'None chosen', 'Ninguno') : tr(context, '${_sel.length} chosen', '${_sel.length} elegidos'),
                    style: theme.textTheme.labelMedium?.copyWith(color: cs.onSurfaceVariant),
                  ),
                  const Spacer(),
                  if (_sel.isNotEmpty)
                    PrismButton(
                      label: tr(context, 'Clear', 'Borrar'),
                      onPressed: () {
                        setState(() => _sel = {});
                        widget.onChanged(const {});
                      },
                    ),
                  const SizedBox(width: 6),
                  PrismButton(label: tr(context, 'Done', 'Listo'), tone: PrismButtonTone.filled, onPressed: widget.close),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
