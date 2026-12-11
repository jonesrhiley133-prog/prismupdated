/// Drawing in notes: pens, highlighter, eraser, shapes, colours, stroke
/// width, undo and redo. Stylus pressure is used only when the device
/// actually reports it; nothing is simulated. Handwriting recognition is
/// not offered because Prism has no on-device recogniser.
library;

import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';

import 'package:prism_plurality/features/notes/studio/note_blocks.dart';
import 'package:prism_plurality/features/notes/studio/studio_widgets.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

const sketchColors = <int>[0xFF1F1F1F, 0xFF5A5A5A, 0xFFD64545, 0xFFE58A2E, 0xFFE5C02E, 0xFF3FA34D, 0xFF2E8FD6, 0xFF6A4FD1, 0xFFC94FA8, 0xFFFFFFFF];

/// Paints a sketch scaled into the available box.
class SketchPainter extends CustomPainter {
  SketchPainter(this.data, {this.live, this.background = Colors.transparent, this.line});
  final SketchData data;
  final SketchStroke? live;
  final Color background;
  final Color? line;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width / data.width, size.height / data.height);
    canvas.save();
    canvas.scale(scale);
    if (line != null && data.background != 'blank') {
      PaperPainter(pattern: data.background, texture: 'none', line: line!, step: 28).paint(canvas, Size(data.width, data.height));
    }
    canvas.saveLayer(Rect.fromLTWH(0, 0, data.width, data.height), Paint());
    for (final s in [...data.strokes, ?live]) {
      paintStroke(canvas, s);
    }
    canvas.restore();
    canvas.restore();
  }

  static void paintStroke(Canvas canvas, SketchStroke s) {
    if (s.points.isEmpty) return;
    final paint = Paint()
      ..color = Color(s.color).withValues(alpha: s.tool == 'highlighter' ? 0.35 : 1)
      ..strokeWidth = s.width
      ..strokeCap = s.tool == 'highlighter' ? StrokeCap.square : StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    if (s.tool == 'eraser') {
      paint
        ..blendMode = BlendMode.clear
        ..color = const Color(0xFF000000);
    }
    final a = Offset(s.points.first.$1, s.points.first.$2);
    final b = Offset(s.points.last.$1, s.points.last.$2);
    switch (s.tool) {
      case 'line':
        canvas.drawLine(a, b, paint);
        return;
      case 'arrow':
        canvas.drawLine(a, b, paint);
        final ang = math.atan2(b.dy - a.dy, b.dx - a.dx);
        final len = 10 + s.width * 2;
        for (final d in [2.6, -2.6]) {
          canvas.drawLine(b, b + Offset(math.cos(ang + d) * len, math.sin(ang + d) * len), paint);
        }
        return;
      case 'rect':
        canvas.drawRect(Rect.fromPoints(a, b), paint);
        return;
      case 'ellipse':
        canvas.drawOval(Rect.fromPoints(a, b), paint);
        return;
    }
    if (s.points.length == 1) {
      canvas.drawCircle(a, s.width / 2, paint..style = PaintingStyle.fill);
      return;
    }
    final pr = s.pressures;
    if (pr != null && pr.length == s.points.length) {
      // Real pressure: vary the width segment by segment.
      for (var i = 1; i < s.points.length; i++) {
        final p0 = s.points[i - 1], p1 = s.points[i];
        paint.strokeWidth = s.width * (0.35 + pr[i] * 1.3);
        canvas.drawLine(Offset(p0.$1, p0.$2), Offset(p1.$1, p1.$2), paint);
      }
      return;
    }
    final path = Path()..moveTo(a.dx, a.dy);
    for (var i = 1; i < s.points.length - 1; i++) {
      final p0 = s.points[i], p1 = s.points[i + 1];
      path.quadraticBezierTo(p0.$1, p0.$2, (p0.$1 + p1.$1) / 2, (p0.$2 + p1.$2) / 2);
    }
    path.lineTo(b.dx, b.dy);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(SketchPainter old) => true;
}

/// Opens the full-screen sketch editor. Returns the new encoded sketch, or
/// null when cancelled.
Future<String?> editSketch(BuildContext context, String encoded) => Navigator.of(context, rootNavigator: true).push<String>(
  MaterialPageRoute(fullscreenDialog: true, builder: (_) => SketchEditor(initial: SketchData.decode(encoded))),
);

class SketchEditor extends StatefulWidget {
  const SketchEditor({super.key, required this.initial});
  final SketchData initial;

  @override
  State<SketchEditor> createState() => _SketchEditorState();
}

class _SketchEditorState extends State<SketchEditor> {
  late final List<SketchStroke> _strokes = [...widget.initial.strokes];
  final _redo = <SketchStroke>[];
  late String _bg = widget.initial.background;
  String _tool = 'pen';
  int _color = sketchColors.first;
  double _width = 3;
  SketchStroke? _live;
  bool _pressureSeen = false;
  bool _stylusOnly = false;
  int? _activePointer;

