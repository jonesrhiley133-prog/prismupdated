// Shared visuals for the Journal & Dream Journal: banner, tab pills, action
// tiles, entry cards, month headers and the rich-text renderer.
import 'package:prism_plurality/shared/social_embed/social_embed_card.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:intl/intl.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/journal/jx/jx_data.dart';
import 'package:prism_plurality/features/journal/jx/jx_library.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/mood/widgets/mood_level.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/markdown_text.dart';
import 'package:prism_plurality/shared/widgets/member_avatar.dart';
import 'package:prism_plurality/shared/widgets/prism_expandable_section.dart';

bool jxEs(BuildContext context) => Localizations.localeOf(context).languageCode == 'es';

/// Members by id (including archived ones, so old authors still show).
final jxMembersProvider = Provider<Map<String, Member>>(
  (ref) => {for (final m in ref.watch(allMembersProvider).value ?? const <Member>[]) m.id: m},
);

String jxMemberName(Map<String, Member> m, String id, bool es) {
  final x = m[id];
  if (x == null) return es ? 'Desconocido' : 'Unknown';
  return memberLabel(x);
}

// ── Banner ───────────────────────────────────────────────────────────────────

class JxBannerView extends StatelessWidget {
  const JxBannerView({
    super.key,
    required this.banner,
    required this.title,
    required this.subtitle,
    this.onEdit,
    this.night = false,
  });
  final JxBanner banner;
  final String title;
  final String subtitle;
  final VoidCallback? onEdit;
  final bool night;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final preset = jxBannerPreset(banner.preset);
    final custom = banner.colors.map(Color.new).toList();
    final colors = custom.isNotEmpty
        ? custom
        : preset?.colors.map(Color.new).toList() ??
              (night
                  ? [cs.primaryContainer, cs.tertiaryContainer]
                  : [cs.primaryContainer, cs.secondaryContainer]);
    final fallbackText = custom.isEmpty && preset == null
        ? cs.onPrimaryContainer
        : (preset?.dark ?? (ThemeData.estimateBrightnessForColor(colors.first) == Brightness.dark))
        ? Colors.white
        : Colors.black87;
    final fg = banner.textColor != null ? Color(banner.textColor!) : fallbackText;
    final stickers = banner.stickers.isNotEmpty ? banner.stickers : (preset?.stickers ?? const <String>[]);
    final align = switch (banner.align) {
      'center' => CrossAxisAlignment.center,
      'end' => CrossAxisAlignment.end,
      _ => CrossAxisAlignment.start,
    };
    final textAlign = switch (banner.align) {
      'center' => TextAlign.center,
      'end' => TextAlign.end,
      _ => TextAlign.start,
    };
    final radius = BorderRadius.circular(banner.radius);
    final titleStyle = Theme.of(
      context,
    ).textTheme.headlineSmall?.copyWith(color: fg, fontWeight: FontWeight.w700, fontFamily: banner.font);
    return Semantics(
      label: '$title. $subtitle',
      child: Container(
        height: banner.height,
        decoration: BoxDecoration(
          borderRadius: radius,
          border: banner.border ? Border.all(color: fg.withValues(alpha: 0.35), width: 1.2) : null,
          gradient: banner.gradient && colors.length > 1
              ? LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight)
              : null,
          color: banner.gradient && colors.length > 1 ? null : colors.first,
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (banner.image != null)
              Opacity(
                opacity: banner.imageOpacity,
                child: FittedBox(
                  fit: BoxFit.cover,
                  alignment: Alignment(0, banner.imageY),
                  clipBehavior: Clip.hardEdge,
                  child: SizedBox(width: 600, height: 300, child: PrismMediaView(id: banner.image!)),
                ),
              ),
            if (banner.image != null && banner.overlay > 0)
              ColoredBox(color: Colors.black.withValues(alpha: banner.overlay)),
            if (banner.showStickers)
              for (final (i, s) in stickers.take(4).indexed)
                Positioned(
                  right: 16.0 + i * 34 + (i.isOdd ? 6 : 0),
                  bottom: i.isOdd ? 30 : 12,
                  child: ExcludeSemantics(child: Text(s, style: const TextStyle(fontSize: 28))),
                ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
              child: Column(
                crossAxisAlignment: align,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    title,
                    style: titleStyle,
                    textAlign: textAlign,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      textAlign: textAlign,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: fg.withValues(alpha: 0.9),
                        fontFamily: banner.font,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (onEdit != null)
              Positioned(
                top: 6,
                right: 6,
                child: PrismIconButton(
                  icon: Icons.tune,
                  size: 36,
                  color: fg,
                  tooltip: tr(context, 'Customize banner', 'Personalizar portada'),
                  onPressed: onEdit!,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ── Tabs & pills ─────────────────────────────────────────────────────────────

class JxTabPill extends StatelessWidget {
  const JxTabPill({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final fg = selected ? c.onPrimary : c.onSurface;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            height: 42,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              color: selected ? c.primary : c.surface.withValues(alpha: 0.35),
              border: Border.all(color: selected ? c.primary : c.onSurface.withValues(alpha: 0.16)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 18, color: fg),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: TextStyle(color: fg, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Headmate filter pills with "Everyone" first. [value] null = everyone.
class JxHeadmatePills extends ConsumerWidget {
  const JxHeadmatePills({
    super.key,
    required this.value,
    required this.onChanged,
    required this.ids,
    this.showAnon = false,
  });
  final String? value;
  final ValueChanged<String?> onChanged;
  final Set<String> ids;
  final bool showAnon;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final members = ref.watch(jxMembersProvider);
    final list = [
      for (final id in ids)
        if (members[id] != null) members[id]!,
    ]..sort((a, b) => memberLabel(a).toLowerCase().compareTo(memberLabel(b).toLowerCase()));
    final es = jxEs(context);
    Widget pill(String label, String? id, {Widget? avatar}) => Padding(
      padding: const EdgeInsets.only(right: 6),
      child: PrismChip(
        label: label,
        selected: value == id,
        avatar: avatar,
        onTap: () => onChanged(value == id ? null : id),
      ),
    );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          pill(es ? 'Todos' : 'Everyone', null),
          for (final m in list) pill(m.effectiveName(preferDisplayName: false), m.id, avatar: JxMemberDot(member: m, size: 20)),
          if (showAnon) pill(es ? 'Anónimo' : 'Anonymous', '__anon'),
        ],
      ),
    );
  }
}

class JxMemberDot extends StatelessWidget {
  const JxMemberDot({super.key, required this.member, this.size = 24});
  final Member member;
  final double size;

  @override
  Widget build(BuildContext context) => MemberAvatar(
    avatarImageData: member.avatarImageData,
    memberName: memberLabel(member),
    emoji: member.emoji,
    customColorEnabled: member.customColorEnabled,
    customColorHex: member.customColorHex,
    size: size,
  );
}

/// Overlapping author avatars, or an "anonymous" mark.
class JxAuthors extends ConsumerWidget {
  const JxAuthors({super.key, required this.ids, this.size = 26, this.anonymous = false});
  final List<String> ids;
  final double size;
  final bool anonymous;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final members = ref.watch(jxMembersProvider);
    final cs = Theme.of(context).colorScheme;
    final list = [
      for (final id in ids)
        if (members[id] != null) members[id]!,
    ];
    if (list.isEmpty) {
      return Tooltip(
        message: anonymous ? tr(context, 'Anonymous', 'Anónimo') : tr(context, 'No author', 'Sin autor'),
        child: CircleAvatar(
          radius: size / 2,
          backgroundColor: cs.surfaceContainerHighest,
          child: Icon(
            anonymous ? Icons.visibility_off_outlined : Icons.person_outline,
            size: size * 0.55,
            color: cs.onSurfaceVariant,
          ),
        ),
      );
    }
    final shown = list.take(3).toList();
    return Tooltip(
      message: list.map(memberLabel).join(', '),
      child: SizedBox(
        width: size + (shown.length - 1) * size * 0.6,
        height: size,
        child: Stack(
          children: [
            for (final (i, m) in shown.indexed)
              Positioned(
                left: i * size * 0.6,
                child: JxMemberDot(member: m, size: size),
              ),
          ],
        ),
      ),
    );
  }
}

// ── Actions ──────────────────────────────────────────────────────────────────

class JxActionGrid extends StatelessWidget {
  const JxActionGrid({super.key, required this.actions, required this.onTap, this.compact = false});
  final List<JxAction> actions;
  final ValueChanged<String> onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final es = jxEs(context);
    final cs = Theme.of(context).colorScheme;
    if (compact) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final a in actions)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: PrismButton(
                  label: a.label(es),
                  icon: a.icon,
                  onPressed: () => onTap(a.id),
                  density: PrismControlDensity.compact,
                ),
              ),
          ],
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, c) {
        final cols = c.maxWidth >= 720 ? 6 : (c.maxWidth >= 420 ? 4 : 3);
        final w = (c.maxWidth - (cols - 1) * 8) / cols;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final a in actions)
              SizedBox(
                width: w,
                child: PrismSurface(
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
                  onTap: () => onTap(a.id),
                  semanticLabel: a.label(es),
                  child: Column(
                    children: [
                      Icon(a.icon, color: cs.primary),
                      const SizedBox(height: 6),
                      Text(
                        a.label(es),
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Orders and filters actions by the user's settings.
List<JxAction> jxArrangeActions(List<JxAction> all, List<String> order, Set<String> hidden) {
  final byId = {for (final a in all) a.id: a};
  final out = <JxAction>[
    for (final id in order)
      if (byId[id] != null && !hidden.contains(id)) byId[id]!,
  ];
  for (final a in all) {
    if (!order.contains(a.id) && !hidden.contains(a.id)) out.add(a);
  }
  return out;
}

// ── Section headings ─────────────────────────────────────────────────────────

class JxSectionTitle extends StatelessWidget {
  const JxSectionTitle(
    this.title, {
    super.key,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(4, 18, 4, 8),
  });
  final String title;
  final Widget? trailing;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Padding(
    padding: padding,
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

class JxMonthHeader extends StatelessWidget {
  const JxMonthHeader({super.key, required this.month, required this.count});
  final DateTime month;
  final int count;

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toLanguageTag();
    final label = DateFormat.yMMMM(locale).format(month);
    return JxSectionTitle(
      label[0].toUpperCase() + label.substring(1),
      trailing: Text(
        '$count',
        style: Theme.of(
          context,
        ).textTheme.labelLarge?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    );
  }
}

/// A small descriptive number tile (counts only, no judgements).
class JxStatTile extends StatelessWidget {
  const JxStatTile({super.key, required this.label, required this.value, this.icon});
  final String label;
  final String value;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return PrismSurface(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) Icon(icon, size: 18, color: Theme.of(context).colorScheme.primary),
          Text(value, style: t.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
          Text(label, style: t.labelSmall, maxLines: 2),
        ],
      ),
    );
  }
}

class JxStatRow extends StatelessWidget {
  const JxStatRow({super.key, required this.tiles});
  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final cols = c.maxWidth >= 600 ? tiles.length : 2;
      final w = (c.maxWidth - (cols - 1) * 8) / cols;
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [for (final t in tiles) SizedBox(width: w, child: t)],
      );
    },
  );
}

// ── Entry card ───────────────────────────────────────────────────────────────

String jxDateLabel(BuildContext context, DateTime d, {bool time = true}) {
  final locale = Localizations.localeOf(context).toLanguageTag();
  final day = DateFormat.MMMEd(locale).format(d);
  return time ? '$day · ${DateFormat.jm(locale).format(d)}' : day;
}

enum JxCardStyle { timeline, diary, compact, gallery, notebook, magazine, scrapbook }

class JxEntryCard extends ConsumerWidget {
  const JxEntryCard({
    super.key,
    required this.entry,
    required this.onTap,
    this.style = JxCardStyle.timeline,
    this.onLongPress,
    this.selected = false,
  });
  final JxEntry entry;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final JxCardStyle style;
  final bool selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final es = jxEs(context);
    final s = ref.watch(jxSettingsProvider);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final t = theme.textTheme;
    final e = entry;
    final hide = e.isPrivate && s.blurPrivate || s.hidePreviews || e.locked || e.cw != null;
    final type = ref.watch(jxTypesProvider).where((x) => x.id == e.type).firstOrNull;
    final media = e.allMedia.where((m) => !m.startsWith('audio:')).toList();
    final previewText = e.cw != null
        ? '⚠️ ${e.cw}'
        : (e.locked || (e.isPrivate && s.blurPrivate))
        ? tr(context, 'Private entry', 'Entrada privada')
        : s.hidePreviews
        ? tr(context, 'Preview hidden', 'Vista previa oculta')
        : e.preview;
    final badges = <Widget>[
      if (e.pinned) Icon(Icons.push_pin, size: 14, color: cs.primary),
      if (e.favorite) Icon(Icons.star, size: 14, color: cs.primary),
      if (e.isPrivate) Icon(Icons.lock_outline, size: 14, color: cs.onSurfaceVariant),
      if (e.draft) Icon(Icons.edit_note, size: 16, color: cs.onSurfaceVariant),
    ];
    final mood = e.mood == null
        ? null
        : MoodFace(level: e.mood!, size: style == JxCardStyle.compact ? 20 : 26);
    final header = Row(
      children: [
        JxAuthors(ids: e.authors, anonymous: e.anonymous, size: style == JxCardStyle.compact ? 22 : 28),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                e.displayTitle(es),
                maxLines: style == JxCardStyle.magazine ? 3 : 1,
                overflow: TextOverflow.ellipsis,
                style: (style == JxCardStyle.magazine ? t.titleLarge : t.titleSmall)?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                [jxDateLabel(context, e.at), if (type != null) '${type.emoji} ${type.label(es)}'].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.labelSmall?.copyWith(color: cs.onSurfaceVariant),
              ),
            ],
          ),
        ),
        ...badges.map((b) => Padding(padding: const EdgeInsets.only(left: 4), child: b)),
        if (mood != null) Padding(padding: const EdgeInsets.only(left: 6), child: mood),
      ],
    );
    if (style == JxCardStyle.compact) {
      return PrismSurface(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        onTap: onTap,
        onLongPress: onLongPress,
        accentColor: selected ? cs.primary : null,
        child: header,
      );
    }
    Widget? thumb;
    if (!hide && media.isNotEmpty) {
      if (style == JxCardStyle.gallery || style == JxCardStyle.magazine || style == JxCardStyle.scrapbook) {
        thumb = ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: AspectRatio(
            aspectRatio: style == JxCardStyle.magazine ? 16 / 9 : 4 / 3,
            child: PrismMediaView(id: media.first),
          ),
        );
      } else {
        thumb = SizedBox(
          height: 64,
          child: Row(
            children: [
              for (final m in media.take(4))
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(width: 64, height: 64, child: PrismMediaView(id: m)),
                  ),
                ),
              if (media.length > 4) Text('+${media.length - 4}', style: t.labelMedium),
            ],
          ),
        );
      }
    }
    final tags = e.tags.isEmpty || hide
        ? null
        : Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final tg in e.tags.take(5))
                Text(
                  '#$tg',
                  style: t.labelSmall?.copyWith(color: cs.primary, fontWeight: FontWeight.w600),
                ),
            ],
          );
    final textStyle = style == JxCardStyle.notebook || style == JxCardStyle.diary
        ? t.bodyMedium?.copyWith(height: 1.6, fontFamily: s.editorFont)
        : t.bodySmall?.copyWith(color: cs.onSurfaceVariant);
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (style == JxCardStyle.gallery && thumb != null) ...[thumb, const SizedBox(height: 8)],
        if (style == JxCardStyle.magazine && thumb != null) ...[thumb, const SizedBox(height: 10)],
        header,
        if (previewText.isNotEmpty && style != JxCardStyle.gallery) ...[
          const SizedBox(height: 8),
          Text(
            previewText,
            maxLines: style == JxCardStyle.diary || style == JxCardStyle.notebook ? 6 : 3,
            overflow: TextOverflow.ellipsis,
            style: textStyle,
          ),
        ],
        if (thumb != null && style != JxCardStyle.gallery && style != JxCardStyle.magazine) ...[
          const SizedBox(height: 10),
          thumb,
        ],
        if (tags != null && style != JxCardStyle.gallery) ...[const SizedBox(height: 8), tags],
      ],
    );
    if (style == JxCardStyle.scrapbook) {
      final tilt = (e.id.hashCode % 5 - 2) * 0.012;
      return Transform.rotate(
        angle: tilt,
        child: PrismSurface(
          padding: const EdgeInsets.all(12),
          tone: PrismSurfaceTone.strong,
          onTap: onTap,
          onLongPress: onLongPress,
          accentColor: selected ? cs.primary : (e.color == null ? null : Color(e.color!)),
          child: body,
        ),
      );
    }
    return PrismSurface(
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      onLongPress: onLongPress,
      accentColor: selected ? cs.primary : (e.color == null ? null : Color(e.color!)),
      child: body,
    );
  }
}

