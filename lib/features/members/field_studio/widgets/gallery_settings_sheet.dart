import 'package:prism_plurality/domain/custom_fields/field_gallery_config.dart';
import 'package:prism_plurality/domain/models/custom_field.dart';
import 'package:prism_plurality/features/members/field_studio/providers/field_studio_controller.dart';
import 'package:prism_plurality/features/members/field_studio/services/field_image_refs.dart';
import 'package:prism_plurality/features/members/field_studio/widgets/studio_common.dart';
import 'package:prism_plurality/features/members/widgets/field_gallery_view.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_color_picker_dialog.dart';

String galleryStyleLabel(BuildContext context, FieldGalleryStyle s) =>
    switch (s) {
      FieldGalleryStyle.inline => tr(
        context,
        'Inline (default)',
        'En línea (predeterminado)',
      ),
      FieldGalleryStyle.grid => tr(context, 'Grid', 'Cuadrícula'),
      FieldGalleryStyle.masonry => tr(context, 'Masonry', 'Mosaico'),
      FieldGalleryStyle.horizontal => tr(
        context,
        'Horizontal scroll',
        'Desplazamiento horizontal',
      ),
      FieldGalleryStyle.carousel => tr(context, 'Carousel', 'Carrusel'),
      FieldGalleryStyle.collage => tr(context, 'Collage', 'Collage'),
      FieldGalleryStyle.stack => tr(context, 'Vertical stack', 'Pila vertical'),
      FieldGalleryStyle.polaroid => tr(context, 'Polaroid', 'Polaroid'),
      FieldGalleryStyle.thumbnails => tr(context, 'Thumbnails', 'Miniaturas'),
      FieldGalleryStyle.fullWidth => tr(
        context,
        'Full width',
        'Ancho completo',
      ),
      FieldGalleryStyle.compact => tr(context, 'Compact', 'Compacta'),
    };

/// Edits [field]'s gallery layout. Changes are pending (undoable) until the
/// Studio saves. [previewMarkdown] supplies sample images for the preview.
Future<void> showGallerySettingsSheet(
  BuildContext context,
  CustomField field, {
  String previewMarkdown = '',
}) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (context, controller) => _GallerySettingsSheet(
    field: field,
    previewMarkdown: previewMarkdown,
    scrollController: controller,
  ),
);

class _GallerySettingsSheet extends ConsumerStatefulWidget {
  const _GallerySettingsSheet({
    required this.field,
    required this.previewMarkdown,
    required this.scrollController,
  });

  final CustomField field;
  final String previewMarkdown;
  final ScrollController scrollController;

  @override
  ConsumerState<_GallerySettingsSheet> createState() =>
      _GallerySettingsSheetState();
}

class _GallerySettingsSheetState extends ConsumerState<_GallerySettingsSheet> {
  late FieldGalleryConfig _config = galleryConfigOf(widget.field);

  void _set(FieldGalleryConfig next) => setState(() => _config = next);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = ref.watch(fieldStudioControllerProvider);
    final refs = parseImageRefs(widget.previewMarkdown);
    final c = _config;

