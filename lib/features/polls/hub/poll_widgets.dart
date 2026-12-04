import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/domain/models/poll_option.dart';
import 'package:prism_plurality/features/polls/hub/poll_data.dart';
import 'package:prism_plurality/features/polls/hub/poll_model.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/member_avatar.dart';

/// Parses `#RRGGBB` / `#AARRGGBB`.
Color? hexColor(String? hex) {
  if (hex == null) return null;
  var h = hex.replaceFirst('#', '');
  if (h.length == 6) h = 'FF$h';
  final v = int.tryParse(h, radix: 16);
  return v == null ? null : Color(v);
}

String colorHex(Color c) => '#${c.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';

/// Animation length that respects the user's animation setting and the
/// platform's reduce-motion flag.
Duration pollAnim(BuildContext context, PollSettings s, [int ms = 220]) {
  if (s.animations == 'off' || MediaQuery.of(context).disableAnimations) return Duration.zero;
  return Duration(milliseconds: s.animations == 'reduced' ? ms ~/ 2 : ms);
}

/// Card corner radius from settings, falling back to the theme's.
double pollRadius(PollSettings s) => s.radius ?? PrismTokens.radiusMedium;

/// Remaining time like "2d 14h", "6h 22m", "12m".
String countdown(BuildContext context, Duration d) {
  if (d.isNegative) return tr(context, 'ended', 'terminada');
  if (d.inDays > 0) return '${d.inDays}d ${d.inHours % 24}h';
  if (d.inHours > 0) return '${d.inHours}h ${d.inMinutes % 60}m';
  if (d.inMinutes > 0) return '${d.inMinutes}m';
  return tr(context, 'under a minute', 'menos de un minuto');
}

/// Status label and icon — never colour alone.
({String label, IconData icon, Color color}) statusLook(BuildContext context, PollView p, DateTime now) {
  final cs = Theme.of(context).colorScheme;
  if (p.meta.archived) return (label: tr(context, 'Archived', 'Archivada'), icon: PhosphorIcons.archive(), color: cs.outline);
  return switch (p.status(now)) {
    PollStatus.scheduled => (label: tr(context, 'Scheduled', 'Programada'), icon: PhosphorIcons.calendarPlus(), color: cs.tertiary),
    PollStatus.active => (label: tr(context, 'Active', 'Activa'), icon: PhosphorIcons.broadcast(), color: cs.primary),
    PollStatus.closed => (label: tr(context, 'Closed', 'Cerrada'), icon: PhosphorIcons.lockSimple(), color: cs.secondary),
    PollStatus.expired => (label: tr(context, 'Expired', 'Expirada'), icon: PhosphorIcons.hourglassLow(), color: cs.error),
  };
}

class PollStatusBadge extends StatelessWidget {
  const PollStatusBadge({super.key, required this.poll, required this.now, required this.style});
  final PollView poll;
  final DateTime now;
  final String style;

  @override
  Widget build(BuildContext context) {
    final l = statusLook(context, poll, now);
    final theme = Theme.of(context);
    switch (style) {
      case 'dot':
        return Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(color: l.color, shape: BoxShape.circle)),
          const SizedBox(width: 5),
          Text(l.label, style: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w600)),
        ]);
      case 'text':
        return Text(l.label, style: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700, color: theme.colorScheme.onSurfaceVariant));
      default:
        return PollChipLabel(icon: l.icon, label: l.label, color: l.color);
    }
  }
}

/// A small outlined label with an icon.
class PollChipLabel extends StatelessWidget {
  const PollChipLabel({super.key, required this.label, this.icon, this.color, this.emoji});
  final String label;
  final IconData? icon;
  final Color? color;
  final String? emoji;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = color ?? theme.colorScheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: c.withValues(alpha: 0.4)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (emoji != null) ...[Text(emoji!, style: const TextStyle(fontSize: 12)), const SizedBox(width: 4)] else if (icon != null) ...[
          Icon(icon, size: 13, color: theme.colorScheme.onSurface),
          const SizedBox(width: 4),
        ],
        Flexible(
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w600)),
        ),
      ]),
    );
  }
}

/// Icon + muted text.
class PollMetaItem extends StatelessWidget {
  const PollMetaItem({super.key, required this.icon, required this.text, this.semantics});
  final IconData icon;
  final String text;
  final String? semantics;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label: semantics ?? text,
      excludeSemantics: true,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 15, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(width: 4),
        Text(text, style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
      ]),
    );
  }
}