// ── Rich text ────────────────────────────────────────────────────────────────

class _SpanSyntax extends md.InlineSyntax {
  _SpanSyntax(super.pattern, this.tag, {this.attr});
  final String tag;
  final String? attr;

  @override
  bool onMatch(md.InlineParser parser, Match m) {
    final el = md.Element.text(tag, m[m.groupCount]!);
    if (attr != null) el.attributes[attr!] = m[1]!;
    parser.addNode(el);
    return true;
  }
}

class _SpanBuilder extends MarkdownElementBuilder {
  _SpanBuilder(this.styleFor);
  final TextStyle Function(md.Element el, TextStyle base) styleFor;

  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final base = parentStyle ?? preferredStyle ?? DefaultTextStyle.of(context).style;
    return Text.rich(TextSpan(text: element.textContent, style: styleFor(element, base)));
  }
}

/// Text colours offered in the editor. Theme roles follow the app theme;
/// any other value is a hex colour the user picked.
Color? jxTextColor(String key, ColorScheme cs) => switch (key) {
  'primary' => cs.primary,
  'secondary' => cs.secondary,
  'tertiary' => cs.tertiary,
  'error' => cs.error,
  'muted' => cs.onSurfaceVariant,
  _ => int.tryParse(
    key.replaceFirst('#', ''),
    radix: 16,
  ).let((v) => v == null ? null : Color(0xFF000000 | v)),
};

