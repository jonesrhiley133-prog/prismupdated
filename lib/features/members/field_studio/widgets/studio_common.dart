import 'dart:typed_data';

import 'package:prism_plurality/domain/models/media_attachment.dart';
import 'package:prism_plurality/features/members/field_studio/providers/field_studio_controller.dart';
import 'package:prism_plurality/features/members/providers/bio_image_providers.dart';
import 'package:prism_plurality/features/members/widgets/field_gallery_view.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Unsaved tray bytes for [tag], so previews can show images before they are
/// added to the library.
Uint8List? trayBytesFor(FieldStudioState state, String tag) {
  for (final t in state.tray) {
    if (t.tag == tag && t.bytes != null) return t.bytes;
  }
  return null;
}

/// A square thumbnail for a library tag (or an unsaved tray image).
class StudioTagThumb extends ConsumerWidget {
  const StudioTagThumb({
    super.key,
    required this.tag,
    this.size = 56,
    this.radius = 8,
  });

  final String tag;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bytes = ref.watch(
      fieldStudioControllerProvider.select((s) => trayBytesFor(s, tag)),
    );
    MediaAttachment? attachment;
    if (bytes == null) {
      final library = ref.watch(imageLibraryProvider).value ?? const [];
      for (final a in library) {
        if (a.tag == tag) {
          attachment = a;
          break;
        }
      }
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox.square(
        dimension: size,
        child: bytes == null && attachment == null
            ? ColoredBox(
                color: Theme.of(context).colorScheme.errorContainer,
                child: Icon(
                  AppIcons.imageBroken,
                  size: size * 0.4,
                  color: Theme.of(context).colorScheme.onErrorContainer,
                ),
              )
            : GalleryImage(attachment: attachment, overrideBytes: bytes),
      ),
    );
  }
}

/// Thumbnail for a tray entry.
class TrayThumb extends StatelessWidget {
  const TrayThumb({super.key, required this.image, this.radius = 10});

  final TrayImage image;
  final double radius;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: GalleryImage(attachment: image.library, overrideBytes: image.bytes),
  );
}

/// Small rounded count badge (images in a field, pending changes…).
class StudioCountBadge extends StatelessWidget {
  const StudioCountBadge({super.key, required this.count, this.accent = false});

  final int count;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: accent ? scheme.primary : lookFillOf(context, scheme.surfaceContainerHighest),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        '$count',
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: accent ? scheme.onPrimary : scheme.onSurfaceVariant,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Multi-select picker over the shared image library (every image already used
/// by any profile, note or the Media Manager). Returns the chosen images.
Future<List<MediaAttachment>> showLibraryMultiPicker(
  BuildContext context,
  WidgetRef ref,
) async {
  final library = await readImageLibrarySnapshot(
    ref,
    useCachedValueOnError: true,
  );
  if (!context.mounted) return const [];
  if (library.isEmpty) {
    PrismToast.show(
      context,
      message: tr(
        context,
        'The Prism image library is empty',
        'La biblioteca de imágenes está vacía',
      ),
    );
    return const [];
  }
  final picked = await PrismSheet.showFullScreen<List<MediaAttachment>>(
    context: context,
    builder: (context, controller) =>
        _LibraryMultiPicker(library: library, scrollController: controller),
  );
  return picked ?? const [];
}

class _LibraryMultiPicker extends StatefulWidget {
  const _LibraryMultiPicker({
    required this.library,
    required this.scrollController,
  });

  final List<MediaAttachment> library;
  final ScrollController scrollController;

  @override
  State<_LibraryMultiPicker> createState() => _LibraryMultiPickerState();
}

class _LibraryMultiPickerState extends State<_LibraryMultiPicker> {
  final _selected = <String>{};
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final q = _query.trim().toLowerCase();
    final items = q.isEmpty
        ? widget.library
        : widget.library.where((a) => a.tag.toLowerCase().contains(q)).toList();
    return Column(
      children: [
        PrismSheetTopBar(
          title: tr(context, 'Prism library', 'Biblioteca de Prism'),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: Row(
            children: [
              Expanded(
                child: PrismTextField(
                  hintText: tr(context, 'Search tags', 'Buscar etiquetas'),
                  prefixIcon: Icon(AppIcons.search, size: 18),
                  isDense: true,
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              const SizedBox(width: 8),
              PrismButton(
                label: _selected.length == items.length && items.isNotEmpty
                    ? tr(context, 'None', 'Ninguna')
                    : tr(context, 'All', 'Todas'),
                density: PrismControlDensity.compact,
                onPressed: () => setState(() {
                  if (_selected.length == items.length) {
                    _selected.clear();
                  } else {
                    _selected.addAll(items.map((a) => a.id));
                  }
                }),
              ),
            ],
          ),
        ),
        Expanded(
          child: GridView.builder(
            controller: widget.scrollController,
            padding: const EdgeInsets.all(12),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 140,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
            ),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final a = items[index];
              final selected = _selected.contains(a.id);
              return GestureDetector(
                onTap: () => setState(() {
                  if (!_selected.remove(a.id)) _selected.add(a.id);
                }),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: GalleryImage(attachment: a),
                    ),
                    if (selected)
                      DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: theme.colorScheme.primary,
                            width: 3,
                          ),
                        ),
                      ),
                    Positioned(
                      top: 4,
                      right: 4,
                      child: _CheckDot(selected: selected),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 2,
                        ),
                        color: Colors.black45,
                        child: Text(
                          a.tag,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: PrismButton(
              label: _selected.isEmpty
                  ? tr(context, 'Select images', 'Selecciona imágenes')
                  : tr(
                      context,
                      'Add ${_selected.length} to tray',
                      'Añadir ${_selected.length} a la bandeja',
                    ),
              tone: PrismButtonTone.filled,
              expanded: true,
              enabled: _selected.isNotEmpty,
              onPressed: () => Navigator.of(context).pop([
                for (final a in widget.library)
                  if (_selected.contains(a.id)) a,
              ]),
            ),
          ),
        ),
      ],
    );
  }
}

class _CheckDot extends StatelessWidget {
  const _CheckDot({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? scheme.primary : Colors.black38,
        border: Border.all(color: Colors.white, width: 1.5),
      ),
      child: selected
          ? Icon(AppIcons.check, size: 14, color: scheme.onPrimary)
          : null,
    );
  }
}

/// Public check overlay used by tray tiles.
class StudioCheckDot extends StatelessWidget {
  const StudioCheckDot({super.key, required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) => _CheckDot(selected: selected);
}
