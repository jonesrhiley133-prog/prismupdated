import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:prism_plurality/features/media_hub/media_data.dart';
import 'package:prism_plurality/features/media_hub/views/media_widgets.dart';
import 'package:prism_plurality/features/social/services/social_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/utils/prism_image_picker.dart';

/// Opens the editor. Edits never touch the original: the result is saved as
/// a new item that remembers its source and recipe, so it can be re-edited
/// from the original later.
Future<void> openImageEditor(
  BuildContext context,
  WidgetRef ref,
  MediaEntry e,
) async {
  // Re-editing an edited copy starts from its original with the old recipe.
  final from = e.meta?.str('editedFrom');
  final sourceEntry = from == null
      ? e
      : (ref.read(mediaEntryProvider(from)) ?? e);
  final bytes = await loadMediaBytes(ref, sourceEntry);
  if (!context.mounted) return;
  if (bytes == null) {
    PrismToast.error(
      context,
      message: tr(
        context,
        'This image isn\'t on this device.',
        'Esta imagen no está en este dispositivo.',
      ),
    );
    return;
  }
  final recipe = from == null
      ? null
      : ImageRecipe.fromJson(e.meta?.fields['edits']);
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => MediaEditorScreen(
        bytes: bytes,
        source: sourceEntry,
        editing: from == null ? null : e,
        recipe: recipe,
      ),
    ),
  );
}

class TextLayer {
  TextLayer({
    required this.text,
    this.pos = const Offset(0.5, 0.5),
    this.color = 0xFFFFFFFF,
    this.size = 0.08,
    this.bold = true,
  });
  String text;
  Offset pos;
  int color;
  double size;
  bool bold;
  Map<String, Object?> toJson() => {
    't': text,
    'x': pos.dx,
    'y': pos.dy,
    'c': color,
    's': size,
    'b': bold,
  };
  static TextLayer fromJson(Map m) => TextLayer(
    text: '${m['t'] ?? ''}',
    pos: Offset(
      (m['x'] as num?)?.toDouble() ?? .5,
      (m['y'] as num?)?.toDouble() ?? .5,
    ),
    color: (m['c'] as num?)?.toInt() ?? 0xFFFFFFFF,
    size: (m['s'] as num?)?.toDouble() ?? .08,
    bold: m['b'] != false,
  );
}

class Stroke {
  Stroke(this.color, this.width, [List<Offset>? pts]) : points = pts ?? [];
  final int color;
  final double width;
  final List<Offset> points;
  Map<String, Object?> toJson() => {
    'c': color,
    'w': width,
    'p': [
      for (final o in points)
        [
          double.parse(o.dx.toStringAsFixed(4)),
          double.parse(o.dy.toStringAsFixed(4)),
        ],
    ],
  };
  static Stroke fromJson(Map m) => Stroke(
    (m['c'] as num?)?.toInt() ?? 0xFFFFFFFF,
    (m['w'] as num?)?.toDouble() ?? .01,
    [
      for (final q in (m['p'] as List? ?? const []))
        if (q is List && q.length == 2)
          Offset((q[0] as num).toDouble(), (q[1] as num).toDouble()),
    ],
  );
}

/// Every adjustment, kept as data so edits stay non-destructive.
class ImageRecipe {
  int turns = 0;
  bool flipX = false;
  bool flipY = false;
  double brightness = 0,
      contrast = 1,
      saturation = 1,
      temperature = 0,
      tint = 0;
  double blur = 0, opacity = 1, radius = 0, border = 0;
  bool grayscale = false;
  int borderColor = 0xFFFFFFFF;
  int? background;
  String frame = 'none';
  String filter = 'none';
  int maxSide = 0;
  int quality = 85;
  final texts = <TextLayer>[];
  final strokes = <Stroke>[];

  Map<String, Object?> toJson() => {
    'turns': turns,
    'fx': flipX,
    'fy': flipY,
    'br': brightness,
    'co': contrast,
    'sa': saturation,
    'te': temperature,
    'ti': tint,
    'bl': blur,
    'op': opacity,
    'ra': radius,
    'bo': border,
    'gr': grayscale,
    'bc': borderColor,
    'bg': background,
    'fr': frame,
    'fi': filter,
    'max': maxSide,
    'q': quality,
    'texts': [for (final t in texts) t.toJson()],
    'strokes': [for (final s in strokes) s.toJson()],
  };

