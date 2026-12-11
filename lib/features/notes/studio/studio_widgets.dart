/// Small shared pieces of the Notes workspace: type icons, paper colours
/// and patterns, headmate dots and the inline Markdown text controller and
/// renderer used by the block editor.
library;

import 'dart:math' as math;

import 'package:flutter/gestures.dart';

import 'package:intl/intl.dart';

import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/media_hub/views/emoji_widgets.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/notes/studio/note_blocks.dart';
import 'package:prism_plurality/features/notes/studio/notes_studio_data.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/fonts/prism_fonts.dart';
import 'package:prism_plurality/shared/theme/app_colors.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

bool isEs(BuildContext context) => Localizations.localeOf(context).languageCode == 'es';

IconData noteTypeIcon(String type) => switch (type) {
  'quick' => PhosphorIcons.lightning(),
  'checklist' => PhosphorIcons.checkSquare(),
  'study' => PhosphorIcons.brain(),
  'class' => PhosphorIcons.graduationCap(),
  'meeting' => PhosphorIcons.usersThree(),
  'creative' => PhosphorIcons.feather(),
  'character' => PhosphorIcons.maskHappy(),
  'brainstorm' => PhosphorIcons.lightbulb(),
  'research' => PhosphorIcons.magnifyingGlass(),
  'project' => PhosphorIcons.flag(),
  'letter' => PhosphorIcons.envelopeSimple(),
  'recipe' => PhosphorIcons.forkKnife(),
  'shopping' => PhosphorIcons.shoppingCart(),
  'media' => PhosphorIcons.filmStrip(),
  'reminder' => PhosphorIcons.bell(),
  'reference' => PhosphorIcons.bookmarkSimple(),
  'announcement' => PhosphorIcons.megaphone(),
  'communication' => PhosphorIcons.chatsCircle(),
  'canvas' => PhosphorIcons.scribbleLoop(),
  'table' => PhosphorIcons.table(),
  _ => PhosphorIcons.notepad(),
};

String noteTypeName(BuildContext context, String type) {
  final t = noteTypeOf(type);
  return isEs(context) ? t.es : t.en;
}

IconData collectionIcon(String id) => switch (id) {
  NoteCollection.all => PhosphorIcons.notepad(),
  NoteCollection.quick => PhosphorIcons.tray(),
  NoteCollection.recent => PhosphorIcons.clockCounterClockwise(),
  NoteCollection.pinned => PhosphorIcons.pushPin(),
  NoteCollection.favorites => PhosphorIcons.star(),
  NoteCollection.shared => PhosphorIcons.usersThree(),
  NoteCollection.mine => PhosphorIcons.user(),
  NoteCollection.checklists => PhosphorIcons.checkSquare(),
  NoteCollection.attachments => PhosphorIcons.paperclip(),
  NoteCollection.archived => PhosphorIcons.archive(),
  NoteCollection.deleted => PhosphorIcons.trash(),
  NoteCollection.templates => PhosphorIcons.copy(),
  _ => PhosphorIcons.folder(),
};

String relTime(BuildContext context, DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return tr(context, 'just now', 'ahora');
  if (d.inMinutes < 60) return tr(context, '${d.inMinutes} min ago', 'hace ${d.inMinutes} min');
  if (d.inHours < 24) return tr(context, '${d.inHours} h ago', 'hace ${d.inHours} h');
  if (d.inDays < 7) return tr(context, '${d.inDays} d ago', 'hace ${d.inDays} d');
  return DateFormat.yMMMd(context.dateLocale).format(t);
}

Color? memberColor(Member? m) => m != null && m.customColorEnabled && m.customColorHex != null ? AppColors.fromHex(m.customColorHex!) : null;

/// The members the user can see, by id.
Map<String, Member> watchMembers(WidgetRef ref) => {
  for (final m in ref.watch(userVisibleMemberListProvider).value ?? const <Member>[]) m.id: m,
};

/// A small round headmate marker: their emoji on their colour.
class MemberDot extends StatelessWidget {
  const MemberDot(this.member, {super.key, this.size = 22});
  final Member? member;
  final double size;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final c = memberColor(member) ?? cs.secondaryContainer;
    return Tooltip(
      message: member?.name ?? tr(context, 'Unassigned', 'Sin asignar'),
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: c.withValues(alpha: 0.28), shape: BoxShape.circle, border: Border.all(color: c.withValues(alpha: 0.7))),
        child: Text(member?.emoji ?? '·', style: TextStyle(fontSize: size * 0.55, height: 1)),
      ),
    );
  }
}

