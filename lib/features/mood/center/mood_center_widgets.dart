import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:intl/intl.dart';

import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/domain/models/mood_entry.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/mood/center/mood_center_data.dart';
import 'package:prism_plurality/features/mood/center/mood_center_stats.dart';
import 'package:prism_plurality/features/mood/data/emotion_library.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/member_avatar.dart';

bool moodEs(BuildContext context) => Localizations.localeOf(context).languageCode == 'es';

/// Icons for the icon display style, one per group.
const moodGroupIcons = <String, IconData>{
  'positive': Icons.wb_sunny_outlined,
  'peaceful': Icons.spa_outlined,
  'neutral': Icons.remove_circle_outline,
  'sad': Icons.water_drop_outlined,
  'angry': Icons.local_fire_department_outlined,
  'anxious': Icons.waves,
  'low': Icons.battery_2_bar,
  'high': Icons.bolt,
  'affection': Icons.favorite_border,
  'disconnected': Icons.cloud_outlined,
  'vulnerable': Icons.bubble_chart_outlined,
  'mixed': Icons.auto_awesome_outlined,
};

/// The colour an emotion is drawn in: a custom mood's own, else its
/// group's.
Color moodColorOf(String raw, List<CustomMood> custom, [MoodSettings settings = const MoodSettings({})]) {
  final key = parseEmotionEntry(raw).$1;
  final c = custom.firstWhereOrNull((m) => m.key == key);
  if (c?.color != null) return Color(c!.color!);
  return settings.groupColor(
    moodGroupOf(
      key,
      customGroups: {
        for (final m in custom)
          if (m.group != null) m.key: m.group!,
      },
    ),
  );
}

/// [moodColorOf] with the current settings.
Color watchMoodColor(WidgetRef ref, String raw) =>
    moodColorOf(raw, ref.watch(customMoodsProvider), ref.watch(moodSettingsProvider));

/// One emotion drawn in the chosen display style.
class MoodGlyph extends ConsumerWidget {
  const MoodGlyph(this.raw, {super.key, this.size = 28, this.display});
  final String raw;
  final double size;
  final MoodDisplay? display;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final custom = ref.watch(customMoodsProvider);
    final settings = ref.watch(moodSettingsProvider);
    final mode = display ?? settings.display;
    final groups = ref.watch(customMoodGroupsProvider);
    final group = moodGroupOf(raw, customGroups: groups);
    final color = moodColorOf(raw, custom, settings);
    switch (mode) {
      case MoodDisplay.emoji:
        return SizedBox.square(
          dimension: size,
          child: Center(
            child: Text(
              moodEmoji(raw, custom: custom),
              style: TextStyle(fontSize: size * 0.78, height: 1),
            ),
          ),
        );
      case MoodDisplay.face:
        return CustomPaint(size: Size.square(size), painter: _FacePainter(color, group.valence));
      case MoodDisplay.icon:
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(color: color.withValues(alpha: 0.18), shape: BoxShape.circle),
          child: Icon(moodGroupIcons[group.key] ?? Icons.circle_outlined, size: size * 0.58, color: color),
        );
      case MoodDisplay.text:
        return Container(
          width: size * 0.42,
          height: size * 0.42,
          margin: EdgeInsets.all(size * 0.29),
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        );
    }
  }
}

/// A simple drawn face: the mouth curves with the group's valence.
class _FacePainter extends CustomPainter {
  _FacePainter(this.color, this.valence);
  final Color color;
  final int valence;

  @override
  void paint(Canvas canvas, Size s) {
    final r = s.width / 2;
    final c = Offset(r, r);
    canvas.drawCircle(c, r, Paint()..color = color.withValues(alpha: 0.9));
    final ink = Paint()
      ..color = const Color(0xFF1B2140)
      ..strokeWidth = math.max(1.5, s.width / 14)
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final eye = Paint()..color = const Color(0xFF1B2140);
    canvas.drawCircle(Offset(r * 0.66, r * 0.8), r * 0.1, eye);
    canvas.drawCircle(Offset(r * 1.34, r * 0.8), r * 0.1, eye);
    final curve = (valence - 3) / 2 * r * 0.32;
    final y = r * 1.32 - curve / 2;
    final path = Path()
      ..moveTo(r * 0.62, y)
      ..quadraticBezierTo(r, y + curve, r * 1.38, y);
    canvas.drawPath(path, ink);
  }