  static ImageRecipe? fromJson(Object? o) {
    if (o is! Map) return null;
    double d(String k, double def) => (o[k] as num?)?.toDouble() ?? def;
    final r = ImageRecipe()
      ..turns = (o['turns'] as num?)?.toInt() ?? 0
      ..flipX = o['fx'] == true
      ..flipY = o['fy'] == true
      ..brightness = d('br', 0)
      ..contrast = d('co', 1)
      ..saturation = d('sa', 1)
      ..temperature = d('te', 0)
      ..tint = d('ti', 0)
      ..blur = d('bl', 0)
      ..opacity = d('op', 1)
      ..radius = d('ra', 0)
      ..border = d('bo', 0)
      ..grayscale = o['gr'] == true
      ..borderColor = (o['bc'] as num?)?.toInt() ?? 0xFFFFFFFF
      ..background = (o['bg'] as num?)?.toInt()
      ..frame = '${o['fr'] ?? 'none'}'
      ..filter = '${o['fi'] ?? 'none'}'
      ..maxSide = (o['max'] as num?)?.toInt() ?? 0
      ..quality = (o['q'] as num?)?.toInt() ?? 85;
    for (final t in (o['texts'] as List? ?? const [])) {
      if (t is Map) r.texts.add(TextLayer.fromJson(t));
    }
    for (final s in (o['strokes'] as List? ?? const [])) {
      if (s is Map) r.strokes.add(Stroke.fromJson(s));
    }
    return r;
  }

  bool get needsAlpha => radius > 0 || opacity < 1 || frame == 'circle';

  /// A 4×5 colour matrix combining every colour adjustment.
  List<double> get matrix {
    var m = _identity;
    final f = imageFilters[filter];
    final sat = (grayscale ? 0.0 : saturation) * (f?.sat ?? 1);
    final con = contrast * (f?.con ?? 1);
    final bri = brightness + (f?.bri ?? 0);
    final tem = temperature + (f?.temp ?? 0);
    m = _mul(_saturation(sat), m);
    m = _mul(_contrast(con), m);
    m = _mul(_offset(bri * 255, bri * 255, bri * 255), m);
    m = _mul(_offset(tem * 40, tint * 30, -tem * 40), m);
    if (f?.sepia == true) m = _mul(_sepia, m);
    return m;
  }
}

class ImageFilterPreset {
  const ImageFilterPreset(
    this.en,
    this.es, {
    this.sat = 1,
    this.con = 1,
    this.bri = 0,
    this.temp = 0,
    this.sepia = false,
  });
  final String en, es;
  final double sat, con, bri, temp;
  final bool sepia;
}

const imageFilters = <String, ImageFilterPreset>{
  'none': ImageFilterPreset('Original', 'Original'),
  'vivid': ImageFilterPreset('Vivid', 'Vívido', sat: 1.4, con: 1.1),
  'warm': ImageFilterPreset('Warm', 'Cálido', temp: .35, sat: 1.1),
  'cool': ImageFilterPreset('Cool', 'Frío', temp: -.35),
  'fade': ImageFilterPreset('Fade', 'Desvanecido', con: .8, bri: .08, sat: .8),
  'vintage': ImageFilterPreset(
    'Vintage',
    'Vintage',
    sat: .7,
    temp: .25,
    con: .9,
  ),
  'noir': ImageFilterPreset('Noir', 'Noir', sat: 0, con: 1.35),
  'sepia': ImageFilterPreset('Sepia', 'Sepia', sepia: true),
  'dream': ImageFilterPreset(
    'Dreamy',
    'Soñador',
    bri: .1,
    con: .85,
    sat: 1.2,
    temp: .1,
  ),
  'punch': ImageFilterPreset('Punchy', 'Intenso', con: 1.3, sat: 1.25),
};

const _identity = <double>[
  1,
  0,
  0,
  0,
  0,
  0,
  1,
  0,
  0,
  0,
  0,
  0,
  1,
  0,
  0,
  0,
  0,
  0,
  1,
  0,
];

List<double> _mul(List<double> a, List<double> b) {
  // (a ∘ b): apply b, then a.
  final out = List<double>.filled(20, 0);
  for (var r = 0; r < 4; r++) {
    for (var c = 0; c < 5; c++) {
      var v = 0.0;
      for (var k = 0; k < 4; k++) {
        v += a[r * 5 + k] * b[k * 5 + c];
      }
      if (c == 4) v += a[r * 5 + 4];
      out[r * 5 + c] = v;
    }
  }
  return out;
}

List<double> _saturation(double s) {
  const lr = 0.2126, lg = 0.7152, lb = 0.0722;
  final i = 1 - s;
  return [
    lr * i + s,
    lg * i,
    lb * i,
    0,
    0,
    lr * i,
    lg * i + s,
    lb * i,
    0,
    0,
    lr * i,
    lg * i,
    lb * i + s,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ];
}

