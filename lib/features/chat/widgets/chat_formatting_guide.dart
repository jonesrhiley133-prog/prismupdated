import 'package:prism_plurality/shared/theme/look_theme.dart';
import 'package:flutter/material.dart';

import 'package:prism_plurality/features/chat/widgets/chat_message_text.dart';
import 'package:prism_plurality/shared/l10n/tr.dart';
import 'package:prism_plurality/shared/theme/prism_shapes.dart';
import 'package:prism_plurality/shared/widgets/prism_sheet.dart';

/// Opens the chat formatting guide: what to type, and how it looks.
///
/// Formatting is typed straight into the message box, so there is no toolbar
/// over it; this guide is the one place that explains the symbols.
Future<void> showChatFormattingGuide(BuildContext context) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (context, scroll) => _Guide(scroll: scroll),
);

class _Guide extends StatelessWidget {
  const _Guide({required this.scroll});
  final ScrollController scroll;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final body = theme.textTheme.bodyMedium!;
    final items = <(String, String, String)>[
      ('Bold', 'Negrita', '**bold text**'),
      ('Italic', 'Cursiva', '*italic text*'),
      ('Bold and italic', 'Negrita y cursiva', '***both at once***'),
      ('Strikethrough', 'Tachado', '~~crossed out~~'),
      ('Spoiler (tap to reveal)', 'Spoiler (toca para ver)', '||hidden until tapped||'),
      ('Inline code', 'Código en línea', '`code`'),
      ('Link', 'Enlace', '[Prism](https://example.com)'),
      ('Quote', 'Cita', '> something someone said'),
      ('Bulleted list', 'Lista con viñetas', '- first\n- second'),
      ('Numbered list', 'Lista numerada', '1. first\n2. second'),
      ('Small text', 'Texto pequeño', '-# a quiet aside'),
      ('Code block', 'Bloque de código', '```\nseveral lines\nof code\n```'),
    ];
    return ListView(
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        Text(tr(context, 'Formatting messages', 'Formato de mensajes'), style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Text(
          tr(
            context,
            'Type these symbols around your words in any chat, including Prism Social messages. The message shows the formatting once it is sent. To show a symbol as itself, put a backslash before it, like \\*.',
            'Escribe estos símbolos alrededor de tus palabras en cualquier chat, incluidos los mensajes de Prism Social. El mensaje muestra el formato al enviarse. Para mostrar un símbolo tal cual, pon una barra invertida delante, como \\*.',
          ),
          style: body.copyWith(color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 20),
        for (final (en, es, sample) in items) ...[
          Text(tr(context, en, es), style: theme.textTheme.labelLarge?.copyWith(color: cs.primary)),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: lookFillOf(context, cs.surfaceContainerHigh), borderRadius: prismCorners(context, 14)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr(context, 'Type', 'Escribe'), style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
              const SizedBox(height: 4),
              SelectableText(sample, style: body.copyWith(fontFamily: 'monospace', fontFamilyFallback: const ['Courier'])),
              const SizedBox(height: 12),
              Text(tr(context, 'Shows as', 'Se ve así'), style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
              const SizedBox(height: 4),
              ChatMessageText(content: sample, authorMap: null, baseStyle: body, defaultColor: cs.onSurface),
            ]),
          ),
          const SizedBox(height: 18),
        ],
      ],
    );
  }
}