/// Up to [max] overlapping headmate dots.
class MemberStack extends StatelessWidget {
  const MemberStack(this.members, {super.key, this.size = 20, this.max = 4});
  final List<Member?> members;
  final double size;
  final int max;

  @override
  Widget build(BuildContext context) {
    final shown = members.take(max).toList();
    if (shown.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      width: size + (shown.length - 1) * size * 0.6,
      height: size,
      child: Stack(children: [
        for (final (i, m) in shown.indexed) Positioned(left: i * size * 0.6, child: MemberDot(m, size: size)),
      ]),
    );
  }
}

// ─────────────────────────────── Paper ───────────────────────────────

/// Resolved colours for a note's paper.
class PaperColors {
  const PaperColors(this.paper, this.ink, this.line, this.accent);
  final Color paper;
  final Color ink;
  final Color line;
  final Color accent;
}

PaperColors paperColorsFor(BuildContext context, NoteStyle s, {int? noteColor}) {
  final cs = Theme.of(context).colorScheme;
  final accent = s.accent != null ? Color(s.accent!) : (noteColor != null ? Color(noteColor) : cs.primary);
  final paper = switch (s.tone) {
    PaperTone.white => const Color(0xFFFFFFFF),
    PaperTone.cream => const Color(0xFFFBF5E6),
    PaperTone.dark => const Color(0xFF1D1E22),
    PaperTone.pastel => Color.lerp(const Color(0xFFFFFFFF), accent, 0.14)!,
    PaperTone.custom => s.paperColor != null ? Color(s.paperColor!) : cs.surface,
    _ => noteColor != null ? Color.alphaBlend(Color(noteColor).withValues(alpha: 0.07), cs.surface) : cs.surface,
  };
  final darkPaper = ThemeData.estimateBrightnessForColor(paper) == Brightness.dark;
  final ink = s.tone == PaperTone.theme ? cs.onSurface : (darkPaper ? const Color(0xFFECECEC) : const Color(0xFF26231F));
  final line = (darkPaper ? Colors.white : Colors.black).withValues(alpha: 0.09);
  return PaperColors(paper, ink, line, accent);
}

/// Paints the paper pattern and texture behind a note.
class PaperPainter extends CustomPainter {
  PaperPainter({required this.pattern, required this.texture, required this.line, required this.step, this.top = 0});
  final String pattern;
  final String texture;
  final Color line;
  final double step;
  final double top;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = line
      ..strokeWidth = 1;
    switch (pattern) {
      case PaperPattern.lined:
        for (var y = top + step; y < size.height; y += step) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
        }
      case PaperPattern.grid:
      case PaperPattern.graph:
        final g = pattern == PaperPattern.graph ? step / 2 : step;
        for (var y = top; y < size.height; y += g) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), p..strokeWidth = pattern == PaperPattern.graph && ((y - top) / g).round() % 4 == 0 ? 1.2 : 0.7);
        }
        for (var x = 0.0; x < size.width; x += g) {
          canvas.drawLine(Offset(x, 0), Offset(x, size.height), p..strokeWidth = pattern == PaperPattern.graph && (x / g).round() % 4 == 0 ? 1.2 : 0.7);
        }
      case PaperPattern.dotted:
        final d = Paint()..color = line.withValues(alpha: (line.a * 2.2).clamp(0, 1));
        for (var y = top + step; y < size.height; y += step) {
          for (var x = step; x < size.width; x += step) {
            canvas.drawCircle(Offset(x, y), 1.2, d);
          }
        }
    }
    if (texture != 'none') {
      final rnd = math.Random(7);
      final t = Paint()..color = line.withValues(alpha: line.a * 0.6);
      switch (texture) {
        case 'paper':
          for (var i = 0; i < (size.width * size.height / 900).clamp(0, 4000); i++) {
            canvas.drawCircle(Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height), rnd.nextDouble() * 0.9, t);
          }
        case 'linen':
          t.strokeWidth = 0.5;
          for (var y = 0.0; y < size.height; y += 3) {
            if (rnd.nextDouble() < 0.5) canvas.drawLine(Offset(0, y), Offset(size.width, y), t);
          }
          for (var x = 0.0; x < size.width; x += 3) {
            if (rnd.nextDouble() < 0.3) canvas.drawLine(Offset(x, 0), Offset(x, size.height), t);
          }
        case 'canvas':
          t.strokeWidth = 0.6;
          for (var x = -size.height; x < size.width; x += 6) {
            canvas.drawLine(Offset(x, 0), Offset(x + size.height, size.height), t);
          }
      }
    }
  }

  @override
  bool shouldRepaint(PaperPainter old) => old.pattern != pattern || old.texture != texture || old.line != line || old.step != step || old.top != top;
}