List<double> _contrast(double c) {
  final t = 128 * (1 - c);
  return [c, 0, 0, 0, t, 0, c, 0, 0, t, 0, 0, c, 0, t, 0, 0, 0, 1, 0];
}

List<double> _offset(double r, double g, double b) => [
  1,
  0,
  0,
  0,
  r,
  0,
  1,
  0,
  0,
  g,
  0,
  0,
  1,
  0,
  b,
  0,
  0,
  0,
  1,
  0,
];

const _sepia = <double>[
  .393,
  .769,
  .189,
  0,
  0,
  .349,
  .686,
  .168,
  0,
  0,
  .272,
  .534,
  .131,
  0,
  0,
  0,
  0,
  0,
  1,
  0,
];

enum _Tool { adjust, filters, transform, style, text, draw, export }

class MediaEditorScreen extends ConsumerStatefulWidget {
  const MediaEditorScreen({
    super.key,
    required this.bytes,
    required this.source,
    this.editing,
    this.recipe,
  });
  final Uint8List bytes;
  final MediaEntry source;
  final MediaEntry? editing;
  final ImageRecipe? recipe;
  @override
  ConsumerState<MediaEditorScreen> createState() => _MediaEditorScreenState();
}

class _MediaEditorScreenState extends ConsumerState<MediaEditorScreen> {
  final _boundary = GlobalKey();
  late Uint8List _bytes = widget.bytes;
  late ImageRecipe _r = widget.recipe ?? ImageRecipe();
  _Tool _tool = _Tool.adjust;
  ui.Image? _decoded;
  int _drawColor = 0xFFFF4D6D;
  double _drawWidth = 0.012;
  bool _saving = false;
  bool _fullRes = false;

  @override
  void initState() {
    super.initState();
    _decode();
  }

  Future<void> _decode() async {
    final codec = await ui.instantiateImageCodec(_bytes);
    final f = await codec.getNextFrame();
    if (mounted) setState(() => _decoded = f.image);
  }

  // Undo history: recipe snapshots paired with the working bytes (crops
  // replace the working copy; the original file is never touched).
  final _snapshots = <(ImageRecipe, Uint8List)>[];

  void _snap() {
    final copy = ImageRecipe.fromJson(_r.toJson());
    if (copy != null) _snapshots.add((copy, _bytes));
    if (_snapshots.length > 40) _snapshots.removeAt(0);
  }

  void _undoLast() {
    if (_snapshots.isEmpty) return;
    final (r, b) = _snapshots.removeLast();
    final bytesChanged = !identical(b, _bytes);
    setState(() {
      _r = r;
      _bytes = b;
    });
    if (bytesChanged) _decode();
  }

  void _edit(VoidCallback f) {
    _snap();
    setState(f);
  }

