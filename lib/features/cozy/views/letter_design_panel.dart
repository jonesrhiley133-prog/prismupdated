import 'package:prism_plurality/features/cozy/letter_studio.dart';
import 'package:prism_plurality/shared/fonts/font_browser.dart';
import 'package:prism_plurality/shared/fonts/font_catalog.dart';
import 'package:prism_plurality/shared/fonts/prism_fonts.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// The design controls of the letter composer: template, paper, font,
/// stamp and envelope, plus a live preview.
class LetterDesignPanel extends StatelessWidget {
  const LetterDesignPanel({
    super.key,
    required this.design,
    required this.onChanged,
    required this.onTemplate,
    required this.preview,
  });
  final LetterDesign design;
  final ValueChanged<LetterDesign> onChanged;
  final ValueChanged<LetterTemplate> onTemplate;
  final Widget Function() preview;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fontName = design.font == null
        ? tr(context, 'Default', 'Predeterminada')
        : PrismFonts.isCatalog(design.font)
        ? PrismFonts.familyOf(design.font!)
        : tr(context, 'Imported', 'Importada');
    final stamp = stampById(design.stamp);
    final env = letterEnvelopes
        .where((e) => e.$1 == design.envelope)
        .firstOrNull;
    Widget label(String s) => Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 4),
      child: Text(s, style: theme.textTheme.labelMedium),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            PrismButton(
              icon: Icons.auto_awesome_mosaic_outlined,
              label: tr(context, 'Templates', 'Plantillas'),
              density: PrismControlDensity.compact,
              onPressed: () async {
                final t = await showLetterTemplates(context);
                if (t != null) onTemplate(t);
              },
            ),
            PrismButton(
              icon: Icons.visibility_outlined,
              label: tr(context, 'Preview', 'Vista previa'),
              density: PrismControlDensity.compact,
              onPressed: () => PrismSheet.show<void>(
                context: context,
                title: tr(context, 'Preview', 'Vista previa'),
                builder: (_) => SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  child: preview(),
                ),
              ),
            ),
          ],
        ),
        label(tr(context, 'Paper', 'Papel')),
        SizedBox(
          height: 64,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: letterPapers.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (ctx, i) {
              final p = letterPapers[i];
              final sel = paperById(design.paper).id == p.id;
              return Semantics(
                button: true,
                selected: sel,
                label: p.label(ctx),
                child: GestureDetector(
                  onTap: () => onChanged(design.copyWith(paper: p.id)),
                  child: Column(
                    children: [
                      Container(
                        width: 44,
                        height: 40,
                        decoration: BoxDecoration(
                          color: p.bg,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: sel
                                ? theme.colorScheme.primary
                                : theme.dividerColor,
                            width: sel ? 2.5 : 1,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          'Aa',
                          style: TextStyle(color: p.ink, fontSize: 13),
                        ),
                      ),
                      const SizedBox(height: 2),
                      SizedBox(
                        width: 56,
                        child: Text(
                          p.label(ctx),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.labelSmall,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 4),
        PrismListRow(
          dense: true,
          leading: const Icon(Icons.font_download_outlined),
          title: Text(tr(context, 'Handwriting / font', 'Letra / fuente')),
          subtitle: Text(fontName),
          showChevron: true,
          onTap: () async {
            final pick = await showPrismFontBrowser(
              context,
              current: design.font,
              defaultLabel: tr(context, 'Default', 'Predeterminada'),
            );
            if (pick == null) return;
            if (pick.key != null) await PrismFonts.ensureLoaded(pick.key);
            onChanged(design.copyWith(font: pick.key));
          },
        ),
        PrismListRow(
          dense: true,
          leading: Text(
            stamp?.$2 ?? '▫️',
            style: const TextStyle(fontSize: 22),
          ),
          title: Text(tr(context, 'Stamp', 'Sello')),
          subtitle: Text(
            stamp == null
                ? tr(context, 'No stamp', 'Sin sello')
                : tr(context, 'Tap to change', 'Toca para cambiar'),
          ),
          showChevron: true,
          onTap: () async {
            final id = await showStampPicker(context, design.stamp);
            if (id != null) {
              onChanged(design.copyWith(stamp: id == 'none' ? null : id));
            }
          },
        ),
        label(tr(context, 'Envelope', 'Sobre')),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final e in letterEnvelopes)
              Semantics(
                button: true,
                selected: env?.$1 == e.$1,
                label: tr(context, e.$2, e.$3),
                child: GestureDetector(
                  onTap: () => onChanged(design.copyWith(envelope: e.$1)),
                  child: Container(
                    width: 34,
                    height: 24,
                    decoration: BoxDecoration(
                      color: e.$4,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                        color: env?.$1 == e.$1
                            ? theme.colorScheme.primary
                            : theme.dividerColor,
                        width: env?.$1 == e.$1 ? 2.5 : 1,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

Future<String?> showStampPicker(BuildContext context, String? current) =>
    PrismSheet.show<String>(
      context: context,
      title: tr(context, 'Choose a stamp', 'Elige un sello'),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final s in letterStamps)
              Semantics(
                button: true,
                label: s.$1,
                selected: (current ?? 'none') == s.$1,
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => Navigator.of(ctx).pop(s.$1),
                  child: Container(
                    width: 52,
                    height: 58,
                    decoration: BoxDecoration(
                      color: s.$1 == 'none'
                          ? Theme.of(ctx).colorScheme.surfaceContainerHigh
                          : s.$3,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: (current ?? 'none') == s.$1
                            ? Theme.of(ctx).colorScheme.primary
                            : Colors.transparent,
                        width: 2.5,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: s.$1 == 'none'
                        ? const Icon(Icons.block)
                        : Text(s.$2, style: const TextStyle(fontSize: 26)),
                  ),
                ),
              ),
          ],
        ),
      ),
    );

/// Template gallery grouped by category.
Future<LetterTemplate?> showLetterTemplates(BuildContext context) =>
    PrismSheet.showFullScreen<LetterTemplate>(
      context: context,
      builder: (ctx, scroll) => Column(
        children: [
          PrismSheetTopBar(title: tr(ctx, 'Letter templates', 'Plantillas')),
          Expanded(
            child: ListView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: [
                for (final cat in letterTemplateCategories.entries) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
                    child: Text(
                      tr(ctx, cat.value.$1, cat.value.$2),
                      style: Theme.of(ctx).textTheme.labelLarge,
                    ),
                  ),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final t in letterTemplates.where(
                        (t) => t.category == cat.key,
                      ))
                        _TemplateTile(t),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );

class _TemplateTile extends StatelessWidget {
  const _TemplateTile(this.t);
  final LetterTemplate t;
  @override
  Widget build(BuildContext context) {
    final p = paperById(t.paper);
    final stamp = stampById(t.stamp);
    final font = t.font == null ? null : fontByFamily(t.font!.substring(2));
    return Semantics(
      button: true,
      label: t.label(context),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => Navigator.of(context).pop(t),
        child: Container(
          width: 104,
          height: 96,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: p.bg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Theme.of(context).dividerColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Spacer(),
                  Text(stamp?.$2 ?? '', style: const TextStyle(fontSize: 18)),
                ],
              ),
              const Spacer(),
              Text(
                t.label(context),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: PrismFonts.style(
                  font?.id,
                  TextStyle(color: p.ink, fontSize: 13, height: 1.15),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