/// A headmate's picture and name.
class PollMemberTag extends ConsumerWidget {
  const PollMemberTag({super.key, required this.memberId, this.size = 20, this.showName = true});
  final String memberId;
  final double size;
  final bool showName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = ref.watch(pollMemberMapProvider)[memberId];
    if (m == null) return const SizedBox.shrink();
    return Row(mainAxisSize: MainAxisSize.min, children: [
      PollAvatar(member: m, size: size),
      if (showName) ...[
        const SizedBox(width: 6),
        Flexible(child: Text(pollMemberName(ref, m), overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.labelMedium)),
      ],
    ]);
  }
}

class PollAvatar extends StatelessWidget {
  const PollAvatar({super.key, required this.member, this.size = 24});
  final Member member;
  final double size;

  @override
  Widget build(BuildContext context) => MemberAvatar(
    memberId: member.id,
    avatarImageData: member.avatarImageData,
    memberName: member.displayName ?? member.name,
    emoji: member.emoji,
    customColorEnabled: member.customColorEnabled,
    customColorHex: member.customColorHex,
    size: size,
    deferAvatarLookup: true,
  );
}

/// What sits before an option's label: picture, emoji, headmate or colour.
class OptionLeading extends ConsumerWidget {
  const OptionLeading({super.key, required this.poll, required this.option, this.size = 32});
  final PollView poll;
  final PollOption option;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = poll.meta.option(option.id);
    if (e.image != null) {
      return ClipRRect(borderRadius: BorderRadius.circular(size * 0.25), child: PrismMediaView(id: e.image!, width: size * 1.4, height: size));
    }
    if (e.member != null) {
      final m = ref.watch(pollMemberMapProvider)[e.member];
      if (m != null) return PollAvatar(member: m, size: size * 0.85);
    }
    if (e.emoji != null && e.emoji != option.text) return Text(e.emoji!, style: TextStyle(fontSize: size * 0.6));
    return const SizedBox.shrink();
  }
}

/// A horizontal result bar with the option inside, like a filled pill.
class ResultBar extends StatelessWidget {
  const ResultBar({
    super.key,
    required this.label,
    required this.value,
    required this.trailing,
    this.color,
    this.leading,
    this.selected = false,
    this.winner = false,
    this.style = 'rounded',
    this.duration = const Duration(milliseconds: 220),
    this.semantics,
  });

  final String label;
  final double value;
  final String trailing;
  final Color? color;
  final Widget? leading;
  final bool selected;
  final bool winner;
  final String style;
  final Duration duration;
  final String? semantics;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final c = color ?? cs.primary;
    final thin = style == 'thin';
    final text = Row(children: [
      if (leading != null) ...[leading!, const SizedBox(width: 8)],
      if (selected) ...[Icon(PhosphorIcons.checkCircle(PhosphorIconsStyle.fill), size: 16, color: cs.onSurface), const SizedBox(width: 6)],
      Expanded(
        child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: winner || selected ? FontWeight.w700 : FontWeight.w500)),
      ),
      if (winner) ...[Icon(PhosphorIcons.crown(), size: 15, color: cs.onSurface), const SizedBox(width: 4)],
      Text(trailing, style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700)),
    ]);
    final bar = LayoutBuilder(builder: (context, box) {
      final segments = style == 'segmented';
      return Stack(children: [
        Positioned.fill(child: Container(decoration: BoxDecoration(color: cs.onSurface.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(thin ? 4 : 12)))),
        AnimatedContainer(
          duration: duration,
          curve: Curves.easeOutCubic,
          width: box.maxWidth * value.clamp(0, 1),
          height: thin ? 6 : 44,
          decoration: BoxDecoration(
            color: c.withValues(alpha: thin ? 0.9 : 0.32),
            borderRadius: BorderRadius.circular(thin ? 4 : 12),
          ),
        ),
        if (segments)
          Positioned.fill(
            child: Row(children: [
              for (var i = 1; i < 10; i++) ...[const Spacer(), Container(width: 1.5, color: theme.scaffoldBackgroundColor.withValues(alpha: 0.35))],
              const Spacer(),
            ]),
          ),
      ]);
    });
    return Semantics(
      label: semantics ?? '$label, $trailing${selected ? ', ${tr(context, 'your choice', 'tu elección')}' : ''}${winner ? ', ${tr(context, 'leading', 'en cabeza')}' : ''}',
      excludeSemantics: true,
      child: Container(
        decoration: selected
            ? BoxDecoration(borderRadius: BorderRadius.circular(13), border: Border.all(color: c.withValues(alpha: 0.85), width: 1.5))
            : null,
        child: thin
            ? Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [text, const SizedBox(height: 6), SizedBox(height: 6, child: bar)]),
              )
            : SizedBox(
                height: 44,
                child: Stack(children: [
                  Positioned.fill(child: bar),
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Center(child: text)),
                ]),
              ),
      ),
    );
  }
}

