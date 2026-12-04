import 'package:prism_plurality/features/locations/hub/location_meta.dart';
import 'package:prism_plurality/features/locations/hub/location_tracking.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

import 'package:prism_plurality/domain/models/location.dart';
import 'package:prism_plurality/features/calendar/widgets/calendar_colors.dart';
import 'package:prism_plurality/features/locations/providers/location_providers.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/widgets/prism_emoji_picker.dart';
import 'package:prism_plurality/shared/widgets/prism_glass_icon_button.dart';

Future<void> showLocationEditor(
  BuildContext context, {
  SavedLocation? editing,
  double? lat,
  double? lng,
  double? accuracy,
  String? categoryId,
  String? folderId,
}) {
  return PrismSheet.showFullScreen(
    context: context,
    builder: (context, scroll) => LocationEditorSheet(
      editing: editing,
      scrollController: scroll,
      initialLat: lat,
      initialLng: lng,
      initialAccuracy: accuracy,
      initialCategory: categoryId,
      initialFolder: folderId,
    ),
  );
}

/// Quick-start templates for a new place (name, emoji, category).
const _placeTemplates = <(String, String, String, String)>[
  ('🏠', 'Home', 'Casa', 'residential'),
  ('🎓', 'School', 'Escuela', 'education'),
  ('💼', 'Work', 'Trabajo', 'workplace'),
  ('🛒', 'Grocery store', 'Supermercado', 'shopping'),
  ('☕', 'Café', 'Cafetería', 'restaurants'),
  ('🌳', 'Park', 'Parque', 'outdoors'),
  ('🏥', 'Clinic', 'Clínica', 'healthcare'),
  ('🫂', 'Friend’s place', 'Casa de amistades', 'social'),
  ('🛋️', 'Comfort spot', 'Rincón tranquilo', 'comfort'),
  ('🎬', 'Cinema', 'Cine', 'entertainment'),
  ('🚉', 'Station', 'Estación', 'transport'),
  ('🏖️', 'Beach', 'Playa', 'vacation'),
];

/// Create or edit a saved location.
class LocationEditorSheet extends ConsumerStatefulWidget {
  const LocationEditorSheet({
    super.key,
    this.editing,
    this.scrollController,
    this.initialLat,
    this.initialLng,
    this.initialAccuracy,
    this.initialCategory,
    this.initialFolder,
  });

  final SavedLocation? editing;
  final ScrollController? scrollController;
  final double? initialLat;
  final double? initialLng;
  final double? initialAccuracy;
  final String? initialCategory;
  final String? initialFolder;

  @override
  ConsumerState<LocationEditorSheet> createState() =>
      _LocationEditorSheetState();
}

class _LocationEditorSheetState extends ConsumerState<LocationEditorSheet> {
  late final _name = TextEditingController(text: widget.editing?.name ?? '');
  late final _address = TextEditingController(
    text: widget.editing?.address ?? '',
  );
  late final _notes = TextEditingController(text: widget.editing?.notes ?? '');
  late String? _emoji = widget.editing?.emoji ?? '📍';
  late String? _color = widget.editing?.colorHex;
  late bool _favorite = widget.editing?.isFavorite ?? false;
  bool _saving = false;
  late final PlaceMeta _meta = ref.read(
    placeMetaProvider(widget.editing?.id ?? ''),
  );
  late String _category = widget.initialCategory ?? _meta.categoryId;
  late double? _lat = widget.initialLat ?? _meta.lat;
  late double? _lng = widget.initialLng ?? _meta.lng;
  late double? _accuracy = widget.initialAccuracy;
  late double _radius = _meta.radius;
  bool _locating = false;

  Future<void> _useCurrentLocation() async {
    setState(() => _locating = true);
    final pos = await currentPosition();
    if (!mounted) return;
    setState(() {
      _locating = false;
      if (pos != null) {
        _lat = pos.latitude;
        _lng = pos.longitude;
        _accuracy = pos.accuracy;
      }
    });
    if (pos == null) {
      PrismToast.show(
        context,
        message: tr(
          context,
          'Couldn’t get your location. Check that location is on and allowed.',
          'No se pudo obtener tu ubicación. Revisa que esté activada y permitida.',
        ),
      );
    }
  }

