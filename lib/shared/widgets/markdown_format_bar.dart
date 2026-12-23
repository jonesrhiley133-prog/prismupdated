import 'package:prism_plurality/shared/theme/look_theme.dart';
import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import 'package:prism_plurality/shared/l10n/tr.dart';

/// A one-row formatting bar for Markdown text fields: headings, emphasis,
/// lists, checklists, quotes, code, dividers and `[[note links]]`. Sized for
/// thumbs; scrolls sideways on narrow screens.
class MarkdownFormatBar extends StatelessWidget {
  const MarkdownFormatBar({super.key, required this.controller, this.focusNode});
  final TextEditingController controller;
  final FocusNode? focusNode;

  void _wrap(String left, [String? right]) {
    final r = right ?? left;
    final text = controller.text;
    final sel = controller.selection;
    if (!sel.isValid) {
      controller.value = TextEditingValue(
        text: '$text$left$r',
        selection: TextSelection.collapsed(offset: text.length + left.length),
      );
      return;
    }
    final inner = sel.textInside(text);
    final next = sel.textBefore(text) + left + inner + r + sel.textAfter(text);
    controller.value = TextEditingValue(
      text: next,
      selection: inner.isEmpty
          ? TextSelection.collapsed(offset: sel.start + left.length)
          : TextSelection(baseOffset: sel.start + left.length, extentOffset: sel.start + left.length + inner.length),
    );
    focusNode?.requestFocus();
  }

  /// Adds (or removes, when every selected line has it) [prefix] at the
  /// start of each selected line. [numbered] writes 1. 2. 3.
  void _linePrefix(String prefix, {bool numbered = false}) {
    final text = controller.text;
    var sel = controller.selection;
    if (!sel.isValid) sel = TextSelection.collapsed(offset: text.length);
    final start = text.lastIndexOf('\n', sel.start == 0 ? 0 : sel.start - 1) + 1;
    var end = text.indexOf('\n', sel.end);
    if (end < 0) end = text.length;
    final lines = text.substring(start, end).split('\n');
    final pattern = numbered ? RegExp(r'^\d+\.\s') : RegExp('^${RegExp.escape(prefix)}');
    final all = lines.every(pattern.hasMatch);
    final out = [
      for (final (i, l) in lines.indexed)
        all ? l.replaceFirst(pattern, '') : '${numbered ? '${i + 1}. ' : prefix}$l',
    ].join('\n');
    final next = text.replaceRange(start, end, out);
    controller.value = TextEditingValue(text: next, selection: TextSelection.collapsed(offset: start + out.length));
    focusNode?.requestFocus();
  }

  void _insertBlock(String block) {
    final text = controller.text;
    var sel = controller.selection;
    if (!sel.isValid) sel = TextSelection.collapsed(offset: text.length);
    final before = sel.textBefore(text);
    final lead = before.isEmpty || before.endsWith('\n') ? '' : '\n';
    final insert = '$lead$block\n';
    controller.value = TextEditingValue(
      text: before + insert + sel.textAfter(text),
      selection: TextSelection.collapsed(offset: before.length + insert.length),
    );
    focusNode?.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Widget b(IconData icon, String tip, VoidCallback onTap) => IconButton(
      tooltip: tip,
      onPressed: onTap,
      visualDensity: VisualDensity.compact,
      icon: Icon(icon, size: 20, color: cs.onSurface),
    );
    return Material(
      color: lookFillOf(context, cs.surfaceContainerHigh),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Row(
          children: [
            b(PhosphorIcons.textHOne(), tr(context, 'Heading', 'Título'), () => _linePrefix('## ')),
            b(PhosphorIcons.textB(), tr(context, 'Bold', 'Negrita'), () => _wrap('**')),
            b(PhosphorIcons.textItalic(), tr(context, 'Italic', 'Cursiva'), () => _wrap('_')),
            b(PhosphorIcons.textStrikethrough(), tr(context, 'Strikethrough', 'Tachado'), () => _wrap('~~')),
            b(PhosphorIcons.checkSquare(), tr(context, 'Checklist', 'Lista de tareas'), () => _linePrefix('- [ ] ')),
            b(PhosphorIcons.listBullets(), tr(context, 'Bulleted list', 'Lista'), () => _linePrefix('- ')),
            b(PhosphorIcons.listNumbers(), tr(context, 'Numbered list', 'Lista numerada'), () => _linePrefix('', numbered: true)),
            b(PhosphorIcons.quotes(), tr(context, 'Quote', 'Cita'), () => _linePrefix('> ')),
            b(PhosphorIcons.code(), tr(context, 'Code', 'Código'), () => _wrap('`')),
            b(PhosphorIcons.minus(), tr(context, 'Divider', 'Separador'), () => _insertBlock('\n---')),
            b(PhosphorIcons.linkSimple(), tr(context, 'Link to a note', 'Enlazar nota'), () => _wrap('[[', ']]')),
          ],
        ),
      ),
    );
  }
}