/// Colour for an option: its own colour, else a palette colour by index.
Color optionColor(BuildContext context, PollView p, PollOption o, PollSettings s) {
  if (s.useOptionColors) {
    final c = hexColor(o.colorHex);
    if (c != null) return c;
  }
  return Theme.of(context).colorScheme.primary;
}

/// Distinct colours for charts that need one per slice. Patterns are added
/// by the charts themselves so colour is never the only cue.
List<Color> chartPalette(BuildContext context) {
  final cs = Theme.of(context).colorScheme;
  return [cs.primary, cs.tertiary, cs.secondary, const Color(0xFFE39B5B), const Color(0xFF5FB49C), const Color(0xFFD37295), const Color(0xFF6C8EBF), const Color(0xFFEDC948)];
}

/// Cover thumbnail (or a category glyph when there's no image).
class PollCover extends StatelessWidget {
  const PollCover({super.key, required this.poll, required this.category, this.width = 96, this.height = 96, this.radius = 14});
  final PollView poll;
  final PollCategory? category;
  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final cover = poll.meta.cover;
    final c = Color(category?.color ?? Theme.of(context).colorScheme.primary.toARGB32());
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: width,
        height: height,
        child: cover != null
            ? PrismMediaView(id: cover, width: width, height: height)
            : Container(
                color: c.withValues(alpha: 0.16),
                alignment: Alignment.center,
                child: category?.emoji != null
                    ? Text(category!.emoji!, style: TextStyle(fontSize: height * 0.36))
                    : Icon(category?.icon ?? pollFormatIcon(poll.format), size: height * 0.36, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.8)),
              ),
      ),
    );
  }
}

/// An item for [showPollActionSheet].
class PollAction {
  const PollAction(this.icon, this.label, this.onTap, {this.destructive = false, this.subtitle});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool destructive;
  final String? subtitle;
}

/// A sheet of actions (the overflow menus use this).
Future<void> showPollActionSheet(BuildContext context, {required String title, required List<PollAction> actions}) {
  return PrismSheet.show(
    context: context,
    title: title,
    builder: (ctx) => Flexible(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
        children: [
          for (final a in actions)
            PrismListRow(
              leading: Icon(a.icon, color: a.destructive ? Theme.of(ctx).colorScheme.error : null),
              title: Text(a.label, style: a.destructive ? TextStyle(color: Theme.of(ctx).colorScheme.error) : null),
              subtitle: a.subtitle == null ? null : Text(a.subtitle!),
              onTap: () {
                Navigator.of(ctx).pop();
                a.onTap();
              },
            ),
        ],
      ),
    ),
  );
}

/// Section title used across Polls pages.
class PollSectionTitle extends StatelessWidget {
  const PollSectionTitle(this.title, {super.key, this.icon, this.trailing});
  final String title;
  final IconData? icon;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10, top: 4),
      child: Row(children: [
        if (icon != null) ...[Icon(icon, size: 20, color: theme.colorScheme.primary), const SizedBox(width: 8)],
        Expanded(child: Semantics(header: true, child: Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)))),
        ?trailing,
      ]),
    );
  }
}

/// Picks a headmate (or several). Returns null when dismissed.
Future<List<String>?> pickPollMembers(
  BuildContext context,
  WidgetRef ref, {
  required String title,
  List<String> selected = const [],
  bool single = false,
  Set<String>? only,
}) async {
  final members = [
    for (final m in ref.read(pollMembersProvider))
      if (only == null || only.contains(m.id)) m,
  ];
  var picked = [...selected];
  var done = false;
  await PrismSheet.show(
    context: context,
    title: title,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (members.isEmpty) Text(tr(ctx, 'No headmates to choose from.', 'No hay headmates para elegir.')),
          Flexible(
            child: SingleChildScrollView(
              child: Wrap(spacing: 6, runSpacing: 6, children: [
                for (final m in members)
                  PrismChip(
                    label: pollMemberName(ref, m),
                    avatar: PollAvatar(member: m, size: 20),
                    selected: picked.contains(m.id),
                    onTap: () => set(() {
                      if (single) {
                        picked = [m.id];
                      } else {
                        picked.contains(m.id) ? picked.remove(m.id) : picked.add(m.id);
                      }
                    }),
                  ),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: PrismButton(
              label: tr(ctx, 'Done', 'Listo'),
              tone: PrismButtonTone.filled,
              onPressed: () {
                done = true;
                Navigator.of(ctx).pop();
              },
            ),
          ),
        ]),
      ),
    ),
  );
  return done ? picked : null;
}