extension _Let<T> on T {
  R let<R>(R Function(T) f) => f(this);
}

List<md.InlineSyntax> jxInlineSyntaxes() => [
  _SpanSyntax(r'==(?=\S)(.+?)==', 'jxhl'),
  _SpanSyntax(r'\+\+(?=\S)(.+?)\+\+', 'jxu'),
  _SpanSyntax(r'\{color:([#\w]+)\}(.+?)\{/color\}', 'jxcolor', attr: 'c'),
  _SpanSyntax(r'\{size:(sm|lg|xl)\}(.+?)\{/size\}', 'jxsize', attr: 's'),
  _SpanSyntax(r'\{font:([\w ]+)\}(.+?)\{/font\}', 'jxfont', attr: 'f'),
];

Map<String, MarkdownElementBuilder> jxBuilders(ColorScheme cs) => {
  'jxhl': _SpanBuilder(
    (_, b) => b.copyWith(backgroundColor: cs.tertiaryContainer, color: cs.onTertiaryContainer),
  ),
  'jxu': _SpanBuilder((_, b) => b.copyWith(decoration: TextDecoration.underline)),
  'jxcolor': _SpanBuilder((el, b) => b.copyWith(color: jxTextColor(el.attributes['c'] ?? '', cs))),
  'jxsize': _SpanBuilder((el, b) {
    final f = b.fontSize ?? 14;
    return b.copyWith(
      fontSize: switch (el.attributes['s']) {
        'sm' => f * 0.85,
        'lg' => f * 1.25,
        _ => f * 1.6,
      },
    );
  }),
  'jxfont': _SpanBuilder((el, b) => b.copyWith(fontFamily: el.attributes['f'])),
};

