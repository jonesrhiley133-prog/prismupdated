import 'package:prism_plurality/domain/models/custom_field.dart';
import 'package:prism_plurality/domain/models/custom_field_type_config.dart';

/// How a long-text custom field lays out the images it references.
///
/// [inline] is the classic behaviour (images flow inside the markdown exactly
/// where they were written) and is what every field uses until someone picks a
/// gallery style in Custom Field Studio.
enum FieldGalleryStyle {
  inline,
  grid,
  masonry,
  horizontal,
  carousel,
  collage,
  stack,
  polaroid,
  thumbnails,
  fullWidth,
  compact,
}

enum FieldGalleryAspect { original, square, portrait, landscape, wide }

enum FieldGalleryImageSize { small, medium, large }

enum FieldGalleryAlignment { start, center, end }

/// Where the field's text sits relative to its gallery.
enum FieldGalleryTextPosition { above, below }

/// Per-field gallery display settings.
///
/// Stored under [storageKey] inside the field's existing
/// [LongTextConfig.extra] map — no schema change, no new synced table. The
/// config codec already round-trips unknown `extra` keys, and the regular
/// field editor preserves `extra` on save, so older app versions and peers
/// keep the setting intact and simply render images inline.
class FieldGalleryConfig {
  const FieldGalleryConfig({
    this.style = FieldGalleryStyle.inline,
    this.columns = 3,
    this.spacing = 8,
    this.cornerRadius = 12,
    this.aspect = FieldGalleryAspect.original,
    this.imageSize = FieldGalleryImageSize.medium,
    this.showBorder = false,
    this.borderColorHex,
    this.backgroundColorHex,
    this.showCaptions = false,
    this.alignment = FieldGalleryAlignment.start,
    this.collapsedCount,
    this.allowFullscreen = true,
    this.textPosition = FieldGalleryTextPosition.above,
  });

  static const storageKey = 'studioGallery';
  static const defaults = FieldGalleryConfig();

  final FieldGalleryStyle style;

  /// Grid/masonry/collage/thumbnail/polaroid column count (1–6).
  final int columns;

  /// Gap between images in logical pixels (0–32).
  final double spacing;

  /// Corner radius in logical pixels (0–32).
  final double cornerRadius;
  final FieldGalleryAspect aspect;

  /// Height basis for horizontal, carousel and stack layouts.
  final FieldGalleryImageSize imageSize;
  final bool showBorder;

  /// `#RRGGBB`; null = theme outline colour.
  final String? borderColorHex;

  /// `#RRGGBB`; null = no background panel.
  final String? backgroundColorHex;

  /// Show each image's alt text as a caption.
  final bool showCaptions;
  final FieldGalleryAlignment alignment;

  /// When set, only this many images show until the viewer expands the
  /// gallery ("Show all"). Null = always show everything.
  final int? collapsedCount;

  /// Tapping an image opens the fullscreen viewer.
  final bool allowFullscreen;
  final FieldGalleryTextPosition textPosition;

  bool get isGallery => style != FieldGalleryStyle.inline;

  double? get aspectRatio => switch (aspect) {
    FieldGalleryAspect.original => null,
    FieldGalleryAspect.square => 1,
    FieldGalleryAspect.portrait => 3 / 4,
    FieldGalleryAspect.landscape => 4 / 3,
    FieldGalleryAspect.wide => 16 / 9,
  };

  double get rowHeight => switch (imageSize) {
    FieldGalleryImageSize.small => 96,
    FieldGalleryImageSize.medium => 160,
    FieldGalleryImageSize.large => 240,
  };

  FieldGalleryConfig copyWith({
    FieldGalleryStyle? style,
    int? columns,
    double? spacing,
    double? cornerRadius,
    FieldGalleryAspect? aspect,
    FieldGalleryImageSize? imageSize,
    bool? showBorder,
    String? borderColorHex,
    bool clearBorderColor = false,
    String? backgroundColorHex,
    bool clearBackgroundColor = false,
    bool? showCaptions,
    FieldGalleryAlignment? alignment,
    int? collapsedCount,
    bool clearCollapsedCount = false,
    bool? allowFullscreen,
    FieldGalleryTextPosition? textPosition,
  }) {
    return FieldGalleryConfig(
      style: style ?? this.style,
      columns: columns ?? this.columns,
      spacing: spacing ?? this.spacing,
      cornerRadius: cornerRadius ?? this.cornerRadius,
      aspect: aspect ?? this.aspect,
      imageSize: imageSize ?? this.imageSize,
      showBorder: showBorder ?? this.showBorder,
      borderColorHex: clearBorderColor
          ? null
          : (borderColorHex ?? this.borderColorHex),
      backgroundColorHex: clearBackgroundColor
          ? null
          : (backgroundColorHex ?? this.backgroundColorHex),
      showCaptions: showCaptions ?? this.showCaptions,
      alignment: alignment ?? this.alignment,
      collapsedCount: clearCollapsedCount
          ? null
          : (collapsedCount ?? this.collapsedCount),
      allowFullscreen: allowFullscreen ?? this.allowFullscreen,
      textPosition: textPosition ?? this.textPosition,
    );
  }

