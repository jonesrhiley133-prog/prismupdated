// Shared Nourish visuals: section headings, money, ratings, info-source
// badges, member chips, date strip and small pickers.
import 'package:intl/intl.dart';

import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/finance/providers/finance_providers.dart';
import 'package:prism_plurality/features/finance/utils/finance.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_catalog.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_data.dart';
import 'package:prism_plurality/features/nutrition/nutrition_data.dart' show nutritionActionsProvider;
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/member_avatar.dart';

/// Saves Nourish settings (creates the record the first time).
Future<void> nrSaveSettings(WidgetRef ref, Map<String, Object?> changes) =>
    ref.read(nutritionActionsProvider).updateSettings(changes);

/// Formats cents with the currency chosen in Finances.
String nrMoney(WidgetRef ref, int cents) => ref.read(financeMoneyFormatterProvider)(cents);

/// Parses a typed price into cents (null when empty or not a number).
int? nrParseMoney(String s) => s.trim().isEmpty ? null : parseMoneyCents(s);

/// Cents as editable text ("12.49").
String nrCentsText(int? c) => c == null ? '' : (c / 100).toStringAsFixed(2);

final nrMembersByIdProvider = Provider<Map<String, Member>>(
  (ref) => {for (final m in ref.watch(allMembersProvider).value ?? const <Member>[]) m.id: m},
);

String nrMemberName(Map<String, Member> m, String? id) {
  if (id == null) return '';
  final x = m[id];
  return x == null ? '' : memberLabel(x);
}

String nrTime(BuildContext c, DateTime d) => DateFormat.jm(c.dateLocale).format(d);
String nrDate(BuildContext c, DateTime d) => DateFormat.yMMMEd(c.dateLocale).format(d);
String nrShortDate(BuildContext c, DateTime d) => DateFormat.MMMd(c.dateLocale).format(d);

/// A plain section heading with an optional trailing action.
class NrHeading extends StatelessWidget {
  const NrHeading(this.title, {super.key, this.action, this.onAction, this.icon});
  final String title;
  final String? action;
  final VoidCallback? onAction;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 14, 0, 6),
      child: Row(
        children: [
          if (icon != null) ...[Icon(icon, size: 18, color: t.colorScheme.primary), const SizedBox(width: 8)],
          Expanded(
            child: Text(
              title,
              style: t.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (action != null && onAction != null)
            PrismButton(label: action!, onPressed: onAction!, density: PrismControlDensity.compact),
        ],
      ),
    );
  }
}

/// Quiet empty message inside a section.
class NrEmpty extends StatelessWidget {
  const NrEmpty(this.text, {super.key, this.icon, this.action, this.onAction});
  final String text;
  final IconData? icon;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
      child: Column(
        children: [
          if (icon != null) Icon(icon, color: t.colorScheme.onSurfaceVariant, size: 28),
          const SizedBox(height: 6),
          Text(
            text,
            textAlign: TextAlign.center,
            style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant),
          ),
          if (action != null && onAction != null) ...[
            const SizedBox(height: 8),
            PrismButton(label: action!, onPressed: onAction!, density: PrismControlDensity.compact),
          ],
        ],
      ),
    );
  }
}