  @override
  Widget build(BuildContext context) {
    final es = isSpanish(context);
    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: tr(context, 'Edit image', 'Editar imagen'),
        showBackButton: true,
        actions: [
          PrismTopBarAction(
            icon: Icons.undo,
            tooltip: tr(context, 'Undo', 'Deshacer'),
            onPressed: _snapshots.isEmpty ? null : _undoLast,
          ),
          PrismTopBarAction(
            icon: Icons.restart_alt,
            tooltip: tr(context, 'Reset all', 'Restablecer todo'),
            onPressed: () => _edit(() => _r = ImageRecipe()),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: _decoded == null
                    ? const PrismLoadingState(size: 32)
                    : _preview(),
              ),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (final t in _Tool.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: PrismChip(
                      label: _toolLabel(context, t),
                      selected: _tool == t,
                      onTap: () => setState(() => _tool = t),
                    ),
                  ),
              ],
            ),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.34,
            ),
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                16,
                8,
                16,
                16 + MediaQuery.paddingOf(context).bottom,
              ),
              child: _panel(context, es),
            ),
          ),
        ],
      ),
    );
  }

  String _toolLabel(BuildContext c, _Tool t) => switch (t) {
    _Tool.adjust => tr(c, 'Adjust', 'Ajustar'),
    _Tool.filters => tr(c, 'Filters', 'Filtros'),
    _Tool.transform => tr(c, 'Crop & rotate', 'Recortar y girar'),
    _Tool.style => tr(c, 'Border & frame', 'Borde y marco'),
    _Tool.text => tr(c, 'Text', 'Texto'),
    _Tool.draw => tr(c, 'Draw', 'Dibujar'),
    _Tool.export => tr(c, 'Size & save', 'Tamaño y guardar'),
  };

  Widget _preview() {
    final im = _decoded!;
    final turned = _r.turns.isOdd;
    final aspect = turned ? im.height / im.width : im.width / im.height;
    return LayoutBuilder(
      builder: (context, c) {
        var w = c.maxWidth;
        var h = w / aspect;
        if (h > c.maxHeight) {
          h = c.maxHeight;
          w = h * aspect;
        }
        final borderPx = _r.border * w;
        final frame = _r.frame;
        final framePad = switch (frame) {
          'polaroid' => EdgeInsets.fromLTRB(w * .05, w * .05, w * .05, w * .18),
          'film' => EdgeInsets.symmetric(
            horizontal: w * .03,
            vertical: w * .08,
          ),
          'double' => EdgeInsets.all(w * .04),
          _ => EdgeInsets.zero,
        };
        Widget image = Image.memory(
          _bytes,
          fit: BoxFit.fill,
          gaplessPlayback: true,
        );
        image = Transform(
          alignment: Alignment.center,
          transform: Matrix4.diagonal3Values(
            _r.flipX ? -1 : 1,
            _r.flipY ? -1 : 1,
            1,
          ),
          child: image,
        );
        image = RotatedBox(quarterTurns: _r.turns, child: image);
        image = ColorFiltered(
          colorFilter: ColorFilter.matrix(_r.matrix),
          child: image,
        );
        if (_r.blur > 0) {
          image = ImageFiltered(
            imageFilter: ui.ImageFilter.blur(
              sigmaX: _r.blur * w * .02,
              sigmaY: _r.blur * w * .02,
            ),
            child: image,
          );
        }
        final content = SizedBox(
          width: w - framePad.horizontal - borderPx * 2,
          height: (w - framePad.horizontal - borderPx * 2) / aspect,
          child: LayoutBuilder(
            builder: (context, ic) => Stack(
              fit: StackFit.expand,
              children: [
                ClipRect(child: image),
                CustomPaint(painter: _StrokePainter(_r.strokes)),
                for (final t in _r.texts)
                  Positioned(
                    left: t.pos.dx * ic.maxWidth,
                    top: t.pos.dy * ic.maxHeight,
                    child: FractionalTranslation(
                      translation: const Offset(-.5, -.5),
                      child: GestureDetector(
                        onPanStart: _tool == _Tool.text ? (_) => _snap() : null,
                        onPanUpdate: _tool == _Tool.text
                            ? (d) => setState(() {
                                t.pos = Offset(
                                  (t.pos.dx + d.delta.dx / ic.maxWidth).clamp(
                                    0,
                                    1,
                                  ),
                                  (t.pos.dy + d.delta.dy / ic.maxHeight).clamp(
                                    0,
                                    1,
                                  ),
                                );
                              })
                            : null,
                        onTap: _tool == _Tool.text ? () => _editText(t) : null,
                        child: Text(
                          t.text,
                          style: TextStyle(
                            color: Color(t.color),
                            fontSize: t.size * ic.maxWidth,
                            fontWeight: t.bold
                                ? FontWeight.w800
                                : FontWeight.w400,
                            shadows: const [
                              Shadow(blurRadius: 4, color: Colors.black54),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                if (_tool == _Tool.draw)
                  GestureDetector(
                    onPanStart: (d) => _edit(
                      () => _r.strokes.add(
                        Stroke(_drawColor, _drawWidth, [
                          Offset(
                            d.localPosition.dx / ic.maxWidth,
                            d.localPosition.dy / ic.maxHeight,
                          ),
                        ]),
                      ),
                    ),
                    onPanUpdate: (d) => setState(
                      () => _r.strokes.last.points.add(
                        Offset(
                          d.localPosition.dx / ic.maxWidth,
                          d.localPosition.dy / ic.maxHeight,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
        Widget framed = Container(
          padding: EdgeInsets.all(borderPx),
          decoration: BoxDecoration(
            color: borderPx > 0 ? Color(_r.borderColor) : null,
            borderRadius: BorderRadius.circular(_r.radius * w * .5),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(
              math.max(0, _r.radius * w * .5 - borderPx),
            ),
            child: content,
          ),
        );
        if (frame != 'none' && frame != 'circle') {
          framed = Container(
            padding: framePad,
            decoration: BoxDecoration(
              color: frame == 'film'
                  ? const Color(0xFF111111)
                  : const Color(0xFFFAFAF7),
              border: frame == 'double'
                  ? Border.all(color: Color(_r.borderColor), width: w * .008)
                  : null,
            ),
            child: framed,
          );
        }
        if (frame == 'circle') framed = ClipOval(child: framed);
        if (_r.background != null)
          framed = ColoredBox(color: Color(_r.background!), child: framed);
        return RepaintBoundary(
          key: _boundary,
          child: Opacity(opacity: _r.opacity, child: framed),
        );
      },
    );
  }

  Widget _slider(
    String label,
    double v,
    double min,
    double max,
    ValueChanged<double> set, {
    double reset = 0,
  }) => Row(
    children: [
      SizedBox(
        width: 104,
        child: Text(label, style: Theme.of(context).textTheme.bodySmall),
      ),
      Expanded(
        child: Slider(
          value: v.clamp(min, max),
          min: min,
          max: max,
          onChangeStart: (_) => _snap(),
          onChanged: (x) => setState(() => set(x)),
        ),
      ),
      GestureDetector(
        onTap: () => _edit(() => set(reset)),
        child: SizedBox(
          width: 40,
          child: Text(
            v.toStringAsFixed(2),
            textAlign: TextAlign.end,
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ),
      ),
    ],
  );

  Widget _colors(
    int? value,
    ValueChanged<int> onPick, {
    bool allowNone = false,
    VoidCallback? onNone,
  }) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      if (allowNone)
        GestureDetector(
          onTap: onNone,
          child: CircleAvatar(
            radius: 14,
            child: Icon(
              Icons.block,
              size: 14,
              color: value == null
                  ? Theme.of(context).colorScheme.primary
                  : null,
            ),
          ),
        ),
      for (final c in const [
        0xFFFFFFFF,
        0xFF000000,
        0xFFFF4D6D,
        0xFFFF9F1C,
        0xFFFFD60A,
        0xFF2EC4B6,
        0xFF3A86FF,
        0xFF8338EC,
        0xFFF5E6CC,
        0xFF6B705C,
      ])
        GestureDetector(
          onTap: () => onPick(c),
          child: Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: Color(c),
              shape: BoxShape.circle,
              border: Border.all(
                color: value == c
                    ? Theme.of(context).colorScheme.primary
                    : Theme.of(context).dividerColor,
                width: value == c ? 3 : 1,
              ),
            ),
          ),
        ),
    ],
  );

  Widget _panel(BuildContext context, bool es) {
    switch (_tool) {
      case _Tool.adjust:
        return Column(
          children: [
            _slider(
              tr(context, 'Brightness', 'Brillo'),
              _r.brightness,
              -.5,
              .5,
              (v) => _r.brightness = v,
            ),
            _slider(
              tr(context, 'Contrast', 'Contraste'),
              _r.contrast,
              .4,
              1.8,
              (v) => _r.contrast = v,
              reset: 1,
            ),
            _slider(
              tr(context, 'Saturation', 'Saturación'),
              _r.saturation,
              0,
              2,
              (v) => _r.saturation = v,
              reset: 1,
            ),
            _slider(
              tr(context, 'Temperature', 'Temperatura'),
              _r.temperature,
              -1,
              1,
              (v) => _r.temperature = v,
            ),
            _slider(
              tr(context, 'Tint', 'Matiz'),
              _r.tint,
              -1,
              1,
              (v) => _r.tint = v,
            ),
            _slider(
              tr(context, 'Blur', 'Desenfoque'),
              _r.blur,
              0,
              1,
              (v) => _r.blur = v,
            ),
            _slider(
              tr(context, 'Opacity', 'Opacidad'),
              _r.opacity,
              .1,
              1,
              (v) => _r.opacity = v,
              reset: 1,
            ),
            PrismSwitchRow(
              title: tr(context, 'Grayscale', 'Escala de grises'),
              value: _r.grayscale,
              onChanged: (v) => _edit(() => _r.grayscale = v),
            ),
          ],
        );
      case _Tool.filters:
        return Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final f in imageFilters.entries)
              PrismChip(
                label: es ? f.value.es : f.value.en,
                selected: _r.filter == f.key,
                onTap: () => _edit(() => _r.filter = f.key),
              ),
          ],
        );
      case _Tool.transform:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                PrismButton(
                  label: tr(context, 'Rotate left', 'Girar izq.'),
                  icon: Icons.rotate_left,
                  density: PrismControlDensity.compact,
                  onPressed: () => _edit(() => _r.turns = (_r.turns + 3) % 4),
                ),
                PrismButton(
                  label: tr(context, 'Rotate right', 'Girar der.'),
                  icon: Icons.rotate_right,
                  density: PrismControlDensity.compact,
                  onPressed: () => _edit(() => _r.turns = (_r.turns + 1) % 4),
                ),
                PrismButton(
                  label: tr(context, 'Flip horizontal', 'Voltear horiz.'),
                  icon: Icons.flip,
                  density: PrismControlDensity.compact,
                  onPressed: () => _edit(() => _r.flipX = !_r.flipX),
                ),
                PrismButton(
                  label: tr(context, 'Flip vertical', 'Voltear vert.'),
                  icon: Icons.flip,
                  density: PrismControlDensity.compact,
                  onPressed: () => _edit(() => _r.flipY = !_r.flipY),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              tr(
                context,
                'Crop with an aspect preset',
                'Recortar con proporción',
              ),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final (label, spec) in [
                  (tr(context, 'Free', 'Libre'), PrismCropSpec.free),
                  ('1:1', PrismCropSpec.square),
                  (
                    tr(context, 'Profile picture', 'Foto de perfil'),
                    PrismCropSpec.avatar,
                  ),
                  (tr(context, 'Banner', 'Banner'), PrismCropSpec.banner),
                  (
                    tr(context, 'Background', 'Fondo'),
                    PrismCropSpec.background,
                  ),
                  ('4:3', const PrismCropSpec(aspect: 4 / 3)),
                  ('16:9', const PrismCropSpec(aspect: 16 / 9)),
                  ('9:16', const PrismCropSpec(aspect: 9 / 16)),
                ])
                  PrismChip(
                    label: label,
                    selected: false,
                    onTap: () => _crop(spec),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              tr(
                context,
                'Cropping uses Prism\'s cropper. The original file is kept untouched.',
                'El recorte usa el recortador de Prism. El archivo original no se modifica.',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        );
      case _Tool.style:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _slider(
              tr(context, 'Rounded corners', 'Esquinas'),
              _r.radius,
              0,
              1,
              (v) => _r.radius = v,
            ),
            _slider(
              tr(context, 'Border', 'Borde'),
              _r.border,
              0,
              .1,
              (v) => _r.border = v,
            ),
            _colors(_r.borderColor, (c) => _edit(() => _r.borderColor = c)),
            const SizedBox(height: 12),
            Text(
              tr(context, 'Frame', 'Marco'),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              children: [
                for (final (k, en, sp) in const [
                  ('none', 'None', 'Ninguno'),
                  ('polaroid', 'Instant photo', 'Foto instantánea'),
                  ('film', 'Film', 'Película'),
                  ('double', 'Mat', 'Paspartú'),
                  ('circle', 'Circle', 'Círculo'),
                ])
                  PrismChip(
                    label: es ? sp : en,
                    selected: _r.frame == k,
                    onTap: () => _edit(() => _r.frame = k),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              tr(context, 'Background colour', 'Color de fondo'),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 6),
            _colors(
              _r.background,
              (c) => _edit(() => _r.background = c),
              allowNone: true,
              onNone: () => _edit(() => _r.background = null),
            ),
          ],
        );
      case _Tool.text:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PrismButton(
              label: tr(context, 'Add text', 'Añadir texto'),
              icon: Icons.text_fields,
              onPressed: () async {
                final t = await mediaAskText(
                  context,
                  title: tr(context, 'Text', 'Texto'),
                );
                if (t == null || t.trim().isEmpty) return;
                _edit(() => _r.texts.add(TextLayer(text: t.trim())));
              },
            ),
            const SizedBox(height: 6),
            Text(
              tr(
                context,
                'Drag text on the image to move it. Tap it to edit.',
                'Arrastra el texto para moverlo. Tócalo para editarlo.',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        );
      case _Tool.draw:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _colors(_drawColor, (c) => setState(() => _drawColor = c)),
            _slider(
              tr(context, 'Brush size', 'Pincel'),
              _drawWidth,
              .003,
              .05,
              (v) => _drawWidth = v,
              reset: .012,
            ),
            Row(
              children: [
                PrismButton(
                  label: tr(context, 'Undo stroke', 'Deshacer trazo'),
                  icon: Icons.undo,
                  density: PrismControlDensity.compact,
                  enabled: _r.strokes.isNotEmpty,
                  onPressed: () => _edit(() => _r.strokes.removeLast()),
                ),
                const SizedBox(width: 8),
                PrismButton(
                  label: tr(context, 'Clear drawing', 'Borrar dibujo'),
                  density: PrismControlDensity.compact,
                  enabled: _r.strokes.isNotEmpty,
                  onPressed: () => _edit(() => _r.strokes.clear()),
                ),
              ],
            ),
          ],
        );
      case _Tool.export:
        final im = _decoded;
        final longest = im == null ? 0 : math.max(im.width, im.height);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              tr(
                context,
                'Resize (longest side)',
                'Redimensionar (lado mayor)',
              ),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              children: [
                PrismChip(
                  label: tr(
                    context,
                    'Original ($longest px)',
                    'Original ($longest px)',
                  ),
                  selected: _r.maxSide == 0,
                  onTap: () => _edit(() => _r.maxSide = 0),
                ),
                for (final s in const [2048, 1280, 1024, 512, 256, 128])
                  if (s < longest)
                    PrismChip(
                      label: '$s px',
                      selected: _r.maxSide == s,
                      onTap: () => _edit(() => _r.maxSide = s),
                    ),
              ],
            ),
            const SizedBox(height: 8),
            _slider(
              tr(context, 'JPEG quality', 'Calidad JPEG'),
              _r.quality.toDouble(),
              30,
              100,
              (v) => _r.quality = v.round(),
              reset: 85,
            ),
            Text(
              _r.needsAlpha
                  ? tr(
                      context,
                      'Saved as PNG to keep transparency.',
                      'Se guarda como PNG para conservar la transparencia.',
                    )
                  : tr(
                      context,
                      'Saved as JPEG at this quality.',
                      'Se guarda como JPEG con esta calidad.',
                    ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            PrismSwitchRow(
              title: tr(
                context,
                'Keep full resolution',
                'Mantener resolución completa',
              ),
              subtitle: tr(
                context,
                'Stored as a file on this device only. Off: stored as a synced Prism image (up to 1280 px).',
                'Se guarda como archivo solo en este dispositivo. Desactivado: imagen sincronizada (hasta 1280 px).',
              ),
              value: _fullRes,
              onChanged: (v) => setState(() => _fullRes = v),
            ),
            const SizedBox(height: 8),
            PrismButton(
              label: tr(context, 'Save as new copy', 'Guardar como copia'),
              icon: Icons.save_alt,
              tone: PrismButtonTone.filled,
              isLoading: _saving,
              onPressed: () => _save(replace: false),
            ),
            const SizedBox(height: 8),
            PrismButton(
              label: tr(
                context,
                'Save and use everywhere',
                'Guardar y usar en todas partes',
              ),
              icon: Icons.swap_horiz,
              isLoading: _saving,
              onPressed: () => _save(replace: true),
            ),
            const SizedBox(height: 4),
            Text(
              tr(
                context,
                'The original always stays in your library.',
                'El original siempre se queda en tu biblioteca.',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        );
    }
  }

  Future<void> _editText(TextLayer t) async {
    final s = await mediaAskText(
      context,
      title: tr(context, 'Edit text', 'Editar texto'),
      initial: t.text,
    );
    if (s == null) return;
    _edit(() {
      if (s.trim().isEmpty) {
        _r.texts.remove(t);
      } else {
        t.text = s.trim();
      }
    });
    if (!mounted) return;
    final size = await mediaChoose<double>(
      context,
      title: tr(context, 'Size and colour', 'Tamaño y color'),
      options: [
        (.05, tr(context, 'Small', 'Pequeño'), Icons.text_decrease),
        (.08, tr(context, 'Medium', 'Mediano'), Icons.text_fields),
        (.13, tr(context, 'Large', 'Grande'), Icons.text_increase),
        (
          -1,
          tr(context, 'Change colour', 'Cambiar color'),
          Icons.palette_outlined,
        ),
      ],
    );
    if (size == null || !mounted) return;
    if (size > 0) {
      _edit(() => t.size = size);
      return;
    }
    const palette = [
      0xFFFFFFFF,
      0xFF000000,
      0xFFFF4D6D,
      0xFFFFD60A,
      0xFF2EC4B6,
      0xFF3A86FF,
      0xFF8338EC,
    ];
    final c = await mediaChoose<int>(
      context,
      title: tr(context, 'Colour', 'Color'),
      options: [
        for (final c in palette)
          (
            c,
            '#${c.toRadixString(16).substring(2).toUpperCase()}',
            Icons.circle,
          ),
      ],
    );
    if (c != null) _edit(() => t.color = c);
  }

  Future<void> _crop(PrismCropSpec spec) async {
    final r = await PrismImageCrop.fromBytes(
      context,
      _bytes,
      spec: spec,
      originalId: widget.source.meta?.str('orig') ?? 'editor',
    );
    if (r == null || !mounted) return;
    _snap();
    setState(() {
      _bytes = r.bytes;
      _decoded = null;
      // Rotation and flips were applied before cropping in the cropper's
      // view of the original; start the cropped copy unrotated.
    });
    await _decode();
  }

  Future<void> _save({required bool replace}) async {
    final im = _decoded;
    final ctx = _boundary.currentContext;
    if (im == null || ctx == null) return;
    final es = isSpanish(context);
    setState(() => _saving = true);
    try {
      final box = ctx.findRenderObject()! as RenderRepaintBoundary;
      // Render at the source resolution (or the chosen size).
      final longest = math.max(im.width, im.height).toDouble();
      final target = _r.maxSide > 0
          ? math.min(_r.maxSide.toDouble(), longest)
          : math.min(longest, 4096.0);
      final shown = math.max(box.size.width, box.size.height);
      final ratio = (target / shown).clamp(0.2, 12.0);
      final out = await box.toImage(pixelRatio: ratio);
      final data = await out.toByteData(format: ui.ImageByteFormat.png);
      out.dispose();
      if (data == null) throw StateError('render');
      final png = data.buffer.asUint8List();
      final encoded = await compute(_encodeOutput, (
        png,
        _r.needsAlpha || _r.background == null && _r.frame == 'circle',
        _r.quality,
      ));
      final a = ref.read(mediaHubActionsProvider);
      String? newSrc;
      if (_fullRes) {
        final dir = await getTemporaryDirectory();
        final ext = _r.needsAlpha ? 'png' : 'jpg';
        final f = File(
          p.join(
            dir.path,
            'prism-edit-${DateTime.now().millisecondsSinceEpoch}.$ext',
          ),
        );
        await f.writeAsBytes(encoded);
        newSrc = await a.importFile(
          f.path,
          originalName: '${widget.source.displayName} (edited).$ext',
        );
        await f.delete().catchError((_) => f);
      } else {
        newSrc = await ref
            .read(socialMediaStoreProvider)
            .addImage(encoded, original: widget.source.meta?.str('orig'));
      }
      if (newSrc == null) throw StateError('store');
      final from = widget.source;
      await a.edit(
        newSrc,
        (r) => r
            .copyWith(
              title: '${from.displayName} (${es ? 'editado' : 'edited'})',
              tags: from.tags,
              isPrivate: from.isPrivate,
            )
            .withFields({
              ...r.fields,
              'editedFrom': from.src,
              'edits': _r.toJson(),
              'editedAt': DateTime.now().toIso8601String(),
              if (from.owners.isNotEmpty) 'owners': from.owners,
            }),
      );
      if (replace) {
        final old = widget.editing?.src ?? from.src;
        await a.replaceReferences(old, newSrc);
        for (final al in ref.read(mediaAlbumsProvider)) {
          if (al.items.contains(old) && !al.items.contains(newSrc)) {
            await a.saveAlbum(
              al.record.withFields({
                ...al.record.fields,
                'items': [for (final s in al.items) s == old ? newSrc : s],
              }),
            );
          }
        }
      }
      if (!mounted) return;
      PrismToast.show(context, message: tr(context, 'Saved', 'Guardado'));
      Navigator.of(context).pop();
    } catch (_) {
      if (mounted)
        PrismToast.error(
          context,
          message: tr(
            context,
            'Couldn\'t save the image.',
            'No se pudo guardar la imagen.',
          ),
        );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

Uint8List _encodeOutput((Uint8List, bool, int) args) {
  final (png, alpha, quality) = args;
  if (alpha) return png;
  final d = img.decodePng(png);
  if (d == null) return png;
  return img.encodeJpg(d, quality: quality);
}

class _StrokePainter extends CustomPainter {
  _StrokePainter(this.strokes);
  final List<Stroke> strokes;
  @override
  void paint(Canvas canvas, Size size) {
    for (final s in strokes) {
      final paint = Paint()
        ..color = Color(s.color)
        ..strokeWidth = s.width * size.width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      if (s.points.length == 1) {
        canvas.drawCircle(
          Offset(
            s.points.first.dx * size.width,
            s.points.first.dy * size.height,
          ),
          paint.strokeWidth / 2,
          paint..style = PaintingStyle.fill,
        );
        continue;
      }
      final path = Path()
        ..moveTo(
          s.points.first.dx * size.width,
          s.points.first.dy * size.height,
        );
      for (final pt in s.points.skip(1)) {
        path.lineTo(pt.dx * size.width, pt.dy * size.height);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_StrokePainter old) => true;
}