  SketchData get _data => SketchData(width: widget.initial.width, height: widget.initial.height, strokes: _strokes, background: _bg);

  (double, double) _toCanvas(Offset local, Size box) {
    final scale = math.min(box.width / _data.width, box.height / _data.height);
    return ((local.dx / scale).clamp(0, _data.width).toDouble(), (local.dy / scale).clamp(0, _data.height).toDouble());
  }

  bool _hasPressure(PointerEvent e) => e.kind == PointerDeviceKind.stylus && e.pressureMax > e.pressureMin;

  void _down(PointerDownEvent e, Size box) {
    if (_activePointer != null) return;
    if (_stylusOnly && e.kind != PointerDeviceKind.stylus && e.kind != PointerDeviceKind.invertedStylus) return;
    _activePointer = e.pointer;
    final pressure = _hasPressure(e);
    if (pressure) _pressureSeen = true;
    final tool = e.kind == PointerDeviceKind.invertedStylus ? 'eraser' : _tool;
    if (tool == 'erase-stroke') {
      _eraseAt(_toCanvas(e.localPosition, box));
      return;
    }
    setState(() {
      _live = SketchStroke(
        tool: tool,
        color: _color,
        width: tool == 'highlighter' ? _width * 4 : (tool == 'eraser' ? _width * 4 : _width),
        points: [_toCanvas(e.localPosition, box)],
        pressures: pressure && (tool == 'pen' || tool == 'marker') ? [_norm(e)] : null,
      );
    });
  }

  double _norm(PointerEvent e) => ((e.pressure - e.pressureMin) / (e.pressureMax - e.pressureMin)).clamp(0, 1).toDouble();

  void _move(PointerMoveEvent e, Size box) {
    if (e.pointer != _activePointer) return;
    if (_tool == 'erase-stroke') {
      _eraseAt(_toCanvas(e.localPosition, box));
      return;
    }
    final l = _live;
    if (l == null) return;
    final pt = _toCanvas(e.localPosition, box);
    setState(() {
      if (const {'line', 'arrow', 'rect', 'ellipse'}.contains(l.tool)) {
        if (l.points.length > 1) l.points.removeLast();
        l.points.add(pt);
      } else {
        l.points.add(pt);
        l.pressures?.add(_norm(e));
      }
    });
  }

  void _up(PointerEvent e) {
    if (e.pointer != _activePointer) return;
    _activePointer = null;
    final l = _live;
    if (l == null) return;
    setState(() {
      _strokes.add(l);
      _redo.clear();
      _live = null;
    });
  }