// ─────────────────────────── Inline Markdown ───────────────────────────

TextStyle applyInlineStyles(TextStyle base, Set<String> styles, {required Color accent, required Color ink, String? color}) {
  var s = base;
  if (styles.contains('bold')) s = s.copyWith(fontWeight: FontWeight.w700);
  if (styles.contains('italic')) s = s.copyWith(fontStyle: FontStyle.italic);
  final deco = <TextDecoration>[
    if (styles.contains('underline') || styles.contains('link')) TextDecoration.underline,
    if (styles.contains('strike')) TextDecoration.lineThrough,
  ];
  if (deco.isNotEmpty) s = s.copyWith(decoration: TextDecoration.combine(deco), decorationColor: styles.contains('link') ? accent : null);
  if (styles.contains('code')) {
    s = s.copyWith(fontFamily: 'monospace', fontFamilyFallback: const ['Courier', 'monospace'], backgroundColor: ink.withValues(alpha: 0.08), fontSize: (base.fontSize ?? 15) * 0.92);
  }
  if (styles.contains('highlight')) s = s.copyWith(backgroundColor: accent.withValues(alpha: 0.28));
  if (styles.contains('sup')) s = s.copyWith(fontSize: (base.fontSize ?? 15) * 0.7, fontFeatures: const [FontFeature.superscripts()]);
  if (styles.contains('sub')) s = s.copyWith(fontSize: (base.fontSize ?? 15) * 0.7, fontFeatures: const [FontFeature.subscripts()]);
  if (styles.contains('link') || styles.contains('mention')) s = s.copyWith(color: accent, fontWeight: styles.contains('mention') ? FontWeight.w600 : s.fontWeight);
  if (color != null) {
    final v = int.tryParse(color.substring(1), radix: 16);
    if (v != null) s = s.copyWith(color: Color(0xFF000000 | v));
  }
  return s;
}

/// A text controller that shows inline Markdown styled while you type:
/// bold looks bold, links look like links, and the formatting characters
/// stay visible but faint so the cursor never jumps.
class InlineMarkdownController extends TextEditingController {
  InlineMarkdownController({super.text});

  Color accent = Colors.blue;
  Color ink = Colors.black;
  Map<String, Member> members = const {};
  String? _cacheText;
  TextStyle? _cacheStyle;
  TextSpan? _cache;

  void setLook({required Color accent, required Color ink, required Map<String, Member> members}) {
    if (this.accent == accent && this.ink == ink && identical(this.members, members)) return;
    this.accent = accent;
    this.ink = ink;
    this.members = members;
    _cache = null;
  }

  @override
  TextSpan buildTextSpan({required BuildContext context, TextStyle? style, required bool withComposing}) {
    final base = style ?? const TextStyle();
    if (withComposing && value.isComposingRangeValid) {
      return super.buildTextSpan(context: context, style: style, withComposing: withComposing);
    }
    if (_cache != null && _cacheText == text && _cacheStyle == base) return _cache!;
    final runs = parseInline(text);
    final children = <TextSpan>[];
    for (final r in runs) {
      if (r.marker) {
        children.add(TextSpan(text: r.text, style: base.copyWith(color: ink.withValues(alpha: 0.32), fontSize: (base.fontSize ?? 15) * 0.82, fontWeight: FontWeight.w400, fontStyle: FontStyle.normal)));
      } else if (r.emoji != null) {
        children.add(TextSpan(text: r.text, style: base.copyWith(color: accent.withValues(alpha: 0.7), fontSize: (base.fontSize ?? 15) * 0.75)));
      } else if (r.mention != null) {
        children.add(TextSpan(text: r.text, style: base.copyWith(color: memberColor(members[r.mention]) ?? accent, fontWeight: FontWeight.w600, fontSize: (base.fontSize ?? 15) * 0.8)));
      } else {
        children.add(TextSpan(text: r.text, style: applyInlineStyles(base, r.styles, accent: accent, ink: ink, color: r.color)));
      }
    }
    _cacheText = text;
    _cacheStyle = base;
    _cache = TextSpan(style: base, children: children);
    return _cache!;
  }
}

