import 'package:intl/intl.dart';

import 'package:prism_plurality/features/school/hub/school_model.dart';
import 'package:prism_plurality/features/school/utils/school.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Colour of a class or activity record.
Color recordColor(TrackerRecord? r) => Color(
  r?.integer(SchoolField.color) ?? r?.integer('color') ?? trackerPalette.first,
);

String fmtTime(BuildContext c, DateTime t) =>
    DateFormat.jm(c.dateLocale).format(t);

String fmtDay(BuildContext c, DateTime t) =>
    DateFormat.MMMEd(c.dateLocale).format(t);

String fmtDayTime(BuildContext c, DateTime t) =>
    DateFormat.MMMEd(c.dateLocale).add_jm().format(t);

String typeEmoji(String? t) => schoolAssignmentTypes
    .firstWhere((x) => x.$1 == t, orElse: () => schoolAssignmentTypes.last)
    .$2;

String typeLabel(BuildContext c, String? t) {
  final x = schoolAssignmentTypes.where((x) => x.$1 == t).firstOrNull;
  if (x != null) return tr(c, x.$3, x.$4);
  return t ?? tr(c, 'Other', 'Otro');
}

/// A rounded square with the record's icon, emoji or picture.
class SchoolGlyph extends StatelessWidget {
  const SchoolGlyph({
    super.key,
    this.emoji,
    this.image,
    this.icon,
    required this.color,
    this.size = 44,
  });
  final String? emoji;
  final String? image;
  final IconData? icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * 0.3);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: radius,
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: image != null
          ? PrismMediaView(id: image!, width: size, height: size)
          : emoji != null && emoji!.isNotEmpty
          ? Text(emoji!, style: TextStyle(fontSize: size * 0.48))
          : Icon(icon ?? AppIcons.navSchool, size: size * 0.5, color: color),
    );
  }
}

/// Section title row with an optional trailing action.
class SchoolHeader extends StatelessWidget {
  const SchoolHeader(
    this.title, {
    super.key,
    this.icon,
    this.action,
    this.onAction,
    this.trailing,
  });
  final String title;
  final IconData? icon;
  final String? action;
  final VoidCallback? onAction;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 20, color: theme.colorScheme.primary),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          ?trailing,
          if (action != null && onAction != null)
            PrismButton(
              label: action!,
              tone: PrismButtonTone.subtle,
              density: PrismControlDensity.compact,
              onPressed: onAction!,
            ),
        ],
      ),
    );
  }
}

/// A rounded panel used for the home sections.
class SchoolPanel extends StatelessWidget {
  const SchoolPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.accent,
  });
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color? accent;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: PrismSurface(
      padding: padding,
      onTap: onTap,
      accentColor: accent,
      child: child,
    ),
  );
}

/// One tab of [SchoolTabBar].
class SchoolTabDef<T> {
  const SchoolTabDef(this.value, this.icon, this.label);
  final T value;
  final IconData icon;
  final String label;
}

/// Icon-and-label tabs in a rounded rail that scrolls sideways on phones.
class SchoolTabBar<T> extends StatelessWidget {
  const SchoolTabBar({
    super.key,
    required this.tabs,
    required this.selected,
    required this.onChanged,
  });
  final List<SchoolTabDef<T>> tabs;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: lookFillOf(context, cs.surfaceContainerHighest.withValues(alpha: 0.45)),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.5)),
      ),
      padding: const EdgeInsets.all(4),
      child: LayoutBuilder(
        builder: (context, box) {
          const minW = 74.0;
          final fits = box.maxWidth / tabs.length >= minW;
          final w = fits ? box.maxWidth / tabs.length : minW;
          final row = Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final t in tabs)
                SizedBox(
                  width: w,
                  child: Semantics(
                    selected: t.value == selected,
                    button: true,
                    label: t.label,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => onChanged(t.value),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: t.value == selected
                              ? cs.primary.withValues(alpha: 0.22)
                              : null,
                          borderRadius: BorderRadius.circular(18),
                          border: t.value == selected
                              ? Border.all(
                                  color: cs.primary.withValues(alpha: 0.55),
                                )
                              : null,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              t.icon,
                              size: 22,
                              color: t.value == selected
                                  ? cs.onSurface
                                  : cs.onSurfaceVariant,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              t.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontWeight: t.value == selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
          return fits
              ? row
              : SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: row,
                );
        },
      ),
    );
  }
}