  @override
  bool shouldRepaint(_FacePainter old) => old.color != color || old.valence != valence;
}

/// A rounded section with a quiet title. Used across the Mood Center
/// instead of repeated stat tiles.
class MoodCard extends StatelessWidget {
  const MoodCard({
    super.key,
    this.title,
    this.subtitle,
    this.trailing,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
  });
  final String? title;
  final String? subtitle;
  final Widget? trailing;
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: PrismSurface(
        padding: padding,
        borderRadius: 22,
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title!,
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  ?trailing,
                ],
              ),
              if (subtitle != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    subtitle!,
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ),
              const SizedBox(height: 12),
            ],
            child,
          ],
        ),
      ),
    );
  }
}

/// A 1–10 scale in the chosen style. Tapping the current value clears it.
class MoodScaleInput extends ConsumerWidget {
  const MoodScaleInput({
    super.key,
    required this.label,
    required this.low,
    required this.high,
    required this.value,
    required this.onChanged,
    this.color,
    this.style,
  });
  final String label;
  final String low;
  final String high;
  final int? value;
  final ValueChanged<int?> onChanged;
  final Color? color;
  final ScaleStyle? style;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final s = style ?? ref.watch(moodSettingsProvider).scaleStyle;
    final accent = color ?? theme.colorScheme.primary;
    final muted = theme.colorScheme.onSurfaceVariant;
    void tap(int v) => onChanged(v == value ? null : v);
    final Widget input = switch (s) {
      ScaleStyle.words => Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final v in const [2, 4, 6, 8, 10])
            PrismChip(
              label: scaleWord(v),
              selected: value != null && (value! + 1) ~/ 2 * 2 == v,
              selectedColor: accent,
              onTap: () => tap(v),
            ),
        ],
      ),
      _ => Row(
        children: [
          for (var v = 1; v <= 10; v++)
            Expanded(
              child: Semantics(
                button: true,
                selected: value == v,
                label: '$label $v',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => tap(v),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      height: s == ScaleStyle.dots ? 14 : 32,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: value != null && v <= value!
                            ? accent.withValues(alpha: v == value ? 1 : 0.35 + v * 0.04)
                            : theme.colorScheme.onSurface.withValues(alpha: 0.07),
                        borderRadius: BorderRadius.circular(s == ScaleStyle.dots ? 7 : 10),
                      ),
                      child: s == ScaleStyle.numbers
                          ? Text(
                              '$v',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: value != null && v <= value! ? Colors.white : muted,
                                fontWeight: v == value ? FontWeight.w700 : FontWeight.w500,
                              ),
                            )
                          : null,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
              Text(
                value == null
                    ? (moodEs(context) ? 'Sin marcar' : 'Not set')
                    : (s == ScaleStyle.numbers ? '$value/10' : scaleWord(value!)),
                style: theme.textTheme.labelMedium?.copyWith(color: value == null ? muted : accent),
              ),
            ],
          ),
          const SizedBox(height: 6),
          input,
          if (s != ScaleStyle.words)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Row(
                children: [
                  Text(low, style: theme.textTheme.bodySmall?.copyWith(color: muted)),
                  const Spacer(),
                  Text(high, style: theme.textTheme.bodySmall?.copyWith(color: muted)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Small avatar + name for a headmate id (null = whole system).
class MoodMemberTag extends ConsumerWidget {
  const MoodMemberTag(this.memberId, {super.key, this.size = 18});
  final String? memberId;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final members = ref.watch(allMembersProvider).value ?? const <Member>[];
    final prefer = ref.watch(memberNamePreferDisplayProvider);
    final m = members.firstWhereOrNull((x) => x.id == memberId);
    final name =
        m?.effectiveName(preferDisplayName: prefer) ?? (moodEs(context) ? 'Todo el sistema' : 'Whole system');
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (m != null)
          MemberAvatar(
            avatarImageData: m.avatarImageData,
            memberName: name,
            emoji: m.emoji,
            customColorEnabled: m.customColorEnabled,
            customColorHex: m.customColorHex,
            size: size,
          )
        else
          Icon(Icons.groups_2_outlined, size: size, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            name,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ),
      ],
    );
  }
}