    Widget section(String title, Widget child) => Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          child,
        ],
      ),
    );

    Widget chips<T>(
      List<T> values,
      T current,
      String Function(T) label,
      ValueChanged<T> onTap,
    ) => Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final v in values)
          PrismChip(
            label: label(v),
            selected: v == current,
            labelMaxLines: 1,
            onTap: () => onTap(v),
          ),
      ],
    );

    Widget slider(
      String label,
      double value,
      double min,
      double max,
      int divisions,
      ValueChanged<double> onChanged,
    ) => Row(
      children: [
        SizedBox(
          width: 110,
          child: Text(label, style: theme.textTheme.bodyMedium),
        ),
        Expanded(
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            divisions: divisions,
            label: value.round().toString(),
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 32,
          child: Text('${value.round()}', textAlign: TextAlign.end),
        ),
      ],
    );

    final usesColumns = {
      FieldGalleryStyle.grid,
      FieldGalleryStyle.masonry,
      FieldGalleryStyle.collage,
      FieldGalleryStyle.polaroid,
    }.contains(c.style);
    final usesSize = {
      FieldGalleryStyle.horizontal,
      FieldGalleryStyle.carousel,
      FieldGalleryStyle.stack,
      FieldGalleryStyle.thumbnails,
    }.contains(c.style);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PrismSheetTopBar(
          title: tr(
            context,
            'Gallery layout · ${widget.field.name}',
            'Diseño de galería · ${widget.field.name}',
          ),
        ),
        Expanded(
          child: ListView(
            controller: widget.scrollController,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              // Live preview with the field's own images (or tray images).
              PrismSurface(
                padding: const EdgeInsets.all(12),
                child: refs.isEmpty
                    ? Text(
                        tr(
                          context,
                          'Add images to this field to preview the layout.',
                          'Añade imágenes a este campo para ver el diseño.',
                        ),
                        style: theme.textTheme.bodySmall,
                      )
                    : c.isGallery
                    ? FieldGalleryView(
                        refs: refs,
                        config: c,
                        bytesOverride: (tag) => trayBytesFor(state, tag),
                      )
                    : Text(
                        tr(
                          context,
                          'Inline: images stay where they are in the text, exactly as today.',
                          'En línea: las imágenes quedan donde están en el texto, como siempre.',
                        ),
                        style: theme.textTheme.bodySmall,
                      ),
              ),
              section(
                tr(context, 'Style', 'Estilo'),
                chips(
                  FieldGalleryStyle.values,
                  c.style,
                  (s) => galleryStyleLabel(context, s),
                  (v) => _set(c.copyWith(style: v)),
                ),
              ),
              if (c.isGallery) ...[
                section(
                  tr(context, 'Aspect ratio', 'Proporción'),
                  chips(
                    FieldGalleryAspect.values,
                    c.aspect,
                    (a) => switch (a) {
                      FieldGalleryAspect.original => tr(
                        context,
                        'Original',
                        'Original',
                      ),
                      FieldGalleryAspect.square => '1:1',
                      FieldGalleryAspect.portrait => '3:4',
                      FieldGalleryAspect.landscape => '4:3',
                      FieldGalleryAspect.wide => '16:9',
                    },
                    (v) => _set(c.copyWith(aspect: v)),
                  ),
                ),
                if (usesColumns)
                  section(
                    tr(context, 'Columns', 'Columnas'),
                    slider(
                      tr(context, 'Columns', 'Columnas'),
                      c.columns.toDouble(),
                      1,
                      6,
                      5,
                      (v) => _set(c.copyWith(columns: v.round())),
                    ),
                  ),
                if (usesSize)
                  section(
                    tr(context, 'Image size', 'Tamaño de imagen'),
                    chips(
                      FieldGalleryImageSize.values,
                      c.imageSize,
                      (s) => switch (s) {
                        FieldGalleryImageSize.small => tr(
                          context,
                          'Small',
                          'Pequeño',
                        ),
                        FieldGalleryImageSize.medium => tr(
                          context,
                          'Medium',
                          'Mediano',
                        ),
                        FieldGalleryImageSize.large => tr(
                          context,
                          'Large',
                          'Grande',
                        ),
                      },
                      (v) => _set(c.copyWith(imageSize: v)),
                    ),
                  ),
                section(
                  tr(context, 'Shape & spacing', 'Forma y espaciado'),
                  Column(
                    children: [
                      slider(
                        tr(context, 'Spacing', 'Espaciado'),
                        c.spacing,
                        0,
                        32,
                        16,
                        (v) => _set(c.copyWith(spacing: v.roundToDouble())),
                      ),
                      slider(
                        tr(context, 'Corners', 'Esquinas'),
                        c.cornerRadius,
                        0,
                        32,
                        16,
                        (v) =>
                            _set(c.copyWith(cornerRadius: v.roundToDouble())),
                      ),
                    ],
                  ),
                ),
                section(
                  tr(context, 'Alignment', 'Alineación'),
                  chips(
                    FieldGalleryAlignment.values,
                    c.alignment,
                    (a) => switch (a) {
                      FieldGalleryAlignment.start => tr(
                        context,
                        'Start',
                        'Inicio',
                      ),
                      FieldGalleryAlignment.center => tr(
                        context,
                        'Center',
                        'Centro',
                      ),
                      FieldGalleryAlignment.end => tr(context, 'End', 'Final'),
                    },
                    (v) => _set(c.copyWith(alignment: v)),
                  ),
                ),
                section(
                  tr(context, 'Text', 'Texto'),
                  chips(
                    FieldGalleryTextPosition.values,
                    c.textPosition,
                    (p) => p == FieldGalleryTextPosition.above
                        ? tr(context, 'Text above images', 'Texto encima')
                        : tr(context, 'Text below images', 'Texto debajo'),
                    (v) => _set(c.copyWith(textPosition: v)),
                  ),
                ),
                const SizedBox(height: 8),
                PrismSwitchRow(
                  title: tr(context, 'Show captions', 'Mostrar leyendas'),
                  subtitle: tr(
                    context,
                    "Uses each image's alt text",
                    'Usa el texto alternativo',
                  ),
                  value: c.showCaptions,
                  onChanged: (v) => _set(c.copyWith(showCaptions: v)),
                ),
                PrismSwitchRow(
                  title: tr(
                    context,
                    'Tap to view fullscreen',
                    'Tocar para pantalla completa',
                  ),
                  value: c.allowFullscreen,
                  onChanged: (v) => _set(c.copyWith(allowFullscreen: v)),
                ),
                PrismSwitchRow(
                  title: tr(
                    context,
                    'Collapse long galleries',
                    'Contraer galerías largas',
                  ),
                  subtitle: c.collapsedCount == null
                      ? tr(context, 'Always show every image', 'Mostrar todas')
                      : tr(
                          context,
                          'Show ${c.collapsedCount} until expanded',
                          'Mostrar ${c.collapsedCount} hasta expandir',
                        ),
                  value: c.collapsedCount != null,
                  onChanged: (v) => _set(
                    v
                        ? c.copyWith(collapsedCount: 6)
                        : c.copyWith(clearCollapsedCount: true),
                  ),
                ),
                if (c.collapsedCount != null)
                  slider(
                    tr(context, 'Show first', 'Mostrar primeras'),
                    c.collapsedCount!.toDouble(),
                    1,
                    24,
                    23,
                    (v) => _set(c.copyWith(collapsedCount: v.round())),
                  ),
                PrismSwitchRow(
                  title: tr(context, 'Borders', 'Bordes'),
                  value: c.showBorder,
                  onChanged: (v) => _set(c.copyWith(showBorder: v)),
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (c.showBorder)
                      _ColorButton(
                        label: tr(context, 'Border color', 'Color del borde'),
                        hex: c.borderColorHex,
                        onPicked: (hex) => _set(
                          hex == null
                              ? c.copyWith(clearBorderColor: true)
                              : c.copyWith(borderColorHex: hex),
                        ),
                      ),
                    _ColorButton(
                      label: tr(context, 'Background', 'Fondo'),
                      hex: c.backgroundColorHex,
                      onPicked: (hex) => _set(
                        hex == null
                            ? c.copyWith(clearBackgroundColor: true)
                            : c.copyWith(backgroundColorHex: hex),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: PrismButton(
                    label: tr(context, 'Cancel', 'Cancelar'),
                    tone: PrismButtonTone.outlined,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: PrismButton(
                    label: tr(context, 'Apply', 'Aplicar'),
                    tone: PrismButtonTone.filled,
                    onPressed: () {
                      ref
                          .read(fieldStudioControllerProvider.notifier)
                          .setGallery(widget.field.id, _config);
                      Navigator.of(context).pop();
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ColorButton extends StatelessWidget {
  const _ColorButton({
    required this.label,
    required this.hex,
    required this.onPicked,
  });

  final String label;
  final String? hex;
  final ValueChanged<String?> onPicked;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Color? color;
    if (hex != null) {
      color = Color(int.parse('FF${hex!.substring(1)}', radix: 16));
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        PrismButton(
          label: label,
          density: PrismControlDensity.compact,
          icon: AppIcons.palette,
          onPressed: () async {
            final picked = await showPrismColorPickerDialog(
              context: context,
              initialColor: color ?? theme.colorScheme.primary,
            );
            if (picked == null) return;
            onPicked(picked);
          },
        ),
        if (color != null) ...[
          const SizedBox(width: 6),
          Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(color: theme.colorScheme.outline),
            ),
          ),
          IconButton(
            tooltip: tr(context, 'Clear', 'Quitar'),
            icon: Icon(AppIcons.clear, size: 16),
            onPressed: () => onPicked(null),
          ),
        ],
      ],
    );
  }
}