  Map<String, dynamic> toJson() => {
    'style': style.name,
    'columns': columns,
    'spacing': spacing,
    'cornerRadius': cornerRadius,
    'aspect': aspect.name,
    'imageSize': imageSize.name,
    'showBorder': showBorder,
    if (borderColorHex != null) 'borderColorHex': borderColorHex,
    if (backgroundColorHex != null) 'backgroundColorHex': backgroundColorHex,
    'showCaptions': showCaptions,
    'alignment': alignment.name,
    if (collapsedCount != null) 'collapsedCount': collapsedCount,
    'allowFullscreen': allowFullscreen,
    'textPosition': textPosition.name,
  };

  /// Lenient decode: unknown/malformed values fall back to defaults so a
  /// newer peer's payload never breaks rendering here.
  factory FieldGalleryConfig.fromJson(Map<String, dynamic> json) {
    T pick<T extends Enum>(List<T> values, Object? raw, T fallback) {
      for (final v in values) {
        if (v.name == raw) return v;
      }
      return fallback;
    }

    double num_(Object? raw, double fallback, double min, double max) =>
        raw is num ? raw.toDouble().clamp(min, max) : fallback;

    String? hex(Object? raw) =>
        raw is String && RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(raw)
        ? raw
        : null;

    final collapsed = json['collapsedCount'];
    return FieldGalleryConfig(
      style: pick(FieldGalleryStyle.values, json['style'], defaults.style),
      columns: num_(json['columns'], 3, 1, 6).round(),
      spacing: num_(json['spacing'], 8, 0, 32),
      cornerRadius: num_(json['cornerRadius'], 12, 0, 32),
      aspect: pick(FieldGalleryAspect.values, json['aspect'], defaults.aspect),
      imageSize: pick(
        FieldGalleryImageSize.values,
        json['imageSize'],
        defaults.imageSize,
      ),
      showBorder: json['showBorder'] == true,
      borderColorHex: hex(json['borderColorHex']),
      backgroundColorHex: hex(json['backgroundColorHex']),
      showCaptions: json['showCaptions'] == true,
      alignment: pick(
        FieldGalleryAlignment.values,
        json['alignment'],
        defaults.alignment,
      ),
      collapsedCount: collapsed is num && collapsed >= 1
          ? collapsed.round()
          : null,
      allowFullscreen: json['allowFullscreen'] != false,
      textPosition: pick(
        FieldGalleryTextPosition.values,
        json['textPosition'],
        defaults.textPosition,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is FieldGalleryConfig && _mapEquals(toJson(), other.toJson());

  @override
  int get hashCode =>
      Object.hashAll(toJson().entries.map((e) => Object.hash(e.key, e.value)));

  static bool _mapEquals(Map<String, dynamic> a, Map<String, dynamic> b) {
    if (a.length != b.length) return false;
    for (final e in a.entries) {
      if (b[e.key] != e.value) return false;
    }
    return true;
  }
}

/// Whether [field] can hold images (only long text renders block images).
bool fieldSupportsImages(CustomField field) =>
    (field.fieldTypeId ?? _legacyTypeId(field.fieldType)) == 'long_text';

String _legacyTypeId(CustomFieldType type) => switch (type) {
  CustomFieldType.text => 'text',
  CustomFieldType.color => 'color',
  CustomFieldType.date => 'date',
  CustomFieldType.longText => 'long_text',
  CustomFieldType.choice => 'choice',
};

/// Reads the gallery config stored on [field], or [FieldGalleryConfig.defaults]
/// (inline) when none is set.
FieldGalleryConfig galleryConfigOf(CustomField field) {
  final config = field.typeConfig;
  if (config is! LongTextConfig) return FieldGalleryConfig.defaults;
  final raw = config.extra[FieldGalleryConfig.storageKey];
  if (raw is! Map) return FieldGalleryConfig.defaults;
  return FieldGalleryConfig.fromJson(Map<String, dynamic>.from(raw));
}

/// Returns the [LongTextConfig] to write so [field] carries [gallery], keeping
/// its header icon, title visibility and every other forward-compat key.
/// Returns null when the field's stored config can't be safely rewritten
/// (an unrecognised future config shape is preserved untouched instead).
LongTextConfig? longTextConfigWithGallery(
  CustomField field,
  FieldGalleryConfig gallery,
) {
  if (field.unknownTypeConfigRaw != null) return null;
  final existing = field.typeConfig;
  if (existing != null && existing is! LongTextConfig) return null;
  final base = existing is LongTextConfig ? existing : const LongTextConfig();
  final extra = Map<String, dynamic>.from(base.extra);
  if (gallery.isGallery) {
    extra[FieldGalleryConfig.storageKey] = gallery.toJson();
  } else {
    extra.remove(FieldGalleryConfig.storageKey);
  }
  return base.copyWith(extra: extra);
}