/// A check-in in a list: time, feelings, who, and a lock when private.
class MoodEntryCard extends ConsumerWidget {
  const MoodEntryCard({
    super.key,
    required this.entry,
    this.onTap,
    this.onLongPress,
    this.selected = false,
    this.showDate = false,
  });
  final MoodEntry entry;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool selected;
  final bool showDate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final es = moodEs(context);
    final meta = ref.watch(moodMetaProvider)[entry.id];
    final custom = ref.watch(customMoodsProvider);
    final primary = primaryEmotion(entry, meta);
    final t = entry.recordedAt.toLocal();
    final time = showDate ? DateFormat('EEE d MMM · HH:mm').format(t) : DateFormat('HH:mm').format(t);
    final others = [
      for (final k in entry.emotions)
        if (parseEmotionEntry(k).$1 != primary) emotionLabel(k),
    ];
    final members = entryMembers(entry, meta);
    final attr = meta?.attribution ?? MoodAttribution.individual;
    final accent = primary == null
        ? theme.colorScheme.primary
        : moodColorOf(primary, custom, ref.watch(moodSettingsProvider));
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: PrismSurface(
        onTap: onTap,
        onLongPress: onLongPress,
        tone: selected ? PrismSurfaceTone.accent : PrismSurfaceTone.subtle,
        accentColor: selected ? theme.colorScheme.primary : null,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 4,
              height: 40,
              decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(width: 10),
            if (primary != null) MoodGlyph(primary, size: 32) else const SizedBox(width: 32),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          primary == null ? (es ? 'Registro' : 'Check-in') : emotionLabel(primary),
                          style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (meta?.isPrivate ?? false)
                        Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: Icon(
                            Icons.lock_outline,
                            size: 14,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      const SizedBox(width: 6),
                      Text(
                        time,
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                  if (others.isNotEmpty)
                    Text(
                      others.join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      if (attr == MoodAttribution.collective)
                        _Hint(Icons.diversity_3_outlined, es ? 'Colectivo' : 'Collective')
                      else if (attr == MoodAttribution.unattributed)
                        _Hint(Icons.help_outline, es ? 'Sin atribuir' : 'Unattributed')
                      else
                        Flexible(
                          child: Wrap(
                            spacing: 10,
                            children: [
                              for (final m in members.take(3)) MoodMemberTag(m),
                              if (members.length > 3)
                                Text('+${members.length - 3}', style: theme.textTheme.bodySmall),
                            ],
                          ),
                        ),
                      if (entry.note?.isNotEmpty ?? false) ...[
                        const SizedBox(width: 8),
                        Icon(Icons.notes, size: 14, color: theme.colorScheme.onSurfaceVariant),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: c),
        const SizedBox(width: 4),
        Text(text, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: c)),
      ],
    );
  }
}

/// A row of proportional bars (label, count), quiet and readable.
class MoodBars extends StatelessWidget {
  const MoodBars({super.key, required this.items, this.max = 6});
  final List<(Widget, String, int, Color)> items;
  final int max;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shown = items.take(max).toList();
    if (shown.isEmpty) return const SizedBox.shrink();
    final top = shown.map((e) => e.$3).reduce(math.max);
    return Column(
      children: [
        for (final (lead, label, n, color) in shown)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                SizedBox(width: 26, child: lead),
                const SizedBox(width: 8),
                SizedBox(
                  width: 104,
                  child: Text(label, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, c) => Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        height: 10,
                        width: math.max(6, c.maxWidth * n / top),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text('$n', style: theme.textTheme.labelMedium),
              ],
            ),
          ),
      ],
    );
  }
}

/// Avatar for a headmate id; a group icon for null.
class MoodHeadmateAvatar extends ConsumerWidget {
  const MoodHeadmateAvatar(this.memberId, {super.key, this.size = 40});
  final String? memberId;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final members = ref.watch(allMembersProvider).value ?? const <Member>[];
    final m = members.firstWhereOrNull((x) => x.id == memberId);
    if (m == null) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.14),
          shape: BoxShape.circle,
        ),
        child: Icon(Icons.groups_2_outlined, size: size * 0.55),
      );
    }
    return MemberAvatar(
      avatarImageData: m.avatarImageData,
      memberName: m.effectiveName(preferDisplayName: ref.watch(memberNamePreferDisplayProvider)),
      emoji: m.emoji,
      customColorEnabled: m.customColorEnabled,
      customColorHex: m.customColorHex,
      size: size,
    );
  }
}