  Future<void> _saveMeta(String id) =>
      ref.read(locationHubActionsProvider).savePlace(id, {
        'category': _category,
        'lat': _lat,
        'lng': _lng,
        'radius': _radius.roundToDouble(),
        if (widget.editing == null && widget.initialFolder != null)
          'folder': widget.initialFolder,
      });

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty || _saving) return;
    setState(() => _saving = true);
    final n = ref.read(locationsNotifierProvider.notifier);
    final e = widget.editing;
    if (e == null) {
      final loc = await n.createLocation(
        name: _name.text,
        emoji: _emoji,
        colorHex: _color,
        address: _address.text,
        notes: _notes.text,
        isFavorite: _favorite,
      );
      if (loc != null) await _saveMeta(loc.id);
    } else {
      await _saveMeta(e.id);
      await n.saveLocation(
        e.copyWith(
          name: _name.text.trim(),
          emoji: _emoji,
          colorHex: _color,
          address: _address.text.trim().isEmpty ? null : _address.text.trim(),
          notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
          isFavorite: _favorite,
        ),
      );
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final l10n = context.l10n;
    final ok = await PrismDialog.confirm(
      context: context,
      title: l10n.locationsDeleteTitle,
      message: l10n.locationsDeleteMessage(widget.editing!.name),
      confirmLabel: l10n.delete,
      cancelLabel: l10n.cancel,
      destructive: true,
    );
    if (!ok || !mounted) return;
    await ref.read(locationHubActionsProvider).deletePlace(widget.editing!.id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    return ListenableBuilder(
      listenable: _name,
      builder: (context, _) {
        final canSave = _name.text.trim().isNotEmpty && !_saving;
        return SafeArea(
          child: Column(
            children: [
              PrismSheetTopBar(
                title: widget.editing == null
                    ? l10n.locationsNewTitle
                    : l10n.locationsEditTitle,
                trailing: PrismGlassIconButton(
                  icon: AppIcons.check,
                  tooltip: l10n.save,
                  size: PrismTokens.topBarActionSize,
                  tint: canSave ? theme.colorScheme.primary : null,
                  accentIcon: canSave,
                  onPressed: canSave ? _save : null,
                ),
              ),
              Expanded(
                child: ListView(
                  controller: widget.scrollController,
                  padding: EdgeInsets.fromLTRB(
                    16,
                    8,
                    16,
                    MediaQuery.of(context).viewInsets.bottom + 24,
                  ),
                  children: [
                    Row(
                      children: [
                        Semantics(
                          button: true,
                          label: l10n.locationsChooseIcon,
                          child: InkWell(
                            borderRadius: prismCorners(context, 16),
                            onTap: () async {
                              final picked = await PrismEmojiPicker.showPicker(
                                context,
                              );
                              if (picked != null) {
                                setState(() => _emoji = picked);
                              }
                            },
                            child: Container(
                              width: 56,
                              height: 56,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color:
                                    (parseHexColor(_color) ??
                                            theme.colorScheme.primary)
                                        .withValues(alpha: 0.18),
                                borderRadius: prismCorners(context, 16),
                              ),
                              child: Text(
                                _emoji ?? '📍',
                                style: const TextStyle(fontSize: 28),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: PrismTextField(
                            controller: _name,
                            labelText: l10n.locationsNameLabel,
                            autofocus: widget.editing == null,
                          ),
                        ),
                      ],
                    ),
                    if (widget.editing == null) ...[
                      const SizedBox(height: 14),
                      Text(
                        tr(
                          context,
                          'Start from a template',
                          'Empezar con una plantilla',
                        ),
                        style: theme.textTheme.labelLarge,
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final (emoji, en, es, cat) in _placeTemplates)
                            PrismChip(
                              label: '$emoji ${tr(context, en, es)}',
                              selected: false,
                              onTap: () => setState(() {
                                _emoji = emoji;
                                _category = cat;
                                if (_name.text.trim().isEmpty) {
                                  _name.text = tr(context, en, es);
                                }
                              }),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 16),
                    Text(
                      tr(context, 'Category', 'Categoría'),
                      style: theme.textTheme.labelLarge,
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final c
                            in ref
                                .watch(locationSettingsProvider)
                                .allCategories)
                          PrismChip(
                            label: '${c.emoji} ${c.label(context)}',
                            selected: _category == c.id,
                            onTap: () => setState(() => _category = c.id),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    PrismSurface(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(PhosphorIcons.crosshair(), size: 18),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _lat == null
                                      ? tr(
                                          context,
                                          'No map position yet',
                                          'Aún sin posición en el mapa',
                                        )
                                      : tr(
                                          context,
                                          'Position saved${_accuracy == null ? '' : ' · ±${_accuracy!.round()} m'}',
                                          'Posición guardada${_accuracy == null ? '' : ' · ±${_accuracy!.round()} m'}',
                                        ),
                                  style: theme.textTheme.bodyMedium,
                                ),
                              ),
                              if (_lat != null)
                                PrismIconButton(
                                  icon: PhosphorIcons.x(),
                                  size: 32,
                                  tooltip: tr(
                                    context,
                                    'Remove position',
                                    'Quitar posición',
                                  ),
                                  onPressed: () => setState(() {
                                    _lat = null;
                                    _lng = null;
                                    _accuracy = null;
                                  }),
                                ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            tr(
                              context,
                              'Needed only for the map and optional automatic visit logging. Stays in your encrypted database.',
                              'Solo se usa para el mapa y el registro automático opcional. Queda en tu base de datos cifrada.',
                            ),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          if (currentPositionSupported) ...[
                            const SizedBox(height: 8),
                            PrismButton(
                              label: tr(
                                context,
                                'Use my current location',
                                'Usar mi ubicación actual',
                              ),
                              icon: PhosphorIcons.navigationArrow(),
                              density: PrismControlDensity.compact,
                              isLoading: _locating,
                              onPressed: _useCurrentLocation,
                            ),
                          ],
                          if (_lat != null) ...[
                            const SizedBox(height: 10),
                            Text(
                              tr(
                                context,
                                'Detection radius: ${_radius.round()} m',
                                'Radio de detección: ${_radius.round()} m',
                              ),
                              style: theme.textTheme.labelLarge,
                            ),
                            Slider(
                              value: _radius,
                              min: 50,
                              max: 1000,
                              divisions: 19,
                              label: '${_radius.round()} m',
                              onChanged: (v) => setState(() => _radius = v),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        for (final hex in [null, ...calendarColorSwatches])
                          InkWell(
                            customBorder: prismCircleBorder(context),
                            onTap: () => setState(() => _color = hex),
                            child: Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                borderRadius: prismRound(context),
                                color:
                                    parseHexColor(hex) ??
                                    theme.colorScheme.primary,
                                border: Border.all(
                                  width: 3,
                                  color: _color == hex
                                      ? theme.colorScheme.onSurface
                                      : Colors.transparent,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    PrismTextField(
                      controller: _address,
                      labelText: l10n.locationsAddressLabel,
                      helperText: tr(
                        context,
                        'Optional. Never shown in notifications.',
                        'Opcional. Nunca aparece en notificaciones.',
                      ),
                    ),
                    const SizedBox(height: 12),
                    PrismTextField(
                      controller: _notes,
                      labelText: l10n.locationsNotesLabel,
                      maxLines: 4,
                      minLines: 2,
                    ),
                    const SizedBox(height: 12),
                    PrismSwitchRow(
                      title: l10n.locationsFavorite,
                      icon: AppIcons.star,
                      value: _favorite,
                      onChanged: (v) => setState(() => _favorite = v),
                    ),
                    if (widget.editing != null) ...[
                      const SizedBox(height: 24),
                      PrismButton(
                        label: l10n.delete,
                        tone: PrismButtonTone.destructive,
                        onPressed: _delete,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