/// Where a piece of restaurant information came from.
class NrSourceBadge extends StatelessWidget {
  const NrSourceBadge({super.key, required this.source, this.stale = false});
  final String source;
  final bool stale;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final (label, color) = stale
        ? (nrL(context, 'Possibly outdated', 'Posiblemente desactualizado'), cs.error)
        : switch (source) {
            NrInfoSource.official => (nrL(context, 'Official', 'Oficial'), cs.primary),
            NrInfoSource.estimated => (nrL(context, 'Estimated', 'Estimado'), cs.tertiary),
            _ => (nrL(context, 'Entered by you', 'Ingresado por ti'), cs.secondary),
          };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(PrismShapes.of(context).radius(8)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// 1–5 dots, tappable when [onChanged] is given. Tapping the current value
/// clears it.
class NrDots extends StatelessWidget {
  const NrDots({super.key, required this.value, this.onChanged, this.size = 22, this.labels});
  final int? value;
  final ValueChanged<int?>? onChanged;
  final double size;
  final List<String>? labels;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          Semantics(
            button: onChanged != null,
            selected: value == i,
            label: labels != null && labels!.length == 5 ? labels![i - 1] : '$i / 5',
            child: InkResponse(
              onTap: onChanged == null ? null : () => onChanged!(value == i ? null : i),
              radius: size,
              child: Padding(
                padding: EdgeInsets.all(onChanged == null ? 1 : 5),
                child: Container(
                  width: size * 0.62,
                  height: size * 0.62,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: value != null && i <= value! ? cs.primary : cs.surfaceContainerHighest,
                    border: Border.all(color: cs.primary.withValues(alpha: 0.4)),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Headmates a record belongs to, as small avatars.
class NrMemberStack extends ConsumerWidget {
  const NrMemberStack({super.key, required this.ids, this.size = 20});
  final Iterable<String> ids;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = ref.watch(nrMembersByIdProvider);
    final list = [for (final id in ids) ?m[id]];
    if (list.isEmpty) return const SizedBox.shrink();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final x in list.take(3))
          Padding(
            padding: const EdgeInsets.only(left: 2),
            child: MemberAvatar(
              avatarImageData: x.avatarImageData,
              memberName: x.name,
              emoji: x.emoji,
              customColorEnabled: x.customColorEnabled,
              customColorHex: x.customColorHex,
              size: size,
            ),
          ),
        if (list.length > 3)
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text('+${list.length - 3}', style: Theme.of(context).textTheme.labelSmall),
          ),
      ],
    );
  }
}

/// Chooses the headmates a log belongs to: one main headmate plus anyone
/// who shared it. One record either way.
class NrWhoPicker extends ConsumerWidget {
  const NrWhoPicker({
    super.key,
    required this.member,
    required this.shared,
    required this.onMember,
    required this.onShared,
  });
  final String? member;
  final Set<String> shared;
  final ValueChanged<String?> onMember;
  final ValueChanged<Set<String>> onShared;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final members = ref.watch(activeMembersProvider).value ?? const <Member>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TrackerMemberPicker(
          label: nrL(context, 'Headmate', 'Integrante'),
          value: member,
          noneLabel: nrL(context, 'Nobody in particular', 'Nadie en particular'),
          onChanged: onMember,
        ),
        if (members.length > 1) ...[
          TrackerLabel(nrL(context, 'Also shared with', 'También compartido con')),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final m in members)
                if (m.id != member)
                  PrismChip(
                    label: memberLabel(m),
                    selected: shared.contains(m.id),
                    onTap: () => onShared(
                      shared.contains(m.id) ? ({...shared}..remove(m.id)) : {...shared, m.id},
                    ),
                  ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Horizontal week strip around [selected]; arrows move a week.
class NrDateStrip extends StatelessWidget {
  const NrDateStrip({super.key, required this.selected, required this.onChanged, this.marks = const {}});
  final DateTime selected;
  final ValueChanged<DateTime> onChanged;

  /// Days with something logged.
  final Set<DateTime> marks;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final cs = t.colorScheme;
    final today = nrDay(DateTime.now());
    final start = nrDay(selected).subtract(Duration(days: selected.weekday - 1));
    final fmt = DateFormat.E(context.dateLocale);
    return Row(
      children: [
        PrismIconButton(
          icon: Icons.chevron_left,
          size: 34,
          tooltip: nrL(context, 'Previous week', 'Semana anterior'),
          onPressed: () => onChanged(selected.subtract(const Duration(days: 7))),
        ),
        Expanded(
          child: Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Builder(
                    builder: (context) {
                      final d = start.add(Duration(days: i));
                      final sel = d == nrDay(selected);
                      final future = d.isAfter(today);
                      return Semantics(
                        button: true,
                        selected: sel,
                        label: nrDate(context, d),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(PrismShapes.of(context).radius(12)),
                          onTap: () => onChanged(d),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            margin: const EdgeInsets.symmetric(horizontal: 2),
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            decoration: BoxDecoration(
                              color: sel ? cs.primary : Colors.transparent,
                              borderRadius: BorderRadius.circular(PrismShapes.of(context).radius(12)),
                              border: d == today && !sel ? Border.all(color: cs.primary) : null,
                            ),
                            child: Column(
                              children: [
                                Text(
                                  fmt.format(d),
                                  maxLines: 1,
                                  overflow: TextOverflow.clip,
                                  style: t.textTheme.labelSmall?.copyWith(
                                    color: sel ? cs.onPrimary : cs.onSurfaceVariant,
                                  ),
                                ),
                                Text(
                                  '${d.day}',
                                  style: t.textTheme.titleSmall?.copyWith(
                                    color: sel
                                        ? cs.onPrimary
                                        : future
                                        ? cs.onSurfaceVariant
                                        : cs.onSurface,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Container(
                                  width: 4,
                                  height: 4,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: marks.contains(d)
                                        ? (sel ? cs.onPrimary : cs.primary)
                                        : Colors.transparent,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
        PrismIconButton(
          icon: Icons.chevron_right,
          size: 34,
          tooltip: nrL(context, 'Next week', 'Semana siguiente'),
          onPressed: () => onChanged(selected.add(const Duration(days: 7))),
        ),
      ],
    );
  }
}

/// A square photo thumbnail or a tinted icon tile.
class NrThumb extends StatelessWidget {
  const NrThumb({super.key, this.media, required this.icon, this.size = 44, this.color});
  final String? media;
  final IconData icon;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final r = BorderRadius.circular(PrismShapes.of(context).radius(12));
    if (media != null) {
      return ClipRRect(
        borderRadius: r,
        child: PrismMediaView(id: media!, width: size, height: size),
      );
    }
    final c = color ?? cs.primary;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: c.withValues(alpha: 0.14), borderRadius: r),
      child: Icon(icon, color: c, size: size * 0.5),
    );
  }
}

IconData nrGroupIcon(String group) => nrFoodGroups[group]?.$3 ?? Icons.restaurant_outlined;
String nrGroupName(BuildContext c, String group) {
  final g = nrFoodGroups[group];
  return g == null ? group : nrL(c, g.$1, g.$2);
}

IconData nrDrinkIcon(String group) => nrDrinkGroups[group]?.$3 ?? Icons.local_drink_outlined;
String nrDrinkGroupName(BuildContext c, String group) {
  final g = nrDrinkGroups[group];
  return g == null ? group : nrL(c, g.$1, g.$2);
}

IconData nrRestaurantIcon(String kind) => nrRestaurantKinds[kind]?.$3 ?? Icons.storefront_outlined;
String nrRestaurantKindName(BuildContext c, String kind) {
  final g = nrRestaurantKinds[kind];
  return g == null ? kind : nrL(c, g.$1, g.$2);
}

/// Tag-style multi-select from a (key, en, es) list.
class NrTagPicker extends StatelessWidget {
  const NrTagPicker({super.key, required this.options, required this.selected, required this.onChanged});
  final List<(String, String, String)> options;
  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final o in options)
        PrismChip(
          label: nrL(context, o.$2, o.$3),
          selected: selected.contains(o.$1),
          onTap: () => onChanged(selected.contains(o.$1) ? ({...selected}..remove(o.$1)) : {...selected, o.$1}),
        ),
    ],
  );
}

/// Single choice from (key, en, es); tapping the selected one clears it.
class NrChoice extends StatelessWidget {
  const NrChoice({super.key, required this.options, required this.value, required this.onChanged});
  final List<(String, String, String)> options;
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final o in options)
        PrismChip(
          label: nrL(context, o.$2, o.$3),
          selected: value == o.$1,
          onTap: () => onChanged(value == o.$1 ? null : o.$1),
        ),
    ],
  );
}

/// A reorderable list of (key, label) with show/hide switches. Returns the
/// new order and hidden set through [onChanged].
class NrOrderEditor extends StatefulWidget {
  const NrOrderEditor({
    super.key,
    required this.items,
    required this.order,
    required this.hidden,
    required this.onChanged,
    this.locked = const {},
  });
  final Map<String, String> items;
  final List<String> order;
  final Set<String> hidden;
  final Set<String> locked;
  final void Function(List<String> order, Set<String> hidden) onChanged;

  @override
  State<NrOrderEditor> createState() => _NrOrderEditorState();
}

class _NrOrderEditorState extends State<NrOrderEditor> {
  late final List<String> _order = [...widget.order];
  late Set<String> _hidden = {...widget.hidden};

  @override
  Widget build(BuildContext context) => ReorderableListView(
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    buildDefaultDragHandles: false,
    onReorderItem: (a, b) {
      setState(() => _order.insert(b, _order.removeAt(a)));
      widget.onChanged(_order, _hidden);
    },
    children: [
      for (final (i, k) in _order.indexed)
        PrismListRow(
          key: ValueKey(k),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          leading: ReorderableDragStartListener(index: i, child: const Icon(Icons.drag_indicator)),
          title: Text(widget.items[k] ?? k),
          trailing: widget.locked.contains(k)
              ? null
              : Switch(
                  value: !_hidden.contains(k),
                  onChanged: (v) {
                    setState(() => _hidden = v ? ({..._hidden}..remove(k)) : {..._hidden, k});
                    widget.onChanged(_order, _hidden);
                  },
                ),
        ),
    ],
  );
}

/// Asks a yes/no question with custom labels; null when dismissed.
Future<bool?> nrAsk(
  BuildContext context, {
  required String title,
  String? message,
  required String yes,
  required String no,
  bool destructive = false,
}) => PrismDialog.show<bool>(
  context: context,
  title: title,
  message: message,
  builder: (ctx) => const SizedBox.shrink(),
  actions: [
    _DialogAction(label: no, value: false),
    _DialogAction(label: yes, value: true, destructive: destructive),
  ],
);

class _DialogAction extends StatelessWidget {
  const _DialogAction({required this.label, required this.value, this.destructive = false});
  final String label;
  final bool value;
  final bool destructive;

  @override
  Widget build(BuildContext context) => PrismButton(
    label: label,
    tone: value ? (destructive ? PrismButtonTone.destructive : PrismButtonTone.filled) : PrismButtonTone.subtle,
    onPressed: () => Navigator.of(context).pop(value),
  );
}
