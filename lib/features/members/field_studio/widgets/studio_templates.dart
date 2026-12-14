import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:prism_plurality/domain/custom_fields/field_gallery_config.dart';
import 'package:prism_plurality/features/members/field_studio/providers/field_studio_controller.dart';
import 'package:prism_plurality/features/members/field_studio/providers/studio_fields.dart';
import 'package:prism_plurality/features/members/field_studio/widgets/gallery_settings_sheet.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// A reusable starting point for an image-friendly long-text field: a name,
/// an icon, a short description of what it's for, and a gallery layout.
/// Applying one creates an ordinary Prism custom field — it never writes into
/// any alter's profile on its own, so nothing existing is overwritten.
class StudioFieldTemplate {
  const StudioFieldTemplate({
    required this.name,
    required this.emoji,
    required this.description,
    required this.gallery,
    this.custom = false,
  });

  final String name;
  final String emoji;
  final String description;
  final FieldGalleryConfig gallery;
  final bool custom;

  Map<String, dynamic> toJson() => {
    'name': name,
    'emoji': emoji,
    'description': description,
    'gallery': gallery.toJson(),
  };

  factory StudioFieldTemplate.fromJson(Map<String, dynamic> json) =>
      StudioFieldTemplate(
        name: json['name'] as String? ?? 'Template',
        emoji: json['emoji'] as String? ?? '🖼️',
        description: json['description'] as String? ?? '',
        gallery: json['gallery'] is Map
            ? FieldGalleryConfig.fromJson(
                Map<String, dynamic>.from(json['gallery'] as Map),
              )
            : FieldGalleryConfig.defaults,
        custom: true,
      );
}

const _g = FieldGalleryConfig.new;

final builtInFieldTemplates = <StudioFieldTemplate>[
  StudioFieldTemplate(
    name: 'Appearance References',
    emoji: '🪞',
    description: 'Reference images for how this alter looks.',
    gallery: _g(style: FieldGalleryStyle.masonry, columns: 3),
  ),
  StudioFieldTemplate(
    name: 'Source Memories',
    emoji: '📼',
    description: 'Images connected to source material or memories.',
    gallery: _g(style: FieldGalleryStyle.horizontal, showCaptions: true),
  ),
  StudioFieldTemplate(
    name: 'Moodboard',
    emoji: '🎨',
    description: 'A collage of colours, textures and vibes.',
    gallery: _g(style: FieldGalleryStyle.collage, columns: 3, spacing: 4),
  ),
  StudioFieldTemplate(
    name: 'Fashion & Outfits',
    emoji: '👗',
    description: 'Clothing, outfits and style inspiration.',
    gallery: _g(
      style: FieldGalleryStyle.grid,
      columns: 3,
      aspect: FieldGalleryAspect.portrait,
    ),
  ),
  StudioFieldTemplate(
    name: 'Favorite Characters',
    emoji: '⭐',
    description: 'Characters this alter loves.',
    gallery: _g(
      style: FieldGalleryStyle.polaroid,
      columns: 3,
      showCaptions: true,
    ),
  ),
  StudioFieldTemplate(
    name: 'Comfort Characters',
    emoji: '🧸',
    description: 'Characters that bring comfort.',
    gallery: _g(
      style: FieldGalleryStyle.polaroid,
      columns: 2,
      showCaptions: true,
    ),
  ),
  StudioFieldTemplate(
    name: 'Personal Artwork',
    emoji: '🖌️',
    description: 'Art this alter made.',
    gallery: _g(style: FieldGalleryStyle.carousel, showCaptions: true),
  ),
  StudioFieldTemplate(
    name: 'Headspace Appearance',
    emoji: '🌌',
    description: 'How this alter appears in headspace.',
    gallery: _g(style: FieldGalleryStyle.fullWidth),
  ),
  StudioFieldTemplate(
    name: 'Favorite Places',
    emoji: '🗺️',
    description: 'Places, real or imagined.',
    gallery: _g(
      style: FieldGalleryStyle.grid,
      columns: 2,
      aspect: FieldGalleryAspect.landscape,
      showCaptions: true,
    ),
  ),
  StudioFieldTemplate(
    name: 'Personal Aesthetics',
    emoji: '✨',
    description: 'The aesthetic this alter identifies with.',
    gallery: _g(style: FieldGalleryStyle.masonry, columns: 4, spacing: 4),
  ),
  StudioFieldTemplate(
    name: 'Collections',
    emoji: '🗃️',
    description: 'Things this alter collects.',
    gallery: _g(style: FieldGalleryStyle.thumbnails),
  ),
  StudioFieldTemplate(
    name: 'Profile Decorations',
    emoji: '🎀',
    description: 'Small decorative images for the profile.',
    gallery: _g(
      style: FieldGalleryStyle.compact,
      alignment: FieldGalleryAlignment.center,
    ),
  ),
  StudioFieldTemplate(
    name: 'Interests & Hobbies',
    emoji: '🎧',
    description: 'Hobbies, fandoms and interests.',
    gallery: _g(
      style: FieldGalleryStyle.grid,
      columns: 4,
      aspect: FieldGalleryAspect.square,
      showCaptions: true,
    ),
  ),
  StudioFieldTemplate(
    name: 'Photo Album',
    emoji: '📷',
    description: 'A general photo album.',
    gallery: _g(style: FieldGalleryStyle.grid, columns: 3, collapsedCount: 9),
  ),
  StudioFieldTemplate(
    name: 'Personal Memories',
    emoji: '💭',
    description: 'Moments worth remembering.',
    gallery: _g(style: FieldGalleryStyle.stack, showCaptions: true),
  ),
];

const _prefsKey = 'fieldStudio.customTemplates';