/// One plain-language observation about logged moods.
@immutable
class Observation {
  const Observation(this.icon, this.text, {this.color});
  final IconData icon;
  final String text;
  final Color? color;
}

class ObservationRow extends StatelessWidget {
  const ObservationRow(this.o, {super.key});
  final Observation o;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = o.color ?? theme.colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(color: c.withValues(alpha: 0.14), shape: BoxShape.circle),
            child: Icon(o.icon, size: 16, color: c),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(o.text, style: theme.textTheme.bodyMedium),
            ),
          ),
        ],
      ),
    );
  }
}

/// Icons for the common-emotion chips on the Overview.
const quickEmotionIcons = <String, String>{
  'anxious': '⛈️',
  'overwhelmed': '🌀',
  'tired': '💤',
  'calm': '🍃',
  'focused': '🎯',
  'happy': '☀️',
  'sad': '💧',
  'angry': '💢',
  'numb': '➖',
  'excited': '✨',
};

/// A face from the 7-step row: a tinted circle with a coloured ring.
class MoodFace7 extends StatelessWidget {
  const MoodFace7(this.level, {super.key, this.size = 52, this.selected = false});
  final int level;
  final double size;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final l = moodLevel(level);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            l.color.withValues(alpha: selected ? 0.55 : 0.38),
            l.color.withValues(alpha: selected ? 0.30 : 0.16),
          ],
        ),
        border: Border.all(
          color: selected ? Colors.white.withValues(alpha: 0.9) : l.color.withValues(alpha: 0.85),
          width: selected ? 2.5 : 2,
        ),
      ),
      alignment: Alignment.center,
      child: Text(l.emoji, style: TextStyle(fontSize: size * 0.52, height: 1)),
    );
  }
}

/// Very Bad → Amazing, with labels.
class MoodFaceRow extends StatelessWidget {
  const MoodFaceRow({super.key, required this.selected, required this.onTap});
  final int? selected;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final es = moodEs(context);
    return LayoutBuilder(
      builder: (context, c) {
        final size = ((c.maxWidth / 7) - 8).clamp(34.0, 58.0);
        return Row(
          children: [
            for (final l in moodLevels)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: selected == l.value,
                  label: l.label(es),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onTap(l.value),
                    child: Column(
                      children: [
                        MoodFace7(l.value, size: size, selected: selected == l.value),
                        const SizedBox(height: 6),
                        Text(
                          l.label(es),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            fontWeight: selected == l.value ? FontWeight.w700 : FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// A rounded navy panel, as used by the Overview.
class MoodPanel extends StatelessWidget {
  const MoodPanel({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap});
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) =>
      PrismSurface(padding: padding, borderRadius: 22, onTap: onTap, child: child);
}

/// A small outlined pill (range chips, influence tags, links).
class MoodPill extends StatelessWidget {
  const MoodPill({
    super.key,
    required this.label,
    this.leading,
    this.trailing,
    this.selected = false,
    this.onTap,
    this.dense = false,
  });
  final String label;
  final Widget? leading;
  final Widget? trailing;
  final bool selected;
  final VoidCallback? onTap;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = theme.colorScheme.primary;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(40),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: EdgeInsets.symmetric(horizontal: dense ? 10 : 16, vertical: dense ? 6 : 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(40),
            color: selected ? p.withValues(alpha: 0.22) : theme.colorScheme.onSurface.withValues(alpha: 0.04),
            border: Border.all(
              color: selected
                  ? p.withValues(alpha: 0.9)
                  : theme.colorScheme.onSurface.withValues(alpha: 0.16),
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (leading != null) ...[leading!, SizedBox(width: dense ? 5 : 8)],
              Text(
                label,
                style: (dense ? theme.textTheme.labelMedium : theme.textTheme.labelLarge)?.copyWith(
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 8), trailing!],
            ],
          ),
        ),
      ),
    );
  }
}