/// Inline Markdown rendered for reading: markers hidden, links tappable.
class InlineText extends StatelessWidget {
  const InlineText(
    this.source, {
    super.key,
    required this.style,
    required this.accent,
    required this.ink,
    this.members = const {},
    this.onWiki,
    this.onLink,
    this.onMember,
    this.textAlign = TextAlign.start,
  });
  final String source;
  final TextStyle style;
  final Color accent;
  final Color ink;
  final Map<String, Member> members;
  final ValueChanged<String>? onWiki;
  final ValueChanged<String>? onLink;
  final ValueChanged<String>? onMember;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    final spans = <InlineSpan>[];
    for (final r in parseInline(source)) {
      if (r.marker) continue;
      if (r.emoji != null) {
        final sz = (style.fontSize ?? 15) * 1.3;
        spans.add(WidgetSpan(alignment: PlaceholderAlignment.middle, child: CustomEmojiImage(id: r.emoji!.$2, code: r.emoji!.$1, size: sz)));
        continue;
      }
      if (r.mention != null) {
        final m = members[r.mention];
        spans.add(TextSpan(
          text: '@${m?.name ?? tr(context, 'someone', 'alguien')}',
          style: style.copyWith(color: memberColor(m) ?? accent, fontWeight: FontWeight.w600),
          recognizer: onMember == null ? null : (TapGestureRecognizer()..onTap = () => onMember!(r.mention!)),
        ));
        continue;
      }
      final href = r.href;
      final isMember = href != null && href.startsWith('member:');
      spans.add(TextSpan(
        text: r.text,
        style: applyInlineStyles(style, isMember ? {...r.styles, 'mention'} : r.styles, accent: isMember ? (memberColor(members[href.substring(7)]) ?? accent) : accent, ink: ink, color: r.color),
        recognizer: r.wiki != null && onWiki != null
            ? (TapGestureRecognizer()..onTap = () => onWiki!(r.wiki!))
            : href != null
            ? (TapGestureRecognizer()
                ..onTap = () {
                  if (isMember) {
                    onMember?.call(href.substring(7));
                  } else {
                    onLink?.call(href);
                  }
                })
            : null,
      ));
    }
    return Text.rich(TextSpan(children: spans), style: style, textAlign: textAlign);
  }
}

/// Font style for a note's chosen font key (catalog, imported or none).
TextStyle noteFontStyle(String? key, TextStyle base) {
  if (key == null) return base;
  try {
    return PrismFonts.style(key, base);
  } catch (_) {
    return base;
  }
}

/// Asks for one line of text.
Future<String?> askText(BuildContext context, {required String title, String initial = '', String? hint, String? confirm, int maxLines = 1}) async {
  final c = TextEditingController(text: initial);
  final ok = await PrismDialog.show<bool>(
    context: context,
    title: title,
    builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      PrismTextField(controller: c, autofocus: true, hintText: hint, maxLines: maxLines, minLines: 1, onSubmitted: maxLines == 1 ? (_) => Navigator.of(ctx).pop(true) : null),
      const SizedBox(height: 14),
      Row(mainAxisAlignment: MainAxisAlignment.end, children: [
        PrismButton(label: tr(ctx, 'Cancel', 'Cancelar'), onPressed: () => Navigator.of(ctx).pop(false)),
        const SizedBox(width: 8),
        PrismButton(label: confirm ?? tr(ctx, 'Save', 'Guardar'), tone: PrismButtonTone.filled, onPressed: () => Navigator.of(ctx).pop(true)),
      ]),
    ]),
  );
  final v = c.text;
  c.dispose();
  return ok == true ? v : null;
}