/// Splits a body into plain markdown and `:::kind arg … :::` blocks
/// (collapse, center, right).
List<(String?, String?, String)> jxSegments(String body) {
  final re = RegExp(r'^:::(collapse|center|right)[ \t]*(.*)\n([\s\S]*?)\n:::[ \t]*$', multiLine: true);
  final out = <(String?, String?, String)>[];
  var i = 0;
  for (final m in re.allMatches(body)) {
    if (m.start > i) out.add((null, null, body.substring(i, m.start)));
    out.add((m[1], m[2]?.trim(), m[3]!));
    i = m.end;
  }
  if (i < body.length) out.add((null, null, body.substring(i)));
  return out;
}

/// Renders an entry body: markdown with highlight, underline, colour, size
/// and font spans, spoilers, mentions, tables, checklists, inline media and
/// collapsible or aligned blocks.
class JxRichBody extends ConsumerWidget {
  const JxRichBody({super.key, required this.body, this.scale = 1, this.font});
  final String body;
  final double scale;
  final String? font;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final members = ref.watch(jxMembersProvider);
    final base = Theme.of(context).textTheme.bodyLarge?.copyWith(
      height: 1.55,
      fontFamily: font,
      fontSize: (Theme.of(context).textTheme.bodyLarge?.fontSize ?? 16) * scale,
    );
    Widget md0(String data, {TextAlign? align}) => MarkdownText(
      data: data.trim(),
      baseStyle: base,
      selectable: false,
      memberMap: members,
      textAlign: align,
      extraInlineSyntaxes: jxInlineSyntaxes(),
      extraBuilders: jxBuilders(cs),
      imageBuilder: (uri, title, alt) => _inline(context, uri),
    );
    final segs = jxSegments(body);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (kind, arg, text) in segs)
          if (text.trim().isNotEmpty || kind != null)
            switch (kind) {
              'collapse' => Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: PrismSurface(
                  padding: EdgeInsets.zero,
                  child: PrismExpandableSection(
                    title: Text((arg ?? '').isEmpty ? tr(context, 'Details', 'Detalles') : arg!),
                    children: [Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), child: md0(text))],
                  ),
                ),
              ),
              'center' => md0(text, align: TextAlign.center),
              'right' => md0(text, align: TextAlign.right),
              _ => md0(text),
            },
        // Shared posts and videos play right in the entry.
        SocialEmbeds(text: body, max: 6),
      ],
    );
  }

  Widget _inline(BuildContext context, Uri uri) {
    final s = uri.toString();
    if (!s.startsWith('prism-media:')) return const SizedBox.shrink();
    final id = Uri.decodeComponent(s.substring('prism-media:'.length));
    final isAudio = id.startsWith('audio:');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: isAudio
            ? PrismMediaView(id: id)
            : ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 360),
                child: PrismMediaView(id: id, fit: BoxFit.contain),
              ),
      ),
    );
  }
}