  void _eraseAt((double, double) p) {
    final hit = _strokes.lastIndexWhere((s) => s.points.any((q) => (q.$1 - p.$1).abs() < 12 && (q.$2 - p.$2).abs() < 12));
    if (hit >= 0) {
      setState(() {
        _redo.clear();
        _strokes.removeAt(hit);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final paper = _bg == 'dark' ? const Color(0xFF1D1E22) : const Color(0xFFFFFFFF);
    Widget tool(String id, IconData icon, String label) => PrismIconButton(
      icon: icon,
      tooltip: label,
      color: _tool == id ? cs.primary : null,
      onPressed: () => setState(() => _tool = id),
    );
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyZ, control: true): _undo,
        const SingleActivator(LogicalKeyboardKey.keyZ, meta: true): _undo,
        const SingleActivator(LogicalKeyboardKey.keyY, control: true): _redoOne,
        const SingleActivator(LogicalKeyboardKey.keyZ, meta: true, shift: true): _redoOne,
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: cs.surfaceContainerLow,
          body: SafeArea(
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
                child: Row(children: [
                  PrismIconButton(icon: AppIcons.close, tooltip: tr(context, 'Cancel', 'Cancelar'), onPressed: () => Navigator.of(context).pop()),
                  const SizedBox(width: 6),
                  Expanded(child: Text(tr(context, 'Sketch', 'Dibujo'), style: Theme.of(context).textTheme.titleMedium)),
                  PrismIconButton(icon: PhosphorIcons.arrowCounterClockwise(), tooltip: tr(context, 'Undo', 'Deshacer'), enabled: _strokes.isNotEmpty, onPressed: _undo),
                  PrismIconButton(icon: PhosphorIcons.arrowClockwise(), tooltip: tr(context, 'Redo', 'Rehacer'), enabled: _redo.isNotEmpty, onPressed: _redoOne),
                  PrismIconButton(
                    icon: PhosphorIcons.trash(),
                    tooltip: tr(context, 'Clear', 'Borrar todo'),
                    enabled: _strokes.isNotEmpty,
                    onPressed: () async {
                      final ok = await PrismDialog.confirm(context: context, title: tr(context, 'Clear the drawing?', '¿Borrar el dibujo?'), destructive: true, confirmLabel: tr(context, 'Clear', 'Borrar'), cancelLabel: tr(context, 'Cancel', 'Cancelar'));
                      if (ok) {
                        setState(() {
                          _redo
                            ..clear()
                            ..addAll(_strokes.reversed);
                          _strokes.clear();
                        });
                      }
                    },
                  ),
                  const SizedBox(width: 6),
                  PrismButton(label: tr(context, 'Done', 'Listo'), tone: PrismButtonTone.filled, density: PrismControlDensity.compact, onPressed: () => Navigator.of(context).pop(_data.encode())),
                ]),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(children: [
                  tool('pen', PhosphorIcons.pen(), tr(context, 'Pen', 'Bolígrafo')),
                  tool('marker', PhosphorIcons.paintBrush(), tr(context, 'Marker', 'Rotulador')),
                  tool('highlighter', PhosphorIcons.highlighter(), tr(context, 'Highlighter', 'Resaltador')),
                  tool('eraser', PhosphorIcons.eraser(), tr(context, 'Eraser', 'Goma')),
                  tool('erase-stroke', PhosphorIcons.selectionSlash(), tr(context, 'Stroke eraser', 'Borrar trazos')),
                  tool('line', PhosphorIcons.lineSegment(), tr(context, 'Line', 'Línea')),
                  tool('arrow', PhosphorIcons.arrowUpRight(), tr(context, 'Arrow', 'Flecha')),
                  tool('rect', PhosphorIcons.square(), tr(context, 'Rectangle', 'Rectángulo')),
                  tool('ellipse', PhosphorIcons.circle(), tr(context, 'Ellipse', 'Elipse')),
                  const SizedBox(width: 10),
                  for (final c in sketchColors)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Semantics(
                        button: true,
                        selected: _color == c,
                        label: '#${c.toRadixString(16).substring(2)}',
                        child: GestureDetector(
                          onTap: () => setState(() => _color = c),
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(color: Color(c), shape: BoxShape.circle, border: Border.all(color: _color == c ? cs.primary : cs.outlineVariant, width: _color == c ? 3 : 1)),
                          ),
                        ),
                      ),
                    ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(children: [
                  Text(tr(context, 'Size', 'Grosor'), style: Theme.of(context).textTheme.labelMedium),
                  Expanded(child: Slider(value: _width, min: 1, max: 24, onChanged: (v) => setState(() => _width = v))),
                  PrismPopupMenu<String>(
                    icon: PhosphorIcons.gridFour(),
                    tooltip: tr(context, 'Background', 'Fondo'),
                    onSelected: (v) => setState(() => _bg = v),
                    items: [
                      PrismMenuItem(value: 'blank', label: tr(context, 'Blank', 'En blanco'), icon: PhosphorIcons.square()),
                      PrismMenuItem(value: 'lined', label: tr(context, 'Lined', 'Rayado'), icon: PhosphorIcons.rows()),
                      PrismMenuItem(value: 'dots', label: tr(context, 'Dotted', 'Punteado'), icon: PhosphorIcons.dotsNine()),
                      PrismMenuItem(value: 'grid', label: tr(context, 'Grid', 'Cuadrícula'), icon: PhosphorIcons.gridFour()),
                    ],
                  ),
                  if (_pressureSeen)
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Tooltip(
                        message: tr(context, 'Your stylus reports pressure, so lines vary with it.', 'Tu lápiz informa la presión; el trazo varía con ella.'),
                        child: Icon(PhosphorIcons.penNib(), size: 18, color: cs.primary),
                      ),
                    ),
                  const SizedBox(width: 8),
                  PrismChip(label: tr(context, 'Stylus only', 'Solo lápiz'), selected: _stylusOnly, onTap: () => setState(() => _stylusOnly = !_stylusOnly)),
                ]),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: _data.width / _data.height,
                      child: LayoutBuilder(builder: (context, c) {
                        final box = Size(c.maxWidth, c.maxHeight);
                        return Semantics(
                          label: tr(context, 'Drawing canvas, ${_strokes.length} strokes', 'Lienzo de dibujo, ${_strokes.length} trazos'),
                          child: Listener(
                            onPointerDown: (e) => _down(e, box),
                            onPointerMove: (e) => _move(e, box),
                            onPointerUp: _up,
                            onPointerCancel: _up,
                            child: DecoratedBox(
                              decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(8), border: Border.all(color: cs.outlineVariant)),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: CustomPaint(
                                  size: box,
                                  painter: SketchPainter(_data, live: _live, line: (_bg == 'dark' ? Colors.white : Colors.black).withValues(alpha: 0.1)),
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  void _undo() {
    if (_strokes.isEmpty) return;
    setState(() => _redo.add(_strokes.removeLast()));
  }

  void _redoOne() {
    if (_redo.isEmpty) return;
    setState(() => _strokes.add(_redo.removeLast()));
  }
}