Future<List<StudioFieldTemplate>> loadCustomTemplates() async {
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getStringList(_prefsKey) ?? const [];
  final out = <StudioFieldTemplate>[];
  for (final s in raw) {
    try {
      out.add(
        StudioFieldTemplate.fromJson(jsonDecode(s) as Map<String, dynamic>),
      );
    } catch (_) {
      // Skip unreadable entries rather than failing the whole list.
    }
  }
  return out;
}

Future<void> saveCustomTemplate(StudioFieldTemplate t) async {
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getStringList(_prefsKey) ?? <String>[];
  final existing = await loadCustomTemplates();
  final kept = [
    for (var i = 0; i < existing.length; i++)
      if (existing[i].name != t.name) raw[i],
  ];
  await prefs.setStringList(_prefsKey, [...kept, jsonEncode(t.toJson())]);
}

Future<void> deleteCustomTemplate(String name) async {
  final prefs = await SharedPreferences.getInstance();
  final existing = await loadCustomTemplates();
  await prefs.setStringList(_prefsKey, [
    for (final t in existing)
      if (t.name != name) jsonEncode(t.toJson()),
  ]);
}

/// "New field" sheet: blank field or one of the templates. Returns the id of
/// the queued field (or of an existing field with the same name, which is
/// reused instead of creating a duplicate).
Future<String?> showNewFieldSheet(BuildContext context, WidgetRef ref) async {
  final custom = await loadCustomTemplates();
  if (!context.mounted) return null;
  final choice = await PrismSheet.showFullScreen<Object>(
    context: context,
    builder: (context, controller) =>
        _NewFieldSheet(custom: custom, scrollController: controller),
  );
  if (choice == null || !context.mounted) return null;

  final controller = ref.read(fieldStudioControllerProvider.notifier);
  final fields = ref.read(studioFieldsProvider);
  if (choice is StudioFieldTemplate) {
    for (final e in fields) {
      if (e.field.name.trim().toLowerCase() == choice.name.toLowerCase()) {
        final apply = await PrismDialog.confirm(
          context: context,
          title: tr(context, 'Field already exists', 'El campo ya existe'),
          message: tr(
            context,
            '"${e.field.name}" already exists. Apply this template\'s gallery '
                'layout to it instead? Its content is not changed.',
            '"${e.field.name}" ya existe. ¿Aplicar el diseño de la plantilla? '
                'Su contenido no cambia.',
          ),
          confirmLabel: tr(context, 'Apply layout', 'Aplicar diseño'),
          cancelLabel: tr(context, 'Just open it', 'Solo abrirlo'),
        );
        if (apply && e.supportsImages) {
          controller.setGallery(e.field.id, choice.gallery);
        }
        return e.field.id;
      }
    }
    return controller.createField(
      name: choice.name,
      emoji: choice.emoji,
      gallery: choice.gallery,
    );
  }
  if (choice is String && choice.trim().isNotEmpty) {
    return controller.createField(name: choice.trim());
  }
  return null;
}

class _NewFieldSheet extends StatefulWidget {
  const _NewFieldSheet({required this.custom, required this.scrollController});

  final List<StudioFieldTemplate> custom;
  final ScrollController scrollController;

  @override
  State<_NewFieldSheet> createState() => _NewFieldSheetState();
}

class _NewFieldSheetState extends State<_NewFieldSheet> {
  final _name = TextEditingController();
  late List<StudioFieldTemplate> _custom = widget.custom;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget row(StudioFieldTemplate t) => PrismListRow(
      dense: true,
      leading: Text(t.emoji, style: const TextStyle(fontSize: 22)),
      title: Text(t.name),
      subtitle: Text(
        '${galleryStyleLabel(context, t.gallery.style)}'
        '${t.description.isEmpty ? '' : ' · ${t.description}'}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: t.custom
          ? IconButton(
              tooltip: tr(context, 'Delete template', 'Eliminar plantilla'),
              icon: Icon(AppIcons.deleteOutline, size: 18),
              onPressed: () async {
                await deleteCustomTemplate(t.name);
                final next = await loadCustomTemplates();
                if (mounted) setState(() => _custom = next);
              },
            )
          : null,
      onTap: () => Navigator.of(context).pop(t),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PrismSheetTopBar(title: tr(context, 'New custom field', 'Nuevo campo')),
        Expanded(
          child: ListView(
            controller: widget.scrollController,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              Text(
                tr(
                  context,
                  'Creates a regular long-text custom field (the same kind as '
                      'Settings → Custom Fields). It only appears on a profile '
                      'once that alter has content in it.',
                  'Crea un campo de texto largo normal (igual que en Ajustes → '
                      'Campos). Solo aparece en un perfil cuando tiene contenido.',
                ),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: PrismTextField(
                      controller: _name,
                      hintText: tr(context, 'Field name', 'Nombre del campo'),
                      onSubmitted: (v) => Navigator.of(context).pop(v),
                    ),
                  ),
                  const SizedBox(width: 8),
                  PrismButton(
                    label: tr(context, 'Create', 'Crear'),
                    tone: PrismButtonTone.filled,
                    onPressed: () => Navigator.of(context).pop(_name.text),
                  ),
                ],
              ),
              if (_custom.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  tr(context, 'My templates', 'Mis plantillas'),
                  style: theme.textTheme.labelMedium,
                ),
                for (final t in _custom) row(t),
              ],
              const SizedBox(height: 16),
              Text(
                tr(context, 'Templates', 'Plantillas'),
                style: theme.textTheme.labelMedium,
              ),
              for (final t in builtInFieldTemplates) row(t),
            ],
          ),
        ),
      ],
    );
  }
}