/// A row of selectable emoji options.
class JxOptionChips extends StatelessWidget {
  const JxOptionChips({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.multi = true,
  });
  final List<JxOption> options;
  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;
  final bool multi;

  @override
  Widget build(BuildContext context) {
    final es = jxEs(context);
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final o in options)
          PrismChip(
            label: '${o.emoji} ${o.label(es)}',
            selected: selected.contains(o.id),
            onTap: () {
              final next = multi ? {...selected} : <String>{};
              selected.contains(o.id) ? next.remove(o.id) : next.add(o.id);
              onChanged(next);
            },
          ),
      ],
    );
  }
}

/// 1–[max] dot scale.
class JxScale extends StatelessWidget {
  const JxScale({super.key, required this.value, required this.onChanged, this.max = 5, this.labels});
  final int? value;
  final ValueChanged<int?> onChanged;
  final int max;
  final (String, String)? labels;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (var i = 1; i <= max; i++)
              Semantics(
                button: true,
                selected: value == i,
                label: '$i / $max',
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => onChanged(value == i ? null : i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 120),
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: value != null && i <= value! ? cs.primary : cs.surfaceContainerHighest,
                    ),
                    child: Text(
                      '$i',
                      style: TextStyle(
                        color: value != null && i <= value! ? cs.onPrimary : cs.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        if (labels != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '1 = ${labels!.$1} · $max = ${labels!.$2}',
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ),
      ],
    );
  }
}

/// Mood picker using the app's mood faces.
class JxMoodPicker extends StatelessWidget {
  const JxMoodPicker({super.key, required this.value, required this.onChanged});
  final int? value;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    children: [
      for (var i = 1; i <= 5; i++)
        Semantics(
          button: true,
          selected: value == i,
          label: MoodLevel.label(context, i),
          child: InkWell(
            borderRadius: BorderRadius.circular(24),
            onTap: () => onChanged(value == i ? null : i),
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 120),
              opacity: value == null || value == i ? 1 : 0.4,
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: MoodFace(level: i, size: 36),
              ),
            ),
          ),
        ),
    ],
  );
}
