import 'package:flutter/material.dart';

import 'package:prism_plurality/features/chat/chat_plus/chat_plus_data.dart';
import 'package:prism_plurality/shared/fonts/prism_fonts.dart';

/// How one message renders under a [ChatLook]. With an empty look every
/// value matches Prism's default flat layout, so nothing changes until a
/// preset or tweak is chosen.
@immutable
class BubbleStyle {
  const BubbleStyle._({
    required this.look,
    required this.avatarSize,
    required this.showAvatars,
    required this.showNames,
    required this.showTimestamps,
    required this.animate,
    required this.decoration,
    required this.padding,
    required this.textColor,
    required this.maxWidthFraction,
    required this.spacing,
  });

  final ChatLook look;
  final double avatarSize;
  final bool showAvatars;
  final bool showNames;
  final bool showTimestamps;
  final bool animate;

  /// Null for the default flat layout (no bubble).
  final BoxDecoration? decoration;
  final EdgeInsets padding;

  /// Null keeps the theme's text colour.
  final Color? textColor;
  final double? maxWidthFraction;

  /// Extra vertical space between messages; null keeps the default.
  final double? spacing;

  bool get hasBubble => decoration != null;

  static BubbleStyle of(
    ChatLook look, {
    required ThemeData theme,
    required bool mine,
    Color? authorColor,
    bool reduceMotion = false,
  }) {
    final wantsBubble =
        look.incomingColor != null ||
        look.outgoingColor != null ||
        look.alterColors ||
        look.bubbleRadius != null ||
        (look.borderWidth ?? 0) > 0 ||
        look.padding != null ||
        look.bubbleOpacity != null;
    BoxDecoration? deco;
    Color? text;
    if (wantsBubble) {
      final cs = theme.colorScheme;
      Color base;
      if (look.alterColors && authorColor != null) {
        base = Color.alphaBlend(
          authorColor.withValues(alpha: 0.22),
          cs.surfaceContainerHigh,
        );
      } else {
        final c = mine ? look.outgoingColor : look.incomingColor;
        base = c != null
            ? Color(c)
            : (mine ? cs.primaryContainer : cs.surfaceContainerHigh);
      }
      final opacity = (look.bubbleOpacity ?? 1).clamp(0.0, 1.0);
      final fill = base.withValues(alpha: base.a * opacity);
      final border = look.borderWidth ?? 0;
      deco = BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(look.bubbleRadius ?? 14),
        border: border > 0
            ? Border.all(color: cs.outlineVariant, width: border)
            : null,
      );
      // Pick readable text on solid fills; translucent ones keep the theme.
      if (opacity > 0.6) {
        final effective = Color.alphaBlend(fill, cs.surface);
        text =
            ThemeData.estimateBrightnessForColor(effective) == Brightness.dark
            ? Colors.white
            : const Color(0xFF1C1B1F);
      }
    }
    final p = look.padding ?? 10;
    return BubbleStyle._(
      look: look,
      avatarSize: look.avatarSize ?? 36,
      showAvatars: look.showAvatars ?? true,
      showNames: look.showNames ?? true,
      showTimestamps: look.showTimestamps ?? true,
      animate: !reduceMotion && look.animations != false,
      decoration: deco,
      padding: deco == null
          ? EdgeInsets.zero
          : EdgeInsets.symmetric(horizontal: p + 2, vertical: p),
      textColor: text,
      maxWidthFraction: look.maxWidthFraction,
      spacing: look.spacing,
    );
  }

  /// The message text style with the look's typography applied.
  TextStyle text(TextStyle base) {
    var s = base.copyWith(
      fontSize: look.fontSize,
      height: look.lineHeight,
      letterSpacing: look.letterSpacing,
      fontWeight: switch (look.fontWeight) {
        final int w => FontWeight.values[((w ~/ 100) - 1).clamp(0, 8)],
        null => null,
      },
    );
    final f = look.fontFamily;
    if (f != null) s = PrismFonts.style(f, s);
    return s;
  }

  /// Wraps the message column in a bubble when the look asks for one.
  /// Like [wrap] but without the bubble background, for messages that are
  /// only images, emoji or stickers.
  Widget wrapBare(BuildContext context, Widget child) {
    final w = maxWidthFraction;
    if (w != null && w > 0 && w < 1) {
      return ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * w,
        ),
        child: child,
      );
    }
    return child;
  }

  Widget wrap(BuildContext context, Widget child) {
    Widget out = child;
    if (decoration != null) {
      out = DecoratedBox(
        decoration: decoration!,
        child: Padding(padding: padding, child: child),
      );
    }
    final w = maxWidthFraction;
    if (w != null && w > 0 && w < 1) {
      out = ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * w,
        ),
        child: out,
      );
    }
    return out;
  }
}