/// A square action tile (icon over a label).
class SchoolActionTile extends StatelessWidget {
  const SchoolActionTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.width = 104,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final double width;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: width,
      child: PrismSurface(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        onTap: onTap,
        semanticLabel: label,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 26, color: theme.colorScheme.onSurface),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelMedium,
            ),
          ],
        ),
      ),
    );
  }
}

/// Small pill with text.
class SchoolPill extends StatelessWidget {
  const SchoolPill(this.text, {super.key, this.color});
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = color ?? theme.colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: c.withValues(alpha: 0.45)),
      ),
      child: Text(
        text,
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onSurface,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// A thin rounded progress bar.
class SchoolBar extends StatelessWidget {
  const SchoolBar({
    super.key,
    required this.value,
    this.color,
    this.height = 8,
  });
  final double value;
  final Color? color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: LinearProgressIndicator(
        value: value.clamp(0, 1).toDouble(),
        minHeight: height,
        color: color ?? cs.primary,
        backgroundColor: cs.onSurface.withValues(alpha: 0.08),
      ),
    );
  }
}

/// Weekday dots: filled for days the record meets.
class WeekdayDots extends StatelessWidget {
  const WeekdayDots({super.key, required this.days, required this.color});
  final Set<int> days;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        for (var d = 1; d <= 5; d++)
          Expanded(
            child: Column(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: days.contains(d)
                        ? color
                        : theme.colorScheme.onSurface.withValues(alpha: 0.12),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  DateFormat.E(context.dateLocale).format(DateTime(2024, 1, d)),
                  style: theme.textTheme.labelSmall,
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Small labelled empty message.
class SchoolEmpty extends StatelessWidget {
  const SchoolEmpty(this.text, {super.key, this.action, this.onAction});
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        children: [
          Text(
            text,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (action != null && onAction != null) ...[
            const SizedBox(height: 8),
            PrismButton(
              label: action!,
              icon: AppIcons.add,
              density: PrismControlDensity.compact,
              onPressed: onAction!,
            ),
          ],
        ],
      ),
    );
  }
}

/// Two widgets side by side on wide screens, stacked on phones.
class SchoolPair extends StatelessWidget {
  const SchoolPair({super.key, required this.left, this.right});
  final Widget left;
  final Widget? right;

  @override
  Widget build(BuildContext context) {
    if (right == null) return left;
    return LayoutBuilder(
      builder: (context, box) => box.maxWidth < 640
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [left, right!],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: left),
                const SizedBox(width: 12),
                Expanded(child: right!),
              ],
            ),
    );
  }
}

/// Asks for a line (or a few lines) of text. Null when dismissed.
Future<String?> askText(
  BuildContext context, {
  required String title,
  String initial = '',
  String? label,
  int maxLines = 1,
  TextInputType? keyboard,
}) async {
  final c = TextEditingController(text: initial);
  String? out;
  await PrismSheet.show(
    context: context,
    title: title,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PrismTextField(
            controller: c,
            autofocus: true,
            labelText: label,
            maxLines: maxLines,
            minLines: 1,
            keyboardType: keyboard,
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: PrismButton(
              label: tr(ctx, 'Save', 'Guardar'),
              tone: PrismButtonTone.filled,
              onPressed: () {
                out = c.text.trim();
                Navigator.of(ctx).pop();
              },
            ),
          ),
        ],
      ),
    ),
  );
  return out;
}

Future<bool> confirmSchool(
  BuildContext context,
  String title, {
  String? message,
  String? confirm,
}) => PrismDialog.confirm(
  context: context,
  title: title,
  message: message,
  confirmLabel: confirm ?? tr(context, 'Delete', 'Eliminar'),
  cancelLabel: tr(context, 'Cancel', 'Cancelar'),
  destructive: true,
);

/// Minutes after midnight → localised time.
String minuteLabel(BuildContext c, int m) =>
    fmtTime(c, DateTime(2000, 1, 1, m ~/ 60, m % 60));

/// Picks a time of day as minutes after midnight.
Future<int?> pickMinute(BuildContext context, int initial) async {
  final t = await showPrismTimePicker(
    context: context,
    initialTime: TimeOfDay(hour: initial ~/ 60, minute: initial % 60),
  );
  return t == null ? null : t.hour * 60 + t.minute;
}

Future<DateTime?> pickDay(
  BuildContext context, {
  DateTime? initial,
  DateTime? first,
  DateTime? last,
}) => showPrismDatePicker(
  context: context,
  initialDate: initial ?? DateTime.now(),
  firstDate: first ?? DateTime(2000),
  lastDate: last ?? DateTime(2100),
);

/// A number without a trailing ".0".
String fmtNumber(num v) =>
    v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);
